import 'package:flutter_test/flutter_test.dart';
import 'package:niyata/models/timer_state.dart';
import 'package:niyata/services/notification_service.dart';

class _FakeNotificationClient implements NotificationClient {
  bool permissionGranted = true;
  bool exactAlarms = true;
  int permissionRequests = 0;
  final List<({int id, String title, String body, DateTime? countdownEndTime})>
  ongoingCalls = [];
  final List<
    ({
      int id,
      String title,
      String body,
      DateTime scheduledTime,
      bool exact,
      bool enableSound,
      bool enableVibration,
    })
  >
  scheduledCalls = [];
  final List<int> cancelledIds = [];

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> requestPermission() async {
    permissionRequests += 1;
    return permissionGranted;
  }

  @override
  Future<bool> canScheduleExactAlarms() async => exactAlarms;

  @override
  Future<void> showOngoing({
    required int id,
    required String title,
    required String body,
    required DateTime? countdownEndTime,
  }) async {
    ongoingCalls.add((
      id: id,
      title: title,
      body: body,
      countdownEndTime: countdownEndTime,
    ));
  }

  @override
  Future<void> scheduleCompletion({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledTime,
    required bool exact,
    required bool enableSound,
    required bool enableVibration,
  }) async {
    scheduledCalls.add((
      id: id,
      title: title,
      body: body,
      scheduledTime: scheduledTime,
      exact: exact,
      enableSound: enableSound,
      enableVibration: enableVibration,
    ));
  }

  @override
  Future<void> cancel(int id) async {
    cancelledIds.add(id);
  }
}

void main() {
  group('NotificationService', () {
    test(
      'requests permission once per session and skips unsupported platforms',
      () async {
        final client = _FakeNotificationClient();
        final supported = NotificationService(
          client: client,
          isSupportedPlatform: () => true,
        );

        expect(await supported.requestPermissionOnFirstTimerStart(), isTrue);
        expect(await supported.requestPermissionOnFirstTimerStart(), isTrue);
        expect(client.permissionRequests, 1);

        final unsupported = NotificationService(
          client: client,
          isSupportedPlatform: () => false,
        );
        expect(await unsupported.requestPermissionOnFirstTimerStart(), isFalse);
        await unsupported.scheduleCompletion(
          endTime: DateTime.utc(2026, 12, 21, 12),
          sessionType: TimerSessionType.focus,
          breakDuration: const Duration(minutes: 5),
        );
        expect(client.scheduledCalls, isEmpty);
      },
    );

    test(
      'schedules focus and break completion with exact/inexact fallback and sound/vibration flags',
      () async {
        final client = _FakeNotificationClient();
        final service = NotificationService(
          client: client,
          isSupportedPlatform: () => true,
        );
        final end = DateTime.utc(2026, 12, 21, 12, 25);

        await service.scheduleCompletion(
          endTime: end,
          sessionType: TimerSessionType.focus,
          breakDuration: const Duration(minutes: 5),
          enableSound: true,
          enableVibration: false,
        );
        expect(client.scheduledCalls, hasLength(1));
        expect(client.scheduledCalls.first.title, 'Focus complete');
        expect(client.scheduledCalls.first.body, 'Take a 5m break');
        expect(client.scheduledCalls.first.exact, isTrue);
        expect(client.scheduledCalls.first.enableSound, isTrue);
        expect(client.scheduledCalls.first.enableVibration, isFalse);

        client.exactAlarms = false;
        await service.scheduleCompletion(
          endTime: end,
          sessionType: TimerSessionType.breakSession,
          breakDuration: const Duration(minutes: 5),
        );
        expect(client.scheduledCalls.last.title, 'Break complete');
        expect(client.scheduledCalls.last.body, 'Ready to focus');
        expect(client.scheduledCalls.last.exact, isFalse);
      },
    );

    test('formats ongoing countdown and static paused notification', () async {
      final client = _FakeNotificationClient();
      final service = NotificationService(
        client: client,
        isSupportedPlatform: () => true,
      );
      final end = DateTime.utc(2026, 12, 21, 12, 25);

      await service.showOngoingCountdown(
        endTime: end,
        sessionType: TimerSessionType.focus,
      );
      expect(client.ongoingCalls.last.countdownEndTime, end);

      await service.showOngoingPaused(
        remaining: const Duration(minutes: 12, seconds: 34),
        sessionType: TimerSessionType.focus,
      );
      expect(client.ongoingCalls.last.countdownEndTime, isNull);
      expect(client.ongoingCalls.last.body, 'Paused · 12:34 left');

      await service.cancelAll();
      expect(client.cancelledIds, [
        NotificationService.completionNotificationId,
        NotificationService.ongoingNotificationId,
      ]);
    });
  });
}

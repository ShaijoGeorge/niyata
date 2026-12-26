import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:niyata/models/timer_state.dart';
import 'package:niyata/services/audio_service.dart';
import 'package:niyata/services/notification_service.dart';
import 'package:niyata/services/preferences_service.dart';
import 'package:niyata/services/timer_service.dart';

class _FakeAudioService implements AudioService {
  int playCount = 0;

  @override
  Future<void> playCompletion() async {
    playCount++;
  }

  @override
  void dispose() {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late DateTime currentNow;
  late _FakeAudioService fakeAudio;
  late _FakeNotificationClient fakeNotifications;
  late PreferencesService prefsService;
  late int vibrateCount;

  TimerService createService() {
    return TimerService(
      audioService: fakeAudio,
      notificationService: NotificationService(
        client: fakeNotifications,
        isSupportedPlatform: () => true,
      ),
      preferencesService: prefsService,
      now: () => currentNow,
      onVibrate: () async {
        vibrateCount++;
      },
    );
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    currentNow = DateTime(2026, 12, 17, 10, 0, 0);
    fakeAudio = _FakeAudioService();
    fakeNotifications = _FakeNotificationClient();
    prefsService = PreferencesService();
    vibrateCount = 0;
  });

  test(
    'Initial timer duration defaults to 25m focus and 5m break in idle state',
    () {
      final service = createService();
      addTearDown(service.dispose);

      expect(service.state.sessionType, TimerSessionType.focus);
      expect(service.state.status, TimerStatus.idle);
      expect(service.state.focusDuration, const Duration(minutes: 25));
      expect(service.state.breakDuration, const Duration(minutes: 5));
      expect(service.state.remaining, const Duration(minutes: 25));
      expect(service.state.endTime, isNull);
      expect(service.state.formattedTime, '25:00');
    },
  );

  test('Starting a session begins countdown with absolute endTime', () {
    final service = createService();
    addTearDown(service.dispose);

    service.start();

    expect(service.state.isRunning, isTrue);
    expect(service.state.endTime, currentNow.add(const Duration(minutes: 25)));
    expect(service.state.formattedTime, '25:00');
  });

  test('Pausing a session stops decreasing and clears endTime', () {
    final service = createService();
    addTearDown(service.dispose);

    service.start();
    currentNow = currentNow.add(const Duration(minutes: 5));
    service.pause();

    expect(service.state.isPaused, isTrue);
    expect(service.state.endTime, isNull);
    expect(service.state.remaining, const Duration(minutes: 20));

    // Advancing clock while paused does not change remaining time.
    currentNow = currentNow.add(const Duration(minutes: 3));
    service.syncWithClock();
    expect(service.state.remaining, const Duration(minutes: 20));
  });

  test(
    'Resuming a session continues countdown from saved remaining duration',
    () {
      final service = createService();
      addTearDown(service.dispose);

      service.start();
      currentNow = currentNow.add(const Duration(minutes: 5));
      service.pause();

      currentNow = currentNow.add(const Duration(minutes: 10));
      service.start();

      expect(service.state.isRunning, isTrue);
      expect(
        service.state.endTime,
        currentNow.add(const Duration(minutes: 20)),
      );

      currentNow = currentNow.add(const Duration(minutes: 2));
      service.syncWithClock();
      expect(service.state.remaining, const Duration(minutes: 18));
    },
  );

  test(
    'Resetting a session restores configured duration from running, paused, and finished',
    () async {
      final service = createService();
      addTearDown(service.dispose);

      // From running
      service.start();
      currentNow = currentNow.add(const Duration(minutes: 4));
      service.reset();
      expect(service.state.status, TimerStatus.idle);
      expect(service.state.remaining, const Duration(minutes: 25));
      expect(service.state.endTime, isNull);

      // From paused
      service.start();
      currentNow = currentNow.add(const Duration(minutes: 2));
      service.pause();
      service.reset();
      expect(service.state.status, TimerStatus.idle);
      expect(service.state.remaining, const Duration(minutes: 25));

      // From finished
      service.start();
      currentNow = currentNow.add(const Duration(minutes: 25));
      service.syncWithClock();
      await Future<void>.delayed(Duration.zero);
      expect(service.state.isFinished, isTrue);

      service.reset();
      expect(service.state.status, TimerStatus.idle);
      expect(service.state.isFinished, isFalse);
      expect(service.state.remaining, const Duration(minutes: 25));
    },
  );

  test(
    'Timer expiration transitions to finished and clamps negative duration to zero',
    () async {
      final service = createService();
      addTearDown(service.dispose);

      service.start();
      currentNow = currentNow.add(const Duration(minutes: 30));
      service.syncWithClock();
      await Future<void>.delayed(Duration.zero);

      expect(service.state.isFinished, isTrue);
      expect(service.state.remaining, Duration.zero);
      expect(service.state.endTime, isNull);
      expect(service.state.displayText, '00:00');
    },
  );

  test(
    'Completion callback and alerts are invoked only once per expiration',
    () async {
      final service = createService();
      addTearDown(service.dispose);

      int finishedNotifications = 0;
      service.addListener(() {
        if (service.state.isFinished) {
          finishedNotifications++;
        }
      });

      service.start();
      currentNow = currentNow.add(const Duration(minutes: 25));
      service.syncWithClock();
      service.syncWithClock();
      service.pause();
      service.start();
      await Future<void>.delayed(Duration.zero);

      expect(finishedNotifications, 1);
      expect(fakeAudio.playCount, 1);
      expect(vibrateCount, 1);
    },
  );

  test(
    'Focus-to-break transition switches session and starts break countdown',
    () async {
      final service = createService();
      addTearDown(service.dispose);

      service.start();
      currentNow = currentNow.add(const Duration(minutes: 25));
      service.syncWithClock();
      await Future<void>.delayed(Duration.zero);
      expect(service.state.isFinished, isTrue);

      service.startBreak();

      expect(service.state.sessionType, TimerSessionType.breakSession);
      expect(service.state.sessionLabel, 'BREAK');
      expect(service.state.isRunning, isTrue);
      expect(service.state.remaining, const Duration(minutes: 5));
      expect(service.state.formattedTime, '05:00');
      expect(service.state.endTime, currentNow.add(const Duration(minutes: 5)));

      currentNow = currentNow.add(const Duration(minutes: 1));
      service.pause();
      expect(service.state.remaining, const Duration(minutes: 4));

      service.reset();
      expect(service.state.remaining, const Duration(minutes: 5));
      expect(service.state.status, TimerStatus.idle);

      service.switchSession(TimerSessionType.focus);
      expect(service.state.sessionType, TimerSessionType.focus);
      expect(service.state.remaining, const Duration(minutes: 25));
    },
  );

  test(
    'Restoring persisted running timer state recovers accurate remaining time',
    () async {
      final service1 = createService();
      service1.start();
      await Future<void>.delayed(Duration.zero);
      service1.dispose();

      // Simulate app closed for 7 minutes, then reopened.
      currentNow = currentNow.add(const Duration(minutes: 7));
      final service2 = createService();
      addTearDown(service2.dispose);
      await service2.restore();

      expect(service2.state.isRunning, isTrue);
      expect(service2.state.remaining, const Duration(minutes: 18));
    },
  );

  test(
    'Restoring persisted paused timer state recovers exact paused duration',
    () async {
      final service1 = createService();
      service1.start();
      currentNow = currentNow.add(const Duration(minutes: 6));
      service1.pause();
      await Future<void>.delayed(Duration.zero);
      service1.dispose();

      // Simulate app closed for 1 hour while paused.
      currentNow = currentNow.add(const Duration(hours: 1));
      final service2 = createService();
      addTearDown(service2.dispose);
      await service2.restore();

      expect(service2.state.isPaused, isTrue);
      expect(service2.state.remaining, const Duration(minutes: 19));
      expect(service2.state.endTime, isNull);
    },
  );

  test(
    'restore(resetIfMissing: true) resets running timer when storage was cleared',
    () async {
      final service = createService();
      addTearDown(service.dispose);

      service.start();
      await Future<void>.delayed(Duration.zero);
      currentNow = currentNow.add(const Duration(minutes: 3));
      service.syncWithClock();
      expect(service.state.isRunning, isTrue);

      final prefs = await SharedPreferences.getInstance();
      await prefs.clear();
      await service.restore(resetIfMissing: true);

      expect(service.state.isRunning, isFalse);
      expect(service.state.status, TimerStatus.idle);
      expect(service.state.remaining, service.state.focusDuration);
    },
  );

  test(
    'Restoring persisted expired running timer completes without alerts',
    () async {
      final service1 = createService();
      service1.start();
      await Future<void>.delayed(Duration.zero);
      service1.dispose();

      // Simulate app closed past the 25-minute end time.
      currentNow = currentNow.add(const Duration(minutes: 30));
      final service2 = createService();
      addTearDown(service2.dispose);
      await service2.restore();

      expect(service2.state.isFinished, isTrue);
      expect(service2.state.remaining, Duration.zero);
      expect(fakeAudio.playCount, 0);
      expect(vibrateCount, 0);
    },
  );

  test('Multiple pause and resume cycles have zero time drift', () {
    final service = createService();
    addTearDown(service.dispose);

    service.start();
    for (int i = 0; i < 5; i++) {
      currentNow = currentNow.add(const Duration(minutes: 2, seconds: 30));
      service.pause();
      currentNow = currentNow.add(const Duration(seconds: 40));
      service.start();
    }

    // 5 * 2.5 minutes = 12.5 minutes elapsed -> 12m30s remaining.
    currentNow = currentNow.add(const Duration(seconds: 30));
    service.syncWithClock();
    expect(service.state.remaining, const Duration(minutes: 12));
  });

  test('Sound and vibration preferences gate completion feedback', () async {
    final service = createService();
    addTearDown(service.dispose);
    service.enableSound = false;
    service.enableVibration = false;

    service.start();
    currentNow = currentNow.add(const Duration(minutes: 25));
    service.syncWithClock();
    await Future<void>.delayed(Duration.zero);

    expect(service.state.isFinished, isTrue);
    expect(fakeAudio.playCount, 0);
    expect(vibrateCount, 0);
  });

  test(
    'configureDurations validates bounds and does not alter running session',
    () {
      final service = createService();
      addTearDown(service.dispose);

      service.start();
      currentNow = currentNow.add(const Duration(minutes: 5));
      service.syncWithClock();
      expect(service.state.remaining, const Duration(minutes: 20));

      service.configureDurations(
        focusDuration: const Duration(minutes: 200),
        breakDuration: const Duration(minutes: 0),
      );

      // Running session remains unaffected; next session gets clamped values.
      expect(service.state.remaining, const Duration(minutes: 20));
      expect(service.state.focusDuration, const Duration(minutes: 120));
      expect(service.state.breakDuration, const Duration(minutes: 1));

      service.reset();
      expect(service.state.remaining, const Duration(minutes: 120));
    },
  );

  test(
    'configureDurations protects paused, break, and finished sessions while updating subsequent sessions',
    () async {
      final service = createService();
      addTearDown(service.dispose);

      // Paused focus session: remaining preserved, next session gets 50/10.
      service.start();
      currentNow = currentNow.add(const Duration(minutes: 5));
      service.pause();
      expect(service.state.isPaused, isTrue);
      expect(service.state.remaining, const Duration(minutes: 20));

      service.configureDurations(
        focusDuration: const Duration(minutes: 50),
        breakDuration: const Duration(minutes: 10),
      );
      expect(service.state.isPaused, isTrue);
      expect(service.state.remaining, const Duration(minutes: 20));
      expect(service.state.focusDuration, const Duration(minutes: 50));
      expect(service.state.breakDuration, const Duration(minutes: 10));

      // Complete current focus session, then start break -> uses new 10m break.
      service.start();
      currentNow = currentNow.add(const Duration(minutes: 20));
      service.syncWithClock();
      await Future<void>.delayed(Duration.zero);
      expect(service.state.isFinished, isTrue);

      // Configuring while finished preserves DONE state until next session starts.
      service.configureDurations(
        focusDuration: const Duration(minutes: 90),
        breakDuration: const Duration(minutes: 15),
      );
      expect(service.state.isFinished, isTrue);
      expect(service.state.remaining, Duration.zero);

      service.startBreak();
      expect(service.state.isBreak, isTrue);
      expect(service.state.isRunning, isTrue);
      expect(service.state.remaining, const Duration(minutes: 15));

      // Running break and paused break are also preserved.
      currentNow = currentNow.add(const Duration(minutes: 3));
      service.syncWithClock();
      service.configureDurations(
        focusDuration: const Duration(minutes: 45),
        breakDuration: const Duration(minutes: 5),
      );
      expect(service.state.isRunning, isTrue);
      expect(service.state.remaining, const Duration(minutes: 12));

      service.pause();
      service.configureDurations(
        focusDuration: const Duration(minutes: 60),
        breakDuration: const Duration(minutes: 8),
      );
      expect(service.state.isPaused, isTrue);
      expect(service.state.remaining, const Duration(minutes: 12));

      service.startFocus();
      expect(service.state.isBreak, isFalse);
      expect(service.state.remaining, const Duration(minutes: 60));
    },
  );

  test(
    'TimerService triggers scheduled & ongoing notifications across start, pause, resume, reset, and foreground/background finish',
    () async {
      final client = _FakeNotificationClient();
      final notifService = NotificationService(
        client: client,
        isSupportedPlatform: () => true,
      );
      bool foreground = true;

      final service = TimerService(
        audioService: fakeAudio,
        notificationService: notifService,
        preferencesService: PreferencesService(),
        now: () => currentNow,
        onVibrate: () async {},
        isAppForeground: () => foreground,
      );
      addTearDown(service.dispose);

      // Start -> schedules completion and posts ongoing countdown.
      service.start();
      await Future<void>.delayed(Duration.zero);
      expect(client.scheduledCalls, hasLength(1));
      expect(client.ongoingCalls, hasLength(1));
      expect(client.ongoingCalls.last.countdownEndTime, isNotNull);

      // Pause -> cancels completion and switches ongoing to static paused text.
      currentNow = currentNow.add(const Duration(minutes: 12, seconds: 26));
      service.pause();
      await Future<void>.delayed(Duration.zero);
      expect(
        client.cancelledIds,
        contains(NotificationService.completionNotificationId),
      );
      expect(client.ongoingCalls.last.countdownEndTime, isNull);
      expect(client.ongoingCalls.last.body, 'Paused · 12:34 left');

      // Resume -> reschedules completion for new endTime & restores countdown.
      service.start();
      await Future<void>.delayed(Duration.zero);
      expect(client.scheduledCalls, hasLength(2));
      expect(client.ongoingCalls.last.countdownEndTime, isNotNull);

      // Foreground finish -> cancels scheduled completion to avoid double alert & dismisses ongoing.
      client.cancelledIds.clear();
      currentNow = currentNow.add(const Duration(minutes: 13));
      service.syncWithClock();
      await Future<void>.delayed(Duration.zero);
      expect(
        client.cancelledIds,
        contains(NotificationService.completionNotificationId),
      );
      expect(
        client.cancelledIds,
        contains(NotificationService.ongoingNotificationId),
      );

      // Background finish -> dismisses ongoing, keeps scheduled completion alert.
      service.reset();
      await Future<void>.delayed(Duration.zero);
      client.cancelledIds.clear();
      foreground = false;
      service.start();
      await Future<void>.delayed(Duration.zero);
      currentNow = currentNow.add(const Duration(minutes: 25));
      service.syncWithClock();
      await Future<void>.delayed(Duration.zero);
      expect(
        client.cancelledIds,
        contains(NotificationService.ongoingNotificationId),
      );
      expect(
        client.cancelledIds.contains(
          NotificationService.completionNotificationId,
        ),
        isFalse,
      );
    },
  );

  test(
    'Denied notification permission invokes callback once and skips scheduling',
    () async {
      final client = _FakeNotificationClient()..permissionGranted = false;
      var deniedCallbacks = 0;
      final service = TimerService(
        audioService: fakeAudio,
        notificationService: NotificationService(
          client: client,
          isSupportedPlatform: () => true,
        ),
        preferencesService: prefsService,
        now: () => currentNow,
        onNotificationPermissionDenied: () => deniedCallbacks++,
      );
      addTearDown(service.dispose);

      service.start();
      await Future<void>.delayed(Duration.zero);

      expect(client.permissionRequests, 1);
      expect(deniedCallbacks, 1);
      expect(client.scheduledCalls, isEmpty);
      expect(client.ongoingCalls, isEmpty);

      // Subsequent start in the same session does not re-prompt the OS permission dialog.
      service.pause();
      await Future<void>.delayed(Duration.zero);
      service.start();
      await Future<void>.delayed(Duration.zero);
      expect(client.permissionRequests, 1);
      expect(deniedCallbacks, 2);
      expect(client.scheduledCalls, isEmpty);
    },
  );
}

class _FakeNotificationClient implements NotificationClient {
  bool permissionGranted = true;
  int permissionRequests = 0;
  final List<({int id, String title, String body, DateTime? countdownEndTime})>
  ongoingCalls = [];
  final List<({int id, DateTime scheduledTime})> scheduledCalls = [];
  final List<int> cancelledIds = [];

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> requestPermission() async {
    permissionRequests += 1;
    return permissionGranted;
  }

  @override
  Future<bool> canScheduleExactAlarms() async => true;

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
    scheduledCalls.add((id: id, scheduledTime: scheduledTime));
  }

  @override
  Future<void> cancel(int id) async {
    cancelledIds.add(id);
  }
}

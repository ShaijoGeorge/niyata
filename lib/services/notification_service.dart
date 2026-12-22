import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../models/timer_state.dart';

/// Platform-neutral adapter over local notifications for deterministic testing.
abstract class NotificationClient {
  Future<void> initialize();
  Future<bool> requestPermission();
  Future<bool> canScheduleExactAlarms();
  Future<void> showOngoing({
    required int id,
    required String title,
    required String body,
    required DateTime? countdownEndTime,
  });
  Future<void> scheduleCompletion({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledTime,
    required bool exact,
    required bool enableSound,
    required bool enableVibration,
  });
  Future<void> cancel(int id);
}

class FlutterLocalNotificationClient implements NotificationClient {
  static const String _ongoingChannelId = 'niyata_timer_ongoing';
  static const String _ongoingChannelName = 'Timer Countdown';
  static const String _completionChannelId = 'niyata_timer_completion';
  static const String _completionChannelName = 'Timer Alerts';
  static const String _silentCompletionChannelId =
      'niyata_timer_completion_silent';
  static const String _silentCompletionChannelName = 'Timer Silent Alerts';

  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;

  FlutterLocalNotificationClient({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  @override
  Future<void> initialize() async {
    if (_initialized) return;
    tz_data.initializeTimeZones();

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosInit = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    const settings = InitializationSettings(android: androidInit, iOS: iosInit);
    await _plugin.initialize(settings: settings);

    final androidPlugin = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (androidPlugin != null) {
      await androidPlugin.createNotificationChannel(
        const AndroidNotificationChannel(
          _ongoingChannelId,
          _ongoingChannelName,
          description: 'Live countdown while a focus or break timer runs.',
          importance: Importance.low,
          playSound: false,
          enableVibration: false,
          showBadge: false,
        ),
      );
      await androidPlugin.createNotificationChannel(
        const AndroidNotificationChannel(
          _completionChannelId,
          _completionChannelName,
          description: 'Alerts when a focus or break session completes.',
          importance: Importance.high,
          playSound: true,
          enableVibration: true,
        ),
      );
      await androidPlugin.createNotificationChannel(
        const AndroidNotificationChannel(
          _silentCompletionChannelId,
          _silentCompletionChannelName,
          description: 'Silent alerts when sound and vibration are disabled.',
          importance: Importance.high,
          playSound: false,
          enableVibration: false,
        ),
      );
    }

    _initialized = true;
  }

  @override
  Future<bool> requestPermission() async {
    await initialize();
    if (defaultTargetPlatform == TargetPlatform.android) {
      final androidPlugin = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      if (androidPlugin == null) return false;
      final enabled = await androidPlugin.areNotificationsEnabled() ?? false;
      if (enabled) return true;
      return (await androidPlugin.requestNotificationsPermission()) ?? false;
    }
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      final iosPlugin = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      if (iosPlugin == null) return false;
      return (await iosPlugin.requestPermissions(
            alert: true,
            badge: false,
            sound: true,
          )) ??
          false;
    }
    return false;
  }

  @override
  Future<bool> canScheduleExactAlarms() async {
    if (defaultTargetPlatform != TargetPlatform.android) return true;
    final androidPlugin = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    return (await androidPlugin?.canScheduleExactNotifications()) ?? false;
  }

  @override
  Future<void> showOngoing({
    required int id,
    required String title,
    required String body,
    required DateTime? countdownEndTime,
  }) async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    await initialize();

    final androidDetails = AndroidNotificationDetails(
      _ongoingChannelId,
      _ongoingChannelName,
      channelDescription: 'Live countdown while a focus or break timer runs.',
      importance: Importance.low,
      priority: Priority.low,
      ongoing: true,
      autoCancel: false,
      onlyAlertOnce: true,
      showWhen: countdownEndTime != null,
      when: countdownEndTime?.millisecondsSinceEpoch,
      usesChronometer: countdownEndTime != null,
      chronometerCountDown: countdownEndTime != null,
      playSound: false,
      enableVibration: false,
      silent: true,
      visibility: NotificationVisibility.public,
    );

    await _plugin.show(
      id: id,
      title: title,
      body: body,
      notificationDetails: NotificationDetails(android: androidDetails),
    );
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
    await initialize();

    final useDefaultChannel = enableSound || enableVibration;
    final androidDetails = AndroidNotificationDetails(
      useDefaultChannel ? _completionChannelId : _silentCompletionChannelId,
      useDefaultChannel ? _completionChannelName : _silentCompletionChannelName,
      importance: Importance.high,
      priority: Priority.high,
      playSound: enableSound,
      enableVibration: enableVibration,
      visibility: NotificationVisibility.public,
    );
    final iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentSound: enableSound,
      presentBanner: true,
    );

    await _plugin.zonedSchedule(
      id: id,
      title: title,
      body: body,
      scheduledDate: tz.TZDateTime.from(scheduledTime.toUtc(), tz.UTC),
      notificationDetails: NotificationDetails(
        android: androidDetails,
        iOS: iosDetails,
      ),
      androidScheduleMode: exact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle,
    );
  }

  @override
  Future<void> cancel(int id) async {
    await initialize();
    await _plugin.cancel(id: id);
  }
}

/// Manages scheduled timer completion alerts and Android ongoing countdowns.
class NotificationService {
  static const int ongoingNotificationId = 1001;
  static const int completionNotificationId = 1002;

  final NotificationClient _client;
  final bool Function()? _isSupportedPlatformOverride;

  bool _isDisposed = false;
  bool _permissionRequestedThisSession = false;
  bool _hasPermission = false;

  NotificationService({
    NotificationClient? client,
    bool Function()? isSupportedPlatform,
  }) : _client = client ?? FlutterLocalNotificationClient(),
       _isSupportedPlatformOverride = isSupportedPlatform;

  bool get isSupportedPlatform {
    if (_isSupportedPlatformOverride != null) {
      return _isSupportedPlatformOverride();
    }
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }

  Future<bool> requestPermissionOnFirstTimerStart() async {
    if (_isDisposed || !isSupportedPlatform) return false;
    if (_permissionRequestedThisSession) return _hasPermission;
    _permissionRequestedThisSession = true;
    try {
      _hasPermission = await _client.requestPermission();
    } catch (e) {
      debugPrint('Notification permission request failed: $e');
      _hasPermission = false;
    }
    return _hasPermission;
  }

  Future<void> scheduleCompletion({
    required DateTime endTime,
    required TimerSessionType sessionType,
    required Duration breakDuration,
    bool enableSound = true,
    bool enableVibration = true,
  }) async {
    if (_isDisposed || !isSupportedPlatform) return;
    try {
      final isBreak = sessionType == TimerSessionType.breakSession;
      final title = isBreak ? 'Break complete' : 'Focus complete';
      final body = isBreak
          ? 'Ready to focus'
          : 'Take a ${breakDuration.inMinutes}m break';
      final exact = await _client.canScheduleExactAlarms();
      await _client.scheduleCompletion(
        id: completionNotificationId,
        title: title,
        body: body,
        scheduledTime: endTime,
        exact: exact,
        enableSound: enableSound,
        enableVibration: enableVibration,
      );
    } catch (e) {
      debugPrint('Failed to schedule completion notification: $e');
    }
  }

  Future<void> cancelCompletion() async {
    if (_isDisposed || !isSupportedPlatform) return;
    try {
      await _client.cancel(completionNotificationId);
    } catch (e) {
      debugPrint('Failed to cancel completion notification: $e');
    }
  }

  Future<void> showOngoingCountdown({
    required DateTime endTime,
    required TimerSessionType sessionType,
  }) async {
    if (_isDisposed || !isSupportedPlatform) return;
    try {
      final label = sessionType == TimerSessionType.breakSession
          ? 'Break'
          : 'Focus';
      await _client.showOngoing(
        id: ongoingNotificationId,
        title: label,
        body: 'Session in progress',
        countdownEndTime: endTime,
      );
    } catch (e) {
      debugPrint('Failed to show ongoing countdown notification: $e');
    }
  }

  Future<void> showOngoingPaused({
    required Duration remaining,
    required TimerSessionType sessionType,
  }) async {
    if (_isDisposed || !isSupportedPlatform) return;
    try {
      final label = sessionType == TimerSessionType.breakSession
          ? 'Break'
          : 'Focus';
      final totalSeconds = remaining.inSeconds < 0 ? 0 : remaining.inSeconds;
      final minutes = (totalSeconds ~/ 60).toString().padLeft(2, '0');
      final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
      await _client.showOngoing(
        id: ongoingNotificationId,
        title: label,
        body: 'Paused · $minutes:$seconds left',
        countdownEndTime: null,
      );
    } catch (e) {
      debugPrint('Failed to show paused notification: $e');
    }
  }

  Future<void> dismissOngoing() async {
    if (_isDisposed || !isSupportedPlatform) return;
    try {
      await _client.cancel(ongoingNotificationId);
    } catch (e) {
      debugPrint('Failed to dismiss ongoing notification: $e');
    }
  }

  Future<void> cancelAll() async {
    await cancelCompletion();
    await dismissOngoing();
  }

  void dispose() {
    _isDisposed = true;
  }
}

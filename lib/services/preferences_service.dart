import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/app_preferences.dart';
import '../models/clock_appearance_profile.dart';
import '../models/focus_preset.dart';
import '../models/timer_state.dart';

/// Persists user preferences and active timer state via SharedPreferences.
class PreferencesService {
  static const String _seenTutorialKey = 'seenTutorial';
  static const String _clockFormatKey = 'pref_clock_format';
  static const String _clockFontKey = 'pref_clock_font';
  static const String _appFontKey = 'pref_app_font';
  static const String _clockLayoutKey = 'pref_clock_layout';
  static const String _clockScaleKey = 'pref_clock_scale';
  static const String _isLandscapeKey = 'pref_is_landscape';
  static const String _showSecondsKey = 'pref_show_seconds';
  static const String _showMillisecondsKey = 'pref_show_milliseconds';
  static const String _showDateKey = 'pref_show_date';
  static const String _dateFormatKey = 'pref_date_format';
  static const String _showWordmarkKey = 'pref_show_wordmark';
  static const String _keepScreenAwakeKey = 'pref_keep_screen_awake';
  static const String _focusMinutesKey = 'pref_focus_minutes';
  static const String _breakMinutesKey = 'pref_break_minutes';
  static const String _soundEnabledKey = 'pref_sound_enabled';
  static const String _vibrationEnabledKey = 'pref_vibration_enabled';
  static const String _notificationsEnabledKey = 'pref_notifications_enabled';
  static const String _ongoingNotificationEnabledKey =
      'pref_ongoing_notification_enabled';
  static const String _notificationPermissionHintShownKey =
      'pref_notification_permission_hint_shown';

  static const String _sessionTypeKey = 'timer_session_type';
  static const String _statusKey = 'timer_status';
  static const String _endTimeMsKey = 'timer_end_time_ms';
  static const String _remainingMsKey = 'timer_remaining_ms';
  static const String _focusSecondsKey = 'timer_focus_seconds';
  static const String _breakSecondsKey = 'timer_break_seconds';

  static const String _installationIdKey = 'analytics_installation_id';
  static const String _analyticsOptOutKey = 'analytics_opt_out';
  static const String _lastAnalyticsPingMsKey = 'analytics_last_ping_ms';

  static const String _focusPresetsKey = 'pref_focus_presets_v1';
  static const String _selectedFocusPresetIdKey =
      'pref_selected_focus_preset_id';
  static const String _clockAppearanceProfilesKey =
      'pref_clock_appearance_profiles_v1';
  static const String _selectedClockAppearanceProfileIdKey =
      'pref_selected_clock_appearance_profile_id';

  final Future<SharedPreferences> Function() _prefsProvider;

  PreferencesService({Future<SharedPreferences> Function()? prefsProvider})
    : _prefsProvider = prefsProvider ?? SharedPreferences.getInstance;

  Future<void> _writeQueue = Future<void>.value();

  Future<T> _enqueueWrite<T>(Future<T> Function() action) {
    final next = _writeQueue.then((_) => action());
    _writeQueue = next.then((_) {}, onError: (_) {});
    return next;
  }

  Future<AppPreferences> loadPreferences() async {
    await _writeQueue;
    final prefs = await _prefsProvider();

    final formatName = prefs.getString(_clockFormatKey);
    final clockFormat = ClockFormat.values.firstWhere(
      (f) => f.name == formatName,
      orElse: () => ClockFormat.h12,
    );

    final clockFontName = prefs.getString(_clockFontKey);
    final clockFont = ClockFont.values.firstWhere(
      (f) => f.name == clockFontName,
      orElse: () => ClockFont.inter,
    );

    final appFontName = prefs.getString(_appFontKey);
    final appFont = AppFont.values.firstWhere(
      (f) => f.name == appFontName,
      orElse: () => AppFont.inter,
    );

    final layoutName = prefs.getString(_clockLayoutKey);
    final clockLayout = ClockLayout.values.firstWhere(
      (l) => l.name == layoutName,
      orElse: () => ClockLayout.classic,
    );

    final dateFormatName = prefs.getString(_dateFormatKey);
    final dateFormat = DateDisplayFormat.values.firstWhere(
      (d) => d.name == dateFormatName,
      orElse: () => DateDisplayFormat.standard,
    );

    final rawFocus =
        prefs.getInt(_focusMinutesKey) ?? AppPreferences.defaultFocusMinutes;
    final rawBreak =
        prefs.getInt(_breakMinutesKey) ?? AppPreferences.defaultBreakMinutes;

    final rawScale =
        prefs.getDouble(_clockScaleKey) ?? AppPreferences.defaultClockScale;
    final rawShowWordmark = prefs.get(_showWordmarkKey);
    final showWordmark = rawShowWordmark is bool ? rawShowWordmark : true;

    return AppPreferences(
      clockFormat: clockFormat,
      clockFont: clockFont,
      appFont: appFont,
      clockLayout: clockLayout,
      clockScale: AppPreferences.clampClockScale(rawScale),
      isLandscape: prefs.getBool(_isLandscapeKey) ?? true,
      showSeconds: prefs.getBool(_showSecondsKey) ?? true,
      showMilliseconds: prefs.getBool(_showMillisecondsKey) ?? false,
      showDate: prefs.getBool(_showDateKey) ?? true,
      dateFormat: dateFormat,
      showWordmark: showWordmark,
      keepScreenAwake: prefs.getBool(_keepScreenAwakeKey) ?? true,
      focusDurationMinutes: AppPreferences.clampFocusMinutes(rawFocus),
      breakDurationMinutes: AppPreferences.clampBreakMinutes(rawBreak),
      soundEnabled: prefs.getBool(_soundEnabledKey) ?? true,
      vibrationEnabled: prefs.getBool(_vibrationEnabledKey) ?? true,
      notificationsEnabled: prefs.getBool(_notificationsEnabledKey) ?? true,
      ongoingNotificationEnabled:
          prefs.getBool(_ongoingNotificationEnabledKey) ?? true,
      seenTutorial: prefs.getBool(_seenTutorialKey) ?? false,
    );
  }

  /// Persists ordinary app preferences.
  /// Returns `true` if every preference write succeeded, `false` otherwise.
  Future<bool> savePreferences(AppPreferences preferences) {
    return _enqueueWrite(() async {
      try {
        final prefs = await _prefsProvider();
        final results = await Future.wait<bool>([
          prefs.setString(_clockFormatKey, preferences.clockFormat.name),
          prefs.setString(_clockFontKey, preferences.clockFont.name),
          prefs.setString(_appFontKey, preferences.appFont.name),
          prefs.setString(_clockLayoutKey, preferences.clockLayout.name),
          prefs.setDouble(
            _clockScaleKey,
            AppPreferences.clampClockScale(preferences.clockScale),
          ),
          prefs.setBool(_isLandscapeKey, preferences.isLandscape),
          prefs.setBool(_showSecondsKey, preferences.showSeconds),
          prefs.setBool(_showMillisecondsKey, preferences.showMilliseconds),
          prefs.setBool(_showDateKey, preferences.showDate),
          prefs.setString(_dateFormatKey, preferences.dateFormat.name),
          prefs.setBool(_showWordmarkKey, preferences.showWordmark),
          prefs.setBool(_keepScreenAwakeKey, preferences.keepScreenAwake),
          prefs.setInt(
            _focusMinutesKey,
            AppPreferences.clampFocusMinutes(preferences.focusDurationMinutes),
          ),
          prefs.setInt(
            _breakMinutesKey,
            AppPreferences.clampBreakMinutes(preferences.breakDurationMinutes),
          ),
          prefs.setBool(_soundEnabledKey, preferences.soundEnabled),
          prefs.setBool(_vibrationEnabledKey, preferences.vibrationEnabled),
          prefs.setBool(
            _notificationsEnabledKey,
            preferences.notificationsEnabled,
          ),
          prefs.setBool(
            _ongoingNotificationEnabledKey,
            preferences.ongoingNotificationEnabled,
          ),
          prefs.setBool(_seenTutorialKey, preferences.seenTutorial),
        ]);
        return results.every((ok) => ok);
      } catch (e) {
        debugPrint('Failed to save preferences: $e');
        return false;
      }
    });
  }

  Future<bool> hasSeenTutorial() async {
    await _writeQueue;
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_seenTutorialKey) ?? false;
  }

  Future<void> markTutorialSeen() {
    return _enqueueWrite(() async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_seenTutorialKey, true);
    });
  }

  Future<bool> hasShownNotificationPermissionHint() async {
    await _writeQueue;
    final prefs = await _prefsProvider();
    return prefs.getBool(_notificationPermissionHintShownKey) ?? false;
  }

  Future<void> markNotificationPermissionHintShown() {
    return _enqueueWrite(() async {
      final prefs = await _prefsProvider();
      await prefs.setBool(_notificationPermissionHintShownKey, true);
    });
  }

  Future<void> saveTimerState(TimerState state) {
    return _enqueueWrite(() => _writeTimerState(state));
  }

  Future<void> _writeTimerState(TimerState state) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _sessionTypeKey,
      state.sessionType == TimerSessionType.breakSession ? 'break' : 'focus',
    );
    await prefs.setString(_statusKey, state.status.name);
    await prefs.setInt(_remainingMsKey, state.remaining.inMilliseconds);
    await prefs.setInt(_focusSecondsKey, state.focusDuration.inSeconds);
    await prefs.setInt(_breakSecondsKey, state.breakDuration.inSeconds);

    if (state.endTime != null) {
      await prefs.setInt(_endTimeMsKey, state.endTime!.millisecondsSinceEpoch);
    } else {
      await prefs.remove(_endTimeMsKey);
    }
  }

  Future<TimerState?> loadTimerState() async {
    await _writeQueue;
    final prefs = await SharedPreferences.getInstance();
    if (!prefs.containsKey(_statusKey)) return null;

    final sessionStr = prefs.getString(_sessionTypeKey) ?? 'focus';
    final sessionType = sessionStr == 'break'
        ? TimerSessionType.breakSession
        : TimerSessionType.focus;

    final statusStr = prefs.getString(_statusKey) ?? TimerStatus.idle.name;
    final status = TimerStatus.values.firstWhere(
      (s) => s.name == statusStr,
      orElse: () => TimerStatus.idle,
    );

    final focusSeconds =
        prefs.getInt(_focusSecondsKey) ??
        TimerState.defaultFocusDuration.inSeconds;
    final breakSeconds =
        prefs.getInt(_breakSecondsKey) ??
        TimerState.defaultBreakDuration.inSeconds;
    final remainingMs = prefs.getInt(_remainingMsKey);
    final endTimeMs = prefs.getInt(_endTimeMsKey);

    final focusDuration = Duration(seconds: focusSeconds);
    final breakDuration = Duration(seconds: breakSeconds);
    final configured = sessionType == TimerSessionType.focus
        ? focusDuration
        : breakDuration;

    return TimerState(
      sessionType: sessionType,
      status: status,
      focusDuration: focusDuration,
      breakDuration: breakDuration,
      remaining: remainingMs != null
          ? Duration(milliseconds: remainingMs < 0 ? 0 : remainingMs)
          : configured,
      endTime: endTimeMs != null
          ? DateTime.fromMillisecondsSinceEpoch(endTimeMs)
          : null,
    );
  }

  Future<void> clearActiveTimerState() {
    return _enqueueWrite(() async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_endTimeMsKey);
      await prefs.setString(_statusKey, TimerStatus.idle.name);
    });
  }

  Future<String?> getInstallationId() async {
    await _writeQueue;
    try {
      final prefs = await _prefsProvider();
      return prefs.getString(_installationIdKey);
    } catch (e) {
      debugPrint('Failed to load installation id: $e');
      return null;
    }
  }

  Future<void> setInstallationId(String id) {
    return _enqueueWrite(() async {
      final prefs = await _prefsProvider();
      await prefs.setString(_installationIdKey, id);
    });
  }

  Future<bool> isAnalyticsOptedOut() async {
    await _writeQueue;
    try {
      final prefs = await _prefsProvider();
      return prefs.getBool(_analyticsOptOutKey) ?? false;
    } catch (e) {
      debugPrint('Failed to read analytics opt-out: $e');
      return false;
    }
  }

  /// Persists the analytics opt-out preference.
  /// Returns `true` if persisted successfully, `false` otherwise.
  Future<bool> setAnalyticsOptedOut(bool optedOut) {
    return _enqueueWrite(() async {
      try {
        final prefs = await _prefsProvider();
        return await prefs.setBool(_analyticsOptOutKey, optedOut);
      } catch (e) {
        debugPrint('Failed to save analytics opt-out: $e');
        return false;
      }
    });
  }

  Future<DateTime?> getLastAnalyticsPingAt() async {
    await _writeQueue;
    final prefs = await _prefsProvider();
    final ms = prefs.getInt(_lastAnalyticsPingMsKey);
    return ms != null ? DateTime.fromMillisecondsSinceEpoch(ms) : null;
  }

  Future<void> setLastAnalyticsPingAt(DateTime timestamp) {
    return _enqueueWrite(() async {
      final prefs = await _prefsProvider();
      await prefs.setInt(
        _lastAnalyticsPingMsKey,
        timestamp.millisecondsSinceEpoch,
      );
    });
  }

  Future<void> clearLastAnalyticsPingAt() {
    return _enqueueWrite(() async {
      final prefs = await _prefsProvider();
      await prefs.remove(_lastAnalyticsPingMsKey);
    });
  }

  /// Loads saved focus presets, skipping any malformed individual entries.
  Future<List<FocusPreset>> loadFocusPresets() async {
    await _writeQueue;
    try {
      final prefs = await _prefsProvider();
      return _decodeFocusPresets(prefs.getString(_focusPresetsKey));
    } catch (e) {
      debugPrint('Failed to load focus presets: $e');
      return const [];
    }
  }

  List<FocusPreset> _decodeFocusPresets(String? raw) {
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      final presets = <FocusPreset>[];
      final seenIds = <String>{};
      for (final entry in decoded) {
        final preset = FocusPreset.tryFromJson(entry);
        if (preset != null && seenIds.add(preset.id)) {
          presets.add(preset);
        }
      }
      return presets;
    } catch (e) {
      debugPrint('Malformed focus presets payload ignored: $e');
      return const [];
    }
  }

  /// Persists the full list of focus presets without touching other keys.
  /// Returns `true` if persisted successfully, `false` otherwise.
  Future<bool> saveFocusPresets(List<FocusPreset> presets) {
    return _enqueueWrite(() async {
      try {
        final prefs = await _prefsProvider();
        final encoded = jsonEncode(presets.map((p) => p.toJson()).toList());
        return await prefs.setString(_focusPresetsKey, encoded);
      } catch (e) {
        debugPrint('Failed to save focus presets: $e');
        return false;
      }
    });
  }

  /// Inserts or updates a single focus preset by ID.
  /// Returns `true` if persisted successfully, `false` otherwise.
  Future<bool> saveFocusPreset(FocusPreset preset) {
    return _enqueueWrite(() async {
      try {
        final prefs = await _prefsProvider();
        final current = List<FocusPreset>.from(
          _decodeFocusPresets(prefs.getString(_focusPresetsKey)),
        );
        final index = current.indexWhere((p) => p.id == preset.id);
        if (index >= 0) {
          current[index] = preset;
        } else {
          current.add(preset);
        }
        final encoded = jsonEncode(current.map((p) => p.toJson()).toList());
        return await prefs.setString(_focusPresetsKey, encoded);
      } catch (e) {
        debugPrint('Failed to save focus preset: $e');
        return false;
      }
    });
  }

  /// Deletes a saved focus preset and clears selection if it was active.
  /// Returns `true` if persisted successfully, `false` otherwise.
  Future<bool> deleteFocusPreset(String presetId) {
    return _enqueueWrite(() async {
      try {
        final prefs = await _prefsProvider();
        final current = _decodeFocusPresets(prefs.getString(_focusPresetsKey));
        final updated = current.where((p) => p.id != presetId).toList();
        final encoded = jsonEncode(updated.map((p) => p.toJson()).toList());
        final saved = await prefs.setString(_focusPresetsKey, encoded);
        if (!saved) return false;

        if (prefs.getString(_selectedFocusPresetIdKey) == presetId) {
          await prefs.remove(_selectedFocusPresetIdKey);
        }
        return true;
      } catch (e) {
        debugPrint('Failed to delete focus preset: $e');
        return false;
      }
    });
  }

  /// Loads the currently selected focus preset ID, or `null` if none is set.
  Future<String?> loadSelectedFocusPresetId() async {
    await _writeQueue;
    try {
      final prefs = await _prefsProvider();
      final value = prefs.getString(_selectedFocusPresetIdKey);
      if (value == null || value.isEmpty) return null;
      return value;
    } catch (e) {
      debugPrint('Failed to load selected focus preset id: $e');
      return null;
    }
  }

  /// Persists or clears the selected focus preset ID.
  /// Returns `true` if persisted successfully, `false` otherwise.
  Future<bool> saveSelectedFocusPresetId(String? presetId) {
    return _enqueueWrite(() async {
      try {
        final prefs = await _prefsProvider();
        if (presetId == null || presetId.trim().isEmpty) {
          return await prefs.remove(_selectedFocusPresetIdKey);
        } else {
          return await prefs.setString(
            _selectedFocusPresetIdKey,
            presetId.trim(),
          );
        }
      } catch (e) {
        debugPrint('Failed to save selected focus preset id: $e');
        return false;
      }
    });
  }

  /// Loads saved clock appearance profiles, skipping malformed entries.
  Future<List<ClockAppearanceProfile>> loadClockAppearanceProfiles() async {
    await _writeQueue;
    try {
      final prefs = await _prefsProvider();
      return _decodeClockAppearanceProfiles(
        prefs.getString(_clockAppearanceProfilesKey),
      );
    } catch (e) {
      debugPrint('Failed to load clock appearance profiles: $e');
      return const [];
    }
  }

  List<ClockAppearanceProfile> _decodeClockAppearanceProfiles(String? raw) {
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      final profiles = <ClockAppearanceProfile>[];
      final seenIds = <String>{};
      for (final entry in decoded) {
        final profile = ClockAppearanceProfile.tryFromJson(entry);
        if (profile != null && seenIds.add(profile.id)) {
          profiles.add(profile);
        }
      }
      return profiles;
    } catch (e) {
      debugPrint('Malformed clock appearance profiles payload ignored: $e');
      return const [];
    }
  }

  /// Persists the full list of clock appearance profiles.
  /// Returns `true` if persisted successfully, `false` otherwise.
  Future<bool> saveClockAppearanceProfiles(
    List<ClockAppearanceProfile> profiles,
  ) {
    return _enqueueWrite(() async {
      try {
        final prefs = await _prefsProvider();
        final encoded = jsonEncode(profiles.map((p) => p.toJson()).toList());
        return await prefs.setString(_clockAppearanceProfilesKey, encoded);
      } catch (e) {
        debugPrint('Failed to save clock appearance profiles: $e');
        return false;
      }
    });
  }

  /// Inserts or updates a single clock appearance profile by ID.
  /// Returns `true` if persisted successfully, `false` otherwise.
  Future<bool> saveClockAppearanceProfile(ClockAppearanceProfile profile) {
    return _enqueueWrite(() async {
      try {
        final prefs = await _prefsProvider();
        final current = List<ClockAppearanceProfile>.from(
          _decodeClockAppearanceProfiles(
            prefs.getString(_clockAppearanceProfilesKey),
          ),
        );
        final index = current.indexWhere((p) => p.id == profile.id);
        if (index >= 0) {
          current[index] = profile;
        } else {
          current.add(profile);
        }
        final encoded = jsonEncode(current.map((p) => p.toJson()).toList());
        return await prefs.setString(_clockAppearanceProfilesKey, encoded);
      } catch (e) {
        debugPrint('Failed to save clock appearance profile: $e');
        return false;
      }
    });
  }

  /// Deletes a saved appearance profile and clears selection if it was active.
  /// Returns `true` if persisted successfully, `false` otherwise.
  Future<bool> deleteClockAppearanceProfile(String profileId) {
    return _enqueueWrite(() async {
      try {
        final prefs = await _prefsProvider();
        final current = _decodeClockAppearanceProfiles(
          prefs.getString(_clockAppearanceProfilesKey),
        );
        final updated = current.where((p) => p.id != profileId).toList();
        final encoded = jsonEncode(updated.map((p) => p.toJson()).toList());
        final saved = await prefs.setString(
          _clockAppearanceProfilesKey,
          encoded,
        );
        if (!saved) return false;

        if (prefs.get(_selectedClockAppearanceProfileIdKey) == profileId) {
          await prefs.remove(_selectedClockAppearanceProfileIdKey);
        }
        return true;
      } catch (e) {
        debugPrint('Failed to delete clock appearance profile: $e');
        return false;
      }
    });
  }

  /// Loads the currently selected clock appearance profile ID, or `null`.
  Future<String?> loadSelectedClockAppearanceProfileId() async {
    await _writeQueue;
    try {
      final prefs = await _prefsProvider();
      final value = prefs.get(_selectedClockAppearanceProfileIdKey);
      if (value is! String || value.isEmpty) return null;
      return value;
    } catch (e) {
      debugPrint('Failed to load selected clock appearance profile id: $e');
      return null;
    }
  }

  /// Persists or clears the selected clock appearance profile ID.
  /// Returns `true` if persisted successfully, `false` otherwise.
  Future<bool> saveSelectedClockAppearanceProfileId(String? profileId) {
    return _enqueueWrite(() async {
      try {
        final prefs = await _prefsProvider();
        if (profileId == null || profileId.trim().isEmpty) {
          return await prefs.remove(_selectedClockAppearanceProfileIdKey);
        } else {
          return await prefs.setString(
            _selectedClockAppearanceProfileIdKey,
            profileId.trim(),
          );
        }
      } catch (e) {
        debugPrint('Failed to save selected clock appearance profile id: $e');
        return false;
      }
    });
  }
}

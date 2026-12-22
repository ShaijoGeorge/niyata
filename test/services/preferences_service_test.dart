import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:niyata/models/app_preferences.dart';
import 'package:niyata/models/clock_appearance_profile.dart';
import 'package:niyata/models/focus_preset.dart';
import 'package:niyata/models/timer_state.dart';
import 'package:niyata/services/preferences_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('Default values are returned when storage is empty', () async {
    final service = PreferencesService();
    final prefs = await service.loadPreferences();

    expect(prefs.clockFormat, ClockFormat.h12);
    expect(prefs.clockFont, ClockFont.inter);
    expect(prefs.appFont, AppFont.inter);
    expect(prefs.clockLayout, ClockLayout.classic);
    expect(prefs.clockScale, 1.0);
    expect(prefs.isLandscape, isTrue);
    expect(prefs.showSeconds, isTrue);
    expect(prefs.showMilliseconds, isFalse);
    expect(prefs.showDate, isTrue);
    expect(prefs.dateFormat, DateDisplayFormat.standard);
    expect(prefs.keepScreenAwake, isTrue);
    expect(prefs.focusDurationMinutes, 25);
    expect(prefs.breakDurationMinutes, 5);
    expect(prefs.soundEnabled, isTrue);
    expect(prefs.vibrationEnabled, isTrue);
    expect(prefs.seenTutorial, isFalse);
    expect(await service.hasSeenTutorial(), isFalse);
    expect(await service.loadTimerState(), isNull);
  });

  test('Saving and loading preferences round-trips all fields', () async {
    final service = PreferencesService();
    const expected = AppPreferences(
      clockFormat: ClockFormat.h24,
      clockFont: ClockFont.digital7,
      appFont: AppFont.jetbrainsMono,
      clockLayout: ClockLayout.editorial,
      clockScale: 1.25,
      isLandscape: true,
      showSeconds: false,
      showMilliseconds: true,
      showDate: false,
      dateFormat: DateDisplayFormat.iso,
      keepScreenAwake: false,
      focusDurationMinutes: 45,
      breakDurationMinutes: 10,
      soundEnabled: false,
      vibrationEnabled: false,
      seenTutorial: true,
    );

    await service.savePreferences(expected);
    final loaded = await service.loadPreferences();

    expect(loaded.clockFormat, ClockFormat.h24);
    expect(loaded.clockFont, ClockFont.digital7);
    expect(loaded.appFont, AppFont.jetbrainsMono);
    expect(loaded.clockLayout, ClockLayout.editorial);
    expect(loaded.clockScale, 1.25);
    expect(loaded.isLandscape, isTrue);
    expect(loaded.showSeconds, isFalse);
    expect(loaded.showMilliseconds, isTrue);
    expect(loaded.showDate, isFalse);
    expect(loaded.dateFormat, DateDisplayFormat.iso);
    expect(loaded.keepScreenAwake, isFalse);
    expect(loaded.focusDurationMinutes, 45);
    expect(loaded.breakDurationMinutes, 10);
    expect(loaded.soundEnabled, isFalse);
    expect(loaded.vibrationEnabled, isFalse);
    expect(loaded.seenTutorial, isTrue);
  });

  test('Updating individual preferences preserves all other values', () async {
    final service = PreferencesService();
    final initial = await service.loadPreferences();

    final updatedFormat = initial.copyWith(clockFormat: ClockFormat.h12AmPm);
    await service.savePreferences(updatedFormat);

    final afterFormat = await service.loadPreferences();
    expect(afterFormat.clockFormat, ClockFormat.h12AmPm);
    expect(afterFormat.showSeconds, isTrue);
    expect(afterFormat.focusDurationMinutes, 25);

    final updatedSound = afterFormat.copyWith(soundEnabled: false);
    await service.savePreferences(updatedSound);

    final afterSound = await service.loadPreferences();
    expect(afterSound.clockFormat, ClockFormat.h12AmPm);
    expect(afterSound.soundEnabled, isFalse);
    expect(afterSound.vibrationEnabled, isTrue);

    await service.markTutorialSeen();
    expect(await service.hasSeenTutorial(), isTrue);
    expect((await service.loadPreferences()).seenTutorial, isTrue);
  });

  test(
    'Missing or invalid stored values fall back safely to valid defaults/bounds',
    () async {
      SharedPreferences.setMockInitialValues({
        'pref_clock_format': 'invalid_format',
        'pref_clock_font': 'unknown_clock_font',
        'pref_app_font': 'unknown_app_font',
        'pref_clock_layout': 'unknown_layout',
        'pref_clock_scale': 3.5,
        'pref_focus_minutes': 999,
        'pref_break_minutes': -5,
        // Omit boolean keys to verify missing-key defaults.
      });

      final service = PreferencesService();
      final prefs = await service.loadPreferences();

      expect(prefs.clockFormat, ClockFormat.h12);
      expect(prefs.clockFont, ClockFont.inter);
      expect(prefs.appFont, AppFont.inter);
      expect(prefs.clockLayout, ClockLayout.classic);
      expect(prefs.clockScale, AppPreferences.maxClockScale);
      expect(prefs.focusDurationMinutes, AppPreferences.maxFocusMinutes);
      expect(prefs.breakDurationMinutes, AppPreferences.minBreakMinutes);
      expect(prefs.showSeconds, isTrue);
      expect(prefs.showDate, isTrue);
      expect(prefs.keepScreenAwake, isTrue);
      expect(prefs.soundEnabled, isTrue);
      expect(prefs.vibrationEnabled, isTrue);
      expect(prefs.seenTutorial, isFalse);
    },
  );

  test(
    'Invalid or partial timer state falls back safely when loading',
    () async {
      SharedPreferences.setMockInitialValues({
        'timer_session_type': 'unknown',
        'timer_status': 'corrupted_status',
        'timer_remaining_ms': -2500,
      });

      final service = PreferencesService();
      final loaded = await service.loadTimerState();

      expect(loaded, isNotNull);
      expect(loaded!.sessionType, TimerSessionType.focus);
      expect(loaded.status, TimerStatus.idle);
      expect(loaded.remaining, Duration.zero);
      expect(loaded.focusDuration, TimerState.defaultFocusDuration);
      expect(loaded.breakDuration, TimerState.defaultBreakDuration);
    },
  );

  test(
    'Restoring previous settings across new service instances works',
    () async {
      final writer = PreferencesService();
      await writer.savePreferences(
        const AppPreferences(
          clockFormat: ClockFormat.h12AmPm,
          isLandscape: true,
          showSeconds: false,
          showDate: false,
          keepScreenAwake: false,
          focusDurationMinutes: 50,
          breakDurationMinutes: 15,
          soundEnabled: false,
          vibrationEnabled: true,
          seenTutorial: true,
        ),
      );

      final endTime = DateTime(2026, 12, 17, 12, 30, 0);
      await writer.saveTimerState(
        TimerState(
          sessionType: TimerSessionType.breakSession,
          status: TimerStatus.running,
          focusDuration: const Duration(minutes: 50),
          breakDuration: const Duration(minutes: 15),
          remaining: const Duration(minutes: 12),
          endTime: endTime,
        ),
      );

      // Simulate app restart with a fresh PreferencesService instance.
      final reader = PreferencesService();
      final restoredPrefs = await reader.loadPreferences();
      final restoredTimer = await reader.loadTimerState();

      expect(restoredPrefs.clockFormat, ClockFormat.h12AmPm);
      expect(restoredPrefs.isLandscape, isTrue);
      expect(restoredPrefs.showSeconds, isFalse);
      expect(restoredPrefs.focusDurationMinutes, 50);
      expect(restoredPrefs.breakDurationMinutes, 15);
      expect(restoredPrefs.soundEnabled, isFalse);
      expect(restoredPrefs.seenTutorial, isTrue);

      expect(restoredTimer, isNotNull);
      expect(restoredTimer!.sessionType, TimerSessionType.breakSession);
      expect(restoredTimer.status, TimerStatus.running);
      expect(restoredTimer.remaining, const Duration(minutes: 12));
      expect(restoredTimer.endTime, endTime);

      await reader.clearActiveTimerState();
      final clearedTimer = await reader.loadTimerState();
      expect(clearedTimer!.status, TimerStatus.idle);
      expect(clearedTimer.endTime, isNull);
    },
  );

  test('Duration clamping enforces min, max, and 5-minute focus steps', () {
    expect(AppPreferences.clampFocusMinutes(1), 5);
    expect(AppPreferences.clampFocusMinutes(150), 120);
    expect(AppPreferences.clampFocusMinutes(27), 25);
    expect(AppPreferences.clampFocusMinutes(28), 30);

    expect(AppPreferences.clampBreakMinutes(0), 1);
    expect(AppPreferences.clampBreakMinutes(45), 30);
    expect(AppPreferences.clampBreakMinutes(12), 12);
  });

  group('Focus preset persistence', () {
    final now = DateTime.utc(2026, 12, 20, 4, 30);

    test(
      'empty storage and existing installs without preset keys work normally',
      () async {
        SharedPreferences.setMockInitialValues({
          'pref_focus_minutes': 40,
          'pref_break_minutes': 8,
          'timer_status': 'paused',
          'timer_remaining_ms': 900000,
        });

        final service = PreferencesService();
        expect(await service.loadFocusPresets(), isEmpty);
        expect(await service.loadSelectedFocusPresetId(), isNull);

        final prefs = await service.loadPreferences();
        expect(prefs.focusDurationMinutes, 40);
        expect(prefs.breakDurationMinutes, 8);
        final timer = await service.loadTimerState();
        expect(timer?.status, TimerStatus.paused);
      },
    );

    test(
      'save, load, update, delete, and reinitialization persist presets without altering other keys',
      () async {
        final service1 = PreferencesService();
        await service1.savePreferences(
          const AppPreferences(
            focusDurationMinutes: 35,
            breakDurationMinutes: 7,
          ),
        );
        await service1.saveTimerState(
          const TimerState(
            status: TimerStatus.paused,
            remaining: Duration(minutes: 15),
          ),
        );

        final deepWork = FocusPreset(
          id: 'preset-deep',
          name: 'Deep Work',
          focusMinutes: 50,
          breakMinutes: 10,
          createdAt: now,
          updatedAt: now,
        );
        final shortFocus = FocusPreset(
          id: 'preset-short',
          name: 'Short Focus',
          focusMinutes: 25,
          breakMinutes: 5,
          createdAt: now,
          updatedAt: now,
        );

        await service1.saveFocusPreset(deepWork);
        await service1.saveFocusPreset(shortFocus);
        await service1.saveSelectedFocusPresetId(deepWork.id);

        // Reinitialize service (simulates app restart).
        final service2 = PreferencesService();
        final loaded = await service2.loadFocusPresets();
        expect(loaded, [deepWork, shortFocus]);
        expect(await service2.loadSelectedFocusPresetId(), 'preset-deep');

        // Update existing preset.
        final updatedDeep = deepWork.copyWith(
          name: 'Deep Focus',
          focusMinutes: 60,
          updatedAt: now.add(const Duration(minutes: 10)),
        );
        await service2.saveFocusPreset(updatedDeep);
        expect(await service2.loadFocusPresets(), [updatedDeep, shortFocus]);

        // Delete selected preset clears selected ID and leaves remaining preset.
        await service2.deleteFocusPreset('preset-deep');
        expect(await service2.loadFocusPresets(), [shortFocus]);
        expect(await service2.loadSelectedFocusPresetId(), isNull);

        // Unrelated preferences and timer state remain untouched.
        final prefs = await service2.loadPreferences();
        expect(prefs.focusDurationMinutes, 35);
        expect(prefs.breakDurationMinutes, 7);
        final timer = await service2.loadTimerState();
        expect(timer?.status, TimerStatus.paused);
        expect(timer?.remaining, const Duration(minutes: 15));
      },
    );

    test(
      'skips malformed individual preset entries while keeping valid presets',
      () async {
        final valid1 = FocusPreset(
          id: 'p1',
          name: 'Deep Work',
          focusMinutes: 50,
          breakMinutes: 10,
          createdAt: now,
          updatedAt: now,
        );
        final valid2 = FocusPreset(
          id: 'p2',
          name: 'Long Study',
          focusMinutes: 90,
          breakMinutes: 15,
          createdAt: now,
          updatedAt: now,
        );

        SharedPreferences.setMockInitialValues({
          'pref_focus_presets_v1': jsonEncode([
            valid1.toJson(),
            {
              'id': 'bad-1',
              'name': '',
              'focus_minutes': 25,
              'break_minutes': 5,
            },
            {
              'id': 'bad-2',
              'name': 'Bad Dur',
              'focus_minutes': 27,
              'break_minutes': 5,
              'created_at': now.toIso8601String(),
              'updated_at': now.toIso8601String(),
            },
            'not-a-map',
            valid2.toJson(),
          ]),
        });

        final service = PreferencesService();
        final loaded = await service.loadFocusPresets();
        expect(loaded, [valid1, valid2]);
      },
    );

    test('handles completely malformed JSON payloads safely', () async {
      SharedPreferences.setMockInitialValues({
        'pref_focus_presets_v1': '{not-valid-json',
      });
      final service = PreferencesService();
      expect(await service.loadFocusPresets(), isEmpty);

      SharedPreferences.setMockInitialValues({
        'pref_focus_presets_v1': '{"unexpected": "object"}',
      });
      expect(await service.loadFocusPresets(), isEmpty);
    });

    test(
      'handles storage read and write failures safely without throwing',
      () async {
        final failingService = PreferencesService(
          prefsProvider: () async => throw Exception('Storage unavailable'),
        );

        expect(await failingService.loadFocusPresets(), isEmpty);
        expect(await failingService.loadSelectedFocusPresetId(), isNull);

        final preset = FocusPreset(
          id: 'p1',
          name: 'Deep Work',
          focusMinutes: 50,
          breakMinutes: 10,
          createdAt: now,
          updatedAt: now,
        );

        expect(await failingService.saveFocusPresets([preset]), isFalse);
        expect(await failingService.saveFocusPreset(preset), isFalse);
        expect(await failingService.deleteFocusPreset('p1'), isFalse);
        expect(await failingService.saveSelectedFocusPresetId('p1'), isFalse);
      },
    );
  });

  group('Focus preset persistence', () {
    final now = DateTime.utc(2026, 12, 20, 4, 30);

    test(
      'empty storage and existing installs without preset keys work normally',
      () async {
        SharedPreferences.setMockInitialValues({
          'pref_focus_minutes': 40,
          'pref_break_minutes': 8,
          'timer_status': 'paused',
          'timer_remaining_ms': 900000,
        });

        final service = PreferencesService();
        expect(await service.loadFocusPresets(), isEmpty);
        expect(await service.loadSelectedFocusPresetId(), isNull);

        final prefs = await service.loadPreferences();
        expect(prefs.focusDurationMinutes, 40);
        expect(prefs.breakDurationMinutes, 8);
        final timer = await service.loadTimerState();
        expect(timer?.status, TimerStatus.paused);
      },
    );

    test(
      'save, load, update, delete, and reinitialization persist presets without altering other keys',
      () async {
        final service1 = PreferencesService();
        await service1.savePreferences(
          const AppPreferences(
            focusDurationMinutes: 35,
            breakDurationMinutes: 7,
          ),
        );
        await service1.saveTimerState(
          const TimerState(
            status: TimerStatus.paused,
            remaining: Duration(minutes: 15),
          ),
        );

        final deepWork = FocusPreset(
          id: 'preset-deep',
          name: 'Deep Work',
          focusMinutes: 50,
          breakMinutes: 10,
          createdAt: now,
          updatedAt: now,
        );
        final shortFocus = FocusPreset(
          id: 'preset-short',
          name: 'Short Focus',
          focusMinutes: 25,
          breakMinutes: 5,
          createdAt: now,
          updatedAt: now,
        );

        await service1.saveFocusPreset(deepWork);
        await service1.saveFocusPreset(shortFocus);
        await service1.saveSelectedFocusPresetId(deepWork.id);

        // Reinitialize service (simulates app restart).
        final service2 = PreferencesService();
        final loaded = await service2.loadFocusPresets();
        expect(loaded, [deepWork, shortFocus]);
        expect(await service2.loadSelectedFocusPresetId(), 'preset-deep');

        // Update existing preset.
        final updatedDeep = deepWork.copyWith(
          name: 'Deep Focus',
          focusMinutes: 60,
          updatedAt: now.add(const Duration(minutes: 10)),
        );
        await service2.saveFocusPreset(updatedDeep);
        expect(await service2.loadFocusPresets(), [updatedDeep, shortFocus]);

        // Delete selected preset clears selected ID and leaves remaining preset.
        await service2.deleteFocusPreset('preset-deep');
        expect(await service2.loadFocusPresets(), [shortFocus]);
        expect(await service2.loadSelectedFocusPresetId(), isNull);

        // Unrelated preferences and timer state remain untouched.
        final prefs = await service2.loadPreferences();
        expect(prefs.focusDurationMinutes, 35);
        expect(prefs.breakDurationMinutes, 7);
        final timer = await service2.loadTimerState();
        expect(timer?.status, TimerStatus.paused);
        expect(timer?.remaining, const Duration(minutes: 15));
      },
    );

    test(
      'skips malformed individual preset entries while keeping valid presets',
      () async {
        final valid1 = FocusPreset(
          id: 'p1',
          name: 'Deep Work',
          focusMinutes: 50,
          breakMinutes: 10,
          createdAt: now,
          updatedAt: now,
        );
        final valid2 = FocusPreset(
          id: 'p2',
          name: 'Long Study',
          focusMinutes: 90,
          breakMinutes: 15,
          createdAt: now,
          updatedAt: now,
        );

        SharedPreferences.setMockInitialValues({
          'pref_focus_presets_v1': jsonEncode([
            valid1.toJson(),
            {
              'id': 'bad-1',
              'name': '',
              'focus_minutes': 25,
              'break_minutes': 5,
            },
            {
              'id': 'bad-2',
              'name': 'Bad Dur',
              'focus_minutes': 27,
              'break_minutes': 5,
              'created_at': now.toIso8601String(),
              'updated_at': now.toIso8601String(),
            },
            'not-a-map',
            valid2.toJson(),
          ]),
        });

        final service = PreferencesService();
        final loaded = await service.loadFocusPresets();
        expect(loaded, [valid1, valid2]);
      },
    );

    test('handles completely malformed JSON payloads safely', () async {
      SharedPreferences.setMockInitialValues({
        'pref_focus_presets_v1': '{not-valid-json',
      });
      final service = PreferencesService();
      expect(await service.loadFocusPresets(), isEmpty);

      SharedPreferences.setMockInitialValues({
        'pref_focus_presets_v1': '{"unexpected": "object"}',
      });
      expect(await service.loadFocusPresets(), isEmpty);
    });

    test(
      'handles storage read and write failures safely without throwing',
      () async {
        final failingService = PreferencesService(
          prefsProvider: () async => throw Exception('Storage unavailable'),
        );

        expect(await failingService.loadFocusPresets(), isEmpty);
        expect(await failingService.loadSelectedFocusPresetId(), isNull);

        final preset = FocusPreset(
          id: 'p1',
          name: 'Deep Work',
          focusMinutes: 50,
          breakMinutes: 10,
          createdAt: now,
          updatedAt: now,
        );

        expect(await failingService.saveFocusPresets([preset]), isFalse);
        expect(await failingService.saveFocusPreset(preset), isFalse);
        expect(await failingService.deleteFocusPreset('p1'), isFalse);
        expect(await failingService.saveSelectedFocusPresetId('p1'), isFalse);
      },
    );
  });

  group('PreferencesService showWordmark persistence', () {
    test('defaults showWordmark to true when key is missing', () async {
      SharedPreferences.setMockInitialValues({});
      final service = PreferencesService();
      final prefs = await service.loadPreferences();
      expect(prefs.showWordmark, isTrue);
    });

    test(
      'persists hidden and visible showWordmark states across reinitialization without altering other preferences',
      () async {
        final service1 = PreferencesService();
        await service1.savePreferences(
          const AppPreferences(
            clockFont: ClockFont.robotoMono,
            clockScale: 1.25,
            showWordmark: false,
          ),
        );

        final service2 = PreferencesService();
        final hiddenPrefs = await service2.loadPreferences();
        expect(hiddenPrefs.showWordmark, isFalse);
        expect(hiddenPrefs.clockFont, ClockFont.robotoMono);
        expect(hiddenPrefs.clockScale, 1.25);

        await service2.savePreferences(
          hiddenPrefs.copyWith(showWordmark: true),
        );
        final service3 = PreferencesService();
        final visiblePrefs = await service3.loadPreferences();
        expect(visiblePrefs.showWordmark, isTrue);
        expect(visiblePrefs.clockFont, ClockFont.robotoMono);
        expect(visiblePrefs.clockScale, 1.25);
      },
    );

    test(
      'falls back safely to true when stored showWordmark is malformed',
      () async {
        SharedPreferences.setMockInitialValues({
          'pref_show_wordmark': 'not-a-bool',
          'pref_clock_font': ClockFont.spaceGrotesk.name,
        });
        final service = PreferencesService();
        final prefs = await service.loadPreferences();
        expect(prefs.showWordmark, isTrue);
        expect(prefs.clockFont, ClockFont.spaceGrotesk);
      },
    );
  });

  group('Clock appearance profile persistence', () {
    final now = DateTime.utc(2026, 12, 20, 12, 0);

    test(
      'saves, updates, renames, deletes, and restores profiles across reinitialization',
      () async {
        final service1 = PreferencesService();
        await service1.savePreferences(
          const AppPreferences(
            focusDurationMinutes: 40,
            clockFormat: ClockFormat.h24,
          ),
        );

        final minimal = ClockAppearanceProfile.create(
          name: 'Minimal',
          appearance: const ClockAppearanceSnapshot(
            clockLayout: ClockLayout.classic,
            showDate: false,
            showSeconds: false,
          ),
          now: now,
          idGenerator: () => 'prof-1',
        );
        final study = ClockAppearanceProfile.create(
          name: 'Study',
          appearance: const ClockAppearanceSnapshot(
            clockLayout: ClockLayout.stacked,
            clockScale: 1.30,
            showWordmark: false,
          ),
          now: now,
          idGenerator: () => 'prof-2',
        );

        await service1.saveClockAppearanceProfile(minimal);
        await service1.saveClockAppearanceProfile(study);
        await service1.saveSelectedClockAppearanceProfileId(study.id);

        final service2 = PreferencesService();
        final loaded = await service2.loadClockAppearanceProfiles();
        expect(loaded, [minimal, study]);
        expect(await service2.loadSelectedClockAppearanceProfileId(), 'prof-2');

        // Rename preserves configuration; update replaces configuration.
        final renamed = minimal.copyWith(
          name: 'Pure Minimal',
          updatedAt: now.add(const Duration(minutes: 5)),
        );
        await service2.saveClockAppearanceProfile(renamed);
        expect((await service2.loadClockAppearanceProfiles()).first, renamed);

        // Delete active profile clears selected ID without altering unrelated prefs.
        await service2.deleteClockAppearanceProfile(study.id);
        expect(await service2.loadClockAppearanceProfiles(), [renamed]);
        expect(await service2.loadSelectedClockAppearanceProfileId(), isNull);
        final prefs = await service2.loadPreferences();
        expect(prefs.focusDurationMinutes, 40);
        expect(prefs.clockFormat, ClockFormat.h24);
      },
    );

    test(
      'skips malformed entries, deduplicates IDs, handles malformed JSON, and handles storage failures',
      () async {
        final valid = ClockAppearanceProfile.create(
          name: 'Editorial',
          appearance: const ClockAppearanceSnapshot(
            clockLayout: ClockLayout.editorial,
          ),
          now: now,
          idGenerator: () => 'prof-valid',
        );

        SharedPreferences.setMockInitialValues({
          'pref_clock_appearance_profiles_v1': jsonEncode([
            valid.toJson(),
            {'id': 'bad-entry', 'name': ''},
            valid.toJson(),
          ]),
          'pref_selected_clock_appearance_profile_id': 12345,
        });

        final service = PreferencesService();
        expect(await service.loadClockAppearanceProfiles(), [valid]);
        expect(await service.loadSelectedClockAppearanceProfileId(), isNull);

        SharedPreferences.setMockInitialValues({
          'pref_clock_appearance_profiles_v1': '{invalid-json',
        });
        expect(await service.loadClockAppearanceProfiles(), isEmpty);

        final failing = PreferencesService(
          prefsProvider: () async => throw Exception('Storage unavailable'),
        );
        expect(await failing.loadClockAppearanceProfiles(), isEmpty);
        expect(await failing.loadSelectedClockAppearanceProfileId(), isNull);
        expect(await failing.saveClockAppearanceProfiles([valid]), isFalse);
        expect(await failing.saveClockAppearanceProfile(valid), isFalse);
        expect(await failing.deleteClockAppearanceProfile(valid.id), isFalse);
        expect(
          await failing.saveSelectedClockAppearanceProfileId(valid.id),
          isFalse,
        );

        final tooLongName = 'A' * (ClockAppearanceProfile.maxNameLength + 1);
        expect(
          ClockAppearanceProfile.validateName(tooLongName),
          'Profile name must be ${ClockAppearanceProfile.maxNameLength} characters or fewer.',
        );
        expect(
          () => ClockAppearanceProfile.create(
            name: tooLongName,
            appearance: const ClockAppearanceSnapshot(),
            now: now,
          ),
          throwsA(isA<ClockAppearanceProfileValidationException>()),
        );
        final oversizedJson = valid.toJson()..['name'] = tooLongName;
        expect(ClockAppearanceProfile.tryFromJson(oversizedJson), isNull);
      },
    );
  });

  group('Ordinary preferences failure and durability', () {
    test(
      'savePreferences returns true and persists across fresh PreferencesService instance',
      () async {
        final writer = PreferencesService();
        const updated = AppPreferences(
          clockFormat: ClockFormat.h24,
          focusDurationMinutes: 45,
          soundEnabled: false,
        );
        expect(await writer.savePreferences(updated), isTrue);

        final freshReader = PreferencesService();
        final loaded = await freshReader.loadPreferences();
        expect(loaded.clockFormat, ClockFormat.h24);
        expect(loaded.focusDurationMinutes, 45);
        expect(loaded.soundEnabled, isFalse);
      },
    );

    test(
      'savePreferences returns false when storage throws or returns false',
      () async {
        final throwingService = PreferencesService(
          prefsProvider: () async => throw Exception('Disk full'),
        );
        expect(
          await throwingService.savePreferences(const AppPreferences()),
          isFalse,
        );

        final falseReturningService = PreferencesService(
          prefsProvider: () async => _FalseSetterSharedPreferences(),
        );
        expect(
          await falseReturningService.savePreferences(const AppPreferences()),
          isFalse,
        );
      },
    );
  });
}

class _FalseSetterSharedPreferences implements SharedPreferences {
  @override
  Future<bool> setBool(String key, bool value) async => false;

  @override
  Future<bool> setInt(String key, int value) async => false;

  @override
  Future<bool> setDouble(String key, double value) async => false;

  @override
  Future<bool> setString(String key, String value) async => false;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

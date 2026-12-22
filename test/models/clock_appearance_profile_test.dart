import 'package:flutter_test/flutter_test.dart';
import 'package:niyata/models/app_preferences.dart';
import 'package:niyata/models/clock_appearance_profile.dart';
import 'package:niyata/models/timer_state.dart';

void main() {
  group('ClockAppearanceSnapshot', () {
    test(
      'captures and applies clock appearance without touching unrelated prefs',
      () {
        const basePrefs = AppPreferences(
          clockFormat: ClockFormat.h12,
          appFont: AppFont.robotoMono,
          focusDurationMinutes: 45,
          breakDurationMinutes: 10,
          soundEnabled: false,
        );

        const snapshot = ClockAppearanceSnapshot(
          clockLayout: ClockLayout.editorial,
          clockFont: ClockFont.digital7,
          clockScale: 1.25,
          clockFormat: ClockFormat.h24,
          showDate: false,
          showSeconds: true,
          showMilliseconds: true,
          dateFormat: DateDisplayFormat.iso,
          showWordmark: false,
        );

        final applied = snapshot.applyTo(basePrefs);
        expect(applied.clockLayout, ClockLayout.editorial);
        expect(applied.clockFont, ClockFont.digital7);
        expect(applied.clockScale, 1.25);
        expect(applied.clockFormat, ClockFormat.h24);
        expect(applied.showDate, isFalse);
        expect(applied.showSeconds, isTrue);
        expect(applied.showMilliseconds, isTrue);
        expect(applied.dateFormat, DateDisplayFormat.iso);
        expect(applied.showWordmark, isFalse);
        expect(snapshot.matchesPreferences(applied), isTrue);

        // Unrelated preferences (including appFont and timer settings) remain untouched.
        expect(applied.appFont, AppFont.robotoMono);
        expect(applied.focusDurationMinutes, 45);
        expect(applied.breakDurationMinutes, 10);
        expect(applied.soundEnabled, isFalse);
      },
    );

    test(
      'tryFromJson preserves compatibility with legacy profiles missing clock_format and show_milliseconds',
      () {
        final legacyJson = {
          'clock_layout': ClockLayout.compact.name,
          'clock_font': ClockFont.robotoMono.name,
          'clock_scale': 1.1,
          'show_date': false,
          'show_seconds': true,
          'date_format': DateDisplayFormat.short.name,
          'show_wordmark': false,
        };

        final parsed = ClockAppearanceSnapshot.tryFromJson(legacyJson);
        expect(parsed, isNotNull);
        expect(parsed!.clockLayout, ClockLayout.compact);
        expect(parsed.clockFormat, ClockFormat.h12);
        expect(parsed.showMilliseconds, isFalse);
      },
    );

    test(
      'tryFromJson rejects invalid layout, font, scale, format, milliseconds, and dateFormat',
      () {
        final valid = const ClockAppearanceSnapshot().toJson();

        expect(
          ClockAppearanceSnapshot.tryFromJson({
            ...valid,
            'clock_layout': 'bad',
          }),
          isNull,
        );
        expect(
          ClockAppearanceSnapshot.tryFromJson({...valid, 'clock_font': 'bad'}),
          isNull,
        );
        expect(
          ClockAppearanceSnapshot.tryFromJson({...valid, 'date_format': 'bad'}),
          isNull,
        );
        expect(
          ClockAppearanceSnapshot.tryFromJson({...valid, 'clock_scale': 2.0}),
          isNull,
        );
        expect(
          ClockAppearanceSnapshot.tryFromJson({...valid, 'clock_scale': 0.2}),
          isNull,
        );
        expect(
          ClockAppearanceSnapshot.tryFromJson({
            ...valid,
            'show_wordmark': 'yes',
          }),
          isNull,
        );
        expect(
          ClockAppearanceSnapshot.tryFromJson({
            ...valid,
            'clock_format': 'bad',
          }),
          isNull,
        );
        expect(
          ClockAppearanceSnapshot.tryFromJson({
            ...valid,
            'show_milliseconds': 'yes',
          }),
          isNull,
        );
      },
    );
  });

  group('ClockAppearanceProfile', () {
    final now = DateTime.utc(2026, 12, 20, 12, 0);

    test(
      'create generates id, trims name, and supports JSON round-trip equality',
      () {
        const snapshot = ClockAppearanceSnapshot(
          clockLayout: ClockLayout.stacked,
          clockFont: ClockFont.spaceGrotesk,
          clockScale: 1.15,
          showDate: true,
          showSeconds: false,
          dateFormat: DateDisplayFormat.short,
          showWordmark: false,
        );

        final profile = ClockAppearanceProfile.create(
          name: '  Study  ',
          appearance: snapshot,
          now: now,
          idGenerator: () => 'profile-1',
        );

        expect(profile.id, 'profile-1');
        expect(profile.name, 'Study');
        expect(profile.createdAt, now);
        expect(profile.updatedAt, now);

        final roundTripped = ClockAppearanceProfile.tryFromJson(
          profile.toJson(),
        );
        expect(roundTripped, profile);
      },
    );

    test('rejects empty, whitespace, and case-insensitive duplicate names', () {
      const snapshot = ClockAppearanceSnapshot();
      final existing = [
        ClockAppearanceProfile.create(
          name: 'Minimal',
          appearance: snapshot,
          now: now,
          idGenerator: () => 'p1',
        ),
      ];

      expect(
        () => ClockAppearanceProfile.create(
          name: '   ',
          appearance: snapshot,
          existing: existing,
        ),
        throwsA(isA<ClockAppearanceProfileValidationException>()),
      );

      expect(
        () => ClockAppearanceProfile.create(
          name: 'minimal',
          appearance: snapshot,
          existing: existing,
        ),
        throwsA(isA<ClockAppearanceProfileValidationException>()),
      );

      // Editing same profile with its own name is allowed.
      final renamed = existing.first.copyWith(
        name: 'Minimal',
        existing: existing,
        updatedAt: now.add(const Duration(minutes: 1)),
      );
      expect(renamed.name, 'Minimal');
    });

    test(
      'tryFromJson handles malformed JSON, missing fields, and invalid timestamps',
      () {
        expect(ClockAppearanceProfile.tryFromJson('not-a-map'), isNull);
        expect(ClockAppearanceProfile.tryFromJson({'id': 'p1'}), isNull);
        expect(
          ClockAppearanceProfile.tryFromJson({
            'id': 'p1',
            'name': 'Valid',
            'appearance': const ClockAppearanceSnapshot().toJson(),
            'created_at': 'not-a-date',
            'updated_at': now.toIso8601String(),
          }),
          isNull,
        );
      },
    );
  });
}

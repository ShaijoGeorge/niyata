import 'package:flutter_test/flutter_test.dart';
import 'package:niyata/models/focus_preset.dart';

void main() {
  final fixedNow = DateTime.utc(2026, 12, 20, 4, 0);

  test('creates valid FocusPreset with generated id and trimmed name', () {
    final preset = FocusPreset.create(
      name: '  Deep Work  ',
      focusMinutes: 50,
      breakMinutes: 10,
      now: fixedNow,
    );

    expect(preset.id, isNotEmpty);
    expect(preset.name, 'Deep Work');
    expect(preset.focusMinutes, 50);
    expect(preset.breakMinutes, 10);
    expect(preset.focusDuration, const Duration(minutes: 50));
    expect(preset.breakDuration, const Duration(minutes: 10));
    expect(preset.createdAt, fixedNow);
    expect(preset.updatedAt, fixedNow);
  });

  test('serializes deterministically and round-trips with equality', () {
    final preset = FocusPreset(
      id: 'preset-1',
      name: 'Long Study',
      focusMinutes: 90,
      breakMinutes: 15,
      createdAt: fixedNow,
      updatedAt: fixedNow.add(const Duration(minutes: 5)),
    );

    final json = preset.toJson();
    expect(json.keys.toList(), [
      'id',
      'name',
      'focus_minutes',
      'break_minutes',
      'created_at',
      'updated_at',
    ]);
    expect(json['focus_minutes'], 90);
    expect(json['break_minutes'], 15);

    final decoded = FocusPreset.fromJson(json);
    expect(decoded, equals(preset));
    expect(decoded.hashCode, equals(preset.hashCode));
  });

  test('rejects empty or whitespace-only names', () {
    expect(FocusPreset.validateName(''), isNotNull);
    expect(FocusPreset.validateName('   \t\n '), isNotNull);
    expect(
      () => FocusPreset.create(
        name: '   ',
        focusMinutes: 25,
        breakMinutes: 5,
        now: fixedNow,
      ),
      throwsA(isA<FocusPresetValidationException>()),
    );
  });

  test(
    'validates duplicate names case-insensitively and excludes edited preset',
    () {
      final existing = [
        FocusPreset(
          id: 'id-1',
          name: 'Deep Work',
          focusMinutes: 50,
          breakMinutes: 10,
          createdAt: fixedNow,
          updatedAt: fixedNow,
        ),
        FocusPreset(
          id: 'id-2',
          name: 'Short Focus',
          focusMinutes: 25,
          breakMinutes: 5,
          createdAt: fixedNow,
          updatedAt: fixedNow,
        ),
      ];

      expect(
        () => FocusPreset.create(
          name: '  deep work ',
          focusMinutes: 25,
          breakMinutes: 5,
          existing: existing,
          now: fixedNow,
        ),
        throwsA(isA<FocusPresetValidationException>()),
      );

      // Editing id-1 with its own name (different casing) is allowed.
      final updatedSame = existing.first.copyWith(
        name: 'deep work',
        focusMinutes: 60,
        existing: existing,
        updatedAt: fixedNow.add(const Duration(minutes: 1)),
      );
      expect(updatedSame.name, 'deep work');
      expect(updatedSame.focusMinutes, 60);

      // Editing id-1 to collide with id-2 is rejected.
      expect(
        () => existing.first.copyWith(name: 'SHORT FOCUS', existing: existing),
        throwsA(isA<FocusPresetValidationException>()),
      );
    },
  );

  test('rejects invalid durations instead of silently clamping', () {
    // Focus out of bounds or non-5-minute increment.
    for (final invalidFocus in [0, 4, 7, 23, 125, -5]) {
      expect(FocusPreset.validateFocusMinutes(invalidFocus), isNotNull);
      expect(
        () => FocusPreset.create(
          name: 'Test',
          focusMinutes: invalidFocus,
          breakMinutes: 5,
          now: fixedNow,
        ),
        throwsA(isA<FocusPresetValidationException>()),
      );
    }

    // Valid focus boundaries and increments.
    expect(FocusPreset.validateFocusMinutes(5), isNull);
    expect(FocusPreset.validateFocusMinutes(25), isNull);
    expect(FocusPreset.validateFocusMinutes(120), isNull);

    // Break out of bounds.
    for (final invalidBreak in [-1, 0, 31, 60]) {
      expect(FocusPreset.validateBreakMinutes(invalidBreak), isNotNull);
      expect(
        () => FocusPreset.create(
          name: 'Test',
          focusMinutes: 25,
          breakMinutes: invalidBreak,
          now: fixedNow,
        ),
        throwsA(isA<FocusPresetValidationException>()),
      );
    }

    // Valid break boundaries.
    expect(FocusPreset.validateBreakMinutes(1), isNull);
    expect(FocusPreset.validateBreakMinutes(30), isNull);
  });

  test(
    'handles malformed JSON, missing fields, and invalid timestamps safely',
    () {
      expect(FocusPreset.tryFromJson('not-a-map'), isNull);
      expect(FocusPreset.tryFromJson({}), isNull);
      expect(
        FocusPreset.tryFromJson({
          'id': '',
          'name': 'Work',
          'focus_minutes': 25,
          'break_minutes': 5,
          'created_at': fixedNow.toIso8601String(),
          'updated_at': fixedNow.toIso8601String(),
        }),
        isNull,
      );
      expect(
        FocusPreset.tryFromJson({
          'id': 'p1',
          'name': 'Work',
          'focus_minutes': 27, // invalid increment
          'break_minutes': 5,
          'created_at': fixedNow.toIso8601String(),
          'updated_at': fixedNow.toIso8601String(),
        }),
        isNull,
      );
      expect(
        FocusPreset.tryFromJson({
          'id': 'p1',
          'name': 'Work',
          'focus_minutes': '25', // wrong type
          'break_minutes': 5,
          'created_at': fixedNow.toIso8601String(),
          'updated_at': fixedNow.toIso8601String(),
        }),
        isNull,
      );
      expect(
        FocusPreset.tryFromJson({
          'id': 'p1',
          'name': 'Work',
          'focus_minutes': 25,
          'break_minutes': 5,
          'created_at': 'not-a-timestamp',
          'updated_at': fixedNow.toIso8601String(),
        }),
        isNull,
      );
      expect(
        () => FocusPreset.fromJson({'id': 'p1'}),
        throwsA(isA<FormatException>()),
      );
    },
  );

  test('enforces FocusPreset.maxNameLength on validation and creation', () {
    final exactMax = 'A' * FocusPreset.maxNameLength;
    expect(FocusPreset.validateName(exactMax), isNull);
    final created = FocusPreset.create(
      name: '  $exactMax  ',
      focusMinutes: 25,
      breakMinutes: 5,
      now: fixedNow,
    );
    expect(created.name.length, FocusPreset.maxNameLength);

    final tooLong = 'A' * (FocusPreset.maxNameLength + 1);
    expect(
      FocusPreset.validateName(tooLong),
      'Preset name must be ${FocusPreset.maxNameLength} characters or fewer.',
    );
    expect(
      () => FocusPreset.create(
        name: tooLong,
        focusMinutes: 25,
        breakMinutes: 5,
        now: fixedNow,
      ),
      throwsA(isA<FocusPresetValidationException>()),
    );
  });
}

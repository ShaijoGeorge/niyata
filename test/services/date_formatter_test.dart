import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:niyata/models/app_preferences.dart';
import 'package:niyata/services/date_formatter.dart';

void main() {
  setUpAll(() async {
    await DateFormatter.initializeAllLocales();
  });

  final sampleDate = DateTime(2026, 12, 18); // Friday, Week 51

  test('formats all DateDisplayFormat variants for en_GB locale', () {
    const enGb = Locale('en', 'GB');

    expect(
      DateFormatter.format(
        sampleDate,
        DateDisplayFormat.standard,
        locale: enGb,
      ),
      'Friday 18 December',
    );
    expect(
      DateFormatter.format(sampleDate, DateDisplayFormat.short, locale: enGb),
      'Fri 18 Dec',
    );
    expect(
      DateFormatter.format(sampleDate, DateDisplayFormat.numeric, locale: enGb),
      '18/12/2026',
    );
    expect(
      DateFormatter.format(sampleDate, DateDisplayFormat.iso, locale: enGb),
      '2026-12-18',
    );
    expect(
      DateFormatter.format(sampleDate, DateDisplayFormat.full, locale: enGb),
      'Friday, 18 December 2026',
    );
    expect(
      DateFormatter.format(
        sampleDate,
        DateDisplayFormat.monthFirst,
        locale: enGb,
      ),
      '18 December 2026',
    );
    expect(
      DateFormatter.format(
        sampleDate,
        DateDisplayFormat.weekNumber,
        locale: enGb,
      ),
      'Week 51 · Friday',
    );
  });

  test(
    'respects locale date ordering and localized names (en_US vs de_DE)',
    () {
      const enUs = Locale('en', 'US');
      const deDe = Locale('de', 'DE');

      expect(
        DateFormatter.format(
          sampleDate,
          DateDisplayFormat.numeric,
          locale: enUs,
        ),
        '12/18/2026',
      );
      expect(
        DateFormatter.format(sampleDate, DateDisplayFormat.full, locale: enUs),
        'Friday, December 18, 2026',
      );

      expect(
        DateFormatter.format(
          sampleDate,
          DateDisplayFormat.numeric,
          locale: deDe,
        ),
        '18.12.2026',
      );
      expect(
        DateFormatter.format(
          sampleDate,
          DateDisplayFormat.standard,
          locale: deDe,
        ),
        'Freitag, 18. Dezember',
      );
      expect(
        DateFormatter.format(
          sampleDate,
          DateDisplayFormat.weekNumber,
          locale: deDe,
        ),
        'Week 51 · Freitag',
      );
    },
  );

  test('computes ISO 8601 week numbers across year boundaries', () {
    expect(DateFormatter.isoWeekNumber(DateTime(2026, 12, 18)), 51);
    expect(DateFormatter.isoWeekNumber(DateTime(2021, 1, 1)), 53);
    expect(DateFormatter.isoWeekNumber(DateTime(2026, 1, 1)), 1);
  });

  test('supports uppercase formatting for clock display', () {
    expect(
      DateFormatter.format(
        sampleDate,
        DateDisplayFormat.short,
        locale: const Locale('en', 'GB'),
        uppercase: true,
      ),
      'FRI 18 DEC',
    );
  });
}

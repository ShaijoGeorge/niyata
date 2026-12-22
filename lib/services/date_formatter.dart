import 'dart:ui';

import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

import '../models/app_preferences.dart';

/// Locale-aware date formatting kept separate from clock rendering widgets.
class DateFormatter {
  DateFormatter._();

  static bool _initialized = false;

  /// Initializes bundled `intl` locale symbol data once on app startup.
  static Future<void> initializeAllLocales() async {
    if (_initialized) return;
    await initializeDateFormatting();
    _initialized = true;
  }

  /// Formats [date] according to [format] and the active [locale].
  static String format(
    DateTime date,
    DateDisplayFormat format, {
    Locale? locale,
    bool uppercase = false,
  }) {
    final resolvedLocale = _resolveLocaleTag(locale);
    final raw = switch (format) {
      DateDisplayFormat.standard => _formatWithFallback(
        date,
        (tag) => DateFormat.MMMMEEEEd(tag),
        resolvedLocale,
      ),
      DateDisplayFormat.short => _formatWithFallback(
        date,
        (tag) => DateFormat.MMMEd(tag),
        resolvedLocale,
      ),
      DateDisplayFormat.numeric => _formatWithFallback(
        date,
        (tag) => DateFormat.yMd(tag),
        resolvedLocale,
      ),
      DateDisplayFormat.iso => DateFormat('yyyy-MM-dd', 'en_US').format(date),
      DateDisplayFormat.full => _formatWithFallback(
        date,
        (tag) => DateFormat.yMMMMEEEEd(tag),
        resolvedLocale,
      ),
      DateDisplayFormat.monthFirst => _formatWithFallback(
        date,
        (tag) => DateFormat.yMMMMd(tag),
        resolvedLocale,
      ),
      DateDisplayFormat.weekNumber => _formatWeekNumber(date, resolvedLocale),
    };
    return uppercase ? raw.toUpperCase() : raw;
  }

  /// Computes the ISO 8601 week number (1..53) for [date].
  static int isoWeekNumber(DateTime date) {
    final utcDate = DateTime.utc(date.year, date.month, date.day);
    final nearestThursday = utcDate.add(Duration(days: 4 - utcDate.weekday));
    final yearStart = DateTime.utc(nearestThursday.year, 1, 1);
    return (nearestThursday.difference(yearStart).inDays ~/ 7) + 1;
  }

  static String _formatWeekNumber(DateTime date, String? localeTag) {
    final week = isoWeekNumber(date);
    final weekday = _formatWithFallback(
      date,
      (tag) => DateFormat.EEEE(tag),
      localeTag,
    );
    return 'Week $week · $weekday';
  }

  static String? _resolveLocaleTag(Locale? locale) {
    if (locale == null) return null;
    final tag = locale.toLanguageTag().replaceAll('-', '_');
    return tag.isEmpty ? null : tag;
  }

  static String _formatWithFallback(
    DateTime date,
    DateFormat Function(String? localeTag) builder,
    String? localeTag,
  ) {
    if (localeTag != null) {
      try {
        return builder(localeTag).format(date);
      } catch (_) {
        final languageOnly = localeTag.split('_').first;
        if (languageOnly.isNotEmpty && languageOnly != localeTag) {
          try {
            return builder(languageOnly).format(date);
          } catch (_) {
            // Fall through to default locale.
          }
        }
      }
    }
    return builder(null).format(date);
  }
}

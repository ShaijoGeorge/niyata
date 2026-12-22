import 'package:flutter/foundation.dart';

import '../services/measurement_service.dart';
import 'app_preferences.dart';
import 'timer_state.dart';

/// Exception thrown when a [ClockAppearanceProfile] fails validation.
class ClockAppearanceProfileValidationException implements Exception {
  final String message;

  const ClockAppearanceProfileValidationException(this.message);

  @override
  String toString() => 'ClockAppearanceProfileValidationException: $message';
}

/// Immutable snapshot of clock-specific visual appearance preferences.
@immutable
class ClockAppearanceSnapshot {
  final ClockLayout clockLayout;
  final ClockFont clockFont;
  final double clockScale;
  final ClockFormat clockFormat;
  final bool showDate;
  final bool showSeconds;
  final bool showMilliseconds;
  final DateDisplayFormat dateFormat;
  final bool showWordmark;

  const ClockAppearanceSnapshot({
    this.clockLayout = ClockLayout.classic,
    this.clockFont = ClockFont.inter,
    this.clockScale = AppPreferences.defaultClockScale,
    this.clockFormat = ClockFormat.h12,
    this.showDate = true,
    this.showSeconds = true,
    this.showMilliseconds = false,
    this.dateFormat = DateDisplayFormat.standard,
    this.showWordmark = true,
  });

  factory ClockAppearanceSnapshot.fromPreferences(AppPreferences prefs) {
    return ClockAppearanceSnapshot(
      clockLayout: prefs.clockLayout,
      clockFont: prefs.clockFont,
      clockScale: AppPreferences.clampClockScale(prefs.clockScale),
      clockFormat: prefs.clockFormat,
      showDate: prefs.showDate,
      showSeconds: prefs.showSeconds,
      showMilliseconds: prefs.showMilliseconds,
      dateFormat: prefs.dateFormat,
      showWordmark: prefs.showWordmark,
    );
  }

  /// Applies all captured clock appearance fields coherently onto [prefs].
  AppPreferences applyTo(AppPreferences prefs) {
    return prefs.copyWith(
      clockLayout: clockLayout,
      clockFont: clockFont,
      clockScale: clockScale,
      clockFormat: clockFormat,
      showDate: showDate,
      showSeconds: showSeconds,
      showMilliseconds: showMilliseconds,
      dateFormat: dateFormat,
      showWordmark: showWordmark,
    );
  }

  /// Returns `true` when [prefs] matches every captured appearance field.
  bool matchesPreferences(AppPreferences prefs) {
    return clockLayout == prefs.clockLayout &&
        clockFont == prefs.clockFont &&
        (clockScale - prefs.clockScale).abs() < 0.0001 &&
        clockFormat == prefs.clockFormat &&
        showDate == prefs.showDate &&
        showSeconds == prefs.showSeconds &&
        showMilliseconds == prefs.showMilliseconds &&
        dateFormat == prefs.dateFormat &&
        showWordmark == prefs.showWordmark;
  }

  String summaryLabel() {
    final scalePct = (clockScale * 100).round();
    return '${clockLayout.displayName} • ${clockFont.displayName} • $scalePct%';
  }

  Map<String, dynamic> toJson() => {
    'clock_layout': clockLayout.name,
    'clock_font': clockFont.name,
    'clock_scale': clockScale,
    'clock_format': clockFormat.name,
    'show_date': showDate,
    'show_seconds': showSeconds,
    'show_milliseconds': showMilliseconds,
    'date_format': dateFormat.name,
    'show_wordmark': showWordmark,
  };

  /// Parses a [ClockAppearanceSnapshot], returning `null` if any field is invalid.
  static ClockAppearanceSnapshot? tryFromJson(Object? raw) {
    if (raw is! Map) return null;

    final layoutName = raw['clock_layout'];
    final fontName = raw['clock_font'];
    final scaleRaw = raw['clock_scale'];
    final formatRaw = raw['clock_format'];
    final showDate = raw['show_date'];
    final showSeconds = raw['show_seconds'];
    final showMillisecondsRaw = raw['show_milliseconds'];
    final dateFormatName = raw['date_format'];
    final showWordmark = raw['show_wordmark'];

    if (layoutName is! String ||
        fontName is! String ||
        scaleRaw is! num ||
        showDate is! bool ||
        showSeconds is! bool ||
        dateFormatName is! String ||
        showWordmark is! bool) {
      return null;
    }

    // Preserve compatibility with saved profiles written before clock_format
    // and show_milliseconds were captured, while rejecting malformed values.
    ClockFormat clockFormat = ClockFormat.h12;
    if (formatRaw != null) {
      if (formatRaw is! String) return null;
      final parsedFormat = _enumByName(ClockFormat.values, formatRaw);
      if (parsedFormat == null) return null;
      clockFormat = parsedFormat;
    }

    bool showMilliseconds = false;
    if (showMillisecondsRaw != null) {
      if (showMillisecondsRaw is! bool) return null;
      showMilliseconds = showMillisecondsRaw;
    }

    final clockScale = scaleRaw.toDouble();
    if (!clockScale.isFinite ||
        clockScale < AppPreferences.minClockScale ||
        clockScale > AppPreferences.maxClockScale) {
      return null;
    }

    final clockLayout = _enumByName(ClockLayout.values, layoutName);
    final clockFont = _enumByName(ClockFont.values, fontName);
    final dateFormat = _enumByName(DateDisplayFormat.values, dateFormatName);
    if (clockLayout == null || clockFont == null || dateFormat == null) {
      return null;
    }

    return ClockAppearanceSnapshot(
      clockLayout: clockLayout,
      clockFont: clockFont,
      clockScale: clockScale,
      clockFormat: clockFormat,
      showDate: showDate,
      showSeconds: showSeconds,
      showMilliseconds: showMilliseconds,
      dateFormat: dateFormat,
      showWordmark: showWordmark,
    );
  }

  static T? _enumByName<T extends Enum>(List<T> values, String name) {
    for (final value in values) {
      if (value.name == name) return value;
    }
    return null;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ClockAppearanceSnapshot &&
        other.clockLayout == clockLayout &&
        other.clockFont == clockFont &&
        (other.clockScale - clockScale).abs() < 0.0001 &&
        other.clockFormat == clockFormat &&
        other.showDate == showDate &&
        other.showSeconds == showSeconds &&
        other.showMilliseconds == showMilliseconds &&
        other.dateFormat == dateFormat &&
        other.showWordmark == showWordmark;
  }

  @override
  int get hashCode => Object.hash(
    clockLayout,
    clockFont,
    clockScale.toStringAsFixed(4),
    clockFormat,
    showDate,
    showSeconds,
    showMilliseconds,
    dateFormat,
    showWordmark,
  );
}

/// Immutable saved clock appearance profile.
@immutable
class ClockAppearanceProfile {
  static const int maxNameLength = 40;

  final String id;
  final String name;
  final ClockAppearanceSnapshot appearance;
  final DateTime createdAt;
  final DateTime updatedAt;

  ClockAppearanceProfile({
    required String id,
    required String name,
    required this.appearance,
    required DateTime createdAt,
    required DateTime updatedAt,
  }) : id = id.trim(),
       name = name.trim(),
       createdAt = createdAt.toUtc(),
       updatedAt = updatedAt.toUtc() {
    if (this.id.isEmpty) {
      throw const ClockAppearanceProfileValidationException(
        'Profile id cannot be empty.',
      );
    }
    final nameError = validateName(this.name);
    if (nameError != null) {
      throw ClockAppearanceProfileValidationException(nameError);
    }
  }

  /// Creates a validated [ClockAppearanceProfile] with a generated UUID v4 id.
  factory ClockAppearanceProfile.create({
    required String name,
    required ClockAppearanceSnapshot appearance,
    Iterable<ClockAppearanceProfile> existing = const [],
    DateTime? now,
    String Function()? idGenerator,
  }) {
    final trimmedName = name.trim();
    final nameError = validateName(trimmedName, existing: existing);
    if (nameError != null) {
      throw ClockAppearanceProfileValidationException(nameError);
    }
    final timestamp = (now ?? DateTime.now()).toUtc();
    return ClockAppearanceProfile(
      id: (idGenerator ?? generateInstallationUuid)(),
      name: trimmedName,
      appearance: appearance,
      createdAt: timestamp,
      updatedAt: timestamp,
    );
  }

  /// Returns a validated updated copy of this profile.
  ClockAppearanceProfile copyWith({
    String? name,
    ClockAppearanceSnapshot? appearance,
    Iterable<ClockAppearanceProfile>? existing,
    DateTime? updatedAt,
  }) {
    final nextName = (name ?? this.name).trim();
    if (existing != null) {
      final nameError = validateName(
        nextName,
        existing: existing,
        excludeId: id,
      );
      if (nameError != null) {
        throw ClockAppearanceProfileValidationException(nameError);
      }
    }
    return ClockAppearanceProfile(
      id: id,
      name: nextName,
      appearance: appearance ?? this.appearance,
      createdAt: createdAt,
      updatedAt: (updatedAt ?? DateTime.now()).toUtc(),
    );
  }

  /// Validates a profile name and checks case-insensitive duplicates in [existing].
  static String? validateName(
    String rawName, {
    Iterable<ClockAppearanceProfile> existing = const [],
    String? excludeId,
  }) {
    final trimmed = rawName.trim();
    if (trimmed.isEmpty) {
      return 'Profile name cannot be empty.';
    }
    if (trimmed.length > maxNameLength) {
      return 'Profile name must be $maxNameLength characters or fewer.';
    }
    final normalized = trimmed.toLowerCase();
    for (final profile in existing) {
      if (excludeId != null && profile.id == excludeId) continue;
      if (profile.name.trim().toLowerCase() == normalized) {
        return 'A profile with this name already exists.';
      }
    }
    return null;
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'appearance': appearance.toJson(),
    'created_at': createdAt.toUtc().toIso8601String(),
    'updated_at': updatedAt.toUtc().toIso8601String(),
  };

  factory ClockAppearanceProfile.fromJson(Map<String, dynamic> json) {
    final parsed = tryFromJson(json);
    if (parsed == null) {
      throw const ClockAppearanceProfileValidationException(
        'Invalid clock appearance profile payload.',
      );
    }
    return parsed;
  }

  /// Parses a [ClockAppearanceProfile], returning `null` for malformed payloads.
  static ClockAppearanceProfile? tryFromJson(Object? raw) {
    if (raw is! Map) return null;

    final id = raw['id'];
    final name = raw['name'];
    final appearance = ClockAppearanceSnapshot.tryFromJson(raw['appearance']);
    final createdAtRaw = raw['created_at'];
    final updatedAtRaw = raw['updated_at'];

    if (id is! String ||
        name is! String ||
        appearance == null ||
        createdAtRaw is! String ||
        updatedAtRaw is! String) {
      return null;
    }

    final createdAt = DateTime.tryParse(createdAtRaw);
    final updatedAt = DateTime.tryParse(updatedAtRaw);
    if (createdAt == null || updatedAt == null) return null;

    try {
      return ClockAppearanceProfile(
        id: id,
        name: name,
        appearance: appearance,
        createdAt: createdAt,
        updatedAt: updatedAt,
      );
    } on ClockAppearanceProfileValidationException {
      return null;
    }
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ClockAppearanceProfile &&
        other.id == id &&
        other.name == name &&
        other.appearance == appearance &&
        other.createdAt == createdAt &&
        other.updatedAt == updatedAt;
  }

  @override
  int get hashCode => Object.hash(id, name, appearance, createdAt, updatedAt);
}

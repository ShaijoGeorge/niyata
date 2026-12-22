import 'package:flutter/foundation.dart';

import '../services/measurement_service.dart';
import 'app_preferences.dart';

/// Exception thrown when a [FocusPreset] fails validation.
class FocusPresetValidationException implements Exception {
  final String message;

  const FocusPresetValidationException(this.message);

  @override
  String toString() => 'FocusPresetValidationException: $message';
}

/// Immutable saved Pomodoro focus and break duration configuration.
@immutable
class FocusPreset {
  static const int maxNameLength = 40;

  final String id;
  final String name;
  final int focusMinutes;
  final int breakMinutes;
  final DateTime createdAt;
  final DateTime updatedAt;

  FocusPreset({
    required String id,
    required String name,
    required this.focusMinutes,
    required this.breakMinutes,
    required DateTime createdAt,
    required DateTime updatedAt,
  }) : id = id.trim(),
       name = name.trim(),
       createdAt = createdAt.toUtc(),
       updatedAt = updatedAt.toUtc() {
    if (this.id.isEmpty) {
      throw const FocusPresetValidationException('Preset id cannot be empty.');
    }
    final nameError = validateName(this.name);
    if (nameError != null) {
      throw FocusPresetValidationException(nameError);
    }
    final focusError = validateFocusMinutes(focusMinutes);
    if (focusError != null) {
      throw FocusPresetValidationException(focusError);
    }
    final breakError = validateBreakMinutes(breakMinutes);
    if (breakError != null) {
      throw FocusPresetValidationException(breakError);
    }
  }

  /// Creates a new validated [FocusPreset] with a generated UUID v4 identifier.
  factory FocusPreset.create({
    required String name,
    required int focusMinutes,
    required int breakMinutes,
    Iterable<FocusPreset> existing = const [],
    DateTime? now,
    String Function()? idGenerator,
  }) {
    final trimmedName = name.trim();
    final nameError = validateName(trimmedName, existing: existing);
    if (nameError != null) {
      throw FocusPresetValidationException(nameError);
    }
    final timestamp = (now ?? DateTime.now()).toUtc();
    return FocusPreset(
      id: (idGenerator ?? generateInstallationUuid)(),
      name: trimmedName,
      focusMinutes: focusMinutes,
      breakMinutes: breakMinutes,
      createdAt: timestamp,
      updatedAt: timestamp,
    );
  }

  Duration get focusDuration => Duration(minutes: focusMinutes);
  Duration get breakDuration => Duration(minutes: breakMinutes);

  /// Returns a validated updated copy of this preset.
  FocusPreset copyWith({
    String? name,
    int? focusMinutes,
    int? breakMinutes,
    Iterable<FocusPreset>? existing,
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
        throw FocusPresetValidationException(nameError);
      }
    }
    return FocusPreset(
      id: id,
      name: nextName,
      focusMinutes: focusMinutes ?? this.focusMinutes,
      breakMinutes: breakMinutes ?? this.breakMinutes,
      createdAt: createdAt,
      updatedAt: (updatedAt ?? DateTime.now()).toUtc(),
    );
  }

  /// Validates a preset name and checks case-insensitive duplicates in [existing].
  static String? validateName(
    String rawName, {
    Iterable<FocusPreset> existing = const [],
    String? excludeId,
  }) {
    final trimmed = rawName.trim();
    if (trimmed.isEmpty) {
      return 'Preset name cannot be empty.';
    }
    if (trimmed.length > maxNameLength) {
      return 'Preset name must be $maxNameLength characters or fewer.';
    }
    final normalized = trimmed.toLowerCase();
    for (final preset in existing) {
      if (excludeId != null && preset.id == excludeId) continue;
      if (preset.name.trim().toLowerCase() == normalized) {
        return 'A preset with this name already exists.';
      }
    }
    return null;
  }

  /// Validates focus duration without clamping (5 to 120 min, 5-min steps).
  static String? validateFocusMinutes(int minutes) {
    if (minutes < AppPreferences.minFocusMinutes ||
        minutes > AppPreferences.maxFocusMinutes) {
      return 'Focus duration must be between ${AppPreferences.minFocusMinutes} and ${AppPreferences.maxFocusMinutes} minutes.';
    }
    if (minutes % AppPreferences.focusStepMinutes != 0) {
      return 'Focus duration must be in ${AppPreferences.focusStepMinutes}-minute increments.';
    }
    return null;
  }

  /// Validates break duration without clamping (1 to 30 min, 1-min steps).
  static String? validateBreakMinutes(int minutes) {
    if (minutes < AppPreferences.minBreakMinutes ||
        minutes > AppPreferences.maxBreakMinutes) {
      return 'Break duration must be between ${AppPreferences.minBreakMinutes} and ${AppPreferences.maxBreakMinutes} minutes.';
    }
    if (minutes % AppPreferences.breakStepMinutes != 0) {
      return 'Break duration must be in ${AppPreferences.breakStepMinutes}-minute increments.';
    }
    return null;
  }

  /// Deterministic JSON representation using UTC ISO-8601 timestamps.
  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'focus_minutes': focusMinutes,
    'break_minutes': breakMinutes,
    'created_at': createdAt.toUtc().toIso8601String(),
    'updated_at': updatedAt.toUtc().toIso8601String(),
  };

  /// Safely parses [raw] into a [FocusPreset], returning `null` if malformed.
  static FocusPreset? tryFromJson(dynamic raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final name = raw['name'];
    final focusMinutes = raw['focus_minutes'];
    final breakMinutes = raw['break_minutes'];
    final rawCreatedAt = raw['created_at'];
    final rawUpdatedAt = raw['updated_at'];

    if (id is! String ||
        name is! String ||
        focusMinutes is! int ||
        breakMinutes is! int ||
        rawCreatedAt is! String ||
        rawUpdatedAt is! String) {
      return null;
    }

    final createdAt = DateTime.tryParse(rawCreatedAt)?.toUtc();
    final updatedAt = DateTime.tryParse(rawUpdatedAt)?.toUtc();
    if (createdAt == null || updatedAt == null) {
      return null;
    }

    try {
      return FocusPreset(
        id: id,
        name: name,
        focusMinutes: focusMinutes,
        breakMinutes: breakMinutes,
        createdAt: createdAt,
        updatedAt: updatedAt,
      );
    } on FocusPresetValidationException {
      return null;
    }
  }

  /// Parses [json] into a [FocusPreset], throwing [FormatException] if invalid.
  factory FocusPreset.fromJson(Map<String, dynamic> json) {
    final parsed = tryFromJson(json);
    if (parsed == null) {
      throw const FormatException('Invalid FocusPreset JSON.');
    }
    return parsed;
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is FocusPreset &&
            runtimeType == other.runtimeType &&
            id == other.id &&
            name == other.name &&
            focusMinutes == other.focusMinutes &&
            breakMinutes == other.breakMinutes &&
            createdAt == other.createdAt &&
            updatedAt == other.updatedAt;
  }

  @override
  int get hashCode =>
      Object.hash(id, name, focusMinutes, breakMinutes, createdAt, updatedAt);
}

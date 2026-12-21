import 'timer_state.dart';

/// Supported typography choices for the main clock and Pomodoro digits.
enum ClockFont {
  inter('Inter', 'Inter', isVariable: false),
  robotoMono('RobotoMono', 'Roboto Mono', isVariable: true),
  ibmPlexMono('IBMPlexMono', 'IBM Plex Mono', isVariable: false),
  spaceGrotesk('SpaceGrotesk', 'Space Grotesk', isVariable: true),
  jetbrainsMono('JetBrainsMono', 'JetBrains Mono', isVariable: true),
  digital7('Digital7', 'Digital-7', isVariable: false);

  final String fontFamily;
  final String displayName;
  final bool isVariable;

  const ClockFont(
    this.fontFamily,
    this.displayName, {
    required this.isVariable,
  });

  bool get isPlusOnly => this != ClockFont.inter;
}

/// Supported typography choices for the app UI, dialogs, and onboarding.
enum AppFont {
  inter('Inter', 'Inter', isVariable: false),
  robotoMono('RobotoMono', 'Roboto Mono', isVariable: true),
  ibmPlexMono('IBMPlexMono', 'IBM Plex Mono', isVariable: false),
  spaceGrotesk('SpaceGrotesk', 'Space Grotesk', isVariable: true),
  jetbrainsMono('JetBrainsMono', 'JetBrains Mono', isVariable: true);

  final String fontFamily;
  final String displayName;
  final bool isVariable;

  const AppFont(this.fontFamily, this.displayName, {required this.isVariable});
}

/// Precision level for clock time readout.
enum ClockPrecision { minutes, seconds, milliseconds }

/// Supported visual layouts for the main clock display.
enum ClockLayout {
  classic('Classic'),
  editorial('Editorial'),
  compact('Compact'),
  stacked('Stacked');

  final String displayName;

  const ClockLayout(this.displayName);

  bool get isPlusOnly => this != ClockLayout.classic;
}

/// Supported date formatting styles for the clock display.
enum DateDisplayFormat {
  standard('Standard', isPlusOnly: false),
  short('Short', isPlusOnly: true),
  numeric('Numeric', isPlusOnly: true),
  iso('ISO', isPlusOnly: true),
  full('Full', isPlusOnly: true),
  monthFirst('Month first', isPlusOnly: true),
  weekNumber('Week number', isPlusOnly: true);

  final String displayName;
  final bool isPlusOnly;

  const DateDisplayFormat(this.displayName, {required this.isPlusOnly});
}

/// Immutable user preferences for Niyata.
class AppPreferences {
  static const int minFocusMinutes = 5;
  static const int maxFocusMinutes = 120;
  static const int focusStepMinutes = 5;
  static const int defaultFocusMinutes = 25;

  static const int minBreakMinutes = 1;
  static const int maxBreakMinutes = 30;
  static const int breakStepMinutes = 1;
  static const int defaultBreakMinutes = 5;

  static const double minClockScale = 0.60;
  static const double maxClockScale = 1.50;
  static const double defaultClockScale = 1.0;

  final ClockFormat clockFormat;
  final ClockFont clockFont;
  final AppFont appFont;
  final ClockLayout clockLayout;
  final double clockScale;
  final bool isLandscape;
  final bool showSeconds;
  final bool showMilliseconds;
  final bool showDate;
  final DateDisplayFormat dateFormat;
  final bool showWordmark;
  final bool keepScreenAwake;
  final int focusDurationMinutes;
  final int breakDurationMinutes;
  final bool soundEnabled;
  final bool vibrationEnabled;
  final bool notificationsEnabled;
  final bool ongoingNotificationEnabled;
  final bool seenTutorial;

  const AppPreferences({
    this.clockFormat = ClockFormat.h12,
    this.clockFont = ClockFont.inter,
    this.appFont = AppFont.inter,
    this.clockLayout = ClockLayout.classic,
    this.clockScale = defaultClockScale,
    this.isLandscape = true,
    this.showSeconds = true,
    this.showMilliseconds = false,
    this.showDate = true,
    this.dateFormat = DateDisplayFormat.standard,
    this.showWordmark = true,
    this.keepScreenAwake = true,
    this.focusDurationMinutes = defaultFocusMinutes,
    this.breakDurationMinutes = defaultBreakMinutes,
    this.soundEnabled = true,
    this.vibrationEnabled = true,
    this.notificationsEnabled = true,
    this.ongoingNotificationEnabled = true,
    this.seenTutorial = false,
  });

  static int clampFocusMinutes(int minutes) {
    final clamped = minutes.clamp(minFocusMinutes, maxFocusMinutes);
    return ((clamped / focusStepMinutes).round() * focusStepMinutes).clamp(
      minFocusMinutes,
      maxFocusMinutes,
    );
  }

  static int clampBreakMinutes(int minutes) {
    return minutes.clamp(minBreakMinutes, maxBreakMinutes);
  }

  static double clampClockScale(double scale) {
    return scale.clamp(minClockScale, maxClockScale).toDouble();
  }

  Duration get focusDuration => Duration(minutes: focusDurationMinutes);
  Duration get breakDuration => Duration(minutes: breakDurationMinutes);

  ClockPrecision get clockPrecision {
    if (showMilliseconds) return ClockPrecision.milliseconds;
    if (showSeconds) return ClockPrecision.seconds;
    return ClockPrecision.minutes;
  }

  AppPreferences withClockPrecision(ClockPrecision precision) {
    switch (precision) {
      case ClockPrecision.minutes:
        return copyWith(showSeconds: false, showMilliseconds: false);
      case ClockPrecision.seconds:
        return copyWith(showSeconds: true, showMilliseconds: false);
      case ClockPrecision.milliseconds:
        return copyWith(showSeconds: true, showMilliseconds: true);
    }
  }

  AppPreferences copyWith({
    ClockFormat? clockFormat,
    ClockFont? clockFont,
    AppFont? appFont,
    ClockLayout? clockLayout,
    double? clockScale,
    bool? isLandscape,
    bool? showSeconds,
    bool? showMilliseconds,
    bool? showDate,
    DateDisplayFormat? dateFormat,
    bool? showWordmark,
    bool? keepScreenAwake,
    int? focusDurationMinutes,
    int? breakDurationMinutes,
    bool? soundEnabled,
    bool? vibrationEnabled,
    bool? notificationsEnabled,
    bool? ongoingNotificationEnabled,
    bool? seenTutorial,
  }) {
    return AppPreferences(
      clockFormat: clockFormat ?? this.clockFormat,
      clockFont: clockFont ?? this.clockFont,
      appFont: appFont ?? this.appFont,
      clockLayout: clockLayout ?? this.clockLayout,
      clockScale: clockScale != null
          ? clampClockScale(clockScale)
          : this.clockScale,
      isLandscape: isLandscape ?? this.isLandscape,
      showSeconds: showSeconds ?? this.showSeconds,
      showMilliseconds: showMilliseconds ?? this.showMilliseconds,
      showDate: showDate ?? this.showDate,
      dateFormat: dateFormat ?? this.dateFormat,
      showWordmark: showWordmark ?? this.showWordmark,
      keepScreenAwake: keepScreenAwake ?? this.keepScreenAwake,
      focusDurationMinutes: focusDurationMinutes != null
          ? clampFocusMinutes(focusDurationMinutes)
          : this.focusDurationMinutes,
      breakDurationMinutes: breakDurationMinutes != null
          ? clampBreakMinutes(breakDurationMinutes)
          : this.breakDurationMinutes,
      soundEnabled: soundEnabled ?? this.soundEnabled,
      vibrationEnabled: vibrationEnabled ?? this.vibrationEnabled,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      ongoingNotificationEnabled:
          ongoingNotificationEnabled ?? this.ongoingNotificationEnabled,
      seenTutorial: seenTutorial ?? this.seenTutorial,
    );
  }
}

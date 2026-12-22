import 'package:material_ui/material_ui.dart';

import '../design_system/theme/niyata_design_theme.dart';
import '../models/app_preferences.dart';

/// Centralized dark monochrome theme and clock typography for Niyata.
class AppTheme {
  AppTheme._();

  static const Color background = Color(0xFF000000);
  static const Color surface = Color(0xFF0D0D0D);
  static const Color surfaceBorder = Color(0x14FFFFFF);

  static const Color primaryText = Color(0xFFF2F2F2);
  static const Color secondaryText = Color(0xFF9A9A9A);
  static const Color subtleText = Color(0xFF9A9A9A);
  static const Color mutedText = Color(0xFF5A5A5A);
  static const Color footerText = Color(0xFF5A5A5A);

  static const double controlIconSize = 24.0;
  static const double minTouchTarget = 48.0;

  /// Reactive notifier for the user-selected application UI font.
  static final ValueNotifier<AppFont> appFontNotifier = ValueNotifier<AppFont>(
    AppFont.inter,
  );

  static String get fontFamily => appFontNotifier.value.fontFamily;

  static List<FontVariation>? weightVariations(bool isVariable, double weight) {
    return isVariable ? [FontVariation('wght', weight)] : null;
  }

  static ThemeData get themeData => buildThemeData(appFontNotifier.value);

  static ThemeData buildThemeData(AppFont appFont) {
    return NiyataDesignTheme.buildThemeData(appFont: appFont);
  }

  static TextStyle displayTextStyle({
    Color color = Colors.white,
    ClockFont clockFont = ClockFont.inter,
  }) {
    final isDigital = clockFont == ClockFont.digital7;
    return TextStyle(
      fontSize: 200,
      fontWeight: isDigital ? FontWeight.w400 : FontWeight.w900,
      fontVariations: weightVariations(clockFont.isVariable, 800),
      color: color,
      fontFamily: clockFont.fontFamily,
      letterSpacing: isDigital ? 2.0 : 4.0,
      fontFeatures: isDigital ? null : const [FontFeature.tabularFigures()],
    );
  }

  static TextStyle periodTextStyle({
    Color color = Colors.white70,
    ClockFont clockFont = ClockFont.inter,
  }) {
    final isDigital = clockFont == ClockFont.digital7;
    return TextStyle(
      fontSize: 44,
      fontWeight: FontWeight.w600,
      fontVariations: weightVariations(clockFont.isVariable, 600),
      color: color,
      fontFamily: clockFont.fontFamily,
      letterSpacing: 2.0,
      fontFeatures: isDigital ? null : const [FontFeature.tabularFigures()],
    );
  }

  static TextStyle get dateTextStyle => TextStyle(
    color: Colors.white38,
    fontSize: 14,
    fontWeight: FontWeight.w500,
    fontVariations: weightVariations(appFontNotifier.value.isVariable, 500),
    fontFamily: fontFamily,
    letterSpacing: 1.6,
    fontFeatures: const [FontFeature.tabularFigures()],
  );

  static TextStyle get helperTextStyle => TextStyle(
    color: mutedText,
    fontSize: 11,
    fontWeight: FontWeight.w500,
    fontVariations: weightVariations(appFontNotifier.value.isVariable, 500),
    fontFamily: fontFamily,
    letterSpacing: 1.2,
  );

  static TextStyle get sectionHeadingStyle => TextStyle(
    color: primaryText,
    fontSize: 24,
    fontWeight: FontWeight.bold,
    fontVariations: weightVariations(appFontNotifier.value.isVariable, 700),
    fontFamily: fontFamily,
    letterSpacing: 2.0,
  );

  static TextStyle get guideTitleStyle => TextStyle(
    color: primaryText,
    fontWeight: FontWeight.bold,
    fontVariations: weightVariations(appFontNotifier.value.isVariable, 700),
    fontSize: 14,
    fontFamily: fontFamily,
  );

  static TextStyle get guideBodyStyle => TextStyle(
    color: secondaryText,
    fontSize: 14,
    height: 1.4,
    fontVariations: weightVariations(appFontNotifier.value.isVariable, 400),
    fontFamily: fontFamily,
  );
}

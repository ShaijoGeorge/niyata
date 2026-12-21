import 'package:material_ui/material_ui.dart';

import '../../app/app_theme.dart';
import '../../models/app_preferences.dart';
import 'colors.dart';

/// Named typography hierarchy for the NIYATA design system.
///
/// Consumes the existing [AppFont] selection and variable-weight helpers
/// without altering clock display typography in [AppTheme].
@immutable
class NiyataTypography {
  final AppFont appFont;

  const NiyataTypography({this.appFont = AppFont.inter});

  String get fontFamily => appFont.fontFamily;

  List<FontVariation>? _weights(double weight) {
    return AppTheme.weightVariations(appFont.isVariable, weight);
  }

  TextStyle get displayLarge => TextStyle(
    color: NiyataColors.textPrimary,
    fontSize: 32,
    height: 1.15,
    fontWeight: FontWeight.w700,
    fontVariations: _weights(700),
    fontFamily: fontFamily,
    letterSpacing: -0.6,
  );

  TextStyle get screenTitle => TextStyle(
    color: NiyataColors.textPrimary,
    fontSize: 22,
    height: 1.25,
    fontWeight: FontWeight.w700,
    fontVariations: _weights(700),
    fontFamily: fontFamily,
    letterSpacing: -0.3,
  );

  TextStyle get sectionHeading => TextStyle(
    color: NiyataColors.textMuted,
    fontSize: 11,
    height: 1.3,
    fontWeight: FontWeight.w700,
    fontVariations: _weights(700),
    fontFamily: fontFamily,
    letterSpacing: 2.0,
  );

  TextStyle get cardTitle => TextStyle(
    color: NiyataColors.textPrimary,
    fontSize: 15,
    height: 1.35,
    fontWeight: FontWeight.w600,
    fontVariations: _weights(600),
    fontFamily: fontFamily,
    letterSpacing: -0.1,
  );

  TextStyle get body => TextStyle(
    color: NiyataColors.textPrimary,
    fontSize: 14,
    height: 1.45,
    fontWeight: FontWeight.w400,
    fontVariations: _weights(400),
    fontFamily: fontFamily,
  );

  TextStyle get bodySecondary => TextStyle(
    color: NiyataColors.textSecondary,
    fontSize: 13,
    height: 1.45,
    fontWeight: FontWeight.w400,
    fontVariations: _weights(400),
    fontFamily: fontFamily,
  );

  TextStyle get label => TextStyle(
    color: NiyataColors.textPrimary,
    fontSize: 13,
    height: 1.25,
    fontWeight: FontWeight.w600,
    fontVariations: _weights(600),
    fontFamily: fontFamily,
    letterSpacing: 0.2,
  );

  TextStyle get caption => TextStyle(
    color: NiyataColors.textMuted,
    fontSize: 12,
    height: 1.35,
    fontWeight: FontWeight.w400,
    fontVariations: _weights(400),
    fontFamily: fontFamily,
  );

  TextStyle get status => TextStyle(
    color: NiyataColors.textSecondary,
    fontSize: 10.5,
    height: 1.2,
    fontWeight: FontWeight.w700,
    fontVariations: _weights(700),
    fontFamily: fontFamily,
    letterSpacing: 1.2,
  );

  TextTheme toTextTheme() {
    return TextTheme(
      displayLarge: displayLarge,
      headlineMedium: screenTitle,
      titleMedium: cardTitle,
      titleSmall: label,
      bodyLarge: body,
      bodyMedium: bodySecondary,
      bodySmall: caption,
      labelLarge: label,
      labelSmall: status,
    );
  }
}

import 'package:material_ui/material_ui.dart';

import '../../app/app_theme.dart';
import '../../models/app_preferences.dart';
import 'colors.dart';

/// Neo-grotesque UI + monospace numeric typography tokens for NIYATA.
///
/// Applies `FontFeature.tabularFigures()` on all numeric metadata outside the clock.
@immutable
class NiyataTypography extends ThemeExtension<NiyataTypography> {
  final AppFont appFont;
  final NiyataColors colors;

  const NiyataTypography({
    this.appFont = AppFont.inter,
    required this.colors,
  });

  factory NiyataTypography.from({
    AppFont appFont = AppFont.inter,
    NiyataColors? colors,
  }) {
    return NiyataTypography(
      appFont: appFont,
      colors: colors ?? NiyataColors.dark(),
    );
  }

  static NiyataTypography of(BuildContext context) {
    return Theme.of(context).extension<NiyataTypography>() ??
        NiyataTypography.from();
  }

  String get fontFamily => appFont.fontFamily;
  String get monoFontFamily => 'IBMPlexMono';

  List<FontVariation>? _weights(double weight) {
    return AppTheme.weightVariations(appFont.isVariable, weight);
  }

  TextStyle get displayLarge => TextStyle(
    color: colors.inkPrimary,
    fontSize: 32,
    height: 1.12,
    fontWeight: FontWeight.w700,
    fontVariations: _weights(700),
    fontFamily: fontFamily,
    letterSpacing: -0.7,
  );

  TextStyle get screenTitle => TextStyle(
    color: colors.inkPrimary,
    fontSize: 22,
    height: 1.2,
    fontWeight: FontWeight.w600,
    fontVariations: _weights(600),
    fontFamily: fontFamily,
    letterSpacing: -0.5,
  );

  TextStyle get sectionLabel => TextStyle(
    color: colors.inkSecondary,
    fontSize: 11,
    height: 1.25,
    fontWeight: FontWeight.w500,
    fontVariations: _weights(500),
    fontFamily: fontFamily,
    letterSpacing: 1.4,
  );

  TextStyle get cardTitle => TextStyle(
    color: colors.inkPrimary,
    fontSize: 15,
    height: 1.3,
    fontWeight: FontWeight.w600,
    fontVariations: _weights(600),
    fontFamily: fontFamily,
    letterSpacing: -0.2,
  );

  TextStyle get body => TextStyle(
    color: colors.inkPrimary,
    fontSize: 14,
    height: 1.45,
    fontWeight: FontWeight.w400,
    fontVariations: _weights(400),
    fontFamily: fontFamily,
  );

  TextStyle get bodySecondary => TextStyle(
    color: colors.inkSecondary,
    fontSize: 13,
    height: 1.45,
    fontWeight: FontWeight.w400,
    fontVariations: _weights(400),
    fontFamily: fontFamily,
  );

  TextStyle get label => TextStyle(
    color: colors.inkPrimary,
    fontSize: 13,
    height: 1.25,
    fontWeight: FontWeight.w500,
    fontVariations: _weights(500),
    fontFamily: fontFamily,
    letterSpacing: 0.1,
  );

  TextStyle get caption => TextStyle(
    color: colors.inkMuted,
    fontSize: 12,
    height: 1.35,
    fontWeight: FontWeight.w400,
    fontVariations: _weights(400),
    fontFamily: fontFamily,
  );

  TextStyle get monoLarge => TextStyle(
    color: colors.inkPrimary,
    fontSize: 28,
    height: 1.15,
    fontWeight: FontWeight.w700,
    fontFamily: monoFontFamily,
    letterSpacing: -0.4,
    fontFeatures: const [FontFeature.tabularFigures()],
  );

  TextStyle get monoMedium => TextStyle(
    color: colors.inkPrimary,
    fontSize: 16,
    height: 1.25,
    fontWeight: FontWeight.w500,
    fontFamily: monoFontFamily,
    fontFeatures: const [FontFeature.tabularFigures()],
  );

  TextStyle get monoSmall => TextStyle(
    color: colors.inkSecondary,
    fontSize: 12,
    height: 1.25,
    fontWeight: FontWeight.w500,
    fontFamily: monoFontFamily,
    letterSpacing: 0.4,
    fontFeatures: const [FontFeature.tabularFigures()],
  );

  TextStyle get monoBadge => TextStyle(
    color: colors.inkPrimary,
    fontSize: 10.5,
    height: 1.15,
    fontWeight: FontWeight.w700,
    fontFamily: monoFontFamily,
    letterSpacing: 1.2,
    fontFeatures: const [FontFeature.tabularFigures()],
  );

  TextStyle get otpDigit => TextStyle(
    color: colors.inkPrimary,
    fontSize: 22,
    height: 1.1,
    fontWeight: FontWeight.w700,
    fontFamily: monoFontFamily,
    fontFeatures: const [FontFeature.tabularFigures()],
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
      labelSmall: monoBadge,
    );
  }

  @override
  NiyataTypography copyWith({AppFont? appFont, NiyataColors? colors}) {
    return NiyataTypography(
      appFont: appFont ?? this.appFont,
      colors: colors ?? this.colors,
    );
  }

  @override
  NiyataTypography lerp(
    covariant ThemeExtension<NiyataTypography>? other,
    double t,
  ) {
    if (other is! NiyataTypography) return this;
    return NiyataTypography(
      appFont: t < 0.5 ? appFont : other.appFont,
      colors: colors.lerp(other.colors, t),
    );
  }
}

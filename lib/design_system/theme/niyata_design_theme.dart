import 'package:material_ui/material_ui.dart';

import '../../models/app_preferences.dart';
import '../tokens/colors.dart';
import '../tokens/motion.dart';
import '../tokens/radii.dart';
import '../tokens/spacing.dart';
import '../tokens/strokes.dart';
import '../tokens/typography.dart';

/// Monochrome horological theme builder for NIYATA.
///
/// Wires [NiyataColors], [NiyataTypography], [NiyataSpacing], [NiyataRadii],
/// and [NiyataMotion] as [ThemeExtension]s and disables Material ripples and
/// M3 tonal tinting globally.
class NiyataDesignTheme {
  NiyataDesignTheme._();

  static ThemeData buildThemeData({
    AppFont appFont = AppFont.inter,
    Brightness brightness = Brightness.dark,
  }) {
    final colors = brightness == Brightness.dark
        ? NiyataColors.dark()
        : NiyataColors.light();
    final typography = NiyataTypography(appFont: appFont, colors: colors);
    const spacing = NiyataSpacing.standard;
    const radii = NiyataRadii.standard;
    const motion = NiyataMotion.standard;

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: typography.fontFamily,
      scaffoldBackgroundColor: colors.bgCanvas,
      splashFactory: NoSplash.splashFactory,
      splashColor: Colors.transparent,
      highlightColor: Colors.transparent,
      hoverColor: Colors.transparent,
      focusColor: Colors.transparent,
      colorScheme: ColorScheme(
        brightness: brightness,
        primary: colors.accentSolid,
        onPrimary: colors.accentOnSolid,
        secondary: colors.inkSecondary,
        onSecondary: colors.accentOnSolid,
        error: colors.inkPrimary,
        onError: colors.accentOnSolid,
        surface: colors.bgSurface1,
        onSurface: colors.inkPrimary,
        outline: colors.borderSubtle,
        surfaceTint: Colors.transparent,
      ),
      textTheme: typography.toTextTheme(),
      appBarTheme: AppBarTheme(
        backgroundColor: colors.bgCanvas,
        foregroundColor: colors.inkPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: typography.screenTitle,
        iconTheme: IconThemeData(color: colors.inkPrimary, size: 22),
      ),
      cardTheme: CardThemeData(
        color: colors.bgSurface1,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: radii.card,
          side: NiyataStrokes.subtleSide(colors),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: colors.borderSubtle,
        thickness: NiyataStrokes.hairline,
        space: 1,
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: colors.inkSecondary,
          highlightColor: Colors.transparent,
          hoverColor: Colors.transparent,
          minimumSize: Size(spacing.minTouchTarget, spacing.minTouchTarget),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: colors.inkPrimary,
          overlayColor: Colors.transparent,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: colors.accentSolid,
          foregroundColor: colors.accentOnSolid,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          shadowColor: Colors.transparent,
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colors.bgSurface2,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: radii.dialog,
          side: NiyataStrokes.strongSide(colors),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colors.bgSurface2,
        surfaceTintColor: Colors.transparent,
        modalBarrierColor: colors.scrim,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: radii.sheet),
      ),
      extensions: <ThemeExtension<dynamic>>[
        colors,
        typography,
        spacing,
        radii,
        motion,
      ],
    );
  }
}

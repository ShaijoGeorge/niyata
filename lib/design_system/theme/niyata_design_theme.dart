import 'package:material_ui/material_ui.dart';

import '../../models/app_preferences.dart';
import '../tokens/colors.dart';
import '../tokens/radii.dart';
import '../tokens/typography.dart';

/// Isolated NIYATA design-system theme builder for redesigned routes and
/// the standalone showcase.
///
/// Does not modify or replace [AppTheme] or protected clock/Pomodoro screens.
class NiyataDesignTheme {
  NiyataDesignTheme._();

  static ThemeData buildThemeData({AppFont appFont = AppFont.inter}) {
    final typography = NiyataTypography(appFont: appFont);

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      fontFamily: typography.fontFamily,
      scaffoldBackgroundColor: NiyataColors.background,
      colorScheme: const ColorScheme.dark(
        surface: NiyataColors.elevatedBackground,
        primary: NiyataColors.textPrimary,
        onPrimary: NiyataColors.textOnLight,
        secondary: NiyataColors.textSecondary,
        onSecondary: NiyataColors.textOnLight,
        error: NiyataColors.error,
        onError: NiyataColors.textOnLight,
        outline: NiyataColors.borderSubtle,
      ),
      textTheme: typography.toTextTheme(),
      appBarTheme: AppBarTheme(
        backgroundColor: NiyataColors.background,
        foregroundColor: NiyataColors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: typography.screenTitle,
      ),
      dividerTheme: const DividerThemeData(
        color: NiyataColors.borderSubtle,
        thickness: 1,
        space: 1,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return NiyataColors.textDisabled;
          }
          return states.contains(WidgetState.selected)
              ? NiyataColors.textOnLight
              : NiyataColors.textSecondary;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return NiyataColors.disabledSurface;
          }
          return states.contains(WidgetState.selected)
              ? NiyataColors.textPrimary
              : NiyataColors.glassFillSubtle;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) {
          return states.contains(WidgetState.selected)
              ? Colors.transparent
              : NiyataColors.borderElevated;
        }),
      ),
      sliderTheme: SliderThemeData(
        trackHeight: 3.0,
        activeTrackColor: NiyataColors.textPrimary,
        inactiveTrackColor: NiyataColors.borderElevated,
        thumbColor: NiyataColors.textPrimary,
        overlayColor: NiyataColors.glassFillElevated,
        disabledActiveTrackColor: NiyataColors.textDisabled,
        disabledInactiveTrackColor: NiyataColors.disabledSurface,
        disabledThumbColor: NiyataColors.textDisabled,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: NiyataColors.glassFillSubtle,
        labelStyle: typography.bodySecondary,
        hintStyle: typography.caption.copyWith(color: NiyataColors.textMuted),
        errorStyle: typography.caption.copyWith(color: NiyataColors.error),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: NiyataRadii.small,
          borderSide: const BorderSide(color: NiyataColors.borderSubtle),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: NiyataRadii.small,
          borderSide: const BorderSide(
            color: NiyataColors.borderFocus,
            width: 1.5,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: NiyataRadii.small,
          borderSide: const BorderSide(color: NiyataColors.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: NiyataRadii.small,
          borderSide: const BorderSide(color: NiyataColors.error, width: 1.5),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: NiyataRadii.small,
          borderSide: const BorderSide(color: NiyataColors.disabledSurface),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: NiyataColors.elevatedSurface,
        shape: RoundedRectangleBorder(
          borderRadius: NiyataRadii.dialog,
          side: const BorderSide(color: NiyataColors.borderElevated),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: NiyataColors.elevatedSurface,
        shape: RoundedRectangleBorder(borderRadius: NiyataRadii.sheet),
      ),
    );
  }
}

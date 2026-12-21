import 'package:material_ui/material_ui.dart';

/// Centralized monochrome and restrained feedback color tokens for NIYATA.
class NiyataColors {
  NiyataColors._();

  // Ambient backgrounds
  static const Color pureBlack = Color(0xFF000000);
  static const Color background = Color(0xFF08090B);
  static const Color elevatedBackground = Color(0xFF0E1013);

  // Solid & translucent surfaces
  static const Color surface = Color(0xFF121418);
  static const Color elevatedSurface = Color(0xFF181B20);
  static const Color disabledSurface = Color(0x0AFFFFFF); // 4% white

  static const Color glassFillSubtle = Color(0x0FFFFFFF); // 6% white
  static const Color glassFillElevated = Color(0x1AFFFFFF); // 10% white
  static const Color glassFillPressed = Color(0x24FFFFFF); // 14% white
  static const Color glassHighlight = Color(0x1FFFFFFF); // 12% white

  // Typography hierarchy
  static const Color textPrimary = Color(0xFFF4F4F5);
  static const Color textSecondary = Color(0xFFA1A1AA);
  static const Color textMuted = Color(0xFF71717A);
  static const Color textDisabled = Color(0xFF52525B);
  static const Color textOnLight = Color(0xFF08090B);

  // Borders
  static const Color borderSubtle = Color(0x1AFFFFFF); // 10% white
  static const Color borderElevated = Color(0x29FFFFFF); // 16% white
  static const Color borderHighlight = Color(0x33FFFFFF); // 20% white
  static const Color borderFocus = Color(0x73FFFFFF); // 45% white

  // Restrained status & semantic colors
  static const Color success = Color(0xFF4ADE80);
  static const Color successSurface = Color(0x1A4ADE80);
  static const Color warning = Color(0xFFFBBF24);
  static const Color warningSurface = Color(0x1AFBBF24);
  static const Color error = Color(0xFFF87171);
  static const Color errorSurface = Color(0x1AF87171);
  static const Color info = Color(0xFF94A3B8);
  static const Color infoSurface = Color(0x1A94A3B8);

  // Modal scrim
  static const Color scrim = Color(0xAD000000); // 68% black
}

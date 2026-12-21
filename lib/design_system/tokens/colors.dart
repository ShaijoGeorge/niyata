import 'package:material_ui/material_ui.dart';

/// Strictly achromatic surface, border, and ink tokens for NIYATA.
///
/// Uses calibrated luminance steps and crisp 1px hairlines instead of
/// drop shadows or blurs. Never uses raw `#FFFFFF` for large body text
/// in dark mode to prevent OLED halation.
@immutable
class NiyataColors extends ThemeExtension<NiyataColors> {
  final Brightness brightness;
  final Color bgCanvas;
  final Color bgSurface1;
  final Color bgSurface2;
  final Color bgSurface3;
  final Color borderSubtle;
  final Color borderStrong;
  final Color inkPrimary;
  final Color inkSecondary;
  final Color inkMuted;
  final Color accentSolid;
  final Color accentOnSolid;
  final Color scrim;

  const NiyataColors({
    required this.brightness,
    required this.bgCanvas,
    required this.bgSurface1,
    required this.bgSurface2,
    required this.bgSurface3,
    required this.borderSubtle,
    required this.borderStrong,
    required this.inkPrimary,
    required this.inkSecondary,
    required this.inkMuted,
    required this.accentSolid,
    required this.accentOnSolid,
    required this.scrim,
  });

  /// Primary AMOLED dark instrument palette.
  factory NiyataColors.dark() => const NiyataColors(
    brightness: Brightness.dark,
    bgCanvas: Color(0xFF000000),
    bgSurface1: Color(0xFF0D0D0D),
    bgSurface2: Color(0xFF161616),
    bgSurface3: Color(0xFF222222),
    borderSubtle: Color(0x14FFFFFF), // #FFFFFF @ 8%
    borderStrong: Color(0x2EFFFFFF), // #FFFFFF @ 18%
    inkPrimary: Color(0xFFF2F2F2),
    inkSecondary: Color(0xFF9A9A9A),
    inkMuted: Color(0xFF5A5A5A),
    accentSolid: Color(0xFFFFFFFF),
    accentOnSolid: Color(0xFF000000),
    scrim: Color(0xB8000000), // #000000 @ 72%
  );

  /// Optional E-Ink light mode palette with full token parity.
  factory NiyataColors.light() => const NiyataColors(
    brightness: Brightness.light,
    bgCanvas: Color(0xFFF7F7F5),
    bgSurface1: Color(0xFFFFFFFF),
    bgSurface2: Color(0xFFEFEFED),
    bgSurface3: Color(0xFFE4E4E0),
    borderSubtle: Color(0x14000000), // #000000 @ 8%
    borderStrong: Color(0x33000000), // #000000 @ 20%
    inkPrimary: Color(0xFF0D0D0D),
    inkSecondary: Color(0xFF5C5C5C),
    inkMuted: Color(0xFF9A9A9A),
    accentSolid: Color(0xFF000000),
    accentOnSolid: Color(0xFFFFFFFF),
    scrim: Color(0xB8000000),
  );

  static NiyataColors of(BuildContext context) {
    return Theme.of(context).extension<NiyataColors>() ?? NiyataColors.dark();
  }

  /// Surface for flat text fields.
  Color get inputFill =>
      brightness == Brightness.dark ? const Color(0xFF0E0E0E) : bgSurface2;

  @override
  NiyataColors copyWith({
    Brightness? brightness,
    Color? bgCanvas,
    Color? bgSurface1,
    Color? bgSurface2,
    Color? bgSurface3,
    Color? borderSubtle,
    Color? borderStrong,
    Color? inkPrimary,
    Color? inkSecondary,
    Color? inkMuted,
    Color? accentSolid,
    Color? accentOnSolid,
    Color? scrim,
  }) {
    return NiyataColors(
      brightness: brightness ?? this.brightness,
      bgCanvas: bgCanvas ?? this.bgCanvas,
      bgSurface1: bgSurface1 ?? this.bgSurface1,
      bgSurface2: bgSurface2 ?? this.bgSurface2,
      bgSurface3: bgSurface3 ?? this.bgSurface3,
      borderSubtle: borderSubtle ?? this.borderSubtle,
      borderStrong: borderStrong ?? this.borderStrong,
      inkPrimary: inkPrimary ?? this.inkPrimary,
      inkSecondary: inkSecondary ?? this.inkSecondary,
      inkMuted: inkMuted ?? this.inkMuted,
      accentSolid: accentSolid ?? this.accentSolid,
      accentOnSolid: accentOnSolid ?? this.accentOnSolid,
      scrim: scrim ?? this.scrim,
    );
  }

  @override
  NiyataColors lerp(covariant ThemeExtension<NiyataColors>? other, double t) {
    if (other is! NiyataColors) return this;
    return NiyataColors(
      brightness: t < 0.5 ? brightness : other.brightness,
      bgCanvas: Color.lerp(bgCanvas, other.bgCanvas, t) ?? bgCanvas,
      bgSurface1: Color.lerp(bgSurface1, other.bgSurface1, t) ?? bgSurface1,
      bgSurface2: Color.lerp(bgSurface2, other.bgSurface2, t) ?? bgSurface2,
      bgSurface3: Color.lerp(bgSurface3, other.bgSurface3, t) ?? bgSurface3,
      borderSubtle:
          Color.lerp(borderSubtle, other.borderSubtle, t) ?? borderSubtle,
      borderStrong:
          Color.lerp(borderStrong, other.borderStrong, t) ?? borderStrong,
      inkPrimary: Color.lerp(inkPrimary, other.inkPrimary, t) ?? inkPrimary,
      inkSecondary:
          Color.lerp(inkSecondary, other.inkSecondary, t) ?? inkSecondary,
      inkMuted: Color.lerp(inkMuted, other.inkMuted, t) ?? inkMuted,
      accentSolid: Color.lerp(accentSolid, other.accentSolid, t) ?? accentSolid,
      accentOnSolid:
          Color.lerp(accentOnSolid, other.accentOnSolid, t) ?? accentOnSolid,
      scrim: Color.lerp(scrim, other.scrim, t) ?? scrim,
    );
  }
}

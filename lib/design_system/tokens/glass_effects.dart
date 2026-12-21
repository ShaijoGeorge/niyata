import 'package:material_ui/material_ui.dart';

import 'colors.dart';
import 'elevations.dart';
import 'radii.dart';

/// Strongly-typed specification for glass and translucent monochrome surfaces.
@immutable
class NiyataGlassSpec {
  final Color fillColor;
  final Color borderColor;
  final double borderWidth;
  final double blurSigma;
  final BorderRadius borderRadius;
  final Gradient? highlightGradient;
  final List<BoxShadow> shadows;

  const NiyataGlassSpec({
    required this.fillColor,
    required this.borderColor,
    this.borderWidth = 1.0,
    this.blurSigma = 0.0,
    this.borderRadius = NiyataRadii.card,
    this.highlightGradient,
    this.shadows = NiyataElevations.none,
  });

  bool get hasBlur => blurSigma > 0.0;

  NiyataGlassSpec copyWith({
    Color? fillColor,
    Color? borderColor,
    double? borderWidth,
    double? blurSigma,
    BorderRadius? borderRadius,
    Gradient? highlightGradient,
    List<BoxShadow>? shadows,
  }) {
    return NiyataGlassSpec(
      fillColor: fillColor ?? this.fillColor,
      borderColor: borderColor ?? this.borderColor,
      borderWidth: borderWidth ?? this.borderWidth,
      blurSigma: blurSigma ?? this.blurSigma,
      borderRadius: borderRadius ?? this.borderRadius,
      highlightGradient: highlightGradient ?? this.highlightGradient,
      shadows: shadows ?? this.shadows,
    );
  }
}

/// Shared glass surface presets for NIYATA.
class NiyataGlassSpecs {
  NiyataGlassSpecs._();

  static const double blurSubtle = 12.0;
  static const double blurStandard = 18.0;
  static const double blurFloating = 22.0;

  static const LinearGradient subtleTopHighlight = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0x14FFFFFF), Color(0x00FFFFFF)],
  );

  /// Lightweight translucent surface without expensive backdrop blur.
  static const NiyataGlassSpec solidSurface = NiyataGlassSpec(
    fillColor: NiyataColors.elevatedBackground,
    borderColor: NiyataColors.borderSubtle,
    blurSigma: 0.0,
    borderRadius: NiyataRadii.card,
  );

  /// Standard translucent card surface (no blur by default for list scrolling).
  static const NiyataGlassSpec subtle = NiyataGlassSpec(
    fillColor: NiyataColors.glassFillSubtle,
    borderColor: NiyataColors.borderSubtle,
    blurSigma: 0.0,
    borderRadius: NiyataRadii.card,
    highlightGradient: subtleTopHighlight,
  );

  /// Elevated frosted glass surface for featured cards and panels.
  static const NiyataGlassSpec elevated = NiyataGlassSpec(
    fillColor: NiyataColors.glassFillElevated,
    borderColor: NiyataColors.borderElevated,
    blurSigma: blurStandard,
    borderRadius: NiyataRadii.panel,
    highlightGradient: subtleTopHighlight,
    shadows: NiyataElevations.card,
  );

  /// Floating pill-shaped navigation bar specification.
  static const NiyataGlassSpec floatingNav = NiyataGlassSpec(
    fillColor: Color(0xCC111317),
    borderColor: NiyataColors.borderHighlight,
    blurSigma: blurFloating,
    borderRadius: NiyataRadii.pillRadius,
    highlightGradient: subtleTopHighlight,
    shadows: NiyataElevations.floating,
  );

  /// Dialog and bottom-sheet modal surface specification.
  static const NiyataGlassSpec modal = NiyataGlassSpec(
    fillColor: Color(0xE0121418),
    borderColor: NiyataColors.borderElevated,
    blurSigma: blurFloating,
    borderRadius: NiyataRadii.dialog,
    highlightGradient: subtleTopHighlight,
    shadows: NiyataElevations.modal,
  );
}

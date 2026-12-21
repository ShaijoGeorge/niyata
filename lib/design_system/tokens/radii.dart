import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Concentric corner radius scale for NIYATA.
@immutable
class NiyataRadii extends ThemeExtension<NiyataRadii> {
  final double xs;
  final double sm;
  final double md;
  final double lg;
  final double xl;
  final double xxl;
  final double pill;

  const NiyataRadii({
    this.xs = 4.0,
    this.sm = 8.0,
    this.md = 12.0,
    this.lg = 16.0,
    this.xl = 20.0,
    this.xxl = 24.0,
    this.pill = 999.0,
  });

  static const NiyataRadii standard = NiyataRadii();

  static NiyataRadii of(BuildContext context) {
    return Theme.of(context).extension<NiyataRadii>() ?? standard;
  }

  /// Concentric inner radius helper: `innerRadius = max(0, outerRadius - padding)`.
  static double concentric(double outerRadius, double padding) {
    return math.max(0.0, outerRadius - padding);
  }

  BorderRadius get small => BorderRadius.all(Radius.circular(sm));
  BorderRadius get medium => BorderRadius.all(Radius.circular(md));
  BorderRadius get card => BorderRadius.all(Radius.circular(lg));
  BorderRadius get dialog => BorderRadius.all(Radius.circular(xl));
  BorderRadius get sheet => BorderRadius.vertical(top: Radius.circular(xl));
  BorderRadius get pillRadius => BorderRadius.all(Radius.circular(pill));

  @override
  NiyataRadii copyWith({
    double? xs,
    double? sm,
    double? md,
    double? lg,
    double? xl,
    double? xxl,
    double? pill,
  }) {
    return NiyataRadii(
      xs: xs ?? this.xs,
      sm: sm ?? this.sm,
      md: md ?? this.md,
      lg: lg ?? this.lg,
      xl: xl ?? this.xl,
      xxl: xxl ?? this.xxl,
      pill: pill ?? this.pill,
    );
  }

  @override
  NiyataRadii lerp(covariant ThemeExtension<NiyataRadii>? other, double t) {
    if (other is! NiyataRadii) return this;
    return this;
  }
}

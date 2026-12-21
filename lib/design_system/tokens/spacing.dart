import 'package:material_ui/material_ui.dart';

/// Strict 4pt/8pt spacing grid for NIYATA.
@immutable
class NiyataSpacing extends ThemeExtension<NiyataSpacing> {
  final double xxs;
  final double xs;
  final double sm;
  final double md;
  final double lg;
  final double xl;
  final double xxl;
  final double xxxl;
  final double huge;
  final double minTouchTarget;
  final double pageHorizontal;
  final double sectionGap;
  final double itemGap;

  const NiyataSpacing({
    this.xxs = 4.0,
    this.xs = 8.0,
    this.sm = 12.0,
    this.md = 16.0,
    this.lg = 20.0,
    this.xl = 24.0,
    this.xxl = 32.0,
    this.xxxl = 40.0,
    this.huge = 48.0,
    this.minTouchTarget = 48.0,
    this.pageHorizontal = 20.0,
    this.sectionGap = 24.0,
    this.itemGap = 12.0,
  });

  static const NiyataSpacing standard = NiyataSpacing();

  static NiyataSpacing of(BuildContext context) {
    return Theme.of(context).extension<NiyataSpacing>() ?? standard;
  }

  @override
  NiyataSpacing copyWith({
    double? xxs,
    double? xs,
    double? sm,
    double? md,
    double? lg,
    double? xl,
    double? xxl,
    double? xxxl,
    double? huge,
    double? minTouchTarget,
    double? pageHorizontal,
    double? sectionGap,
    double? itemGap,
  }) {
    return NiyataSpacing(
      xxs: xxs ?? this.xxs,
      xs: xs ?? this.xs,
      sm: sm ?? this.sm,
      md: md ?? this.md,
      lg: lg ?? this.lg,
      xl: xl ?? this.xl,
      xxl: xxl ?? this.xxl,
      xxxl: xxxl ?? this.xxxl,
      huge: huge ?? this.huge,
      minTouchTarget: minTouchTarget ?? this.minTouchTarget,
      pageHorizontal: pageHorizontal ?? this.pageHorizontal,
      sectionGap: sectionGap ?? this.sectionGap,
      itemGap: itemGap ?? this.itemGap,
    );
  }

  @override
  NiyataSpacing lerp(covariant ThemeExtension<NiyataSpacing>? other, double t) {
    if (other is! NiyataSpacing) return this;
    return this;
  }
}

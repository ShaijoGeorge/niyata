import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../tokens/glass_effects.dart';

/// Foundational translucent and frosted-glass surface primitive for NIYATA.
///
/// Backdrop blur is only applied when [enableBlur] is true and the effective
/// blur sigma is greater than `0`, avoiding unnecessary GPU overhead on list rows.
class GlassSurface extends StatelessWidget {
  final Widget child;
  final NiyataGlassSpec spec;
  final Color? tint;
  final double? opacity;
  final bool? enableBlur;
  final double? blurSigma;
  final Color? borderColor;
  final double? borderWidth;
  final BorderRadius? borderRadius;
  final Gradient? gradient;
  final List<BoxShadow>? shadows;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double? width;
  final double? height;

  const GlassSurface({
    super.key,
    required this.child,
    this.spec = NiyataGlassSpecs.subtle,
    this.tint,
    this.opacity,
    this.enableBlur,
    this.blurSigma,
    this.borderColor,
    this.borderWidth,
    this.borderRadius,
    this.gradient,
    this.shadows,
    this.padding,
    this.margin,
    this.width,
    this.height,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveRadius = borderRadius ?? spec.borderRadius;
    final effectiveBorderColor = borderColor ?? spec.borderColor;
    final effectiveBorderWidth = borderWidth ?? spec.borderWidth;
    final baseFill = tint ?? spec.fillColor;
    final effectiveFill = opacity != null
        ? baseFill.withValues(alpha: opacity!.clamp(0.0, 1.0))
        : baseFill;
    final effectiveGradient = gradient ?? spec.highlightGradient;
    final effectiveShadows = shadows ?? spec.shadows;

    final shouldBlur = enableBlur ?? spec.hasBlur;
    final effectiveSigma = shouldBlur ? (blurSigma ?? spec.blurSigma) : 0.0;

    Widget content = DecoratedBox(
      decoration: BoxDecoration(
        color: effectiveFill,
        gradient: effectiveGradient,
        borderRadius: effectiveRadius,
        border: Border.all(
          color: effectiveBorderColor,
          width: effectiveBorderWidth,
        ),
      ),
      child: padding != null ? Padding(padding: padding!, child: child) : child,
    );

    if (effectiveSigma > 0.0) {
      content = BackdropFilter(
        filter: ImageFilter.blur(
          sigmaX: effectiveSigma,
          sigmaY: effectiveSigma,
        ),
        child: content,
      );
    }

    content = ClipRRect(borderRadius: effectiveRadius, child: content);

    if (effectiveShadows.isNotEmpty) {
      content = DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: effectiveRadius,
          boxShadow: effectiveShadows,
        ),
        child: content,
      );
    }

    if (width != null || height != null) {
      content = SizedBox(width: width, height: height, child: content);
    }

    if (margin != null) {
      content = Padding(padding: margin!, child: content);
    }

    return content;
  }
}

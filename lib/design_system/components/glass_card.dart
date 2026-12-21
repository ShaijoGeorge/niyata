import 'package:material_ui/material_ui.dart';

import '../tokens/colors.dart';
import '../tokens/glass_effects.dart';
import '../tokens/spacing.dart';
import 'glass_surface.dart';

enum GlassCardVariant { standard, elevated }

/// Reusable card container built on [GlassSurface].
///
/// Uses translucent non-blurred surfaces for [GlassCardVariant.standard]
/// and elevated frosted surfaces for [GlassCardVariant.elevated].
class GlassCard extends StatelessWidget {
  final Widget child;
  final GlassCardVariant variant;
  final VoidCallback? onTap;
  final bool? enableBlur;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final BorderRadius? borderRadius;
  final String? semanticLabel;

  const GlassCard({
    super.key,
    required this.child,
    this.variant = GlassCardVariant.standard,
    this.onTap,
    this.enableBlur,
    this.padding = const EdgeInsets.all(NiyataSpacing.md),
    this.margin,
    this.borderRadius,
    this.semanticLabel,
  });

  @override
  Widget build(BuildContext context) {
    final spec = variant == GlassCardVariant.elevated
        ? NiyataGlassSpecs.elevated
        : NiyataGlassSpecs.subtle;
    final radius = borderRadius ?? spec.borderRadius;

    Widget inner = padding != EdgeInsets.zero
        ? Padding(padding: padding, child: child)
        : child;

    if (onTap != null) {
      inner = Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          splashColor: NiyataColors.glassFillElevated,
          highlightColor: NiyataColors.glassFillSubtle,
          child: inner,
        ),
      );
    }

    final card = GlassSurface(
      spec: spec,
      enableBlur: enableBlur,
      borderRadius: radius,
      margin: margin,
      child: inner,
    );

    if (semanticLabel != null) {
      return Semantics(
        button: onTap != null,
        label: semanticLabel,
        child: card,
      );
    }

    return card;
  }
}

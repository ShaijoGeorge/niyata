import 'package:material_ui/material_ui.dart';

import '../tokens/colors.dart';
import '../tokens/radii.dart';
import '../tokens/spacing.dart';
import '../tokens/strokes.dart';
import 'niyata_pressable.dart';

enum NiyataCardTone { surface1, surface2, inverted }

/// Matte monochrome container with 1px hairline stroke and zero blurs/shadows.
class NiyataCard extends StatelessWidget {
  final Widget child;
  final NiyataCardTone tone;
  final EdgeInsetsGeometry? padding;
  final BorderRadius? borderRadius;
  final bool strongBorder;
  final VoidCallback? onTap;
  final NiyataHaptic haptic;

  const NiyataCard({
    super.key,
    required this.child,
    this.tone = NiyataCardTone.surface1,
    this.padding,
    this.borderRadius,
    this.strongBorder = false,
    this.onTap,
    this.haptic = NiyataHaptic.light,
  });

  @override
  Widget build(BuildContext context) {
    final colors = NiyataColors.of(context);
    final radii = NiyataRadii.of(context);
    final spacing = NiyataSpacing.of(context);
    final resolvedRadius = borderRadius ?? radii.card;

    final Color backgroundColor;
    final Border? border;
    switch (tone) {
      case NiyataCardTone.surface1:
        backgroundColor = colors.bgSurface1;
        border = strongBorder
            ? NiyataStrokes.strong(colors)
            : NiyataStrokes.subtle(colors);
        break;
      case NiyataCardTone.surface2:
        backgroundColor = colors.bgSurface2;
        border = strongBorder
            ? NiyataStrokes.strong(colors)
            : NiyataStrokes.subtle(colors);
        break;
      case NiyataCardTone.inverted:
        backgroundColor = colors.brightness == Brightness.dark
            ? const Color(0xFFF0F0EE)
            : colors.accentSolid;
        border = null;
        break;
    }

    final card = Container(
      padding: padding ?? EdgeInsets.all(spacing.md),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: resolvedRadius,
        border: border,
      ),
      child: child,
    );

    if (onTap == null) return card;

    return NiyataPressable(
      onTap: onTap,
      haptic: haptic,
      child: card,
    );
  }
}

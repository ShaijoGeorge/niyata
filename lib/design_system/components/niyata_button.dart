import 'package:material_ui/material_ui.dart';

import '../tokens/colors.dart';
import '../tokens/radii.dart';
import '../tokens/spacing.dart';
import '../tokens/strokes.dart';
import '../tokens/typography.dart';
import 'niyata_pressable.dart';

enum NiyataButtonVariant { primary, secondary, ghost, destructive }

/// Precision monochrome button with fixed dimensions across idle and loading states.
class NiyataButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final NiyataButtonVariant variant;
  final IconData? icon;
  final Widget? leading;
  final bool isLoading;
  final bool expand;
  final BorderRadius? borderRadius;

  const NiyataButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = NiyataButtonVariant.primary,
    this.icon,
    this.leading,
    this.isLoading = false,
    this.expand = false,
    this.borderRadius,
  });

  @override
  Widget build(BuildContext context) {
    final colors = NiyataColors.of(context);
    final typography = NiyataTypography.of(context);
    final spacing = NiyataSpacing.of(context);
    final radii = NiyataRadii.of(context);

    final enabled = onPressed != null && !isLoading;
    final resolvedRadius = borderRadius ?? radii.medium;

    Color background;
    Color foreground;
    BorderSide borderSide;

    switch (variant) {
      case NiyataButtonVariant.primary:
        background = enabled ? colors.accentSolid : colors.bgSurface3;
        foreground = enabled ? colors.accentOnSolid : colors.inkMuted;
        borderSide = const BorderSide(
          color: Colors.transparent,
          width: NiyataStrokes.hairline,
        );
        break;
      case NiyataButtonVariant.secondary:
        background = colors.bgSurface2;
        foreground = enabled ? colors.inkPrimary : colors.inkMuted;
        borderSide = enabled
            ? NiyataStrokes.strongSide(colors)
            : NiyataStrokes.subtleSide(colors);
        break;
      case NiyataButtonVariant.ghost:
        background = Colors.transparent;
        foreground = enabled ? colors.inkSecondary : colors.inkMuted;
        borderSide = const BorderSide(
          color: Colors.transparent,
          width: NiyataStrokes.hairline,
        );
        break;
      case NiyataButtonVariant.destructive:
        background = Colors.transparent;
        foreground = enabled ? colors.inkPrimary : colors.inkMuted;
        borderSide = enabled
            ? NiyataStrokes.strongSide(colors)
            : NiyataStrokes.subtleSide(colors);
        break;
    }

    final haptic = switch (variant) {
      NiyataButtonVariant.primary ||
      NiyataButtonVariant.destructive => NiyataHaptic.medium,
      NiyataButtonVariant.secondary ||
      NiyataButtonVariant.ghost => NiyataHaptic.light,
    };

    final labelRow = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (leading != null) ...[
          IconTheme.merge(
            data: IconThemeData(color: foreground, size: 18),
            child: leading!,
          ),
          SizedBox(width: spacing.xs),
        ] else if (icon != null) ...[
          Icon(icon, size: 18, color: foreground),
          SizedBox(width: spacing.xs),
        ],
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: typography.label.copyWith(
              color: foreground,
              fontWeight: variant == NiyataButtonVariant.primary
                  ? FontWeight.w600
                  : FontWeight.w500,
            ),
          ),
        ),
      ],
    );

    final child = Container(
      height: spacing.minTouchTarget,
      padding: EdgeInsets.symmetric(horizontal: spacing.lg),
      decoration: BoxDecoration(
        color: background,
        borderRadius: resolvedRadius,
        border: Border.fromBorderSide(borderSide),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Opacity(opacity: isLoading ? 0.0 : 1.0, child: labelRow),
          if (isLoading)
            IgnorePointer(
              child: SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 1.8,
                  color: foreground,
                ),
              ),
            ),
        ],
      ),
    );

    return NiyataPressable(
      onTap: enabled ? onPressed : null,
      enabled: enabled,
      haptic: haptic,
      semanticLabel: label,
      child: expand ? SizedBox(width: double.infinity, child: child) : child,
    );
  }
}

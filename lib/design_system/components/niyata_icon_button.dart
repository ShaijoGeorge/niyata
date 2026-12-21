import 'package:material_ui/material_ui.dart';

import '../tokens/colors.dart';
import '../tokens/radii.dart';
import '../tokens/spacing.dart';
import '../tokens/strokes.dart';
import 'niyata_pressable.dart';

enum NiyataIconButtonVariant { outlined, ghost, filled }

/// Precision monochrome icon button with 48dp minimum touch target.
class NiyataIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onPressed;
  final NiyataIconButtonVariant variant;
  final double iconSize;
  final Color? iconColor;
  final String? tooltip;
  final NiyataHaptic haptic;

  const NiyataIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.variant = NiyataIconButtonVariant.outlined,
    this.iconSize = 20.0,
    this.iconColor,
    this.tooltip,
    this.haptic = NiyataHaptic.light,
  });

  @override
  Widget build(BuildContext context) {
    final colors = NiyataColors.of(context);
    final spacing = NiyataSpacing.of(context);
    final radii = NiyataRadii.of(context);
    final enabled = onPressed != null;

    Color background;
    Color foreground;
    Border? border;

    switch (variant) {
      case NiyataIconButtonVariant.outlined:
        background = colors.bgSurface1;
        foreground =
            iconColor ?? (enabled ? colors.inkPrimary : colors.inkMuted);
        border = NiyataStrokes.subtle(colors);
        break;
      case NiyataIconButtonVariant.ghost:
        background = Colors.transparent;
        foreground =
            iconColor ?? (enabled ? colors.inkSecondary : colors.inkMuted);
        border = null;
        break;
      case NiyataIconButtonVariant.filled:
        background = enabled ? colors.accentSolid : colors.bgSurface3;
        foreground =
            iconColor ?? (enabled ? colors.accentOnSolid : colors.inkMuted);
        border = null;
        break;
    }

    final button = NiyataPressable(
      onTap: enabled ? onPressed : null,
      enabled: enabled,
      haptic: haptic,
      semanticLabel: tooltip,
      child: SizedBox(
        width: spacing.minTouchTarget,
        height: spacing.minTouchTarget,
        child: Center(
          child: Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: background,
              borderRadius: radii.medium,
              border: border,
            ),
            child: Icon(icon, size: iconSize, color: foreground),
          ),
        ),
      ),
    );

    if (tooltip != null && tooltip!.isNotEmpty) {
      return Tooltip(message: tooltip!, child: button);
    }
    return button;
  }
}

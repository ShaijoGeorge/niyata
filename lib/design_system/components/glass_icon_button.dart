import 'package:material_ui/material_ui.dart';

import '../tokens/colors.dart';
import '../tokens/motion.dart';
import '../tokens/radii.dart';
import '../tokens/spacing.dart';

/// Monochrome circular icon button with a guaranteed 48x48 touch target.
class GlassIconButton extends StatefulWidget {
  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final String? semanticLabel;
  final bool elevated;
  final double iconSize;

  const GlassIconButton({
    super.key,
    required this.icon,
    this.onPressed,
    this.tooltip,
    this.semanticLabel,
    this.elevated = false,
    this.iconSize = 20,
  });

  @override
  State<GlassIconButton> createState() => _GlassIconButtonState();
}

class _GlassIconButtonState extends State<GlassIconButton> {
  bool _isPressed = false;

  bool get _isEnabled => widget.onPressed != null;

  @override
  Widget build(BuildContext context) {
    final duration = NiyataMotion.durationFor(context, NiyataMotion.fast);
    final fillColor = !_isEnabled
        ? NiyataColors.disabledSurface
        : (_isPressed
              ? NiyataColors.glassFillPressed
              : (widget.elevated
                    ? NiyataColors.glassFillElevated
                    : NiyataColors.glassFillSubtle));
    final borderColor = _isEnabled
        ? (widget.elevated
              ? NiyataColors.borderElevated
              : NiyataColors.borderSubtle)
        : NiyataColors.disabledSurface;
    final iconColor = _isEnabled
        ? NiyataColors.textPrimary
        : NiyataColors.textDisabled;

    Widget button = Semantics(
      button: true,
      enabled: _isEnabled,
      label: widget.semanticLabel ?? widget.tooltip,
      child: AnimatedScale(
        scale: _isPressed && _isEnabled ? 0.94 : 1.0,
        duration: duration,
        curve: NiyataMotion.standardCurve,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: widget.onPressed,
            onTapDown: _isEnabled
                ? (_) => setState(() => _isPressed = true)
                : null,
            onTapUp: (_) => setState(() => _isPressed = false),
            onTapCancel: () => setState(() => _isPressed = false),
            borderRadius: NiyataRadii.pillRadius,
            child: Container(
              constraints: const BoxConstraints(
                minWidth: NiyataSpacing.minTouchTarget,
                minHeight: NiyataSpacing.minTouchTarget,
              ),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: fillColor,
                shape: BoxShape.circle,
                border: Border.all(color: borderColor),
              ),
              child: Icon(widget.icon, size: widget.iconSize, color: iconColor),
            ),
          ),
        ),
      ),
    );

    if (widget.tooltip != null) {
      button = Tooltip(message: widget.tooltip!, child: button);
    }

    return button;
  }
}

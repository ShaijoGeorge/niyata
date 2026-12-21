import 'package:material_ui/material_ui.dart';

import '../tokens/colors.dart';
import '../tokens/motion.dart';
import '../tokens/radii.dart';
import '../tokens/spacing.dart';

enum GlassButtonVariant { primary, secondary, minimal }

/// Monochrome pill button supporting primary, secondary, and minimal variants,
/// plus pressed, disabled, and loading states.
class GlassButton extends StatefulWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final GlassButtonVariant variant;
  final bool isLoading;
  final bool expanded;
  final String? semanticLabel;

  const GlassButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.variant = GlassButtonVariant.primary,
    this.isLoading = false,
    this.expanded = false,
    this.semanticLabel,
  });

  @override
  State<GlassButton> createState() => _GlassButtonState();
}

class _GlassButtonState extends State<GlassButton> {
  bool _isPressed = false;

  bool get _isEnabled => widget.onPressed != null && !widget.isLoading;

  void _setPressed(bool value) {
    if (!_isEnabled || _isPressed == value) return;
    setState(() {
      _isPressed = value;
    });
  }

  @override
  Widget build(BuildContext context) {
    final duration = NiyataMotion.durationFor(context, NiyataMotion.fast);

    final Color backgroundColor;
    final Color foregroundColor;
    final Color borderColor;

    switch (widget.variant) {
      case GlassButtonVariant.primary:
        backgroundColor = !_isEnabled
            ? NiyataColors.disabledSurface
            : (_isPressed
                  ? NiyataColors.textSecondary
                  : NiyataColors.textPrimary);
        foregroundColor = _isEnabled
            ? NiyataColors.textOnLight
            : NiyataColors.textDisabled;
        borderColor = _isEnabled ? backgroundColor : NiyataColors.borderSubtle;
      case GlassButtonVariant.secondary:
        backgroundColor = !_isEnabled
            ? NiyataColors.disabledSurface
            : (_isPressed
                  ? NiyataColors.glassFillPressed
                  : NiyataColors.glassFillElevated);
        foregroundColor = _isEnabled
            ? NiyataColors.textPrimary
            : NiyataColors.textDisabled;
        borderColor = _isEnabled
            ? NiyataColors.borderElevated
            : NiyataColors.borderSubtle;
      case GlassButtonVariant.minimal:
        backgroundColor = _isPressed && _isEnabled
            ? NiyataColors.glassFillSubtle
            : Colors.transparent;
        foregroundColor = _isEnabled
            ? NiyataColors.textPrimary
            : NiyataColors.textDisabled;
        borderColor = Colors.transparent;
    }

    final textStyle =
        (Theme.of(context).textTheme.labelLarge ??
                const TextStyle(fontSize: 13, fontWeight: FontWeight.w600))
            .copyWith(color: foregroundColor);

    final buttonChild = AnimatedContainer(
      duration: duration,
      curve: NiyataMotion.standardCurve,
      constraints: const BoxConstraints(
        minHeight: NiyataSpacing.minTouchTarget,
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: NiyataSpacing.lg,
        vertical: NiyataSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: NiyataRadii.pillRadius,
        border: Border.all(color: borderColor),
      ),
      child: Row(
        mainAxisSize: widget.expanded ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (widget.isLoading) ...[
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation<Color>(foregroundColor),
              ),
            ),
            const SizedBox(width: NiyataSpacing.xs),
          ] else if (widget.icon != null) ...[
            Icon(widget.icon, size: 18, color: foregroundColor),
            const SizedBox(width: NiyataSpacing.xs),
          ],
          Flexible(
            child: Text(
              widget.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textStyle,
            ),
          ),
        ],
      ),
    );

    return Semantics(
      button: true,
      enabled: _isEnabled,
      label: widget.semanticLabel ?? widget.label,
      child: AnimatedScale(
        scale: _isPressed && _isEnabled ? 0.98 : 1.0,
        duration: duration,
        curve: NiyataMotion.standardCurve,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: _isEnabled ? widget.onPressed : null,
            onTapDown: _isEnabled ? (_) => _setPressed(true) : null,
            onTapUp: (_) => _setPressed(false),
            onTapCancel: () => _setPressed(false),
            borderRadius: NiyataRadii.pillRadius,
            child: buttonChild,
          ),
        ),
      ),
    );
  }
}

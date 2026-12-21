import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../tokens/motion.dart';

enum NiyataHaptic { none, selection, light, medium }

/// Tactile press wrapper with damped scale (`0.97`) and opacity (`0.85`)
/// feedback over `100ms` (`Curves.easeOutCubic`), plus optional haptics.
class NiyataPressable extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool enabled;
  final NiyataHaptic haptic;
  final HitTestBehavior behavior;
  final String? semanticLabel;

  const NiyataPressable({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.enabled = true,
    this.haptic = NiyataHaptic.none,
    this.behavior = HitTestBehavior.opaque,
    this.semanticLabel,
  });

  @override
  State<NiyataPressable> createState() => _NiyataPressableState();
}

class _NiyataPressableState extends State<NiyataPressable> {
  bool _pressed = false;

  bool get _isInteractive =>
      widget.enabled && (widget.onTap != null || widget.onLongPress != null);

  void _setPressed(bool value) {
    if (!_isInteractive || _pressed == value) return;
    setState(() => _pressed = value);
  }

  void _triggerHaptic() {
    switch (widget.haptic) {
      case NiyataHaptic.none:
        break;
      case NiyataHaptic.selection:
        unawaited(HapticFeedback.selectionClick());
        break;
      case NiyataHaptic.light:
        unawaited(HapticFeedback.lightImpact());
        break;
      case NiyataHaptic.medium:
        unawaited(HapticFeedback.mediumImpact());
        break;
    }
  }

  void _handleTap() {
    if (!_isInteractive) return;
    _triggerHaptic();
    widget.onTap?.call();
  }

  void _handleLongPress() {
    if (!_isInteractive || widget.onLongPress == null) return;
    _triggerHaptic();
    widget.onLongPress?.call();
  }

  @override
  Widget build(BuildContext context) {
    final motion = NiyataMotion.of(context);
    final duration = NiyataMotion.durationFor(context, motion.pressDuration);
    final reduceMotion = NiyataMotion.shouldReduceMotion(context);

    final content = AnimatedOpacity(
      opacity: _pressed ? motion.pressOpacity : 1.0,
      duration: duration,
      curve: motion.pressCurve,
      child: AnimatedScale(
        scale: (_pressed && !reduceMotion) ? motion.pressScale : 1.0,
        duration: duration,
        curve: motion.pressCurve,
        child: widget.child,
      ),
    );

    return Semantics(
      button: widget.onTap != null,
      enabled: widget.enabled,
      label: widget.semanticLabel,
      child: GestureDetector(
        behavior: widget.behavior,
        onTapDown: _isInteractive ? (_) => _setPressed(true) : null,
        onTapUp: _isInteractive ? (_) => _setPressed(false) : null,
        onTapCancel: _isInteractive ? () => _setPressed(false) : null,
        onTap: widget.onTap != null && _isInteractive ? _handleTap : null,
        onLongPress: widget.onLongPress != null && _isInteractive
            ? _handleLongPress
            : null,
        child: content,
      ),
    );
  }
}

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../tokens/colors.dart';

/// Precision `2px` ruler slider with subtle tick marks and selection haptics.
class NiyataSlider extends StatefulWidget {
  final double value;
  final double min;
  final double max;
  final int? divisions;
  final ValueChanged<double>? onChanged;
  final ValueChanged<double>? onChangeEnd;
  final String? semanticLabel;

  const NiyataSlider({
    super.key,
    required this.value,
    required this.min,
    required this.max,
    this.divisions,
    this.onChanged,
    this.onChangeEnd,
    this.semanticLabel,
  });

  @override
  State<NiyataSlider> createState() => _NiyataSliderState();
}

class _NiyataSliderState extends State<NiyataSlider> {
  double? _lastHapticValue;

  void _handleChanged(double next) {
    if (widget.onChanged == null) return;
    if (widget.divisions != null && _lastHapticValue != next) {
      _lastHapticValue = next;
      unawaited(HapticFeedback.selectionClick());
    }
    widget.onChanged!(next);
  }

  @override
  Widget build(BuildContext context) {
    final colors = NiyataColors.of(context);
    final enabled = widget.onChanged != null;

    return Semantics(
      label: widget.semanticLabel,
      child: SliderTheme(
        data: SliderThemeData(
          trackHeight: 2.0,
          activeTrackColor: enabled ? colors.accentSolid : colors.inkMuted,
          inactiveTrackColor: colors.bgSurface3,
          thumbColor: enabled ? colors.accentSolid : colors.inkMuted,
          overlayColor: Colors.transparent,
          overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
          thumbShape: const RoundSliderThumbShape(
            enabledThumbRadius: 7,
            disabledThumbRadius: 6,
            elevation: 0,
            pressedElevation: 0,
          ),
          tickMarkShape: const _NiyataRulerTickMarkShape(),
          activeTickMarkColor: colors.accentOnSolid.withValues(alpha: 0.45),
          inactiveTickMarkColor: colors.borderStrong,
          showValueIndicator: ShowValueIndicator.never,
        ),
        child: Slider(
          value: widget.value.clamp(widget.min, widget.max),
          min: widget.min,
          max: widget.max,
          divisions: widget.divisions,
          onChanged: enabled ? _handleChanged : null,
          onChangeEnd: widget.onChangeEnd,
        ),
      ),
    );
  }
}

class _NiyataRulerTickMarkShape extends SliderTickMarkShape {
  const _NiyataRulerTickMarkShape();

  @override
  Size getPreferredSize({
    required SliderThemeData sliderTheme,
    required bool isEnabled,
  }) {
    return const Size(1, 6);
  }

  @override
  void paint(
    PaintingContext context,
    Offset center, {
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required Animation<double> enableAnimation,
    required Offset thumbCenter,
    required bool isEnabled,
    required TextDirection textDirection,
  }) {
    final isActive = center.dx <= thumbCenter.dx;
    final color = isActive
        ? (sliderTheme.activeTickMarkColor ?? Colors.black45)
        : (sliderTheme.inactiveTickMarkColor ?? Colors.white24);
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.0;

    context.canvas.drawLine(
      Offset(center.dx, center.dy - 3),
      Offset(center.dx, center.dy + 3),
      paint,
    );
  }
}

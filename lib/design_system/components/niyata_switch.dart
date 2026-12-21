import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../tokens/colors.dart';
import '../tokens/motion.dart';
import '../tokens/spacing.dart';
import '../tokens/strokes.dart';

/// Slim mechanical `42x24` custom monochrome switch.
///
/// Inverted white track + black thumb when ON; `bgSurface3` track + `borderStrong`
/// + `inkSecondary` thumb when OFF. Emits `HapticFeedback.selectionClick()`.
class NiyataSwitch extends StatelessWidget {
  final bool value;
  final ValueChanged<bool>? onChanged;
  final String? semanticLabel;

  const NiyataSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.semanticLabel,
  });

  @override
  Widget build(BuildContext context) {
    final colors = NiyataColors.of(context);
    final spacing = NiyataSpacing.of(context);
    final motion = NiyataMotion.of(context);
    final duration = NiyataMotion.durationFor(context, motion.transitionFast);
    final enabled = onChanged != null;

    final trackColor = !enabled
        ? colors.bgSurface1
        : value
        ? colors.accentSolid
        : colors.bgSurface3;
    final thumbColor = !enabled
        ? colors.inkMuted
        : value
        ? colors.accentOnSolid
        : colors.inkSecondary;

    return Semantics(
      toggled: value,
      enabled: enabled,
      label: semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled
            ? () {
                unawaited(HapticFeedback.selectionClick());
                onChanged!(!value);
              }
            : null,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minWidth: spacing.minTouchTarget,
            minHeight: spacing.minTouchTarget,
          ),
          child: Center(
            child: AnimatedContainer(
              duration: duration,
              curve: motion.transitionCurve,
              width: 42,
              height: 24,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: trackColor,
                borderRadius: BorderRadius.circular(12),
                border: value
                    ? null
                    : Border.fromBorderSide(
                        enabled
                            ? NiyataStrokes.strongSide(colors)
                            : NiyataStrokes.subtleSide(colors),
                      ),
              ),
              child: AnimatedAlign(
                duration: duration,
                curve: motion.transitionCurve,
                alignment: value ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: thumbColor,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

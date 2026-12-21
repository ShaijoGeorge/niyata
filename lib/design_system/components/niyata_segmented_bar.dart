import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../tokens/colors.dart';
import '../tokens/motion.dart';
import '../tokens/strokes.dart';
import '../tokens/typography.dart';

class NiyataSegment<T> {
  final T value;
  final String label;
  final IconData? icon;

  const NiyataSegment({
    required this.value,
    required this.label,
    this.icon,
  });
}

/// Compact floating monochrome pill switcher with solid `#FFFFFF` active capsule.
class NiyataSegmentedBar<T> extends StatelessWidget {
  final List<NiyataSegment<T>> segments;
  final T selectedValue;
  final ValueChanged<T>? onChanged;
  final bool expand;

  const NiyataSegmentedBar({
    super.key,
    required this.segments,
    required this.selectedValue,
    this.onChanged,
    this.expand = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = NiyataColors.of(context);
    final typography = NiyataTypography.of(context);
    final motion = NiyataMotion.of(context);
    final duration = NiyataMotion.durationFor(context, motion.transitionFast);

    const double innerPadding = 4.0;
    const double innerRadius = 19.0;
    const double outerRadius = innerRadius + innerPadding;

    return Container(
      padding: const EdgeInsets.all(innerPadding),
      decoration: BoxDecoration(
        color: colors.bgSurface1,
        borderRadius: BorderRadius.circular(outerRadius),
        border: NiyataStrokes.subtle(colors),
      ),
      child: Row(
        mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
        children: segments.map((segment) {
          final isSelected = segment.value == selectedValue;
          final fg = isSelected ? colors.accentOnSolid : colors.inkSecondary;

          final pill = GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onChanged != null
                ? () {
                    if (!isSelected) {
                      unawaited(HapticFeedback.selectionClick());
                      onChanged!(segment.value);
                    }
                  }
                : null,
            child: AnimatedContainer(
              duration: duration,
              curve: motion.transitionCurve,
              constraints: const BoxConstraints(minHeight: 38),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: isSelected ? colors.accentSolid : Colors.transparent,
                borderRadius: BorderRadius.circular(innerRadius),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (segment.icon != null) ...[
                    Icon(segment.icon, size: 15, color: fg),
                    const SizedBox(width: 6),
                  ],
                  Text(
                    segment.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: typography.label.copyWith(
                      color: fg,
                      fontWeight: isSelected
                          ? FontWeight.w600
                          : FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          );

          return expand ? Expanded(child: pill) : pill;
        }).toList(),
      ),
    );
  }
}

import 'package:material_ui/material_ui.dart';

import '../tokens/colors.dart';
import '../tokens/radii.dart';
import '../tokens/spacing.dart';

enum NiyataStatusTone { neutral, active, success, warning, error, locked }

/// Compact monochrome or semantic status pill badge.
class NiyataStatusIndicator extends StatelessWidget {
  final String label;
  final NiyataStatusTone tone;
  final IconData? icon;
  final bool showDot;

  const NiyataStatusIndicator({
    super.key,
    required this.label,
    this.tone = NiyataStatusTone.neutral,
    this.icon,
    this.showDot = false,
  });

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg, Color border) = switch (tone) {
      NiyataStatusTone.neutral => (
        NiyataColors.glassFillSubtle,
        NiyataColors.textSecondary,
        NiyataColors.borderSubtle,
      ),
      NiyataStatusTone.active => (
        NiyataColors.textPrimary,
        NiyataColors.textOnLight,
        NiyataColors.textPrimary,
      ),
      NiyataStatusTone.success => (
        NiyataColors.successSurface,
        NiyataColors.success,
        NiyataColors.success.withValues(alpha: 0.35),
      ),
      NiyataStatusTone.warning => (
        NiyataColors.warningSurface,
        NiyataColors.warning,
        NiyataColors.warning.withValues(alpha: 0.35),
      ),
      NiyataStatusTone.error => (
        NiyataColors.errorSurface,
        NiyataColors.error,
        NiyataColors.error.withValues(alpha: 0.35),
      ),
      NiyataStatusTone.locked => (
        NiyataColors.disabledSurface,
        NiyataColors.textMuted,
        NiyataColors.borderSubtle,
      ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: NiyataSpacing.xs,
        vertical: NiyataSpacing.xxs,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: NiyataRadii.pillRadius,
        border: Border.all(color: border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showDot) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
            ),
            const SizedBox(width: 5),
          ] else if (icon != null) ...[
            Icon(icon, size: 12, color: fg),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style:
                (Theme.of(context).textTheme.labelSmall ??
                        const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ))
                    .copyWith(color: fg, letterSpacing: 1.0),
          ),
        ],
      ),
    );
  }
}

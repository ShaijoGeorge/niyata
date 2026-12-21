import 'package:material_ui/material_ui.dart';

import '../tokens/colors.dart';
import '../tokens/radii.dart';
import '../tokens/spacing.dart';
import '../tokens/strokes.dart';
import '../tokens/typography.dart';
import 'niyata_badge.dart';
import 'niyata_pressable.dart';

/// Unified settings/account row supporting leading icon, title, subtitle,
/// trailing monospace value, custom trailing widget, chevron, or Plus lock pill.
class NiyataListTile extends StatelessWidget {
  final IconData? icon;
  final String title;
  final String? subtitle;
  final String? trailingValue;
  final Widget? trailing;
  final bool showChevron;
  final bool isLocked;
  final VoidCallback? onTap;
  final bool enabled;
  final bool grouped;
  final String? semanticLabel;

  const NiyataListTile({
    super.key,
    this.icon,
    required this.title,
    this.subtitle,
    this.trailingValue,
    this.trailing,
    this.showChevron = false,
    this.isLocked = false,
    this.onTap,
    this.enabled = true,
    this.grouped = true,
    this.semanticLabel,
  });

  @override
  Widget build(BuildContext context) {
    final colors = NiyataColors.of(context);
    final typography = NiyataTypography.of(context);
    final spacing = NiyataSpacing.of(context);
    final radii = NiyataRadii.of(context);

    final titleColor = enabled ? colors.inkPrimary : colors.inkMuted;
    final subtitleColor = enabled ? colors.inkSecondary : colors.inkMuted;

    final row = ConstrainedBox(
      constraints: BoxConstraints(minHeight: spacing.minTouchTarget + 8),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: spacing.md,
          vertical: spacing.sm,
        ),
        child: Row(
          children: [
            if (icon != null) ...[
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: colors.bgSurface2,
                  borderRadius: radii.small,
                  border: NiyataStrokes.subtle(colors),
                ),
                child: Icon(
                  icon,
                  size: 17,
                  color: enabled ? colors.inkPrimary : colors.inkMuted,
                ),
              ),
              SizedBox(width: spacing.sm),
            ],
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: typography.cardTitle.copyWith(color: titleColor),
                  ),
                  if (subtitle != null && subtitle!.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      style: typography.bodySecondary.copyWith(
                        color: subtitleColor,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (isLocked) ...[
              SizedBox(width: spacing.xs),
              const NiyataBadge(
                label: 'PLUS',
                tone: NiyataBadgeTone.outlined,
                icon: Icons.lock_outline,
              ),
            ],
            if (trailingValue != null) ...[
              SizedBox(width: spacing.xs),
              Text(
                trailingValue!,
                style: typography.monoSmall.copyWith(
                  color: enabled ? colors.inkSecondary : colors.inkMuted,
                ),
              ),
            ],
            if (trailing != null) ...[
              SizedBox(width: spacing.xs),
              trailing!,
            ],
            if (showChevron) ...[
              SizedBox(width: spacing.xxs),
              Icon(
                Icons.chevron_right,
                size: 18,
                color: enabled ? colors.inkMuted : colors.inkMuted,
              ),
            ],
          ],
        ),
      ),
    );

    final wrapped = onTap != null
        ? NiyataPressable(
            onTap: enabled ? onTap : null,
            enabled: enabled,
            haptic: NiyataHaptic.light,
            semanticLabel: semanticLabel ?? title,
            child: row,
          )
        : Semantics(
            enabled: enabled,
            label: semanticLabel ?? title,
            child: row,
          );

    if (grouped) return wrapped;

    return Container(
      decoration: BoxDecoration(
        color: colors.bgSurface1,
        borderRadius: radii.card,
        border: NiyataStrokes.subtle(colors),
      ),
      child: wrapped,
    );
  }
}

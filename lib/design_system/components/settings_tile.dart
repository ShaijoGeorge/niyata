import 'package:material_ui/material_ui.dart';

import '../tokens/colors.dart';
import '../tokens/radii.dart';
import '../tokens/spacing.dart';
import 'glass_card.dart';

/// Shared settings-row component for the NIYATA design system.
///
/// Use [grouped] = true when placed inside a parent [GlassCard] group.
class NiyataSettingsTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool enabled;
  final bool grouped;
  final String? semanticLabel;

  const NiyataSettingsTile({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.enabled = true,
    this.grouped = false,
    this.semanticLabel,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final titleColor = enabled
        ? NiyataColors.textPrimary
        : NiyataColors.textDisabled;
    final subtitleColor = enabled
        ? NiyataColors.textSecondary
        : NiyataColors.textDisabled;

    final row = Semantics(
      button: onTap != null,
      enabled: enabled,
      label: semanticLabel,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: grouped ? BorderRadius.zero : NiyataRadii.card,
          splashColor: NiyataColors.glassFillElevated,
          highlightColor: NiyataColors.glassFillSubtle,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: NiyataSpacing.minTouchTarget + 12,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: NiyataSpacing.md,
                vertical: NiyataSpacing.sm,
              ),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: enabled
                          ? NiyataColors.glassFillSubtle
                          : NiyataColors.disabledSurface,
                      borderRadius: NiyataRadii.small,
                      border: Border.all(color: NiyataColors.borderSubtle),
                    ),
                    child: Icon(
                      icon,
                      size: 18,
                      color: enabled
                          ? NiyataColors.textPrimary
                          : NiyataColors.textDisabled,
                    ),
                  ),
                  const SizedBox(width: NiyataSpacing.sm),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style:
                              textTheme.titleMedium?.copyWith(
                                color: titleColor,
                              ) ??
                              TextStyle(
                                color: titleColor,
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                        if (subtitle != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            subtitle!,
                            style:
                                textTheme.bodySmall?.copyWith(
                                  color: subtitleColor,
                                ) ??
                                TextStyle(color: subtitleColor, fontSize: 12),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (trailing != null) ...[
                    const SizedBox(width: NiyataSpacing.sm),
                    trailing!,
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );

    if (grouped) return row;

    return GlassCard(
      padding: EdgeInsets.zero,
      margin: const EdgeInsets.only(bottom: NiyataSpacing.sm),
      child: row,
    );
  }
}

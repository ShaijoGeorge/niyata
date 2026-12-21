import 'package:material_ui/material_ui.dart';

import '../tokens/colors.dart';
import '../tokens/radii.dart';
import '../tokens/spacing.dart';
import 'glass_button.dart';
import 'glass_card.dart';

enum NiyataFeedbackTone { empty, error, disabled, locked }

/// Reusable empty, error, disabled, and locked feedback state card.
class NiyataEmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;
  final NiyataFeedbackTone tone;
  final String? actionLabel;
  final VoidCallback? onAction;

  const NiyataEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
    this.tone = NiyataFeedbackTone.empty,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final (Color iconBg, Color iconFg) = switch (tone) {
      NiyataFeedbackTone.empty => (
        NiyataColors.glassFillSubtle,
        NiyataColors.textSecondary,
      ),
      NiyataFeedbackTone.error => (
        NiyataColors.errorSurface,
        NiyataColors.error,
      ),
      NiyataFeedbackTone.disabled => (
        NiyataColors.disabledSurface,
        NiyataColors.textDisabled,
      ),
      NiyataFeedbackTone.locked => (
        NiyataColors.glassFillSubtle,
        NiyataColors.textPrimary,
      ),
    };

    return GlassCard(
      padding: const EdgeInsets.all(NiyataSpacing.lg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: NiyataRadii.small,
              border: Border.all(color: NiyataColors.borderSubtle),
            ),
            child: Icon(icon, size: 22, color: iconFg),
          ),
          const SizedBox(height: NiyataSpacing.sm),
          Text(
            title,
            textAlign: TextAlign.center,
            style:
                textTheme.titleMedium?.copyWith(
                  color: tone == NiyataFeedbackTone.disabled
                      ? NiyataColors.textDisabled
                      : NiyataColors.textPrimary,
                ) ??
                const TextStyle(
                  color: NiyataColors.textPrimary,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
          ),
          const SizedBox(height: NiyataSpacing.xxs),
          Text(
            description,
            textAlign: TextAlign.center,
            style:
                textTheme.bodySmall?.copyWith(
                  color: tone == NiyataFeedbackTone.disabled
                      ? NiyataColors.textDisabled
                      : NiyataColors.textSecondary,
                ) ??
                const TextStyle(
                  color: NiyataColors.textSecondary,
                  fontSize: 12.5,
                ),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: NiyataSpacing.md),
            GlassButton(
              label: actionLabel!,
              variant: GlassButtonVariant.secondary,
              onPressed: onAction,
            ),
          ],
        ],
      ),
    );
  }
}

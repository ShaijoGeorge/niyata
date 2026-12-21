import 'package:material_ui/material_ui.dart';

import '../tokens/colors.dart';
import '../tokens/radii.dart';
import '../tokens/spacing.dart';
import '../tokens/strokes.dart';
import '../tokens/typography.dart';
import 'niyata_button.dart';

/// Monochrome empty-state placeholder with optional primary action.
class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;

  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final colors = NiyataColors.of(context);
    final typography = NiyataTypography.of(context);
    final spacing = NiyataSpacing.of(context);
    final radii = NiyataRadii.of(context);

    return Center(
      child: Padding(
        padding: EdgeInsets.all(spacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: colors.bgSurface1,
                borderRadius: radii.card,
                border: NiyataStrokes.subtle(colors),
              ),
              child: Icon(icon, size: 22, color: colors.inkSecondary),
            ),
            SizedBox(height: spacing.md),
            Text(
              title,
              textAlign: TextAlign.center,
              style: typography.cardTitle,
            ),
            if (message != null) ...[
              SizedBox(height: spacing.xs),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: typography.bodySecondary,
              ),
            ],
            if (actionLabel != null && onAction != null) ...[
              SizedBox(height: spacing.lg),
              NiyataButton(
                label: actionLabel!,
                variant: NiyataButtonVariant.secondary,
                onPressed: onAction,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

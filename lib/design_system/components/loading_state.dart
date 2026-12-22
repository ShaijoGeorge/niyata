import 'package:material_ui/material_ui.dart';

import '../tokens/colors.dart';
import '../tokens/spacing.dart';
import '../tokens/typography.dart';

/// Monochrome loading indicator with optional tabular status caption.
class LoadingState extends StatelessWidget {
  final String? message;
  final double size;

  const LoadingState({super.key, this.message, this.size = 24.0});

  @override
  Widget build(BuildContext context) {
    final colors = NiyataColors.of(context);
    final typography = NiyataTypography.of(context);
    final spacing = NiyataSpacing.of(context);

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: size,
            height: size,
            child: CircularProgressIndicator(
              strokeWidth: 2.0,
              color: colors.accentSolid,
              backgroundColor: colors.bgSurface3,
            ),
          ),
          if (message != null) ...[
            SizedBox(height: spacing.sm),
            Text(
              message!,
              style: typography.monoSmall.copyWith(color: colors.inkSecondary),
            ),
          ],
        ],
      ),
    );
  }
}

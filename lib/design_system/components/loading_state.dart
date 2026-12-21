import 'package:material_ui/material_ui.dart';

import '../tokens/colors.dart';
import '../tokens/spacing.dart';

/// Monochrome loading indicator with optional descriptive label.
class NiyataLoadingState extends StatelessWidget {
  final String? message;
  final double size;

  const NiyataLoadingState({super.key, this.message, this.size = 24});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Semantics(
      liveRegion: true,
      label: message ?? 'Loading',
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(NiyataSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: size,
                height: size,
                child: const CircularProgressIndicator(
                  strokeWidth: 2.2,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    NiyataColors.textPrimary,
                  ),
                  backgroundColor: NiyataColors.borderSubtle,
                ),
              ),
              if (message != null) ...[
                const SizedBox(height: NiyataSpacing.sm),
                Text(
                  message!,
                  textAlign: TextAlign.center,
                  style:
                      textTheme.bodyMedium ??
                      const TextStyle(
                        color: NiyataColors.textSecondary,
                        fontSize: 13,
                      ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

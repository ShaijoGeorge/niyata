import 'package:material_ui/material_ui.dart';

import '../tokens/colors.dart';
import '../tokens/glass_effects.dart';
import '../tokens/radii.dart';
import '../tokens/spacing.dart';
import 'glass_surface.dart';

/// Presents a frosted monochrome [GlassBottomSheet].
Future<T?> showGlassBottomSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = true,
  bool useSafeArea = true,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    useSafeArea: useSafeArea,
    backgroundColor: Colors.transparent,
    barrierColor: NiyataColors.scrim,
    elevation: 0,
    builder: builder,
  );
}

/// Reusable frosted-glass bottom sheet container with drag handle and safe area.
class GlassBottomSheet extends StatelessWidget {
  final String? title;
  final String? subtitle;
  final Widget child;
  final bool showDragHandle;
  final EdgeInsetsGeometry padding;

  const GlassBottomSheet({
    super.key,
    required this.child,
    this.title,
    this.subtitle,
    this.showDragHandle = true,
    this.padding = const EdgeInsets.fromLTRB(
      NiyataSpacing.lg,
      NiyataSpacing.sm,
      NiyataSpacing.lg,
      NiyataSpacing.xl,
    ),
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return GlassSurface(
      spec: NiyataGlassSpecs.modal,
      borderRadius: NiyataRadii.sheet,
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: padding,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (showDragHandle)
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: NiyataSpacing.md),
                    decoration: BoxDecoration(
                      color: NiyataColors.borderHighlight,
                      borderRadius: NiyataRadii.pillRadius,
                    ),
                  ),
                ),
              if (title != null) ...[
                Text(
                  title!,
                  style:
                      textTheme.headlineMedium?.copyWith(fontSize: 19) ??
                      const TextStyle(
                        color: NiyataColors.textPrimary,
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                      ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: NiyataSpacing.xxs),
                  Text(
                    subtitle!,
                    style:
                        textTheme.bodyMedium ??
                        const TextStyle(
                          color: NiyataColors.textSecondary,
                          fontSize: 13,
                        ),
                  ),
                ],
                const SizedBox(height: NiyataSpacing.md),
              ],
              child,
            ],
          ),
        ),
      ),
    );
  }
}

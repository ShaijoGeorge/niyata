import 'package:material_ui/material_ui.dart';

import '../tokens/colors.dart';
import '../tokens/glass_effects.dart';
import '../tokens/radii.dart';
import '../tokens/spacing.dart';
import 'glass_icon_button.dart';
import 'glass_surface.dart';

/// Presents a frosted monochrome [GlassDialog].
Future<T?> showGlassDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
}) {
  return showDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    barrierColor: NiyataColors.scrim,
    builder: builder,
  );
}

/// Reusable frosted-glass modal dialog for NIYATA.
class GlassDialog extends StatelessWidget {
  final String title;
  final String? description;
  final Widget? content;
  final List<Widget> actions;
  final bool showCloseButton;
  final double maxWidth;

  const GlassDialog({
    super.key,
    required this.title,
    this.description,
    this.content,
    this.actions = const [],
    this.showCloseButton = false,
    this.maxWidth = 400,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(
        horizontal: NiyataSpacing.lg,
        vertical: NiyataSpacing.xl,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: GlassSurface(
          spec: NiyataGlassSpecs.modal,
          borderRadius: NiyataRadii.dialog,
          padding: const EdgeInsets.all(NiyataSpacing.xl),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(top: NiyataSpacing.xxs),
                        child: Text(
                          title,
                          style:
                              textTheme.headlineMedium?.copyWith(
                                fontSize: 19,
                              ) ??
                              const TextStyle(
                                color: NiyataColors.textPrimary,
                                fontSize: 19,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                      ),
                    ),
                    if (showCloseButton) ...[
                      const SizedBox(width: NiyataSpacing.sm),
                      GlassIconButton(
                        icon: Icons.close_rounded,
                        tooltip: 'Close',
                        onPressed: () => Navigator.of(context).maybePop(),
                      ),
                    ],
                  ],
                ),
                if (description != null) ...[
                  const SizedBox(height: NiyataSpacing.sm),
                  Text(
                    description!,
                    style:
                        textTheme.bodyMedium ??
                        const TextStyle(
                          color: NiyataColors.textSecondary,
                          fontSize: 13.5,
                          height: 1.45,
                        ),
                  ),
                ],
                if (content != null) ...[
                  const SizedBox(height: NiyataSpacing.md),
                  content!,
                ],
                if (actions.isNotEmpty) ...[
                  const SizedBox(height: NiyataSpacing.xl),
                  Wrap(
                    alignment: WrapAlignment.end,
                    spacing: NiyataSpacing.xs,
                    runSpacing: NiyataSpacing.xs,
                    children: actions,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

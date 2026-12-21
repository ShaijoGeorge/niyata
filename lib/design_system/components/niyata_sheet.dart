import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../tokens/colors.dart';
import '../tokens/radii.dart';
import '../tokens/spacing.dart';
import '../tokens/strokes.dart';
import '../tokens/typography.dart';

/// Matte `bgSurface2` modal bottom sheet with 1px top hairline and 36x4 drag handle.
class NiyataSheet extends StatelessWidget {
  final String? title;
  final String? subtitle;
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final bool showDragHandle;

  const NiyataSheet({
    super.key,
    this.title,
    this.subtitle,
    required this.child,
    this.padding,
    this.showDragHandle = true,
  });

  static Future<T?> show<T>({
    required BuildContext context,
    required WidgetBuilder builder,
    bool isScrollControlled = true,
    bool isDismissible = true,
    bool enableDrag = true,
    bool useSafeArea = true,
  }) {
    unawaited(HapticFeedback.lightImpact());
    final colors = NiyataColors.of(context);
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: isScrollControlled,
      isDismissible: isDismissible,
      enableDrag: enableDrag,
      useSafeArea: useSafeArea,
      backgroundColor: Colors.transparent,
      barrierColor: colors.scrim,
      elevation: 0,
      builder: builder,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = NiyataColors.of(context);
    final typography = NiyataTypography.of(context);
    final spacing = NiyataSpacing.of(context);
    final radii = NiyataRadii.of(context);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      decoration: BoxDecoration(
        color: colors.bgSurface2,
        borderRadius: radii.sheet,
        border: Border(top: NiyataStrokes.strongSide(colors)),
      ),
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SafeArea(
        top: false,
        child: Padding(
          padding:
              padding ??
              EdgeInsets.fromLTRB(
                spacing.lg,
                spacing.sm,
                spacing.lg,
                spacing.lg,
              ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (showDragHandle) ...[
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: colors.borderStrong,
                      borderRadius: radii.pillRadius,
                    ),
                  ),
                ),
                SizedBox(height: spacing.md),
              ],
              if (title != null) ...[
                Text(title!, style: typography.screenTitle),
                if (subtitle != null) ...[
                  SizedBox(height: spacing.xxs),
                  Text(subtitle!, style: typography.bodySecondary),
                ],
                SizedBox(height: spacing.md),
              ],
              child,
            ],
          ),
        ),
      ),
    );
  }
}

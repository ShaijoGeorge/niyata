import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../tokens/colors.dart';
import '../tokens/radii.dart';
import '../tokens/spacing.dart';
import '../tokens/strokes.dart';
import '../tokens/typography.dart';

/// Compact matte `bgSurface2` modal dialog with `1px` `borderStrong`.
class NiyataDialog extends StatelessWidget {
  final IconData? icon;
  final String title;
  final String? message;
  final Widget? content;
  final List<Widget> actions;
  final double maxWidth;

  const NiyataDialog({
    super.key,
    this.icon,
    required this.title,
    this.message,
    this.content,
    this.actions = const [],
    this.maxWidth = 360.0,
  });

  static Future<T?> show<T>({
    required BuildContext context,
    required WidgetBuilder builder,
    bool barrierDismissible = true,
  }) {
    unawaited(HapticFeedback.lightImpact());
    final colors = NiyataColors.of(context);
    return showDialog<T>(
      context: context,
      barrierDismissible: barrierDismissible,
      barrierColor: colors.scrim,
      builder: builder,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = NiyataColors.of(context);
    final typography = NiyataTypography.of(context);
    final spacing = NiyataSpacing.of(context);
    final radii = NiyataRadii.of(context);

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: EdgeInsets.symmetric(
        horizontal: spacing.lg,
        vertical: spacing.xl,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Container(
          padding: EdgeInsets.all(spacing.lg),
          decoration: BoxDecoration(
            color: colors.bgSurface2,
            borderRadius: radii.dialog,
            border: NiyataStrokes.strong(colors),
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (icon != null) ...[
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: colors.bgSurface3,
                        borderRadius: radii.medium,
                        border: NiyataStrokes.subtle(colors),
                      ),
                      child: Icon(icon, size: 20, color: colors.inkPrimary),
                    ),
                  ),
                  SizedBox(height: spacing.md),
                ],
                Text(title, style: typography.screenTitle),
                if (message != null) ...[
                  SizedBox(height: spacing.xs),
                  Text(message!, style: typography.bodySecondary),
                ],
                if (content != null) ...[
                  SizedBox(height: spacing.md),
                  content!,
                ],
                if (actions.isNotEmpty) ...[
                  SizedBox(height: spacing.lg),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      for (int i = 0; i < actions.length; i++) ...[
                        if (i > 0) SizedBox(width: spacing.xs),
                        Flexible(child: actions[i]),
                      ],
                    ],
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

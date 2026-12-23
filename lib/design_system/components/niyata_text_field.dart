import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../tokens/colors.dart';
import '../tokens/radii.dart';
import '../tokens/spacing.dart';
import '../tokens/strokes.dart';
import '../tokens/typography.dart';

/// Flat monochrome text input (`#0E0E0E` fill, `1px` `borderSubtle`,
/// `1.5px` `accentSolid` border on focus).
class NiyataTextField extends StatelessWidget {
  final TextEditingController? controller;
  final FocusNode? focusNode;
  final String? label;
  final String? hintText;
  final String? errorText;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final List<TextInputFormatter>? inputFormatters;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final bool enabled;
  final bool autofocus;
  final bool obscureText;
  final bool monospace;
  final Widget? prefixIcon;
  final Widget? suffixIcon;
  final int? maxLength;
  final int? minLines;
  final int? maxLines;
  final bool showCounter;

  const NiyataTextField({
    super.key,
    this.controller,
    this.focusNode,
    this.label,
    this.hintText,
    this.errorText,
    this.keyboardType,
    this.textInputAction,
    this.inputFormatters,
    this.onChanged,
    this.onSubmitted,
    this.enabled = true,
    this.autofocus = false,
    this.obscureText = false,
    this.monospace = false,
    this.prefixIcon,
    this.suffixIcon,
    this.maxLength,
    this.minLines,
    this.maxLines = 1,
    this.showCounter = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = NiyataColors.of(context);
    final typography = NiyataTypography.of(context);
    final spacing = NiyataSpacing.of(context);
    final radii = NiyataRadii.of(context);

    final textStyle = (monospace ? typography.monoMedium : typography.body)
        .copyWith(color: enabled ? colors.inkPrimary : colors.inkMuted);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label != null) ...[
          Text(
            label!,
            style: typography.label.copyWith(color: colors.inkSecondary),
          ),
          SizedBox(height: spacing.xs),
        ],
        TextField(
          controller: controller,
          focusNode: focusNode,
          enabled: enabled,
          autofocus: autofocus,
          obscureText: obscureText,
          keyboardType: keyboardType,
          textInputAction: textInputAction,
          inputFormatters: inputFormatters,
          maxLength: maxLength,
          minLines: minLines,
          maxLines: obscureText ? 1 : maxLines,
          onChanged: onChanged,
          onSubmitted: onSubmitted,
          cursorColor: colors.accentSolid,
          style: textStyle,
          decoration: InputDecoration(
            counterText: showCounter ? null : '',
            counterStyle: typography.monoSmall.copyWith(color: colors.inkMuted),
            hintText: hintText,
            hintStyle: typography.body.copyWith(color: colors.inkMuted),
            errorText: errorText,
            errorStyle: typography.caption.copyWith(color: colors.inkPrimary),
            filled: true,
            fillColor: colors.inputFill,
            prefixIcon: prefixIcon,
            suffixIcon: suffixIcon,
            contentPadding: EdgeInsets.symmetric(
              horizontal: spacing.md,
              vertical: 14,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: radii.medium,
              borderSide: NiyataStrokes.subtleSide(colors),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: radii.medium,
              borderSide: NiyataStrokes.focusSide(colors),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: radii.medium,
              borderSide: NiyataStrokes.strongSide(colors),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: radii.medium,
              borderSide: NiyataStrokes.focusSide(colors),
            ),
            disabledBorder: OutlineInputBorder(
              borderRadius: radii.medium,
              borderSide: NiyataStrokes.subtleSide(colors),
            ),
          ),
        ),
      ],
    );
  }
}

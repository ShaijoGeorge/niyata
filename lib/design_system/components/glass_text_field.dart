import 'package:material_ui/material_ui.dart';

import '../tokens/colors.dart';
import '../tokens/radii.dart';

/// Monochrome glass-styled text input supporting labels, hints, validation
/// errors, focus/disabled states, and accessible contrast.
class GlassTextField extends StatelessWidget {
  final TextEditingController? controller;
  final FocusNode? focusNode;
  final String? labelText;
  final String? hintText;
  final String? errorText;
  final bool enabled;
  final bool obscureText;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final Widget? prefixIcon;
  final Widget? suffixIcon;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final int maxLines;

  const GlassTextField({
    super.key,
    this.controller,
    this.focusNode,
    this.labelText,
    this.hintText,
    this.errorText,
    this.enabled = true,
    this.obscureText = false,
    this.keyboardType,
    this.textInputAction,
    this.prefixIcon,
    this.suffixIcon,
    this.onChanged,
    this.onSubmitted,
    this.maxLines = 1,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return TextField(
      controller: controller,
      focusNode: focusNode,
      enabled: enabled,
      obscureText: obscureText,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      maxLines: maxLines,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      cursorColor: NiyataColors.textPrimary,
      style: (textTheme.bodyLarge ?? const TextStyle(fontSize: 14)).copyWith(
        color: enabled ? NiyataColors.textPrimary : NiyataColors.textDisabled,
      ),
      decoration: InputDecoration(
        labelText: labelText,
        hintText: hintText,
        errorText: errorText,
        filled: true,
        fillColor: enabled
            ? NiyataColors.glassFillSubtle
            : NiyataColors.disabledSurface,
        prefixIcon: prefixIcon,
        suffixIcon: suffixIcon,
        labelStyle: TextStyle(
          color: enabled
              ? NiyataColors.textSecondary
              : NiyataColors.textDisabled,
        ),
        hintStyle: const TextStyle(color: NiyataColors.textMuted),
        errorStyle: const TextStyle(color: NiyataColors.error, fontSize: 12),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: NiyataRadii.small,
          borderSide: const BorderSide(color: NiyataColors.borderSubtle),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: NiyataRadii.small,
          borderSide: const BorderSide(
            color: NiyataColors.borderFocus,
            width: 1.5,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: NiyataRadii.small,
          borderSide: const BorderSide(color: NiyataColors.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: NiyataRadii.small,
          borderSide: const BorderSide(color: NiyataColors.error, width: 1.5),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: NiyataRadii.small,
          borderSide: const BorderSide(color: NiyataColors.disabledSurface),
        ),
      ),
    );
  }
}

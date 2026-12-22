import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../tokens/colors.dart';
import '../tokens/radii.dart';
import '../tokens/strokes.dart';
import '../tokens/typography.dart';

/// 6-cell monospace OTP verification input (`48x56` cells, `12px` radius).
class NiyataOtpField extends StatefulWidget {
  final TextEditingController controller;
  final int length;
  final bool enabled;
  final bool autofocus;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onCompleted;

  const NiyataOtpField({
    super.key,
    required this.controller,
    this.length = 6,
    this.enabled = true,
    this.autofocus = false,
    this.onChanged,
    this.onCompleted,
  });

  @override
  State<NiyataOtpField> createState() => _NiyataOtpFieldState();
}

class _NiyataOtpFieldState extends State<NiyataOtpField> {
  late final FocusNode _focusNode;

  @override
  void initState() {
    super.initState();
    _focusNode = FocusNode();
    _focusNode.addListener(_onStateChanged);
    widget.controller.addListener(_onStateChanged);
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onStateChanged);
    widget.controller.removeListener(_onStateChanged);
    _focusNode.dispose();
    super.dispose();
  }

  void _onStateChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final colors = NiyataColors.of(context);
    final typography = NiyataTypography.of(context);
    final radii = NiyataRadii.of(context);
    final value = widget.controller.text;
    final hasFocus = _focusNode.hasFocus;
    final activeIndex = value.length.clamp(0, widget.length - 1);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.enabled ? () => _focusNode.requestFocus() : null,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: List.generate(widget.length, (index) {
              final hasChar = index < value.length;
              final isActive = hasFocus && index == activeIndex;
              final char = hasChar ? value[index] : '';

              return Flexible(
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: index == 0 || index == widget.length - 1
                        ? 0
                        : 3,
                  ),
                  child: Container(
                    width: 48,
                    height: 56,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: colors.inputFill,
                      borderRadius: radii.medium,
                      border: Border.fromBorderSide(
                        isActive
                            ? NiyataStrokes.focusSide(colors)
                            : hasChar
                            ? NiyataStrokes.strongSide(colors)
                            : NiyataStrokes.subtleSide(colors),
                      ),
                    ),
                    child: Text(
                      char,
                      style: typography.otpDigit.copyWith(
                        color: widget.enabled
                            ? colors.inkPrimary
                            : colors.inkMuted,
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
          Positioned.fill(
            child: Opacity(
              opacity: 0.0,
              child: TextField(
                controller: widget.controller,
                focusNode: _focusNode,
                enabled: widget.enabled,
                autofocus: widget.autofocus,
                maxLength: widget.length,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.done,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(widget.length),
                ],
                enableInteractiveSelection: false,
                decoration: const InputDecoration(
                  counterText: '',
                  border: InputBorder.none,
                ),
                onChanged: (text) {
                  unawaited(HapticFeedback.selectionClick());
                  widget.onChanged?.call(text);
                  if (text.length == widget.length) {
                    widget.onCompleted?.call(text);
                  }
                },
                onSubmitted: widget.onCompleted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

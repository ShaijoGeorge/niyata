import 'package:material_ui/material_ui.dart';

import '../tokens/colors.dart';

/// Accessible monochrome slider preserving standard Flutter [Slider] contracts.
class GlassSlider extends StatelessWidget {
  final double value;
  final double min;
  final double max;
  final int? divisions;
  final String? label;
  final ValueChanged<double>? onChanged;
  final SemanticFormatterCallback? semanticFormatterCallback;

  const GlassSlider({
    super.key,
    required this.value,
    required this.onChanged,
    this.min = 0.0,
    this.max = 1.0,
    this.divisions,
    this.label,
    this.semanticFormatterCallback,
  });

  @override
  Widget build(BuildContext context) {
    return SliderTheme(
      data: SliderTheme.of(context).copyWith(
        trackHeight: 3.0,
        activeTrackColor: NiyataColors.textPrimary,
        inactiveTrackColor: NiyataColors.borderElevated,
        thumbColor: NiyataColors.textPrimary,
        overlayColor: NiyataColors.glassFillElevated,
        disabledActiveTrackColor: NiyataColors.textDisabled,
        disabledInactiveTrackColor: NiyataColors.disabledSurface,
        disabledThumbColor: NiyataColors.textDisabled,
        valueIndicatorColor: NiyataColors.elevatedSurface,
        valueIndicatorTextStyle: const TextStyle(
          color: NiyataColors.textPrimary,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
      child: Slider(
        value: value,
        min: min,
        max: max,
        divisions: divisions,
        label: label,
        onChanged: onChanged,
        semanticFormatterCallback: semanticFormatterCallback,
      ),
    );
  }
}

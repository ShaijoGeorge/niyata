import 'package:material_ui/material_ui.dart';

import '../tokens/colors.dart';

/// Accessible monochrome switch preserving standard Flutter [Switch] contracts.
class GlassSwitch extends StatelessWidget {
  final bool value;
  final ValueChanged<bool>? onChanged;
  final String? semanticLabel;

  const GlassSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.semanticLabel,
  });

  @override
  Widget build(BuildContext context) {
    final control = Switch(
      value: value,
      onChanged: onChanged,
      activeThumbColor: NiyataColors.textOnLight,
      activeTrackColor: NiyataColors.textPrimary,
      inactiveThumbColor: NiyataColors.textSecondary,
      inactiveTrackColor: NiyataColors.glassFillSubtle,
      trackOutlineColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return Colors.transparent;
        return onChanged == null
            ? NiyataColors.disabledSurface
            : NiyataColors.borderElevated;
      }),
    );

    if (semanticLabel == null) return control;

    return Semantics(
      toggled: value,
      enabled: onChanged != null,
      label: semanticLabel,
      child: control,
    );
  }
}

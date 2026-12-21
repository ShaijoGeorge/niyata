import 'package:material_ui/material_ui.dart';

import '../tokens/colors.dart';
import '../tokens/radii.dart';
import '../tokens/strokes.dart';
import '../tokens/typography.dart';

enum NiyataBadgeTone { subtle, outlined, solid }

/// Compact monochrome badge (`FREE`, `PLUS`, or metadata pills).
class NiyataBadge extends StatelessWidget {
  final String label;
  final NiyataBadgeTone tone;
  final IconData? icon;

  const NiyataBadge({
    super.key,
    required this.label,
    this.tone = NiyataBadgeTone.outlined,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final colors = NiyataColors.of(context);
    final typography = NiyataTypography.of(context);
    final radii = NiyataRadii.of(context);

    final Color background;
    final Color foreground;
    final Border? border;

    switch (tone) {
      case NiyataBadgeTone.subtle:
        background = colors.bgSurface3;
        foreground = colors.inkSecondary;
        border = NiyataStrokes.subtle(colors);
        break;
      case NiyataBadgeTone.outlined:
        background = Colors.transparent;
        foreground = colors.inkSecondary;
        border = NiyataStrokes.strong(colors);
        break;
      case NiyataBadgeTone.solid:
        background = colors.accentSolid;
        foreground = colors.accentOnSolid;
        border = Border.all(
          color: Colors.transparent,
          width: NiyataStrokes.hairline,
        );
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: radii.small,
        border: border,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 11, color: foreground),
            const SizedBox(width: 4),
          ],
          Text(label, style: typography.monoBadge.copyWith(color: foreground)),
        ],
      ),
    );
  }
}

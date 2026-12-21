import 'package:material_ui/material_ui.dart';

import '../tokens/colors.dart';
import '../tokens/spacing.dart';

/// Uppercase tracked section header with optional trailing widget.
class NiyataSectionHeader extends StatelessWidget {
  final String title;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;

  const NiyataSectionHeader({
    super.key,
    required this.title,
    this.trailing,
    this.padding = const EdgeInsets.fromLTRB(
      NiyataSpacing.xxs,
      NiyataSpacing.lg,
      NiyataSpacing.xxs,
      NiyataSpacing.xs,
    ),
  });

  @override
  Widget build(BuildContext context) {
    final style =
        Theme.of(context).textTheme.labelSmall?.copyWith(
          color: NiyataColors.textMuted,
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 2.0,
        ) ??
        const TextStyle(
          color: NiyataColors.textMuted,
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 2.0,
        );

    return Padding(
      padding: padding,
      child: Row(
        children: [
          Expanded(
            child: Semantics(header: true, child: Text(title, style: style)),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

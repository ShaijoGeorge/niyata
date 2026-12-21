import 'package:material_ui/material_ui.dart';

import '../tokens/spacing.dart';
import '../tokens/typography.dart';

/// Uppercase tracked instrument section header (`11px`, `w500`, `+1.4` tracking).
class SectionHeader extends StatelessWidget {
  final String title;
  final Widget? trailing;
  final EdgeInsetsGeometry? padding;

  const SectionHeader({
    super.key,
    required this.title,
    this.trailing,
    this.padding,
  });

  @override
  Widget build(BuildContext context) {
    final typography = NiyataTypography.of(context);
    final spacing = NiyataSpacing.of(context);

    return Padding(
      padding:
          padding ??
          EdgeInsets.only(bottom: spacing.sm, left: 2, right: 2),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title.toUpperCase(),
              style: typography.sectionLabel,
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

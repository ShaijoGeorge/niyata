import 'package:material_ui/material_ui.dart';

import '../tokens/colors.dart';
import '../tokens/radii.dart';
import '../tokens/strokes.dart';
import 'niyata_list_tile.dart';

/// Matte `bgSurface1` inset container with `1px` `borderSubtle` and automatic
/// `1px` hairline dividers between grouped children.
///
/// Indents dividers to align with the title column (`62px`) when the preceding
/// row is a [NiyataListTile] with a leading icon, and falls back to full-width
/// dividers for icon-less rows unless [dividerIndent] is specified.
class NiyataGroup extends StatelessWidget {
  final List<Widget> children;
  final BorderRadius? borderRadius;
  final double? dividerIndent;
  final double? dividerEndIndent;

  const NiyataGroup({
    super.key,
    required this.children,
    this.borderRadius,
    this.dividerIndent,
    this.dividerEndIndent,
  });

  double _resolveIndent(Widget child) {
    if (dividerIndent != null) return dividerIndent!;
    if (child is NiyataListTile && child.icon != null) return 62.0;
    return 0.0;
  }

  double _resolveEndIndent(Widget child) {
    if (dividerEndIndent != null) return dividerEndIndent!;
    if (child is NiyataListTile && child.icon != null) return 16.0;
    return 0.0;
  }

  @override
  Widget build(BuildContext context) {
    final colors = NiyataColors.of(context);
    final radii = NiyataRadii.of(context);
    final resolvedRadius = borderRadius ?? radii.card;

    final divided = <Widget>[];
    for (int i = 0; i < children.length; i++) {
      final child = children[i];
      divided.add(child);
      if (i < children.length - 1) {
        divided.add(
          Divider(
            height: 1,
            thickness: NiyataStrokes.hairline,
            indent: _resolveIndent(child),
            endIndent: _resolveEndIndent(child),
            color: colors.borderSubtle,
          ),
        );
      }
    }

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: colors.bgSurface1,
        borderRadius: resolvedRadius,
        border: NiyataStrokes.subtle(colors),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: divided,
      ),
    );
  }
}

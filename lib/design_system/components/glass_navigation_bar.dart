import 'package:material_ui/material_ui.dart';

import '../tokens/colors.dart';
import '../tokens/glass_effects.dart';
import '../tokens/motion.dart';
import '../tokens/radii.dart';
import '../tokens/spacing.dart';
import 'glass_surface.dart';

/// Destination descriptor for [GlassNavigationBar].
@immutable
class GlassNavItem {
  final IconData icon;
  final IconData? activeIcon;
  final String? label;
  final String semanticLabel;

  const GlassNavItem({
    required this.icon,
    this.activeIcon,
    this.label,
    required this.semanticLabel,
  });
}

/// Floating pill-shaped frosted-glass navigation bar.
///
/// Designed as a reusable navigation primitive decoupled from specific routes.
class GlassNavigationBar extends StatelessWidget {
  final List<GlassNavItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final bool showLabels;
  final bool useSafeArea;
  final bool enableBlur;

  const GlassNavigationBar({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
    this.showLabels = true,
    this.useSafeArea = true,
    this.enableBlur = true,
  }) : assert(items.length >= 2);

  @override
  Widget build(BuildContext context) {
    final duration = NiyataMotion.durationFor(context, NiyataMotion.standard);
    final labelStyle =
        Theme.of(context).textTheme.labelSmall ??
        const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700);

    final bar = Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: GlassSurface(
          spec: NiyataGlassSpecs.floatingNav,
          enableBlur: enableBlur,
          padding: const EdgeInsets.all(6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: List.generate(items.length, (index) {
              final item = items[index];
              final isSelected = index == selectedIndex;
              final displayIcon = isSelected
                  ? (item.activeIcon ?? item.icon)
                  : item.icon;
              final fg = isSelected
                  ? NiyataColors.textOnLight
                  : NiyataColors.textSecondary;

              return Flexible(
                child: Semantics(
                  button: true,
                  selected: isSelected,
                  excludeSemantics: true,
                  label: item.semanticLabel,
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () => onSelected(index),
                      borderRadius: NiyataRadii.pillRadius,
                      child: AnimatedContainer(
                        duration: duration,
                        curve: NiyataMotion.standardCurve,
                        constraints: const BoxConstraints(
                          minWidth: NiyataSpacing.minTouchTarget,
                          minHeight: NiyataSpacing.minTouchTarget,
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: NiyataSpacing.md,
                          vertical: NiyataSpacing.xs,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? NiyataColors.textPrimary
                              : Colors.transparent,
                          borderRadius: NiyataRadii.pillRadius,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(displayIcon, size: 19, color: fg),
                            if (showLabels && item.label != null) ...[
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  item.label!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: labelStyle.copyWith(
                                    color: fg,
                                    letterSpacing: 0.4,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );

    if (!useSafeArea) return bar;

    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(
        NiyataSpacing.md,
        NiyataSpacing.xs,
        NiyataSpacing.md,
        NiyataSpacing.md,
      ),
      child: bar,
    );
  }
}

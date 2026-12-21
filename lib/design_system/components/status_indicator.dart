import 'package:material_ui/material_ui.dart';

import '../tokens/colors.dart';
import '../tokens/motion.dart';
import '../tokens/radii.dart';
import '../tokens/spacing.dart';
import '../tokens/strokes.dart';
import '../tokens/typography.dart';

/// Strictly monochrome status indicator with optional `6px` breathing live dot
/// (`0.35` -> `1.0` opacity).
class StatusIndicator extends StatefulWidget {
  final String label;
  final bool live;
  final bool inverted;

  const StatusIndicator({
    super.key,
    required this.label,
    this.live = false,
    this.inverted = false,
  });

  @override
  State<StatusIndicator> createState() => _StatusIndicatorState();
}

class _StatusIndicatorState extends State<StatusIndicator>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  Animation<double>? _opacity;

  @override
  void initState() {
    super.initState();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant StatusIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.live != widget.live) {
      _syncAnimation();
    }
  }

  void _syncAnimation() {
    if (widget.live) {
      _controller ??= AnimationController(
        vsync: this,
        duration: NiyataMotion.standard.breathingDuration,
      );
      _opacity = Tween<double>(
        begin: 0.35,
        end: 1.0,
      ).animate(CurvedAnimation(parent: _controller!, curve: Curves.easeInOut));
      if (!_controller!.isAnimating) {
        _controller!.repeat(reverse: true);
      }
    } else {
      _controller?.stop();
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = NiyataColors.of(context);
    final typography = NiyataTypography.of(context);
    final spacing = NiyataSpacing.of(context);
    final radii = NiyataRadii.of(context);
    final reduceMotion = NiyataMotion.shouldReduceMotion(context);

    final bg = widget.inverted ? colors.accentSolid : colors.bgSurface1;
    final fg = widget.inverted ? colors.accentOnSolid : colors.inkPrimary;
    final dotColor = widget.inverted
        ? colors.accentOnSolid
        : colors.accentSolid;

    Widget dot = Container(
      width: 6,
      height: 6,
      decoration: BoxDecoration(shape: BoxShape.circle, color: dotColor),
    );

    if (widget.live && !reduceMotion && _opacity != null) {
      dot = FadeTransition(opacity: _opacity!, child: dot);
    }

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: spacing.sm,
        vertical: spacing.xxs + 2,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: radii.pillRadius,
        border: widget.inverted ? null : NiyataStrokes.subtle(colors),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          dot,
          SizedBox(width: spacing.xs),
          Text(
            widget.label.toUpperCase(),
            style: typography.monoBadge.copyWith(color: fg),
          ),
        ],
      ),
    );
  }
}

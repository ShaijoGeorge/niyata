import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../design_system/design_system.dart';

/// A single step in the interactive onboarding spotlight tour.
class OnboardingStep {
  final GlobalKey? targetKey;
  final IconData? icon;
  final String title;
  final String description;

  const OnboardingStep({
    this.targetKey,
    this.icon,
    required this.title,
    required this.description,
  });
}

/// Fixed-position, fixed-height horological spotlight overlay that guides
/// users through controls without moving or resizing between steps.
class OnboardingTour extends StatefulWidget {
  final List<OnboardingStep> steps;
  final VoidCallback onComplete;

  const OnboardingTour({
    super.key,
    required this.steps,
    required this.onComplete,
  });

  @override
  State<OnboardingTour> createState() => _OnboardingTourState();
}

class _OnboardingTourState extends State<OnboardingTour>
    with SingleTickerProviderStateMixin {
  int _currentIndex = 0;
  late final AnimationController _pulseController;
  late final Animation<double> _pulseOpacity;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: NiyataMotion.standard.breathingDuration,
    );
    _pulseOpacity = Tween<double>(begin: 0.45, end: 1.0).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
    _pulseController.repeat(reverse: true);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  Rect? _resolveTargetRect(GlobalKey? key) {
    final renderObject = key?.currentContext?.findRenderObject();
    if (renderObject is! RenderBox || !renderObject.hasSize) return null;
    final offset = renderObject.localToGlobal(Offset.zero);
    return offset & renderObject.size;
  }

  void _next() {
    unawaited(HapticFeedback.selectionClick());
    if (_currentIndex + 1 >= widget.steps.length) {
      widget.onComplete();
      return;
    }
    setState(() => _currentIndex++);
  }

  void _previous() {
    if (_currentIndex == 0) return;
    unawaited(HapticFeedback.selectionClick());
    setState(() => _currentIndex--);
  }

  @override
  Widget build(BuildContext context) {
    final colors = NiyataColors.of(context);
    final typography = NiyataTypography.of(context);
    final spacing = NiyataSpacing.of(context);
    final radii = NiyataRadii.of(context);
    final motion = NiyataMotion.of(context);

    final step = widget.steps[_currentIndex];
    final targetRect = _resolveTargetRect(step.targetKey);
    final spotlightRect = targetRect?.inflate(8.0);
    final media = MediaQuery.of(context);
    final screenSize = media.size;
    final safePadding = media.padding;
    final isLandscape = screenSize.width > screenSize.height;
    final isLast = _currentIndex == widget.steps.length - 1;

    final double horizontalMargin = isLandscape ? 24.0 : 20.0;
    final double cardWidth = isLandscape
        ? (screenSize.width * 0.44).clamp(260.0, 360.0)
        : (screenSize.width - horizontalMargin * 2).clamp(240.0, 360.0);
    final double fixedCardHeight = isLandscape ? 208.0 : 228.0;

    final stepCounter =
        '${(_currentIndex + 1).toString().padLeft(2, '0')} / ${widget.steps.length.toString().padLeft(2, '0')}';

    final card = Container(
      width: cardWidth,
      height: fixedCardHeight,
      padding: EdgeInsets.all(spacing.lg),
      decoration: BoxDecoration(
        color: const Color(0xFF141414),
        borderRadius: radii.dialog,
        border: NiyataStrokes.strong(colors),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Row(
                  children: List.generate(widget.steps.length, (index) {
                    final active = index <= _currentIndex;
                    return Expanded(
                      child: AnimatedContainer(
                        duration: NiyataMotion.durationFor(
                          context,
                          motion.transitionStandard,
                        ),
                        curve: Curves.easeOutQuart,
                        height: 2,
                        margin: EdgeInsets.only(
                          right: index < widget.steps.length - 1 ? 4 : 0,
                        ),
                        decoration: BoxDecoration(
                          color: active
                              ? colors.accentSolid
                              : colors.bgSurface3,
                          borderRadius: BorderRadius.circular(1),
                        ),
                      ),
                    );
                  }),
                ),
              ),
              SizedBox(width: spacing.sm),
              Text(
                stepCounter,
                style: typography.monoSmall.copyWith(
                  color: colors.inkSecondary,
                ),
              ),
              SizedBox(width: spacing.xs),
              NiyataButton(
                label: 'Skip',
                variant: NiyataButtonVariant.ghost,
                onPressed: widget.onComplete,
              ),
            ],
          ),
          SizedBox(height: spacing.sm),
          Expanded(
            child: AnimatedSwitcher(
              duration: NiyataMotion.durationFor(
                context,
                motion.transitionStandard,
              ),
              switchInCurve: Curves.easeOutQuart,
              switchOutCurve: Curves.easeOutQuart,
              child: SingleChildScrollView(
                key: ValueKey(_currentIndex),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (step.icon != null) ...[
                          Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: colors.bgSurface3,
                              borderRadius: radii.small,
                              border: NiyataStrokes.subtle(colors),
                            ),
                            child: Icon(
                              step.icon,
                              color: colors.inkPrimary,
                              size: 17,
                            ),
                          ),
                          SizedBox(width: spacing.sm),
                        ],
                        Expanded(
                          child: Text(
                            step.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: typography.cardTitle.copyWith(fontSize: 17),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: spacing.xs),
                    Text(
                      step.description,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: typography.bodySecondary,
                    ),
                  ],
                ),
              ),
            ),
          ),
          SizedBox(height: spacing.sm),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (_currentIndex > 0) ...[
                NiyataButton(
                  label: 'Back',
                  variant: NiyataButtonVariant.ghost,
                  onPressed: _previous,
                ),
                SizedBox(width: spacing.xs),
              ],
              NiyataButton(
                label: isLast ? 'Start' : 'Next',
                variant: NiyataButtonVariant.primary,
                borderRadius: radii.pillRadius,
                onPressed: _next,
              ),
            ],
          ),
        ],
      ),
    );

    final Alignment dockAlignment = spotlightRect == null
        ? Alignment.center
        : (isLandscape ? Alignment.bottomCenter : Alignment.bottomCenter);

    return Positioned.fill(
      child: Material(
        color: Colors.transparent,
        child: Stack(
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _next,
              child: AnimatedBuilder(
                animation: _pulseOpacity,
                builder: (context, _) {
                  return CustomPaint(
                    size: Size.infinite,
                    painter: _SpotlightPainter(
                      spotlightRect: spotlightRect,
                      ringOpacity: NiyataMotion.shouldReduceMotion(context)
                          ? 1.0
                          : _pulseOpacity.value,
                    ),
                  );
                },
              ),
            ),
            Align(
              alignment: dockAlignment,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  safePadding.left + horizontalMargin,
                  safePadding.top + 16.0,
                  safePadding.right + horizontalMargin,
                  safePadding.bottom + (isLandscape ? 20.0 : 24.0),
                ),
                child: card,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SpotlightPainter extends CustomPainter {
  final Rect? spotlightRect;
  final double ringOpacity;

  const _SpotlightPainter({
    required this.spotlightRect,
    required this.ringOpacity,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final fullScreen = Path()
      ..addRect(Rect.fromLTWH(0, 0, size.width, size.height));

    final overlayPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.78)
      ..style = PaintingStyle.fill;

    if (spotlightRect == null) {
      canvas.drawPath(fullScreen, overlayPaint);
      return;
    }

    final rrect = RRect.fromRectAndRadius(
      spotlightRect!,
      const Radius.circular(14),
    );
    final cutout = Path()..addRRect(rrect);
    final dimmed = Path.combine(PathOperation.difference, fullScreen, cutout);

    canvas.drawPath(dimmed, overlayPaint);

    final borderPaint = Paint()
      ..color = Colors.white.withValues(alpha: ringOpacity)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawRRect(rrect, borderPaint);
  }

  @override
  bool shouldRepaint(covariant _SpotlightPainter oldDelegate) {
    return oldDelegate.spotlightRect != spotlightRect ||
        oldDelegate.ringOpacity != ringOpacity;
  }
}

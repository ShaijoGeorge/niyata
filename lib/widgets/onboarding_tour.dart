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

/// Full-screen spotlight overlay that guides users through buttons and features.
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

class _OnboardingTourState extends State<OnboardingTour> {
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
  }

  Rect? _resolveTargetRect(GlobalKey? key) {
    final renderObject = key?.currentContext?.findRenderObject();
    if (renderObject is! RenderBox || !renderObject.hasSize) return null;
    final offset = renderObject.localToGlobal(Offset.zero);
    return offset & renderObject.size;
  }

  void _next() {
    if (_currentIndex + 1 >= widget.steps.length) {
      widget.onComplete();
      return;
    }
    setState(() {
      _currentIndex++;
    });
  }

  void _previous() {
    if (_currentIndex == 0) return;
    setState(() {
      _currentIndex--;
    });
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
    final spotlightRect = targetRect?.inflate(10.0);
    final media = MediaQuery.of(context);
    final screenSize = media.size;
    final safePadding = media.padding;
    final isLast = _currentIndex == widget.steps.length - 1;

    const double cardMaxWidth = 340.0;
    const double horizontalMargin = 20.0;
    final double cardWidth = (screenSize.width - horizontalMargin * 2).clamp(
      240.0,
      cardMaxWidth,
    );

    double? top;
    double? bottom;
    if (spotlightRect != null) {
      if (spotlightRect.center.dy < screenSize.height * 0.5) {
        top = (spotlightRect.bottom + 18.0).clamp(
          safePadding.top + 16.0,
          screenSize.height - safePadding.bottom - 240.0,
        );
      } else {
        bottom = (screenSize.height - spotlightRect.top + 18.0).clamp(
          safePadding.bottom + 16.0,
          screenSize.height - safePadding.top - 240.0,
        );
      }
    }

    final double left = spotlightRect != null
        ? (spotlightRect.center.dx - cardWidth / 2).clamp(
            horizontalMargin,
            screenSize.width - cardWidth - horizontalMargin,
          )
        : (screenSize.width - cardWidth) / 2;

    final stepCounter =
        '${(_currentIndex + 1).toString().padLeft(2, '0')} / ${widget.steps.length.toString().padLeft(2, '0')}';

    final card = Container(
      width: cardWidth,
      padding: EdgeInsets.all(spacing.lg),
      decoration: BoxDecoration(
        color: colors.bgSurface2,
        borderRadius: radii.dialog,
        border: NiyataStrokes.strong(colors),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              NiyataBadge(
                label: stepCounter,
                tone: NiyataBadgeTone.subtle,
              ),
              const Spacer(),
              NiyataButton(
                label: 'Skip',
                variant: NiyataButtonVariant.ghost,
                onPressed: widget.onComplete,
              ),
            ],
          ),
          SizedBox(height: spacing.xs),
          AnimatedSwitcher(
            duration: NiyataMotion.durationFor(context, motion.transitionFast),
            child: Column(
              key: ValueKey(_currentIndex),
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
                        style: typography.cardTitle.copyWith(fontSize: 17),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: spacing.xs),
                Text(step.description, style: typography.bodySecondary),
              ],
            ),
          ),
          SizedBox(height: spacing.lg),
          Row(
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: List.generate(widget.steps.length, (index) {
                  final active = index == _currentIndex;
                  return AnimatedContainer(
                    duration: NiyataMotion.durationFor(
                      context,
                      motion.transitionFast,
                    ),
                    width: active ? 18 : 6,
                    height: 6,
                    margin: const EdgeInsets.only(right: 5),
                    decoration: BoxDecoration(
                      color: active ? colors.accentSolid : colors.bgSurface3,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  );
                }),
              ),
              const Spacer(),
              if (_currentIndex > 0)
                NiyataButton(
                  label: 'Back',
                  variant: NiyataButtonVariant.ghost,
                  onPressed: _previous,
                ),
              SizedBox(width: spacing.xs),
              NiyataButton(
                label: isLast ? 'Done' : 'Next',
                variant: NiyataButtonVariant.primary,
                borderRadius: radii.pillRadius,
                onPressed: _next,
              ),
            ],
          ),
        ],
      ),
    );

    return Positioned.fill(
      child: Material(
        color: Colors.transparent,
        child: Stack(
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _next,
              child: CustomPaint(
                size: Size.infinite,
                painter: _SpotlightPainter(spotlightRect: spotlightRect),
              ),
            ),
            if (spotlightRect == null)
              Center(child: card)
            else
              Positioned(top: top, bottom: bottom, left: left, child: card),
          ],
        ),
      ),
    );
  }
}

class _SpotlightPainter extends CustomPainter {
  final Rect? spotlightRect;

  const _SpotlightPainter({required this.spotlightRect});

  @override
  void paint(Canvas canvas, Size size) {
    final fullScreen = Path()
      ..addRect(Rect.fromLTWH(0, 0, size.width, size.height));

    final overlayPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.75)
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
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawRRect(rrect, borderPaint);
  }

  @override
  bool shouldRepaint(covariant _SpotlightPainter oldDelegate) {
    return oldDelegate.spotlightRect != spotlightRect;
  }
}

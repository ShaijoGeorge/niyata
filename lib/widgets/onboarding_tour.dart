import 'dart:async';

import 'package:flutter/rendering.dart';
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

/// Monochrome spotlight tour overlay with natural-height, zero-clipping card
/// layouts adapted for both landscape (compact wide HUD dock) and portrait
/// (centered anchored card).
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

  void _handlePop() {
    if (_currentIndex > 0) {
      _previous();
    } else {
      widget.onComplete();
    }
  }

  Widget _buildProgressRow(
    BuildContext context, {
    required String stepCounter,
  }) {
    final colors = NiyataColors.of(context);
    final typography = NiyataTypography.of(context);

    return Row(
      children: [
        Expanded(
          child: Row(
            children: List.generate(widget.steps.length, (index) {
              final active = index <= _currentIndex;
              return Expanded(
                child: AnimatedContainer(
                  duration: NiyataMotion.durationFor(
                    context,
                    const Duration(milliseconds: 180),
                  ),
                  curve: Curves.easeOutCubic,
                  height: 2,
                  margin: EdgeInsets.only(
                    right: index < widget.steps.length - 1 ? 4 : 0,
                  ),
                  decoration: BoxDecoration(
                    color: active ? colors.accentSolid : colors.bgSurface3,
                    borderRadius: BorderRadius.circular(1),
                  ),
                ),
              );
            }),
          ),
        ),
        const SizedBox(width: 12),
        Text(
          stepCounter,
          style: typography.monoSmall.copyWith(
            fontSize: 11,
            color: colors.inkSecondary,
          ),
        ),
        const SizedBox(width: 8),
        _TourButton(
          label: 'Skip',
          isPrimary: false,
          height: 28,
          horizontalPadding: 8,
          onTap: widget.onComplete,
        ),
      ],
    );
  }

  Widget _buildStepContent(
    BuildContext context,
    OnboardingStep step, {
    required double minDescriptionHeight,
  }) {
    final colors = NiyataColors.of(context);
    final typography = NiyataTypography.of(context);

    return AnimatedSwitcher(
      duration: NiyataMotion.durationFor(
        context,
        const Duration(milliseconds: 180),
      ),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeOutCubic,
      child: Align(
        key: ValueKey(_currentIndex),
        alignment: Alignment.topLeft,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (step.icon != null) ...[
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: colors.bgSurface3,
                      borderRadius: BorderRadius.circular(7),
                      border: NiyataStrokes.subtle(colors),
                    ),
                    child: Icon(step.icon, color: colors.inkPrimary, size: 15),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: Text(
                    step.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: typography.cardTitle.copyWith(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: colors.inkPrimary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ConstrainedBox(
              constraints: BoxConstraints(minHeight: minDescriptionHeight),
              child: Text(
                step.description,
                style: typography.bodySecondary.copyWith(
                  fontSize: 13,
                  height: 1.4,
                  color: colors.inkSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLandscapeCard(
    BuildContext context,
    OnboardingStep step, {
    required String stepCounter,
    required bool isFirst,
    required bool isLast,
  }) {
    final colors = NiyataColors.of(context);

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 500),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: const Color(0xFF141414),
          borderRadius: BorderRadius.circular(16),
          border: NiyataStrokes.strong(colors),
        ),
        child: SingleChildScrollView(
          physics: const ClampingScrollPhysics(),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildProgressRow(context, stepCounter: stepCounter),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: _buildStepContent(
                      context,
                      step,
                      minDescriptionHeight: 38,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IgnorePointer(
                        ignoring: isFirst,
                        child: Opacity(
                          opacity: isFirst ? 0.0 : 1.0,
                          child: _TourButton(
                            label: 'Back',
                            isPrimary: false,
                            height: 36,
                            horizontalPadding: 12,
                            onTap: _previous,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      _TourButton(
                        label: isLast ? 'Done' : 'Next',
                        isPrimary: true,
                        height: 36,
                        horizontalPadding: 16,
                        onTap: _next,
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPortraitCard(
    BuildContext context,
    OnboardingStep step, {
    required String stepCounter,
    required bool isFirst,
    required bool isLast,
  }) {
    final colors = NiyataColors.of(context);

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 400),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: const Color(0xFF141414),
          borderRadius: BorderRadius.circular(16),
          border: NiyataStrokes.strong(colors),
        ),
        child: SingleChildScrollView(
          physics: const ClampingScrollPhysics(),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildProgressRow(context, stepCounter: stepCounter),
              const SizedBox(height: 14),
              _buildStepContent(context, step, minDescriptionHeight: 56),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IgnorePointer(
                    ignoring: isFirst,
                    child: Opacity(
                      opacity: isFirst ? 0.0 : 1.0,
                      child: _TourButton(
                        label: 'Back',
                        isPrimary: false,
                        height: 40,
                        horizontalPadding: 14,
                        onTap: _previous,
                      ),
                    ),
                  ),
                  _TourButton(
                    label: isLast ? 'Done' : 'Next',
                    isPrimary: true,
                    height: 40,
                    horizontalPadding: 18,
                    onTap: _next,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final step = widget.steps[_currentIndex];
    final targetRect = _resolveTargetRect(step.targetKey);
    final spotlightRect = targetRect?.inflate(8.0);
    final media = MediaQuery.of(context);
    final screenSize = media.size;
    final safePadding = media.padding;
    final isLandscape = screenSize.width > screenSize.height;
    final isLast = _currentIndex == widget.steps.length - 1;
    final isFirst = _currentIndex == 0;

    final stepCounter =
        '${(_currentIndex + 1).toString().padLeft(2, '0')} / ${widget.steps.length.toString().padLeft(2, '0')}';

    final card = isLandscape
        ? _buildLandscapeCard(
            context,
            step,
            stepCounter: stepCounter,
            isFirst: isFirst,
            isLast: isLast,
          )
        : _buildPortraitCard(
            context,
            step,
            stepCounter: stepCounter,
            isFirst: isFirst,
            isLast: isLast,
          );

    return Positioned.fill(
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _handlePop();
        },
        child: Stack(
          children: [
            _SpotlightCutoutPassThrough(
              cutoutRect: spotlightRect,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _next,
                child: CustomPaint(
                  size: Size.infinite,
                  painter: _SpotlightPainter(spotlightRect: spotlightRect),
                ),
              ),
            ),
            Align(
              alignment: isLandscape
                  ? Alignment.bottomCenter
                  : Alignment.center,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  safePadding.left + 16.0,
                  safePadding.top + 16.0,
                  safePadding.right + 16.0,
                  safePadding.bottom + 16.0,
                ),
                child: Material(type: MaterialType.transparency, child: card),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TourButton extends StatelessWidget {
  final String label;
  final bool isPrimary;
  final double height;
  final double horizontalPadding;
  final VoidCallback onTap;

  const _TourButton({
    required this.label,
    required this.isPrimary,
    required this.height,
    required this.horizontalPadding,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = NiyataColors.of(context);
    final typography = NiyataTypography.of(context);

    return NiyataPressable(
      onTap: onTap,
      haptic: isPrimary ? NiyataHaptic.medium : NiyataHaptic.light,
      semanticLabel: label,
      child: Container(
        height: height,
        padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isPrimary ? colors.accentSolid : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: typography.label.copyWith(
            fontSize: 13,
            fontWeight: isPrimary ? FontWeight.w600 : FontWeight.w500,
            color: isPrimary ? colors.accentOnSolid : colors.inkSecondary,
          ),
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
      ..color = Colors.black.withValues(alpha: 0.82)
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

/// Allows pointer hits inside [cutoutRect] (global coordinates) to pass through
/// the dimmed overlay to the spotlighted control underneath.
class _SpotlightCutoutPassThrough extends SingleChildRenderObjectWidget {
  final Rect? cutoutRect;

  const _SpotlightCutoutPassThrough({
    required this.cutoutRect,
    required super.child,
  });

  @override
  RenderObject createRenderObject(BuildContext context) {
    return _RenderSpotlightCutoutPassThrough(cutoutRect: cutoutRect);
  }

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderSpotlightCutoutPassThrough renderObject,
  ) {
    renderObject.cutoutRect = cutoutRect;
  }
}

class _RenderSpotlightCutoutPassThrough extends RenderProxyBox {
  Rect? _cutoutRect;

  _RenderSpotlightCutoutPassThrough({Rect? cutoutRect})
    : _cutoutRect = cutoutRect;

  set cutoutRect(Rect? value) {
    if (_cutoutRect == value) return;
    _cutoutRect = value;
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    final rect = _cutoutRect;
    if (rect != null && rect.contains(localToGlobal(position))) {
      return false;
    }
    return super.hitTest(result, position: position);
  }
}

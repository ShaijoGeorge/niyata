import 'package:material_ui/material_ui.dart';

/// Fast, damped, zero-bounce motion tokens and reduced-motion helpers.
@immutable
class NiyataMotion extends ThemeExtension<NiyataMotion> {
  final Duration pressDuration;
  final Curve pressCurve;
  final double pressScale;
  final double pressOpacity;
  final Duration transitionFast;
  final Duration transitionStandard;
  final Duration transitionModal;
  final Curve transitionCurve;
  final Duration breathingDuration;

  const NiyataMotion({
    this.pressDuration = const Duration(milliseconds: 100),
    this.pressCurve = Curves.easeOutCubic,
    this.pressScale = 0.97,
    this.pressOpacity = 0.85,
    this.transitionFast = const Duration(milliseconds: 200),
    this.transitionStandard = const Duration(milliseconds: 230),
    this.transitionModal = const Duration(milliseconds: 260),
    this.transitionCurve = Curves.easeOutQuart,
    this.breathingDuration = const Duration(milliseconds: 1800),
  });

  static const NiyataMotion standard = NiyataMotion();

  static NiyataMotion of(BuildContext context) {
    return Theme.of(context).extension<NiyataMotion>() ?? standard;
  }

  static bool shouldReduceMotion(BuildContext context) {
    return MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  }

  static Duration durationFor(BuildContext context, Duration preferred) {
    return shouldReduceMotion(context) ? Duration.zero : preferred;
  }

  @override
  NiyataMotion copyWith({
    Duration? pressDuration,
    Curve? pressCurve,
    double? pressScale,
    double? pressOpacity,
    Duration? transitionFast,
    Duration? transitionStandard,
    Duration? transitionModal,
    Curve? transitionCurve,
    Duration? breathingDuration,
  }) {
    return NiyataMotion(
      pressDuration: pressDuration ?? this.pressDuration,
      pressCurve: pressCurve ?? this.pressCurve,
      pressScale: pressScale ?? this.pressScale,
      pressOpacity: pressOpacity ?? this.pressOpacity,
      transitionFast: transitionFast ?? this.transitionFast,
      transitionStandard: transitionStandard ?? this.transitionStandard,
      transitionModal: transitionModal ?? this.transitionModal,
      transitionCurve: transitionCurve ?? this.transitionCurve,
      breathingDuration: breathingDuration ?? this.breathingDuration,
    );
  }

  @override
  NiyataMotion lerp(covariant ThemeExtension<NiyataMotion>? other, double t) {
    if (other is! NiyataMotion) return this;
    return this;
  }
}

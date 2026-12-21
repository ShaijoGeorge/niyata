import 'package:material_ui/material_ui.dart';

/// Centralized animation durations, curves, and reduced-motion helpers.
class NiyataMotion {
  NiyataMotion._();

  static const Duration instant = Duration(milliseconds: 100);
  static const Duration fast = Duration(milliseconds: 150);
  static const Duration standard = Duration(milliseconds: 220);
  static const Duration emphasized = Duration(milliseconds: 300);
  static const Duration modal = Duration(milliseconds: 320);

  static const Curve standardCurve = Curves.easeOutCubic;
  static const Curve emphasizedCurve = Curves.easeInOutCubic;
  static const Curve decelerateCurve = Curves.easeOutQuart;

  static bool shouldReduceMotion(BuildContext context) {
    return MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  }

  static Duration durationFor(BuildContext context, Duration preferred) {
    return shouldReduceMotion(context) ? Duration.zero : preferred;
  }
}

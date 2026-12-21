import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app/app_theme.dart';
import '../design_system/design_system.dart';
import '../models/app_preferences.dart';
import '../services/auth_service.dart';
import '../services/feature_access_service.dart';
import '../services/preferences_service.dart';
import 'clock_screen.dart';
import 'rotation_screen.dart';
import 'welcome_screen.dart';

/// Monochrome AMOLED splash screen with calibrated entrance motion and
/// synchronized initialization + minimum display duration.
class SplashScreen extends StatefulWidget {
  final AuthService? authService;
  final FeatureAccessService? featureAccessService;

  const SplashScreen({super.key, this.authService, this.featureAccessService});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entranceController;
  late final Animation<double> _fade;
  late final Animation<double> _scale;
  late final Animation<double> _hairlineReveal;

  @override
  void initState() {
    super.initState();
    unawaited(
      SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]),
    );

    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 450),
    );
    final curved = CurvedAnimation(
      parent: _entranceController,
      curve: Curves.easeOutQuart,
    );
    _fade = curved;
    _scale = Tween<double>(begin: 0.96, end: 1.0).animate(curved);
    _hairlineReveal = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0.25, 1.0, curve: Curves.easeOutQuart),
      ),
    );

    _entranceController.forward();
    unawaited(_initializeAndNavigate());
  }

  Future<void> _initializeAndNavigate() async {
    final results = await Future.wait<Object?>([
      PreferencesService().loadPreferences(),
      Future<void>.delayed(const Duration(milliseconds: 1000)),
    ]);
    if (!mounted) return;

    final prefs = results[0]! as AppPreferences;
    AppTheme.appFontNotifier.value = prefs.appFont;

    if (prefs.seenTutorial && !prefs.isLandscape) {
      unawaited(
        SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]),
      );
    }

    final Widget destination = !prefs.seenTutorial
        ? WelcomeScreen(
            authService: widget.authService,
            featureAccessService: widget.featureAccessService,
          )
        : (prefs.isLandscape
              ? RotationScreen(
                  toLandscape: true,
                  authService: widget.authService,
                  featureAccessService: widget.featureAccessService,
                )
              : ClockScreen(
                  authService: widget.authService,
                  featureAccessService: widget.featureAccessService,
                ));

    await Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 260),
        pageBuilder: (_, _, _) => destination,
        transitionsBuilder: (_, animation, _, child) {
          final fade = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutQuart,
          );
          return FadeTransition(opacity: fade, child: child);
        },
      ),
    );
  }

  @override
  void dispose() {
    _entranceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = NiyataColors.of(context);
    final typography = NiyataTypography.of(context);
    final spacing = NiyataSpacing.of(context);

    return Scaffold(
      backgroundColor: colors.bgCanvas,
      body: SafeArea(
        child: SizedBox.expand(
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: spacing.xxl,
              vertical: spacing.xl,
            ),
            child: FadeTransition(
              opacity: _fade,
              child: ScaleTransition(
                scale: _scale,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    const Spacer(flex: 3),
                    Container(
                      width: 112,
                      height: 112,
                      padding: EdgeInsets.all(spacing.lg),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: colors.bgSurface1,
                        border: NiyataStrokes.subtle(colors),
                      ),
                      child: Image.asset(
                        'assets/icon/splash_icon.png',
                        fit: BoxFit.contain,
                      ),
                    ),
                    SizedBox(height: spacing.xl),
                    Text(
                      'Niyata',
                      textAlign: TextAlign.center,
                      style: typography.displayLarge.copyWith(
                        letterSpacing: -0.6,
                      ),
                    ),
                    SizedBox(height: spacing.xs),
                    Center(
                      child: SizeTransition(
                        sizeFactor: _hairlineReveal,
                        axis: Axis.horizontal,
                        alignment: Alignment.center,
                        child: Container(
                          width: 36,
                          height: 1,
                          color: colors.borderStrong,
                        ),
                      ),
                    ),
                    SizedBox(height: spacing.xs),
                    Text(
                      'STEADY, DISCIPLINED FOCUS',
                      textAlign: TextAlign.center,
                      style: typography.sectionLabel.copyWith(
                        color: colors.inkSecondary,
                        letterSpacing: 2.0,
                      ),
                    ),
                    const Spacer(flex: 4),
                    Text(
                      'Crafted by Shaijo George',
                      textAlign: TextAlign.center,
                      style: typography.caption.copyWith(
                        color: colors.inkSecondary,
                      ),
                    ),
                    SizedBox(height: spacing.xxs),
                    Text(
                      'v2.0.0',
                      textAlign: TextAlign.center,
                      style: typography.monoSmall.copyWith(
                        fontSize: 11,
                        color: colors.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../design_system/design_system.dart';
import '../services/auth_service.dart';
import '../services/feature_access_service.dart';
import '../services/preferences_service.dart';
import 'clock_screen.dart';
import 'rotation_screen.dart';

/// Minimal instrument welcome screen shown once on first launch.
class WelcomeScreen extends StatelessWidget {
  final AuthService? authService;
  final FeatureAccessService? featureAccessService;

  const WelcomeScreen({super.key, this.authService, this.featureAccessService});

  Future<void> _continue(
    BuildContext context, {
    required bool startTour,
  }) async {
    final prefsService = PreferencesService();
    if (!startTour) {
      await prefsService.markTutorialSeen();
    }
    final prefs = await prefsService.loadPreferences();
    if (!context.mounted) return;

    final shouldShowLandscapeRotation = startTour || prefs.isLandscape;
    if (!shouldShowLandscapeRotation) {
      unawaited(
        SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]),
      );
    }

    final Widget destination = shouldShowLandscapeRotation
        ? RotationScreen(
            startTourOnLaunch: startTour,
            toLandscape: true,
            authService: authService,
            featureAccessService: featureAccessService,
          )
        : ClockScreen(
            startTourOnLaunch: false,
            authService: authService,
            featureAccessService: featureAccessService,
          );

    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        transitionDuration: NiyataMotion.standard.transitionModal,
        pageBuilder: (_, _, _) => destination,
        transitionsBuilder: (_, animation, _, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = NiyataColors.of(context);
    final typography = NiyataTypography.of(context);
    final spacing = NiyataSpacing.of(context);
    final radii = NiyataRadii.of(context);

    return Scaffold(
      backgroundColor: colors.bgCanvas,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: spacing.xxl,
                vertical: spacing.xl,
              ),
              child: Column(
                children: [
                  const Spacer(flex: 3),
                  Container(
                    width: 96,
                    height: 96,
                    padding: EdgeInsets.all(spacing.md),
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
                    'Welcome to Niyata',
                    textAlign: TextAlign.center,
                    style: typography.displayLarge,
                  ),
                  SizedBox(height: spacing.sm),
                  Text(
                    'A quiet space for time and focus.',
                    textAlign: TextAlign.center,
                    style: typography.bodySecondary.copyWith(fontSize: 15),
                  ),
                  const Spacer(flex: 4),
                  NiyataButton(
                    label: 'Take a Quick Tour',
                    variant: NiyataButtonVariant.primary,
                    expand: true,
                    borderRadius: radii.pillRadius,
                    onPressed: () => _continue(context, startTour: true),
                  ),
                  SizedBox(height: spacing.sm),
                  NiyataButton(
                    label: 'Skip',
                    variant: NiyataButtonVariant.ghost,
                    expand: true,
                    onPressed: () => _continue(context, startTour: false),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

import 'dart:async';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app/app_theme.dart';
import '../design_system/design_system.dart';
import '../services/auth_service.dart';
import '../services/feature_access_service.dart';
import '../services/preferences_service.dart';
import 'rotation_screen.dart';
import 'welcome_screen.dart';

class SplashScreen extends StatefulWidget {
  final AuthService? authService;
  final FeatureAccessService? featureAccessService;

  const SplashScreen({super.key, this.authService, this.featureAccessService});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  Timer? _navigationTimer;

  @override
  void initState() {
    super.initState();
    unawaited(
      SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]),
    );
    final prefsFuture = PreferencesService().loadPreferences();
    _navigationTimer = Timer(const Duration(milliseconds: 1500), () async {
      final prefs = await prefsFuture;
      AppTheme.appFontNotifier.value = prefs.appFont;
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => prefs.seenTutorial
              ? RotationScreen(
                  authService: widget.authService,
                  featureAccessService: widget.featureAccessService,
                )
              : WelcomeScreen(
                  authService: widget.authService,
                  featureAccessService: widget.featureAccessService,
                ),
        ),
      );
    });
  }

  @override
  void dispose() {
    _navigationTimer?.cancel();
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
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: spacing.xxl,
            vertical: spacing.xl,
          ),
          child: Column(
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
                style: typography.displayLarge.copyWith(letterSpacing: -0.6),
              ),
              SizedBox(height: spacing.xs),
              Text(
                'STEADY, DISCIPLINED FOCUS',
                style: typography.sectionLabel.copyWith(
                  color: colors.inkSecondary,
                  letterSpacing: 2.0,
                ),
              ),
              const Spacer(flex: 4),
              Text(
                'Crafted by Shaijo George',
                style: typography.caption.copyWith(color: colors.inkSecondary),
              ),
              SizedBox(height: spacing.xxs),
              Text(
                'v2.0.0',
                style: typography.monoSmall.copyWith(
                  fontSize: 11,
                  color: colors.inkMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

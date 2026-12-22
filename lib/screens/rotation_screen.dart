import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app/app_theme.dart';
import '../services/auth_service.dart';
import '../services/feature_access_service.dart';
import '../services/preferences_service.dart';
import '../widgets/rotation_overlay.dart';
import 'clock_screen.dart';

/// Pure-black transition screen between Splash/Welcome and ClockScreen
/// that plays the rotation animation before applying screen orientation.
class RotationScreen extends StatefulWidget {
  final bool startTourOnLaunch;
  final bool toLandscape;
  final AuthService? authService;
  final FeatureAccessService? featureAccessService;

  const RotationScreen({
    super.key,
    this.startTourOnLaunch = false,
    this.toLandscape = true,
    this.authService,
    this.featureAccessService,
  });

  @override
  State<RotationScreen> createState() => _RotationScreenState();
}

class _RotationScreenState extends State<RotationScreen> {
  bool _navigated = false;

  Future<void> _onAnimationFinished() async {
    if (_navigated || !mounted) return;
    _navigated = true;

    final prefsService = PreferencesService();
    final prefs = await prefsService.loadPreferences();
    final isLandscape = widget.startTourOnLaunch
        ? true
        : (widget.toLandscape && prefs.isLandscape);
    if (widget.startTourOnLaunch && !prefs.isLandscape) {
      await prefsService.savePreferences(prefs.copyWith(isLandscape: true));
    }
    if (!mounted) return;

    if (isLandscape) {
      unawaited(
        SystemChrome.setPreferredOrientations([
          DeviceOrientation.landscapeLeft,
          DeviceOrientation.landscapeRight,
        ]),
      );
    } else {
      unawaited(
        SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]),
      );
    }

    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 300),
        pageBuilder: (_, _, _) => ClockScreen(
          startTourOnLaunch: widget.startTourOnLaunch,
          authService: widget.authService,
          featureAccessService: widget.featureAccessService,
        ),
        transitionsBuilder: (_, animation, _, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: ScreenRotationOverlay(
        toLandscape: widget.toLandscape,
        pureBlackBackground: true,
        onFinished: _onAnimationFinished,
      ),
    );
  }
}

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../models/app_preferences.dart';
import '../screens/splash_screen.dart';
import '../services/auth_entitlement_coordinator.dart';
import '../services/auth_service.dart';
import '../services/feature_access_service.dart';
import '../services/plus_entitlement_service.dart';
import 'app_theme.dart';

typedef FocusClockApp = NiyataApp;

/// Root MaterialApp configuration and shared service composition root for Niyata.
class NiyataApp extends StatefulWidget {
  final AuthService? authService;
  final PlusEntitlementService? entitlementService;
  final FeatureAccessService? featureAccessService;

  const NiyataApp({
    super.key,
    this.authService,
    this.entitlementService,
    this.featureAccessService,
  });

  @override
  State<NiyataApp> createState() => _NiyataAppState();
}

class _NiyataAppState extends State<NiyataApp> with WidgetsBindingObserver {
  late final AuthService _authService;
  late final PlusEntitlementService _entitlementService;
  late final FeatureAccessService _featureAccessService;
  late final AuthEntitlementCoordinator _authEntitlementCoordinator;
  late final bool _ownsAuthService;
  late final bool _ownsEntitlementService;
  late final bool _ownsFeatureAccessService;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ownsAuthService = widget.authService == null;
    _authService = widget.authService ?? AuthService();

    _ownsEntitlementService =
        widget.entitlementService == null &&
        widget.featureAccessService == null;
    _entitlementService = widget.entitlementService ?? PlusEntitlementService();

    _ownsFeatureAccessService = widget.featureAccessService == null;
    _featureAccessService =
        widget.featureAccessService ??
        FeatureAccessService(entitlementService: _entitlementService);

    _authEntitlementCoordinator = AuthEntitlementCoordinator(
      authService: _authService,
      entitlementService: _entitlementService,
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _featureAccessService.syncExpiry();
      unawaited(_authEntitlementCoordinator.refreshIfDue());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (_ownsFeatureAccessService) {
      _featureAccessService.dispose();
    }
    _authEntitlementCoordinator.dispose();
    if (_ownsEntitlementService) {
      _entitlementService.dispose();
    }
    if (_ownsAuthService) {
      _authService.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppFont>(
      valueListenable: AppTheme.appFontNotifier,
      builder: (context, appFont, _) {
        return MaterialApp(
          title: 'Niyata',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.buildThemeData(appFont),
          home: SplashScreen(
            authService: _authService,
            featureAccessService: _featureAccessService,
          ),
        );
      },
    );
  }
}

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:niyata/app/app.dart';
import 'package:niyata/app/app_config.dart';
import 'package:niyata/design_system/design_system.dart';
import 'package:niyata/screens/account_screen.dart';
import 'package:niyata/screens/clock_screen.dart';
import 'package:niyata/screens/email_otp_screen.dart';
import 'package:niyata/screens/settings_screen.dart';
import 'package:niyata/screens/splash_screen.dart';
import 'package:niyata/services/auth_service.dart';
import 'package:niyata/services/feature_access_service.dart';
import 'package:niyata/services/plus_entitlement_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _NoopGoogleProvider implements GoogleIdentityProvider {
  @override
  Future<GoogleAuthCredentials?> signIn({
    required String serverClientId,
  }) async => null;

  @override
  Future<void> signOut() async {}
}

class _SpySupabaseAuth implements SupabaseAuthAdapter {
  final StreamController<NiyataUser?> _controller =
      StreamController<NiyataUser?>.broadcast();

  @override
  NiyataUser? get currentUser => null;

  @override
  Stream<NiyataUser?> get onAuthStateChanged => _controller.stream;

  @override
  Future<NiyataUser?> signInWithGoogleIdToken({
    required String idToken,
    String? accessToken,
  }) async => null;

  @override
  Future<void> sendEmailOtp({required String email}) async {}

  @override
  Future<NiyataUser?> verifyEmailOtp({
    required String email,
    required String token,
  }) async => null;

  @override
  Future<void> signOut() async {}

  @override
  Future<void> deleteAccount() async {}

  Future<void> dispose() => _controller.close();
}

class _CountingAuthService extends AuthService {
  int disposeCalls = 0;

  _CountingAuthService({required SupabaseAuthAdapter supabaseAuth})
    : super(
        config: const AppConfig(),
        googleProvider: _NoopGoogleProvider(),
        supabaseAuth: supabaseAuth,
      );

  @override
  void dispose() {
    disposeCalls += 1;
    super.dispose();
  }
}

class _CountingEntitlementService extends PlusEntitlementService {
  int disposeCalls = 0;

  @override
  void dispose() {
    disposeCalls += 1;
    super.dispose();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({'seenTutorial': true});
  });

  testWidgets(
    'NiyataApp passes shared services to SplashScreen and does not dispose injected instances',
    (WidgetTester tester) async {
      final supabaseAuth = _SpySupabaseAuth();
      final authService = _CountingAuthService(supabaseAuth: supabaseAuth);
      final entitlementService = _CountingEntitlementService();
      final featureAccessService = FeatureAccessService(
        entitlementService: entitlementService,
      );
      addTearDown(() async {
        authService.dispose();
        entitlementService.dispose();
        await supabaseAuth.dispose();
      });

      await tester.pumpWidget(
        NiyataApp(
          authService: authService,
          entitlementService: entitlementService,
          featureAccessService: featureAccessService,
        ),
      );
      await tester.pump();

      final splash = tester.widget<SplashScreen>(find.byType(SplashScreen));
      expect(identical(splash.authService, authService), isTrue);
      expect(
        identical(splash.featureAccessService, featureAccessService),
        isTrue,
      );

      // Advance past SplashScreen 1.5s timer and RotationScreen animation.
      await tester.pump(const Duration(milliseconds: 1600));
      await tester.pumpAndSettle();

      final clock = tester.widget<ClockScreen>(find.byType(ClockScreen));
      expect(identical(clock.authService, authService), isTrue);
      expect(
        identical(clock.featureAccessService, featureAccessService),
        isTrue,
      );

      // Unmount NiyataApp: injected services must not be disposed by NiyataApp.
      await tester.pumpWidget(const SizedBox.shrink());
      expect(authService.disposeCalls, 0);
      expect(entitlementService.disposeCalls, 0);
    },
  );

  testWidgets(
    'Consuming screens do not dispose injected shared services on pop',
    (WidgetTester tester) async {
      final supabaseAuth = _SpySupabaseAuth();
      final authService = _CountingAuthService(supabaseAuth: supabaseAuth);
      final entitlementService = _CountingEntitlementService();
      final featureAccessService = FeatureAccessService(
        entitlementService: entitlementService,
      );
      addTearDown(() async {
        authService.dispose();
        entitlementService.dispose();
        await supabaseAuth.dispose();
      });

      await tester.pumpWidget(
        MaterialApp(
          home: SettingsScreen(
            authService: authService,
            featureAccessService: featureAccessService,
          ),
        ),
      );
      await tester.pump();

      await tester.scrollUntilVisible(find.text('Account'), 200);
      await tester.ensureVisible(find.text('Account'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Account'));
      await tester.pumpAndSettle();
      expect(find.byType(AccountScreen), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(authService.disposeCalls, 0);
      expect(entitlementService.disposeCalls, 0);

      await tester.pumpWidget(const SizedBox.shrink());
      expect(authService.disposeCalls, 0);
      expect(entitlementService.disposeCalls, 0);
    },
  );

  testWidgets(
    'Shared AuthService reaches ClockScreen -> SettingsScreen -> AccountScreen -> EmailOtpScreen',
    (WidgetTester tester) async {
      final supabaseAuth = _SpySupabaseAuth();
      final authService = _CountingAuthService(supabaseAuth: supabaseAuth);
      final entitlementService = _CountingEntitlementService();
      final featureAccessService = FeatureAccessService(
        entitlementService: entitlementService,
      );
      addTearDown(() async {
        authService.dispose();
        entitlementService.dispose();
        await supabaseAuth.dispose();
      });

      await tester.pumpWidget(
        NiyataApp(
          authService: authService,
          entitlementService: entitlementService,
          featureAccessService: featureAccessService,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1600));
      await tester.pumpAndSettle();

      expect(find.byType(ClockScreen), findsOneWidget);

      // Controls auto-hide after 3s during pumpAndSettle; tap ClockScreen to show them.
      if (find.byIcon(NiyataIcons.settingsLight).evaluate().isEmpty) {
        await tester.tap(find.byType(ClockScreen));
        await tester.pump(const Duration(milliseconds: 350));
      }

      await tester.tap(find.byIcon(NiyataIcons.settingsLight));
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump(const Duration(milliseconds: 350));
      final settings = tester.widget<SettingsScreen>(
        find.byType(SettingsScreen),
      );
      expect(identical(settings.authService, authService), isTrue);

      await tester.scrollUntilVisible(find.text('Account'), 200);
      await tester.ensureVisible(find.text('Account'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Account'));
      await tester.pumpAndSettle();
      final account = tester.widget<AccountScreen>(find.byType(AccountScreen));
      expect(identical(account.authService, authService), isTrue);

      await tester.ensureVisible(find.text('Continue with Email'));
      await tester.tap(find.text('Continue with Email'));
      await tester.pumpAndSettle();
      final otp = tester.widget<EmailOtpScreen>(find.byType(EmailOtpScreen));
      expect(identical(otp.authService, authService), isTrue);
    },
  );
}

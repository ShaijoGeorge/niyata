import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:niyata/app/app_config.dart';
import 'package:niyata/screens/account_screen.dart';
import 'package:niyata/screens/plus_overview_screen.dart';
import 'package:niyata/screens/settings_screen.dart';
import 'package:niyata/services/auth_service.dart';
import 'package:niyata/services/billing_service.dart';
import 'package:niyata/services/feature_access_service.dart';
import 'package:niyata/services/plus_entitlement_service.dart';
import 'package:niyata/widgets/plus_lock_prompt.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _NoopGoogleProvider implements GoogleIdentityProvider {
  @override
  Future<GoogleAuthCredentials?> signIn({
    required String serverClientId,
  }) async => null;

  @override
  Future<void> signOut() async {}
}

class _FakeSupabaseAuth implements SupabaseAuthAdapter {
  final StreamController<NiyataUser?> _controller =
      StreamController<NiyataUser?>.broadcast();
  NiyataUser? user;

  @override
  NiyataUser? get currentUser => user;

  @override
  Stream<NiyataUser?> get onAuthStateChanged => _controller.stream;

  void emit(NiyataUser? next) {
    user = next;
    _controller.add(next);
  }

  @override
  Future<NiyataUser?> signInWithGoogleIdToken({
    required String idToken,
    String? accessToken,
  }) async => user;

  @override
  Future<void> sendEmailOtp({required String email}) async {}

  @override
  Future<NiyataUser?> verifyEmailOtp({
    required String email,
    required String token,
  }) async => user;

  @override
  Future<void> signOut() async {
    user = null;
    _controller.add(null);
  }

  Future<void> dispose() => _controller.close();
}

class _ControlledEntitlementProvider implements EntitlementProvider {
  Future<EntitlementSnapshot?> Function(String userId)? onFetch;
  int fetchCount = 0;

  @override
  Future<EntitlementSnapshot?> fetchEntitlement({required String userId}) {
    fetchCount += 1;
    final handler = onFetch;
    if (handler == null) return Future.value(null);
    return handler(userId);
  }
}

void main() {
  const config = AppConfig(
    supabaseUrl: 'https://example.supabase.co',
    supabaseAnonKey: 'anon-key',
    googleWebClientId: 'web-client-id.apps.googleusercontent.com',
  );
  const sampleUser = NiyataUser(
    id: 'user-1',
    email: 'user@example.com',
    displayName: 'Niyata Tester',
  );

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Future<
    ({
      _FakeSupabaseAuth supabaseAuth,
      AuthService authService,
      _ControlledEntitlementProvider provider,
      PlusEntitlementService entitlement,
      FeatureAccessService gate,
    })
  >
  createHarness({
    NiyataUser? initialUser,
    bool enforceGating = false,
    DateTime? now,
  }) async {
    final clock = now ?? DateTime.utc(2026, 12, 20, 12, 0);
    final supabaseAuth = _FakeSupabaseAuth()..user = initialUser;
    final authService = AuthService(
      config: config,
      googleProvider: _NoopGoogleProvider(),
      supabaseAuth: supabaseAuth,
    );
    final provider = _ControlledEntitlementProvider();
    final entitlement = PlusEntitlementService(
      provider: provider,
      cache: MemoryEntitlementCacheStore(),
      now: () => clock,
    );
    final gate = FeatureAccessService(
      entitlementService: entitlement,
      now: () => clock,
      enforceGating: enforceGating,
    );
    return (
      supabaseAuth: supabaseAuth,
      authService: authService,
      provider: provider,
      entitlement: entitlement,
      gate: gate,
    );
  }

  testWidgets('opens from SettingsScreen and lists all four Plus features', (
    WidgetTester tester,
  ) async {
    final h = await createHarness();
    await tester.pumpWidget(
      MaterialApp(
        home: SettingsScreen(
          authService: h.authService,
          featureAccessService: h.gate,
        ),
      ),
    );
    await tester.pump();

    await tester.scrollUntilVisible(find.text('NIYATA Plus'), 250);
    await tester.pump();
    await tester.tap(find.text('NIYATA Plus'));
    await tester.pumpAndSettle();

    expect(find.byType(PlusOverviewScreen), findsOneWidget);
    expect(find.text('Signed out'), findsOneWidget);
    expect(find.text('FREE CLOCK'), findsOneWidget);
    expect(find.text('Plus active'), findsNothing);
    expect(
      find.text(
        'Plus enforcement is currently disabled in this build, so Plus features remain unlocked for preview.',
      ),
      findsOneWidget,
    );

    for (final info in PlusFeatureInfo.all) {
      await tester.scrollUntilVisible(find.text(info.title), 180);
      expect(find.text(info.title), findsOneWidget);
      expect(find.text(info.description), findsOneWidget);
    }

    await tester.scrollUntilVisible(find.text('Account & sign in'), 200);
    await tester.tap(find.text('Account & sign in'));
    await tester.pumpAndSettle();
    expect(find.byType(AccountScreen), findsOneWidget);

    h.gate.dispose();
    h.entitlement.dispose();
    h.authService.dispose();
    await h.supabaseAuth.dispose();
  });

  testWidgets(
    'displays active verified online, expiry date, and cached offline states distinctly',
    (WidgetTester tester) async {
      final now = DateTime.utc(2026, 12, 20, 12, 0);
      final expiry = DateTime.utc(2027, 6, 15, 12, 0);
      final h = await createHarness(
        initialUser: sampleUser,
        enforceGating: true,
        now: now,
      );
      h.provider.onFetch = (uid) async => EntitlementSnapshot(
        state: EntitlementStateKind.plus,
        userId: uid,
        status: EntitlementStatus.active,
        source: EntitlementSource.backend,
        expiresAt: expiry,
        fetchedAt: now,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: PlusOverviewScreen(
            authService: h.authService,
            featureAccessService: h.gate,
            billingService: const UnconfiguredBillingService(),
          ),
        ),
      );
      await h.entitlement.refresh(userId: sampleUser.id);
      await tester.pumpAndSettle();

      expect(find.text('Plus active'), findsOneWidget);
      expect(find.text('VERIFIED'), findsOneWidget);
      expect(find.textContaining('Expires'), findsOneWidget);

      // Simulate offline fallback to cached snapshot.
      h.provider.onFetch = (_) async => throw TimeoutException('Offline');
      await h.entitlement.refresh(userId: sampleUser.id);
      await tester.pumpAndSettle();

      expect(find.text('Plus active'), findsOneWidget);
      expect(find.text('CACHED OFFLINE'), findsOneWidget);
      expect(find.text('VERIFIED'), findsNothing);
      expect(
        find.textContaining('Using a valid offline cached entitlement.'),
        findsOneWidget,
      );

      h.gate.dispose();
      h.entitlement.dispose();
      h.authService.dispose();
      await h.supabaseAuth.dispose();
    },
  );

  testWidgets(
    'displays Free, expired, revoked, loading, unknown, and error states without leaking raw errors',
    (WidgetTester tester) async {
      final now = DateTime.utc(2026, 12, 20, 12, 0);
      final h = await createHarness(
        initialUser: sampleUser,
        enforceGating: true,
        now: now,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: PlusOverviewScreen(
            authService: h.authService,
            featureAccessService: h.gate,
          ),
        ),
      );

      // Free
      h.provider.onFetch = (uid) async =>
          EntitlementSnapshot.free(userId: uid, fetchedAt: now);
      await h.entitlement.refresh(userId: sampleUser.id);
      await tester.pumpAndSettle();
      expect(find.text('Free'), findsOneWidget);
      expect(find.text('Plus active'), findsNothing);

      // Expired
      h.provider.onFetch = (uid) async => EntitlementSnapshot(
        state: EntitlementStateKind.free,
        userId: uid,
        status: EntitlementStatus.expired,
        source: EntitlementSource.backend,
        fetchedAt: now,
      );
      await h.entitlement.refresh(userId: sampleUser.id);
      await tester.pumpAndSettle();
      expect(find.text('Plus expired'), findsOneWidget);
      expect(
        find.textContaining('saved presets and appearance profiles'),
        findsOneWidget,
      );

      // Revoked
      h.provider.onFetch = (uid) async => EntitlementSnapshot(
        state: EntitlementStateKind.free,
        userId: uid,
        status: EntitlementStatus.revoked,
        source: EntitlementSource.backend,
        fetchedAt: now,
      );
      await h.entitlement.refresh(userId: sampleUser.id);
      await tester.pumpAndSettle();
      expect(find.text('Plus inactive'), findsOneWidget);
      expect(find.text('REVOKED'), findsOneWidget);

      // Loading
      final completer = Completer<EntitlementSnapshot?>();
      h.provider.onFetch = (_) => completer.future;
      final refreshFuture = h.entitlement.refresh(userId: sampleUser.id);
      await tester.pump();
      expect(find.text('Checking status'), findsOneWidget);

      // Error / unavailable (never shows raw exception message).
      completer.completeError(Exception('secret-db-stacktrace-12345'));
      await refreshFuture;
      await tester.pumpAndSettle();
      expect(find.text('Unable to verify'), findsOneWidget);
      expect(find.textContaining('secret-db-stacktrace-12345'), findsNothing);
      expect(find.text('Retry'), findsOneWidget);

      // Retry button triggers refresh cleanly.
      h.provider.onFetch = (uid) async => EntitlementSnapshot(
        state: EntitlementStateKind.unknown,
        userId: uid,
        status: EntitlementStatus.unknown,
      );
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('Status unknown'), findsOneWidget);
      expect(find.text('Plus active'), findsNothing);

      h.gate.dispose();
      h.entitlement.dispose();
      h.authService.dispose();
      await h.supabaseAuth.dispose();
    },
  );
}

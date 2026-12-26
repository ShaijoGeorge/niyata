import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:niyata/app/app_config.dart';
import 'package:niyata/design_system/design_system.dart';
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

  @override
  Future<void> deleteAccount() async {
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

    await tester.scrollUntilVisible(
      find.text('PLANNED FOR PLUS (COMING LATER)'),
      180,
    );
    expect(find.text('PLANNED FOR PLUS (COMING LATER)'), findsOneWidget);
    expect(find.text('Automatic focus & break cycles'), findsOneWidget);
    expect(find.text('PLANNED'), findsWidgets);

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

  testWidgets(
    'PlusOverviewScreen shows Yearly and Lifetime plans, prompts sign-in when signed out, and hides plans for Lifetime users',
    (WidgetTester tester) async {
      final now = DateTime.utc(2026, 12, 20, 12, 0);
      final h = await createHarness(now: now);
      final billing = _MockBillingService();

      await tester.pumpWidget(
        MaterialApp(
          home: PlusOverviewScreen(
            authService: h.authService,
            featureAccessService: h.gate,
            billingService: billing,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('NIYATA Plus Yearly'), findsOneWidget);
      expect(find.text('₹19'), findsOneWidget);
      expect(
        find.text('One-time payment • Manual renewal (no auto-debit)'),
        findsOneWidget,
      );
      expect(find.text('NIYATA Plus Lifetime'), findsOneWidget);
      expect(find.text('₹49'), findsOneWidget);

      // Signed-out user is prompted to sign in before creating an order.
      await tester.tap(find.text('Continue with ₹19'));
      await tester.pumpAndSettle();
      expect(find.text('Sign in required'), findsOneWidget);
      expect(billing.startedPlans, isEmpty);

      await tester.tap(find.text('Continue to sign in'));
      await tester.pumpAndSettle();
      expect(find.byType(AccountScreen), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      // Sign in and complete a pendingVerification purchase -> shows Refresh button.
      h.supabaseAuth.emit(const NiyataUser(id: 'u1', email: 'u1@niyata.app'));
      billing.nextResult = const BillingResult(
        outcome: BillingOutcome.pendingVerification,
        message: 'Payment confirmation is pending. Tap Refresh to sync.',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continue with ₹19'));
      await tester.pumpAndSettle();
      expect(billing.startedPlans, [PlusPlanOption.yearlyCode]);
      expect(
        find.text('Payment confirmation is pending. Tap Refresh to sync.'),
        findsOneWidget,
      );

      // Active Lifetime user is not encouraged to buy another plan.
      h.provider.onFetch = (uid) async => EntitlementSnapshot(
        state: EntitlementStateKind.plus,
        userId: uid,
        status: EntitlementStatus.active,
        planCode: PlusPlanOption.lifetimeCode,
        source: EntitlementSource.backend,
        fetchedAt: now,
      );
      await h.entitlement.refresh(userId: 'u1');
      await tester.pumpAndSettle();
      expect(
        find.text(
          'You already have permanent NIYATA Plus Lifetime access. No further purchase is needed.',
        ),
        findsOneWidget,
      );
      expect(find.text('Continue with ₹19'), findsNothing);
      expect(find.text('Continue with ₹49'), findsNothing);

      h.gate.dispose();
      h.entitlement.dispose();
      h.authService.dispose();
      await h.supabaseAuth.dispose();
    },
  );

  testWidgets(
    'locks plan selection during every in-progress purchase phase and unlocks on cancel/failure',
    (WidgetTester tester) async {
      final h = await createHarness(initialUser: sampleUser);
      final billing = _ControlledBillingService();

      await tester.pumpWidget(
        MaterialApp(
          home: PlusOverviewScreen(
            authService: h.authService,
            featureAccessService: h.gate,
            billingService: billing,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Start purchase on NIYATA Plus Yearly.
      await tester.ensureVisible(find.text('Continue with ₹19'));
      await tester.tap(find.text('Continue with ₹19'));
      await tester.pump();

      NiyataButton buttonFor(String label) => tester.widget<NiyataButton>(
        find.ancestor(
          of: find.text(label),
          matching: find.byType(NiyataButton),
        ),
      );

      for (final phase in BillingLifecyclePhase.values) {
        billing.emitPhase(phase);
        await tester.pump();

        // Active plan is clearly identified during purchase.
        expect(find.textContaining('NIYATA Plus Yearly'), findsWidgets);
        expect(
          buttonFor('Continue with ₹19').variant,
          NiyataButtonVariant.primary,
        );
        expect(
          buttonFor('Continue with ₹49').variant,
          NiyataButtonVariant.secondary,
        );

        // Attempting to tap the other plan card or its button must not change selection.
        await tester.ensureVisible(find.text('NIYATA Plus Lifetime'));
        await tester.pump();
        await tester.tap(find.text('NIYATA Plus Lifetime'));
        await tester.pump();
        await tester.ensureVisible(find.text('Continue with ₹49'));
        await tester.pump();
        await tester.tap(find.text('Continue with ₹49'));
        await tester.pump();

        expect(
          buttonFor('Continue with ₹19').variant,
          NiyataButtonVariant.primary,
        );
        expect(
          buttonFor('Continue with ₹49').variant,
          NiyataButtonVariant.secondary,
        );
        expect(billing.startedPlans, [PlusPlanOption.yearlyCode]);
      }

      // Cancellation re-enables plan selection.
      billing.complete(
        const BillingResult(
          outcome: BillingOutcome.cancelled,
          message: 'Checkout closed.',
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('NIYATA Plus Lifetime'));
      await tester.pump();
      await tester.tap(find.text('NIYATA Plus Lifetime'));
      await tester.pump();
      expect(
        buttonFor('Continue with ₹49').variant,
        NiyataButtonVariant.primary,
      );

      // Failure also re-enables plan selection after locking during purchase.
      await tester.ensureVisible(find.text('Continue with ₹49'));
      await tester.pump();
      await tester.tap(find.text('Continue with ₹49'));
      await tester.pump();
      expect(billing.startedPlans, [
        PlusPlanOption.yearlyCode,
        PlusPlanOption.lifetimeCode,
      ]);

      await tester.ensureVisible(find.text('NIYATA Plus Yearly'));
      await tester.pump();
      await tester.tap(find.text('NIYATA Plus Yearly'));
      await tester.pump();
      expect(
        buttonFor('Continue with ₹49').variant,
        NiyataButtonVariant.primary,
      );

      billing.complete(
        const BillingResult(
          outcome: BillingOutcome.failed,
          message: 'Payment failed.',
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('NIYATA Plus Yearly'));
      await tester.pump();
      await tester.tap(find.text('NIYATA Plus Yearly'));
      await tester.pump();
      expect(
        buttonFor('Continue with ₹19').variant,
        NiyataButtonVariant.primary,
      );

      h.gate.dispose();
      h.entitlement.dispose();
      h.authService.dispose();
      await h.supabaseAuth.dispose();
    },
  );
}

class _ControlledBillingService implements BillingService {
  final List<String> startedPlans = [];
  Completer<BillingResult>? _completer;
  ValueChanged<BillingLifecyclePhase>? _onPhaseChanged;

  @override
  bool get isAvailable => true;

  @override
  Future<BillingResult> startPurchase({
    required String planCode,
    ValueChanged<BillingLifecyclePhase>? onPhaseChanged,
  }) {
    startedPlans.add(planCode);
    _onPhaseChanged = onPhaseChanged;
    _completer = Completer<BillingResult>();
    return _completer!.future;
  }

  void emitPhase(BillingLifecyclePhase phase) {
    _onPhaseChanged?.call(phase);
  }

  void complete(BillingResult result) {
    _completer?.complete(result);
    _completer = null;
  }

  @override
  Future<BillingResult> restorePurchases() async =>
      const BillingResult(outcome: BillingOutcome.unavailable, message: 'None');

  @override
  void dispose() {}
}

class _MockBillingService implements BillingService {
  final List<String> startedPlans = [];
  BillingResult nextResult = const BillingResult(
    outcome: BillingOutcome.verified,
    message: 'Verified',
  );

  @override
  bool get isAvailable => true;

  @override
  Future<BillingResult> startPurchase({
    required String planCode,
    ValueChanged<BillingLifecyclePhase>? onPhaseChanged,
  }) async {
    startedPlans.add(planCode);
    onPhaseChanged?.call(BillingLifecyclePhase.initializingOrder);
    onPhaseChanged?.call(BillingLifecyclePhase.openingCheckout);
    return nextResult;
  }

  @override
  Future<BillingResult> restorePurchases() async => nextResult;

  @override
  void dispose() {}
}

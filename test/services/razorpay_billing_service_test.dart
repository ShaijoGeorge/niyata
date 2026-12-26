import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:niyata/services/auth_service.dart';
import 'package:niyata/services/billing_service.dart';
import 'package:niyata/services/plus_entitlement_service.dart';
import 'package:niyata/services/razorpay_billing_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeSupabaseAuth implements SupabaseAuthAdapter {
  final StreamController<NiyataUser?> _controller =
      StreamController<NiyataUser?>.broadcast();
  NiyataUser? user;

  @override
  NiyataUser? get currentUser => user;

  @override
  Stream<NiyataUser?> get onAuthStateChanged => _controller.stream;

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
}

class _FakeEntitlementProvider implements EntitlementProvider {
  EntitlementSnapshot? nextSnapshot;

  @override
  Future<EntitlementSnapshot?> fetchEntitlement({
    required String userId,
  }) async => nextSnapshot;
}

class _FakeBackendClient implements RazorpayBackendClient {
  RazorpayOrderResponse orderResponse = const RazorpayOrderResponse(
    orderId: 'order_test_1',
    amountPaise: 1900,
    currency: 'INR',
    planCode: 'plus_yearly',
    keyId: 'rzp_test_key',
  );
  Object? createOrderError;
  Object? verifyError;
  int createOrderCalls = 0;
  int verifyCalls = 0;

  @override
  Future<RazorpayOrderResponse> createOrder({required String planCode}) async {
    createOrderCalls += 1;
    if (createOrderError != null) throw createOrderError!;
    return orderResponse;
  }

  @override
  Future<void> verifyPayment({
    required String orderId,
    required String paymentId,
    required String signature,
  }) async {
    verifyCalls += 1;
    if (verifyError != null) throw verifyError!;
  }
}

class _FakeCheckoutClient implements RazorpayCheckoutClient {
  Completer<RazorpayCheckoutResult>? pendingCompleter;
  RazorpayCheckoutResult? nextResult;
  Map<String, Object?>? lastOptions;
  bool disposed = false;

  @override
  Future<RazorpayCheckoutResult> openCheckout(Map<String, Object?> options) {
    lastOptions = options;
    if (pendingCompleter != null) return pendingCompleter!.future;
    return Future.value(nextResult ?? const RazorpayCheckoutResult.cancelled());
  }

  @override
  void dispose() {
    disposed = true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('RazorpayBillingService', () {
    test('rejects purchase when signed out without creating order', () async {
      final auth = AuthService(supabaseAuth: _FakeSupabaseAuth());
      final entitlement = PlusEntitlementService(
        provider: _FakeEntitlementProvider(),
        cache: MemoryEntitlementCacheStore(),
      );
      final backend = _FakeBackendClient();
      final checkout = _FakeCheckoutClient();
      final billing = RazorpayBillingService(
        authService: auth,
        entitlementService: entitlement,
        backend: backend,
        checkout: checkout,
        isBackendConfigured: () => true,
      );
      addTearDown(() {
        billing.dispose();
        entitlement.dispose();
        auth.dispose();
      });

      final result = await billing.startPurchase(
        planCode: PlusPlanOption.yearlyCode,
      );
      expect(result.outcome, BillingOutcome.unavailable);
      expect(backend.createOrderCalls, 0);
    });

    test(
      'completes full verified purchase lifecycle and refreshes entitlement',
      () async {
        final now = DateTime.utc(2026, 12, 20, 12, 0);
        final fakeAuth = _FakeSupabaseAuth()
          ..user = const NiyataUser(id: 'user-1', email: 'test@niyata.app');
        final auth = AuthService(supabaseAuth: fakeAuth);
        final provider = _FakeEntitlementProvider()
          ..nextSnapshot = EntitlementSnapshot(
            state: EntitlementStateKind.plus,
            userId: 'user-1',
            status: EntitlementStatus.active,
            planCode: PlusPlanOption.yearlyCode,
            source: EntitlementSource.backend,
            expiresAt: now.add(const Duration(days: 365)),
            fetchedAt: now,
          );
        final entitlement = PlusEntitlementService(
          provider: provider,
          cache: MemoryEntitlementCacheStore(),
          now: () => now,
        );
        final backend = _FakeBackendClient();
        final checkout = _FakeCheckoutClient()
          ..nextResult = const RazorpayCheckoutResult.success(
            orderId: 'order_test_1',
            paymentId: 'pay_test_1',
            signature: 'sig_test_1',
          );
        final billing = RazorpayBillingService(
          authService: auth,
          entitlementService: entitlement,
          backend: backend,
          checkout: checkout,
          isBackendConfigured: () => true,
        );
        addTearDown(() {
          billing.dispose();
          entitlement.dispose();
          auth.dispose();
        });

        final phases = <BillingLifecyclePhase>[];
        final result = await billing.startPurchase(
          planCode: PlusPlanOption.yearlyCode,
          onPhaseChanged: phases.add,
        );

        expect(result.outcome, BillingOutcome.verified);
        expect(phases, [
          BillingLifecyclePhase.initializingOrder,
          BillingLifecyclePhase.openingCheckout,
          BillingLifecyclePhase.processingPayment,
          BillingLifecyclePhase.verifyingPayment,
        ]);
        expect(checkout.lastOptions?['order_id'], 'order_test_1');
        expect(checkout.lastOptions?['amount'], 1900);
        expect(checkout.lastOptions?['key'], 'rzp_test_key');
        expect(backend.verifyCalls, 1);
        expect(entitlement.isPlusActive, isTrue);
      },
    );

    test(
      'SDK success alone never grants Plus when backend verification is pending or fails',
      () async {
        final fakeAuth = _FakeSupabaseAuth()
          ..user = const NiyataUser(id: 'user-1');
        final auth = AuthService(supabaseAuth: fakeAuth);
        final entitlement = PlusEntitlementService(
          provider: _FakeEntitlementProvider(),
          cache: MemoryEntitlementCacheStore(),
        );
        final backend = _FakeBackendClient()
          ..verifyError = const RazorpayBackendException(
            409,
            'Payment is not captured yet',
          );
        final checkout = _FakeCheckoutClient()
          ..nextResult = const RazorpayCheckoutResult.success(
            orderId: 'order_test_1',
            paymentId: 'pay_test_1',
            signature: 'sig_test_1',
          );
        final billing = RazorpayBillingService(
          authService: auth,
          entitlementService: entitlement,
          backend: backend,
          checkout: checkout,
          isBackendConfigured: () => true,
        );
        addTearDown(() {
          billing.dispose();
          entitlement.dispose();
          auth.dispose();
        });

        final result = await billing.startPurchase(
          planCode: PlusPlanOption.yearlyCode,
        );
        expect(result.outcome, BillingOutcome.pendingVerification);
        expect(entitlement.isPlusActive, isFalse);
      },
    );

    test(
      'handles user cancellation and prevents concurrent duplicate orders',
      () async {
        final fakeAuth = _FakeSupabaseAuth()
          ..user = const NiyataUser(id: 'user-1');
        final auth = AuthService(supabaseAuth: fakeAuth);
        final entitlement = PlusEntitlementService(
          provider: _FakeEntitlementProvider(),
          cache: MemoryEntitlementCacheStore(),
        );
        final backend = _FakeBackendClient();
        final completer = Completer<RazorpayCheckoutResult>();
        final checkout = _FakeCheckoutClient()..pendingCompleter = completer;
        final billing = RazorpayBillingService(
          authService: auth,
          entitlementService: entitlement,
          backend: backend,
          checkout: checkout,
          isBackendConfigured: () => true,
        );
        addTearDown(() {
          billing.dispose();
          entitlement.dispose();
          auth.dispose();
        });

        final firstFuture = billing.startPurchase(
          planCode: PlusPlanOption.lifetimeCode,
        );
        await Future<void>.delayed(Duration.zero);

        final secondResult = await billing.startPurchase(
          planCode: PlusPlanOption.lifetimeCode,
        );
        expect(secondResult.outcome, BillingOutcome.pendingVerification);
        expect(backend.createOrderCalls, 1);

        completer.complete(const RazorpayCheckoutResult.cancelled());
        final firstResult = await firstFuture;
        expect(firstResult.outcome, BillingOutcome.cancelled);
        expect(backend.verifyCalls, 0);
      },
    );
  });
}

import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:niyata/app/app_config.dart';
import 'package:niyata/services/auth_entitlement_coordinator.dart';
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

class _FakeEntitlementProvider implements EntitlementProvider {
  Future<EntitlementSnapshot?> Function(String userId)? onFetch;

  @override
  Future<EntitlementSnapshot?> fetchEntitlement({required String userId}) {
    final handler = onFetch;
    if (handler == null) return Future.value(null);
    return handler(userId);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Feature policy', () {
    test(
      'release mode always enforces gating and cannot be disabled; debug respects QA flag and test overrides',
      () {
        const envFlag = bool.fromEnvironment(
          'NIYATA_ENFORCE_PLUS_GATING',
          defaultValue: false,
        );
        expect(FeatureAccessService.defaultEnforceGating, envFlag);

        expect(
          FeatureAccessService.resolveEnforceGating(
            isReleaseMode: false,
            envEnforceGating: false,
          ),
          isFalse,
        );
        expect(
          FeatureAccessService.resolveEnforceGating(
            isReleaseMode: false,
            envEnforceGating: true,
          ),
          isTrue,
        );
        expect(
          FeatureAccessService.resolveEnforceGating(
            isReleaseMode: false,
            envEnforceGating: true,
            explicitOverride: false,
          ),
          isFalse,
        );
        // Release mode cannot be disabled by env flag or explicit false override.
        expect(
          FeatureAccessService.resolveEnforceGating(
            isReleaseMode: true,
            envEnforceGating: false,
            explicitOverride: false,
          ),
          isTrue,
        );
      },
    );

    test(
      'release mode always enforces gating and cannot be disabled; debug respects QA flag and test overrides',
      () {
        const envFlag = bool.fromEnvironment(
          'NIYATA_ENFORCE_PLUS_GATING',
          defaultValue: false,
        );
        expect(FeatureAccessService.defaultEnforceGating, envFlag);

        expect(
          FeatureAccessService.resolveEnforceGating(
            isReleaseMode: false,
            envEnforceGating: false,
          ),
          isFalse,
        );
        expect(
          FeatureAccessService.resolveEnforceGating(
            isReleaseMode: false,
            envEnforceGating: true,
          ),
          isTrue,
        );
        expect(
          FeatureAccessService.resolveEnforceGating(
            isReleaseMode: false,
            envEnforceGating: true,
            explicitOverride: false,
          ),
          isFalse,
        );
        // Release mode cannot be disabled by env flag or explicit false override.
        expect(
          FeatureAccessService.resolveEnforceGating(
            isReleaseMode: true,
            envEnforceGating: false,
            explicitOverride: false,
          ),
          isTrue,
        );
      },
    );

    test('maps only implemented features with agreed tiers', () {
      expect(PlusFeature.values, hasLength(9));
      for (final plusFeature in [
        PlusFeature.additionalDateFormats,
        PlusFeature.savedFocusPresets,
        PlusFeature.hideWordmark,
        PlusFeature.savedClockProfiles,
        PlusFeature.customClockFont,
        PlusFeature.customClockScale,
        PlusFeature.additionalClockLayouts,
        PlusFeature.millisecondsDisplay,
      ]) {
        expect(
          FeatureAccessService.policies[plusFeature]?.tier,
          FeatureTier.plus,
        );
      }
      expect(
        FeatureAccessService.policies[PlusFeature.customAppFont]?.tier,
        FeatureTier.free,
      );
    });

    test(
      'distinguishes Plus tier from pre-payment enforceGating=false and enforced mode',
      () async {
        final now = DateTime.utc(2026, 12, 20, 12, 0);
        final provider = _FakeEntitlementProvider()
          ..onFetch = (uid) async =>
              EntitlementSnapshot.free(userId: uid, fetchedAt: now);
        final entitlement = PlusEntitlementService(
          provider: provider,
          now: () => now,
        );
        final unlocked = FeatureAccessService(
          entitlementService: entitlement,
          now: () => now,
          enforceGating: false,
        );
        final enforced = FeatureAccessService(
          entitlementService: entitlement,
          now: () => now,
          enforceGating: true,
        );
        addTearDown(() {
          unlocked.dispose();
          enforced.dispose();
          entitlement.dispose();
        });

        await entitlement.refresh(userId: 'user-1');

        final prePaymentResult = unlocked.evaluate(
          PlusFeature.additionalDateFormats,
        );
        expect(prePaymentResult.policyTier, FeatureTier.plus);
        expect(prePaymentResult.gatingEnforced, isFalse);
        expect(prePaymentResult.status, FeatureAccessStatus.allowed);
        expect(unlocked.canAccess(PlusFeature.additionalDateFormats), isTrue);
        expect(
          unlocked.requiresPlus(PlusFeature.additionalDateFormats),
          isFalse,
        );

        expect(enforced.canAccess(PlusFeature.customAppFont), isTrue);
        expect(enforced.canAccess(PlusFeature.customClockFont), isFalse);
        expect(enforced.canAccess(PlusFeature.customClockScale), isFalse);
        expect(enforced.canAccess(PlusFeature.additionalClockLayouts), isFalse);
        expect(enforced.canAccess(PlusFeature.millisecondsDisplay), isFalse);
        expect(enforced.canAccess(PlusFeature.additionalDateFormats), isFalse);
        expect(enforced.canAccess(PlusFeature.hideWordmark), isFalse);
        expect(enforced.canAccess(PlusFeature.savedClockProfiles), isFalse);
        expect(enforced.canAccess(PlusFeature.savedFocusPresets), isFalse);
        expect(
          enforced.requiresPlus(PlusFeature.additionalDateFormats),
          isTrue,
        );
        expect(enforced.requiresPlus(PlusFeature.hideWordmark), isTrue);
        expect(enforced.requiresPlus(PlusFeature.savedClockProfiles), isTrue);
        expect(enforced.requiresPlus(PlusFeature.customClockFont), isTrue);
        expect(enforced.requiresPlus(PlusFeature.customClockScale), isTrue);
        expect(
          enforced.requiresPlus(PlusFeature.additionalClockLayouts),
          isTrue,
        );
        expect(enforced.requiresPlus(PlusFeature.millisecondsDisplay), isTrue);
        expect(enforced.canAccess(PlusFeature.savedFocusPresets), isFalse);
        expect(enforced.requiresPlus(PlusFeature.savedFocusPresets), isTrue);

        provider.onFetch = (uid) async => EntitlementSnapshot(
          state: EntitlementStateKind.plus,
          userId: uid,
          status: EntitlementStatus.active,
          fetchedAt: now,
        );
        await entitlement.refresh(userId: 'user-1');

        expect(enforced.canAccess(PlusFeature.additionalDateFormats), isTrue);
        expect(
          enforced.requiresPlus(PlusFeature.additionalDateFormats),
          isFalse,
        );
        expect(enforced.canAccess(PlusFeature.savedFocusPresets), isTrue);
        expect(enforced.requiresPlus(PlusFeature.savedFocusPresets), isFalse);
      },
    );
  });

  group('Reactive transitions and state distinctions', () {
    test(
      'distinguishes loading, requiresPlus, unavailable, and allowed states',
      () async {
        final now = DateTime.utc(2026, 12, 20, 12, 0);
        final completer = Completer<EntitlementSnapshot?>();
        final provider = _FakeEntitlementProvider()
          ..onFetch = (_) => completer.future;
        final entitlement = PlusEntitlementService(
          provider: provider,
          now: () => now,
        );
        final gate = FeatureAccessService(
          entitlementService: entitlement,
          enforceGating: true,
        );
        addTearDown(() {
          gate.dispose();
          entitlement.dispose();
        });

        // Signed out -> requiresPlus.
        final signedOutResult = gate.evaluate(
          PlusFeature.additionalDateFormats,
        );
        expect(signedOutResult.status, FeatureAccessStatus.requiresPlus);
        expect(signedOutResult.isAllowed, isFalse);

        // Loading -> loading (never grants Plus).
        final refreshFuture = entitlement.refresh(userId: 'user-1');
        final loadingResult = gate.evaluate(PlusFeature.additionalDateFormats);
        expect(loadingResult.status, FeatureAccessStatus.loading);
        expect(loadingResult.isAllowed, isFalse);

        // Confirmed Free -> requiresPlus.
        completer.complete(
          EntitlementSnapshot.free(
            userId: 'user-1',
            // Older than the cache TTL so an offline fallback cannot reuse it.
            fetchedAt: now.subtract(const Duration(hours: 80)),
          ),
        );
        await refreshFuture;
        final freeResult = gate.evaluate(PlusFeature.additionalDateFormats);
        expect(freeResult.status, FeatureAccessStatus.requiresPlus);
        expect(freeResult.entitlementState, EntitlementStateKind.free);
        expect(freeResult.isAllowed, isFalse);

        // Verification error -> unavailable (distinguishable from Free, never grants Plus).
        provider.onFetch = (_) async => throw const SocketException('Offline');
        await entitlement.refresh(userId: 'user-1');
        final errorResult = gate.evaluate(PlusFeature.additionalDateFormats);
        expect(errorResult.status, FeatureAccessStatus.unavailable);
        expect(errorResult.entitlementState, EntitlementStateKind.error);
        expect(errorResult.isAllowed, isFalse);

        // Unknown backend status -> unavailable (never grants Plus).
        provider.onFetch = (uid) async => EntitlementSnapshot.fromRow({
          'user_id': uid,
          'status': 'mystery',
        }, fetchedAt: DateTime.utc(2026, 12, 20));
        await entitlement.refresh(userId: 'user-1');
        final unknownResult = gate.evaluate(PlusFeature.additionalDateFormats);
        expect(unknownResult.status, FeatureAccessStatus.unavailable);
        expect(unknownResult.isAllowed, isFalse);
      },
    );

    test(
      'reacts to sign-in, account switch, revocation, and sign-out via coordinator',
      () async {
        final now = DateTime.utc(2026, 12, 20, 12, 0);
        final supabaseAuth = _FakeSupabaseAuth();
        final auth = AuthService(
          config: const AppConfig(),
          googleProvider: _NoopGoogleProvider(),
          supabaseAuth: supabaseAuth,
        );
        final provider = _FakeEntitlementProvider()
          ..onFetch = (uid) async => EntitlementSnapshot(
            state: uid == 'user-a'
                ? EntitlementStateKind.plus
                : EntitlementStateKind.free,
            userId: uid,
            status: uid == 'user-a'
                ? EntitlementStatus.active
                : EntitlementStatus.free,
            source: EntitlementSource.backend,
            fetchedAt: now,
          );
        final entitlement = PlusEntitlementService(
          provider: provider,
          cache: MemoryEntitlementCacheStore(),
          now: () => now,
        );
        final coordinator = AuthEntitlementCoordinator(
          authService: auth,
          entitlementService: entitlement,
        );
        final gate = FeatureAccessService(
          entitlementService: entitlement,
          now: () => now,
          enforceGating: true,
        );
        addTearDown(() async {
          gate.dispose();
          coordinator.dispose();
          entitlement.dispose();
          auth.dispose();
          await supabaseAuth.dispose();
        });

        var notifications = 0;
        gate.addListener(() => notifications += 1);

        // Sign in as Plus user A -> unlocked.
        supabaseAuth.emit(const NiyataUser(id: 'user-a'));
        await Future<void>.delayed(Duration.zero);
        expect(gate.canAccess(PlusFeature.additionalDateFormats), isTrue);
        expect(notifications, greaterThan(0));

        // Revocation detected on refresh -> locked immediately.
        provider.onFetch = (uid) async => EntitlementSnapshot(
          state: EntitlementStateKind.free,
          userId: uid,
          status: EntitlementStatus.revoked,
          source: EntitlementSource.backend,
          fetchedAt: now,
        );
        await entitlement.refresh(userId: 'user-a');
        expect(gate.canAccess(PlusFeature.additionalDateFormats), isFalse);

        // Restore active, then switch to Free user B -> locked.
        provider.onFetch = (uid) async => EntitlementSnapshot(
          state: uid == 'user-a'
              ? EntitlementStateKind.plus
              : EntitlementStateKind.free,
          userId: uid,
          status: uid == 'user-a'
              ? EntitlementStatus.active
              : EntitlementStatus.free,
          source: EntitlementSource.backend,
          fetchedAt: now,
        );
        await entitlement.refresh(userId: 'user-a');
        expect(gate.canAccess(PlusFeature.additionalDateFormats), isTrue);

        supabaseAuth.emit(const NiyataUser(id: 'user-b'));
        await Future<void>.delayed(Duration.zero);
        expect(gate.canAccess(PlusFeature.additionalDateFormats), isFalse);

        // Sign back into A then sign out -> immediately locked.
        supabaseAuth.emit(const NiyataUser(id: 'user-a'));
        await Future<void>.delayed(Duration.zero);
        expect(gate.canAccess(PlusFeature.additionalDateFormats), isTrue);

        await auth.signOut();
        await Future<void>.delayed(Duration.zero);
        expect(gate.canAccess(PlusFeature.additionalDateFormats), isFalse);
      },
    );

    test(
      'backend expiry and cache expiry update access deterministically',
      () async {
        var now = DateTime.utc(2026, 12, 20, 12, 0);
        final provider = _FakeEntitlementProvider()
          ..onFetch = (uid) async => EntitlementSnapshot(
            state: EntitlementStateKind.plus,
            userId: uid,
            status: EntitlementStatus.active,
            source: EntitlementSource.backend,
            expiresAt: now.add(const Duration(hours: 2)),
            fetchedAt: now,
          );
        final entitlement = PlusEntitlementService(
          provider: provider,
          now: () => now,
        );
        final gate = FeatureAccessService(
          entitlementService: entitlement,
          now: () => now,
          enforceGating: true,
        );
        addTearDown(() {
          gate.dispose();
          entitlement.dispose();
        });

        await entitlement.refresh(userId: 'user-1');
        expect(gate.canAccess(PlusFeature.additionalDateFormats), isTrue);

        var notifications = 0;
        gate.addListener(() => notifications += 1);

        // Backend expiry passes while app stays open -> syncExpiry notifies & locks.
        now = now.add(const Duration(hours: 3));
        gate.syncExpiry();
        expect(gate.canAccess(PlusFeature.additionalDateFormats), isFalse);
        expect(notifications, 1);

        // Offline cache restoration works within TTL and expires past TTL.
        now = DateTime.utc(2026, 12, 20, 12, 0);
        provider.onFetch = (uid) async => EntitlementSnapshot(
          state: EntitlementStateKind.plus,
          userId: uid,
          status: EntitlementStatus.active,
          source: EntitlementSource.backend,
          fetchedAt: now,
        );
        await entitlement.refresh(userId: 'user-1');

        now = now.add(const Duration(hours: 24));
        provider.onFetch = (_) async => throw TimeoutException('Offline');
        await entitlement.refresh(userId: 'user-1');
        expect(gate.canAccess(PlusFeature.additionalDateFormats), isTrue);

        now = now.add(const Duration(hours: 49));
        gate.syncExpiry();
        expect(gate.canAccess(PlusFeature.additionalDateFormats), isFalse);

        // Backend-verified Plus with no expiresAt also expires if app stays open > 72h offline.
        now = DateTime.utc(2026, 12, 20, 12, 0);
        provider.onFetch = (uid) async => EntitlementSnapshot(
          state: EntitlementStateKind.plus,
          userId: uid,
          status: EntitlementStatus.active,
          source: EntitlementSource.backend,
          expiresAt: null,
          fetchedAt: now,
        );
        await entitlement.refresh(userId: 'user-1');
        expect(gate.canAccess(PlusFeature.additionalDateFormats), isTrue);

        now = now.add(const Duration(hours: 73));
        gate.syncExpiry();
        expect(gate.canAccess(PlusFeature.additionalDateFormats), isFalse);
      },
    );

    test('dispose stops notifications and removes listener cleanly', () async {
      final now = DateTime.utc(2026, 12, 20, 12, 0);
      final provider = _FakeEntitlementProvider()
        ..onFetch = (uid) async => EntitlementSnapshot(
          state: EntitlementStateKind.plus,
          userId: uid,
          status: EntitlementStatus.active,
          fetchedAt: now,
        );
      final entitlement = PlusEntitlementService(
        provider: provider,
        now: () => now,
      );
      final gate = FeatureAccessService(
        entitlementService: entitlement,
        now: () => now,
        enforceGating: true,
      );
      addTearDown(entitlement.dispose);

      var notifications = 0;
      gate.addListener(() => notifications += 1);
      gate.dispose();

      await entitlement.refresh(userId: 'user-1');
      expect(notifications, 0);
    });
  });
}

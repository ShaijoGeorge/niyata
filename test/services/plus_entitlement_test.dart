import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:niyata/services/billing_service.dart';
import 'package:niyata/services/feature_access_service.dart';
import 'package:niyata/services/plus_entitlement_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _FakeEntitlementProvider implements EntitlementProvider {
  Future<EntitlementSnapshot?> Function(String userId)? onFetch;

  @override
  Future<EntitlementSnapshot?> fetchEntitlement({required String userId}) {
    final handler = onFetch;
    if (handler == null) return Future.value(null);
    return handler(userId);
  }
}

class _FailingCacheStore implements EntitlementCacheStore {
  @override
  Future<EntitlementSnapshot?> read(String userId) async {
    throw Exception('Disk read error');
  }

  @override
  Future<void> write(EntitlementSnapshot snapshot) async {
    throw Exception('Disk write error');
  }

  @override
  Future<void> clearForUser(String userId) async {
    throw Exception('Disk clear error');
  }

  @override
  Future<void> clear() async {
    throw Exception('Disk clearAll error');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('EntitlementSnapshot backend parsing', () {
    final now = DateTime.utc(2026, 12, 20, 12, 0);

    test('parses valid active, free, expired, and revoked rows', () {
      final active = EntitlementSnapshot.fromRow({
        'user_id': 'u1',
        'status': 'active',
        'plan_code': 'plus_lifetime',
        'expires_at': null,
      }, fetchedAt: now);
      expect(active.state, EntitlementStateKind.plus);
      expect(active.status, EntitlementStatus.active);
      expect(active.source, EntitlementSource.backend);
      expect(active.isActiveAt(now), isTrue);

      final free = EntitlementSnapshot.fromRow({
        'user_id': 'u1',
        'status': 'free',
      }, fetchedAt: now);
      expect(free.state, EntitlementStateKind.free);
      expect(free.status, EntitlementStatus.free);
      expect(free.isActiveAt(now), isFalse);

      final expiredStatus = EntitlementSnapshot.fromRow({
        'user_id': 'u1',
        'status': 'expired',
      }, fetchedAt: now);
      expect(expiredStatus.state, EntitlementStateKind.free);
      expect(expiredStatus.status, EntitlementStatus.expired);
      expect(expiredStatus.isActiveAt(now), isFalse);

      final expiredTimestamp = EntitlementSnapshot.fromRow({
        'user_id': 'u1',
        'status': 'active',
        'expires_at': now
            .subtract(const Duration(minutes: 1))
            .toIso8601String(),
      }, fetchedAt: now);
      expect(expiredTimestamp.state, EntitlementStateKind.free);
      expect(expiredTimestamp.status, EntitlementStatus.active);
      expect(expiredTimestamp.isActiveAt(now), isFalse);

      final revoked = EntitlementSnapshot.fromRow({
        'user_id': 'u1',
        'status': 'revoked',
      }, fetchedAt: now);
      expect(revoked.state, EntitlementStateKind.free);
      expect(revoked.status, EntitlementStatus.revoked);
      expect(revoked.isActiveAt(now), isFalse);
    });

    test(
      'unrecognized backend status stays unknown and never becomes free or plus',
      () {
        final snapshot = EntitlementSnapshot.fromRow({
          'user_id': 'u1',
          'status': 'pending_review',
        }, fetchedAt: now);

        expect(snapshot.state, EntitlementStateKind.unknown);
        expect(snapshot.status, EntitlementStatus.unknown);
        expect(snapshot.isActiveAt(now), isFalse);
      },
    );

    test('malformed backend responses throw MalformedEntitlementException', () {
      expect(
        () => EntitlementSnapshot.fromRow({'user_id': 'u1'}, fetchedAt: now),
        throwsA(isA<MalformedEntitlementException>()),
      );
      expect(
        () => EntitlementSnapshot.fromRow({
          'user_id': 'u1',
          'status': 'active',
          'expires_at': 'not-a-date',
        }, fetchedAt: now),
        throwsA(isA<MalformedEntitlementException>()),
      );
      expect(
        () => EntitlementSnapshot.fromRow(
          {'user_id': 'other-user', 'status': 'active'},
          fetchedAt: now,
          expectedUserId: 'u1',
        ),
        throwsA(isA<MalformedEntitlementException>()),
      );
    });
  });

  group('PlusEntitlementService lifecycle and error handling', () {
    test('signed-out state is signedOut and not Plus active', () async {
      final service = PlusEntitlementService(
        provider: _FakeEntitlementProvider(),
      );
      addTearDown(service.dispose);

      expect(service.snapshot.state, EntitlementStateKind.signedOut);
      expect(service.isPlusActive, isFalse);

      final refreshed = await service.refresh(userId: null);
      expect(refreshed.state, EntitlementStateKind.signedOut);
      expect(service.isPlusActive, isFalse);
    });

    test('emits loading state while refresh is in flight', () async {
      final completer = Completer<EntitlementSnapshot?>();
      final provider = _FakeEntitlementProvider()
        ..onFetch = (_) => completer.future;
      final service = PlusEntitlementService(provider: provider);
      addTearDown(service.dispose);

      final states = <EntitlementStateKind>[];
      service.addListener(() => states.add(service.snapshot.state));

      final future = service.refresh(userId: 'user-1');
      expect(service.snapshot.state, EntitlementStateKind.loading);
      expect(service.isRefreshing, isTrue);

      completer.complete(
        EntitlementSnapshot.free(
          userId: 'user-1',
          fetchedAt: DateTime.utc(2026, 12, 20),
        ),
      );
      await future;

      expect(states, contains(EntitlementStateKind.loading));
      expect(service.snapshot.state, EntitlementStateKind.free);
      expect(service.isRefreshing, isFalse);
    });

    test(
      'network and backend failures produce error state without cache',
      () async {
        final provider = _FakeEntitlementProvider()
          ..onFetch = (_) async => throw const SocketException('Offline');
        final service = PlusEntitlementService(provider: provider);
        addTearDown(service.dispose);

        await service.refresh(userId: 'user-1');
        expect(service.snapshot.state, EntitlementStateKind.error);
        expect(service.snapshot.errorMessage, isNotEmpty);
        expect(service.isPlusActive, isFalse);

        provider.onFetch = (_) async =>
            throw const PostgrestException(message: 'Server error');
        await service.refresh(userId: 'user-1');
        expect(service.snapshot.state, EntitlementStateKind.error);
        expect(
          service.snapshot.errorMessage,
          'Unable to verify entitlement right now.',
        );
        expect(service.isPlusActive, isFalse);
      },
    );

    test(
      'malformed backend response produces error state and is not cached',
      () async {
        final cache = MemoryEntitlementCacheStore();
        final provider = _FakeEntitlementProvider()
          ..onFetch = (_) async =>
              throw const MalformedEntitlementException('Invalid status');
        final service = PlusEntitlementService(
          provider: provider,
          cache: cache,
        );
        addTearDown(service.dispose);

        await service.refresh(userId: 'user-1');
        expect(service.snapshot.state, EntitlementStateKind.error);
        expect(service.isPlusActive, isFalse);
        expect(await cache.read('user-1'), isNull);
      },
    );

    test('unknown backend status stays unknown and is not cached', () async {
      final cache = MemoryEntitlementCacheStore();
      final now = DateTime.utc(2026, 12, 20, 12, 0);
      final provider = _FakeEntitlementProvider()
        ..onFetch = (uid) async => EntitlementSnapshot.fromRow({
          'user_id': uid,
          'status': 'unrecognized_value',
        }, fetchedAt: now);
      final service = PlusEntitlementService(
        provider: provider,
        cache: cache,
        now: () => now,
      );
      addTearDown(service.dispose);

      await service.refresh(userId: 'user-1');
      expect(service.snapshot.state, EntitlementStateKind.unknown);
      expect(service.isPlusActive, isFalse);
      expect(await cache.read('user-1'), isNull);
    });
  });

  group('Persistent SharedPreferencesEntitlementCacheStore', () {
    test(
      'persists across service recreation and restores offline within 72h TTL',
      () async {
        var now = DateTime.utc(2026, 12, 20, 12, 0);
        final provider1 = _FakeEntitlementProvider()
          ..onFetch = (uid) async => EntitlementSnapshot(
            state: EntitlementStateKind.plus,
            userId: uid,
            status: EntitlementStatus.active,
            planCode: 'plus_lifetime',
            fetchedAt: now,
          );

        final service1 = PlusEntitlementService(
          provider: provider1,
          now: () => now,
        );
        await service1.refresh(userId: 'user-1');
        expect(service1.isPlusActive, isTrue);
        service1.dispose();

        // Simulate app restart 24 hours later while offline.
        now = now.add(const Duration(hours: 24));
        final offlineProvider = _FakeEntitlementProvider()
          ..onFetch = (_) async => throw TimeoutException('Offline');
        final service2 = PlusEntitlementService(
          provider: offlineProvider,
          now: () => now,
        );
        addTearDown(service2.dispose);

        await service2.refresh(userId: 'user-1');
        expect(service2.snapshot.state, EntitlementStateKind.plus);
        expect(service2.snapshot.source, EntitlementSource.cache);
        expect(service2.isPlusActive, isTrue);

        // Advance past 72h TTL while still offline -> expires to error, no Plus.
        now = now.add(const Duration(hours: 49));
        expect(service2.isPlusActive, isFalse);
        await service2.refresh(userId: 'user-1');
        expect(service2.snapshot.state, EntitlementStateKind.error);
        expect(service2.isPlusActive, isFalse);
      },
    );

    test(
      'persists confirmed Free offline and updates on reconnection',
      () async {
        var now = DateTime.utc(2026, 12, 20, 12, 0);
        final provider = _FakeEntitlementProvider()
          ..onFetch = (uid) async =>
              EntitlementSnapshot.free(userId: uid, fetchedAt: now);

        final service = PlusEntitlementService(
          provider: provider,
          now: () => now,
        );
        addTearDown(service.dispose);
        await service.refresh(userId: 'user-1');
        expect(service.snapshot.state, EntitlementStateKind.free);
        expect(service.snapshot.source, EntitlementSource.backend);

        // Offline within TTL uses cached Free.
        now = now.add(const Duration(hours: 12));
        provider.onFetch = (_) async => throw TimeoutException('Offline');
        await service.refresh(userId: 'user-1');
        expect(service.snapshot.state, EntitlementStateKind.free);
        expect(service.snapshot.source, EntitlementSource.cache);
        expect(service.isPlusActive, isFalse);

        // Reconnection refreshes from backend and detects revocation if any.
        provider.onFetch = (uid) async => EntitlementSnapshot(
          state: EntitlementStateKind.free,
          userId: uid,
          status: EntitlementStatus.revoked,
          source: EntitlementSource.backend,
          fetchedAt: now,
        );
        await service.refresh(userId: 'user-1');
        expect(service.snapshot.status, EntitlementStatus.revoked);
        expect(service.snapshot.source, EntitlementSource.backend);
        expect(service.isPlusActive, isFalse);
      },
    );

    test(
      'rejects corrupted JSON, unsupported schema version, and wrong user id',
      () async {
        final store = SharedPreferencesEntitlementCacheStore();
        final prefs = await SharedPreferences.getInstance();

        await prefs.setString('entitlement_cache_v1_user-1', '{bad-json');
        expect(await store.read('user-1'), isNull);
        expect(prefs.getString('entitlement_cache_v1_user-1'), isNull);

        await prefs.setString(
          'entitlement_cache_v1_user-1',
          '{"v":99,"user_id":"user-1","status":"active","fetched_at":"2026-12-20T12:00:00Z"}',
        );
        expect(await store.read('user-1'), isNull);

        await prefs.setString(
          'entitlement_cache_v1_user-2',
          '{"v":1,"user_id":"user-1","status":"active","fetched_at":"2026-12-20T12:00:00Z"}',
        );
        expect(await store.read('user-2'), isNull);
      },
    );

    test(
      'isolates caches between Account A and Account B and supports per-user clear',
      () async {
        final now = DateTime.utc(2026, 12, 20, 12, 0);
        final store = SharedPreferencesEntitlementCacheStore();

        await store.write(
          EntitlementSnapshot(
            state: EntitlementStateKind.plus,
            userId: 'user-a',
            status: EntitlementStatus.active,
            fetchedAt: now,
          ),
        );
        await store.write(
          EntitlementSnapshot.free(userId: 'user-b', fetchedAt: now),
        );

        expect((await store.read('user-a'))?.status, EntitlementStatus.active);
        expect((await store.read('user-b'))?.status, EntitlementStatus.free);

        await store.clearForUser('user-a');
        expect(await store.read('user-a'), isNull);
        expect((await store.read('user-b'))?.status, EntitlementStatus.free);
      },
    );

    test('storage read and write failures never crash or grant Plus', () async {
      final now = DateTime.utc(2026, 12, 20, 12, 0);
      final provider = _FakeEntitlementProvider()
        ..onFetch = (_) async => throw TimeoutException('Offline');
      final service = PlusEntitlementService(
        provider: provider,
        cache: _FailingCacheStore(),
        now: () => now,
      );
      addTearDown(service.dispose);

      await service.refresh(userId: 'user-1');
      expect(service.snapshot.state, EntitlementStateKind.error);
      expect(service.isPlusActive, isFalse);

      // Write failure on active response also never throws.
      provider.onFetch = (uid) async => EntitlementSnapshot(
        state: EntitlementStateKind.plus,
        userId: uid,
        status: EntitlementStatus.active,
        fetchedAt: now,
      );
      await service.refresh(userId: 'user-1');
      expect(service.isPlusActive, isTrue);
    });
  });

  test('FeatureAccessService respects enforceGating and Plus status', () async {
    final now = DateTime.utc(2026, 12, 19, 12, 0);
    final provider = _FakeEntitlementProvider()
      ..onFetch = (uid) async =>
          EntitlementSnapshot.free(userId: uid, fetchedAt: now);

    final entitlement = PlusEntitlementService(
      provider: provider,
      now: () => now,
    );
    addTearDown(entitlement.dispose);

    final unlockedGate = FeatureAccessService(entitlementService: entitlement);
    expect(unlockedGate.canAccess(PlusFeature.customClockFont), isTrue);
    expect(unlockedGate.requiresPlus(PlusFeature.customClockFont), isFalse);

    final enforcedGate = FeatureAccessService(
      entitlementService: entitlement,
      enforceGating: true,
    );
    await entitlement.refresh(userId: 'user-1');
    expect(enforcedGate.canAccess(PlusFeature.additionalDateFormats), isFalse);
    expect(
      enforcedGate.requiresPlus(PlusFeature.additionalDateFormats),
      isTrue,
    );
    expect(enforcedGate.canAccess(PlusFeature.additionalClockLayouts), isFalse);
    expect(
      enforcedGate.requiresPlus(PlusFeature.additionalClockLayouts),
      isTrue,
    );
    expect(enforcedGate.canAccess(PlusFeature.customAppFont), isTrue);
    expect(enforcedGate.requiresPlus(PlusFeature.customAppFont), isFalse);

    provider.onFetch = (uid) async => EntitlementSnapshot(
      state: EntitlementStateKind.plus,
      userId: uid,
      status: EntitlementStatus.active,
      fetchedAt: now,
    );
    await entitlement.refresh(userId: 'user-1');
    expect(enforcedGate.canAccess(PlusFeature.additionalDateFormats), isTrue);
    expect(
      enforcedGate.requiresPlus(PlusFeature.additionalDateFormats),
      isFalse,
    );
  });

  test('UnconfiguredBillingService never grants Plus', () async {
    const billing = UnconfiguredBillingService();
    expect(billing.isAvailable, isFalse);

    final purchase = await billing.startPurchase(planCode: 'plus_lifetime');
    expect(purchase.outcome, BillingOutcome.unavailable);

    final restore = await billing.restorePurchases();
    expect(restore.outcome, BillingOutcome.unavailable);
  });

  test(
    'concurrent refresh calls for the same user reuse the in-flight request',
    () async {
      final now = DateTime.utc(2026, 12, 20, 12, 0);
      final completer = Completer<EntitlementSnapshot?>();
      var callCount = 0;
      final provider = _FakeEntitlementProvider()
        ..onFetch = (uid) {
          callCount += 1;
          return completer.future;
        };

      final service = PlusEntitlementService(
        provider: provider,
        cache: MemoryEntitlementCacheStore(),
        now: () => now,
      );
      addTearDown(service.dispose);

      final first = service.refresh(userId: 'user-1');
      final second = service.refresh(userId: 'user-1');
      expect(callCount, 1);

      completer.complete(
        EntitlementSnapshot(
          state: EntitlementStateKind.plus,
          userId: 'user-1',
          status: EntitlementStatus.active,
          fetchedAt: now,
        ),
      );
      final results = await Future.wait([first, second]);
      expect(callCount, 1);
      expect(results.first.status, EntitlementStatus.active);
      expect(results.last.status, EntitlementStatus.active);
    },
  );
}

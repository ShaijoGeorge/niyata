import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:niyata/app/app_config.dart';
import 'package:niyata/services/auth_entitlement_coordinator.dart';
import 'package:niyata/services/auth_service.dart';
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

  Future<void> dispose() => _controller.close();
}

class _ControlledEntitlementProvider implements EntitlementProvider {
  final List<String> requestedUserIds = [];
  Future<EntitlementSnapshot?> Function(String userId)? onFetch;

  @override
  Future<EntitlementSnapshot?> fetchEntitlement({required String userId}) {
    requestedUserIds.add(userId);
    final handler = onFetch;
    if (handler == null) {
      return Future.value(
        EntitlementSnapshot.free(
          userId: userId,
          fetchedAt: DateTime.utc(2026, 12, 20),
        ),
      );
    }
    return handler(userId);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  const config = AppConfig(
    supabaseUrl: 'https://example.supabase.co',
    supabaseAnonKey: 'anon-key',
    googleWebClientId: 'web-client-id',
  );
  const userA = NiyataUser(id: 'user-a', email: 'a@example.com');
  const userB = NiyataUser(id: 'user-b', email: 'b@example.com');

  test(
    'initial signed-out state keeps entitlement unknown and skips fetch',
    () async {
      final supabaseAuth = _FakeSupabaseAuth();
      final auth = AuthService(
        config: config,
        googleProvider: _NoopGoogleProvider(),
        supabaseAuth: supabaseAuth,
      );
      final provider = _ControlledEntitlementProvider();
      final entitlement = PlusEntitlementService(provider: provider);
      final coordinator = AuthEntitlementCoordinator(
        authService: auth,
        entitlementService: entitlement,
      );
      addTearDown(() async {
        coordinator.dispose();
        entitlement.dispose();
        auth.dispose();
        await supabaseAuth.dispose();
      });

      await Future<void>.delayed(Duration.zero);

      expect(provider.requestedUserIds, isEmpty);
      expect(entitlement.snapshot.status, EntitlementStatus.unknown);
      expect(entitlement.isPlusActive, isFalse);
    },
  );

  test(
    'initial session restoration immediately triggers entitlement refresh',
    () async {
      final supabaseAuth = _FakeSupabaseAuth()..user = userA;
      final auth = AuthService(
        config: config,
        googleProvider: _NoopGoogleProvider(),
        supabaseAuth: supabaseAuth,
      );
      final provider = _ControlledEntitlementProvider()
        ..onFetch = (uid) async => EntitlementSnapshot(
          state: EntitlementStateKind.plus,
          userId: uid,
          status: EntitlementStatus.active,
          planCode: 'plus_lifetime',
          fetchedAt: DateTime.utc(2026, 12, 20),
        );
      final entitlement = PlusEntitlementService(
        provider: provider,
        now: () => DateTime.utc(2026, 12, 20),
      );
      final coordinator = AuthEntitlementCoordinator(
        authService: auth,
        entitlementService: entitlement,
      );
      addTearDown(() async {
        coordinator.dispose();
        entitlement.dispose();
        auth.dispose();
        await supabaseAuth.dispose();
      });

      await Future<void>.delayed(Duration.zero);

      expect(provider.requestedUserIds, ['user-a']);
      expect(entitlement.snapshot.userId, 'user-a');
      expect(entitlement.isPlusActive, isTrue);
    },
  );

  test(
    'sign-in refreshes entitlement and sign-out clears state and cache',
    () async {
      final supabaseAuth = _FakeSupabaseAuth();
      final auth = AuthService(
        config: config,
        googleProvider: _NoopGoogleProvider(),
        supabaseAuth: supabaseAuth,
      );
      final cache = MemoryEntitlementCacheStore();
      final provider = _ControlledEntitlementProvider()
        ..onFetch = (uid) async => EntitlementSnapshot(
          state: EntitlementStateKind.plus,
          userId: uid,
          status: EntitlementStatus.active,
          fetchedAt: DateTime.utc(2026, 12, 20),
        );
      final entitlement = PlusEntitlementService(
        provider: provider,
        cache: cache,
        now: () => DateTime.utc(2026, 12, 20),
      );
      final coordinator = AuthEntitlementCoordinator(
        authService: auth,
        entitlementService: entitlement,
      );
      addTearDown(() async {
        coordinator.dispose();
        entitlement.dispose();
        auth.dispose();
        await supabaseAuth.dispose();
      });

      supabaseAuth.emit(userA);
      await Future<void>.delayed(Duration.zero);

      expect(entitlement.isPlusActive, isTrue);
      expect(await cache.read('user-a'), isNotNull);

      await auth.signOut();
      await Future<void>.delayed(Duration.zero);

      expect(entitlement.isPlusActive, isFalse);
      expect(entitlement.snapshot.state, EntitlementStateKind.signedOut);
      expect(entitlement.snapshot.status, EntitlementStatus.unknown);
      expect(entitlement.snapshot.userId, isNull);
    },
  );

  test(
    'account switching from Plus user A to Free user B clears A state',
    () async {
      final supabaseAuth = _FakeSupabaseAuth()..user = userA;
      final auth = AuthService(
        config: config,
        googleProvider: _NoopGoogleProvider(),
        supabaseAuth: supabaseAuth,
      );
      final cache = MemoryEntitlementCacheStore();
      final provider = _ControlledEntitlementProvider()
        ..onFetch = (uid) async => EntitlementSnapshot(
          state: uid == 'user-a'
              ? EntitlementStateKind.plus
              : EntitlementStateKind.free,
          userId: uid,
          status: uid == 'user-a'
              ? EntitlementStatus.active
              : EntitlementStatus.free,
          fetchedAt: DateTime.utc(2026, 12, 20),
        );
      final entitlement = PlusEntitlementService(
        provider: provider,
        cache: cache,
        now: () => DateTime.utc(2026, 12, 20),
      );
      final coordinator = AuthEntitlementCoordinator(
        authService: auth,
        entitlementService: entitlement,
      );
      addTearDown(() async {
        coordinator.dispose();
        entitlement.dispose();
        auth.dispose();
        await supabaseAuth.dispose();
      });

      await Future<void>.delayed(Duration.zero);
      expect(entitlement.isPlusActive, isTrue);

      supabaseAuth.emit(userB);
      await Future<void>.delayed(Duration.zero);

      expect(provider.requestedUserIds, ['user-a', 'user-b']);
      expect(entitlement.snapshot.userId, 'user-b');
      expect(entitlement.snapshot.status, EntitlementStatus.free);
      expect(entitlement.isPlusActive, isFalse);
      expect((await cache.read('user-b'))?.status, EntitlementStatus.free);
    },
  );

  test(
    'late response for Account A never overwrites Account B state or cache',
    () async {
      final supabaseAuth = _FakeSupabaseAuth();
      final auth = AuthService(
        config: config,
        googleProvider: _NoopGoogleProvider(),
        supabaseAuth: supabaseAuth,
      );
      final cache = MemoryEntitlementCacheStore();
      final completerA = Completer<EntitlementSnapshot?>();
      final completerB = Completer<EntitlementSnapshot?>();

      final provider = _ControlledEntitlementProvider()
        ..onFetch = (uid) {
          if (uid == 'user-a') return completerA.future;
          return completerB.future;
        };

      final entitlement = PlusEntitlementService(
        provider: provider,
        cache: cache,
        now: () => DateTime.utc(2026, 12, 20),
      );
      final coordinator = AuthEntitlementCoordinator(
        authService: auth,
        entitlementService: entitlement,
      );
      addTearDown(() async {
        coordinator.dispose();
        entitlement.dispose();
        auth.dispose();
        await supabaseAuth.dispose();
      });

      // Account A signs in and request A starts.
      supabaseAuth.emit(userA);
      await Future<void>.delayed(Duration.zero);
      expect(provider.requestedUserIds, ['user-a']);

      // Account A signs out, then Account B signs in before A completes.
      await auth.signOut();
      supabaseAuth.emit(userB);
      await Future<void>.delayed(Duration.zero);
      expect(provider.requestedUserIds, ['user-a', 'user-b']);

      // B completes first with Free.
      completerB.complete(
        EntitlementSnapshot.free(
          userId: 'user-b',
          fetchedAt: DateTime.utc(2026, 12, 20),
        ),
      );
      await Future<void>.delayed(Duration.zero);

      expect(entitlement.snapshot.userId, 'user-b');
      expect(entitlement.snapshot.status, EntitlementStatus.free);
      expect(entitlement.isPlusActive, isFalse);

      // Late response for A arrives with active Plus: must be ignored.
      completerA.complete(
        EntitlementSnapshot(
          state: EntitlementStateKind.plus,
          userId: 'user-a',
          status: EntitlementStatus.active,
          planCode: 'plus_lifetime',
          fetchedAt: DateTime.utc(2026, 12, 20),
        ),
      );
      await Future<void>.delayed(Duration.zero);

      expect(entitlement.snapshot.userId, 'user-b');
      expect(entitlement.snapshot.status, EntitlementStatus.free);
      expect(entitlement.isPlusActive, isFalse);
      expect((await cache.read('user-b'))?.status, EntitlementStatus.free);
    },
  );

  test('late response cannot restore Plus or cache after sign-out', () async {
    final supabaseAuth = _FakeSupabaseAuth();
    final auth = AuthService(
      config: config,
      googleProvider: _NoopGoogleProvider(),
      supabaseAuth: supabaseAuth,
    );
    final cache = MemoryEntitlementCacheStore();
    final completerA = Completer<EntitlementSnapshot?>();
    final provider = _ControlledEntitlementProvider()
      ..onFetch = (_) => completerA.future;

    final entitlement = PlusEntitlementService(
      provider: provider,
      cache: cache,
      now: () => DateTime.utc(2026, 12, 20),
    );
    final coordinator = AuthEntitlementCoordinator(
      authService: auth,
      entitlementService: entitlement,
    );
    addTearDown(() async {
      coordinator.dispose();
      entitlement.dispose();
      auth.dispose();
      await supabaseAuth.dispose();
    });

    supabaseAuth.emit(userA);
    await Future<void>.delayed(Duration.zero);

    await auth.signOut();
    await Future<void>.delayed(Duration.zero);

    completerA.complete(
      EntitlementSnapshot(
        state: EntitlementStateKind.plus,
        userId: 'user-a',
        status: EntitlementStatus.active,
        fetchedAt: DateTime.utc(2026, 12, 20),
      ),
    );
    await Future<void>.delayed(Duration.zero);

    expect(entitlement.isPlusActive, isFalse);
    expect(entitlement.snapshot.status, EntitlementStatus.unknown);
    expect(entitlement.snapshot.userId, isNull);
    expect(await cache.read('user-a'), isNull);
  });

  test(
    'repeated auth events for the same user do not trigger duplicate fetches',
    () async {
      final supabaseAuth = _FakeSupabaseAuth();
      final auth = AuthService(
        config: config,
        googleProvider: _NoopGoogleProvider(),
        supabaseAuth: supabaseAuth,
      );
      final provider = _ControlledEntitlementProvider();
      final entitlement = PlusEntitlementService(provider: provider);
      final coordinator = AuthEntitlementCoordinator(
        authService: auth,
        entitlementService: entitlement,
      );
      addTearDown(() async {
        coordinator.dispose();
        entitlement.dispose();
        auth.dispose();
        await supabaseAuth.dispose();
      });

      supabaseAuth.emit(userA);
      await Future<void>.delayed(Duration.zero);
      supabaseAuth.emit(userA);
      await Future<void>.delayed(Duration.zero);
      supabaseAuth.emit(userA);
      await Future<void>.delayed(Duration.zero);

      expect(provider.requestedUserIds, ['user-a']);
    },
  );

  test('dispose removes AuthService listener', () async {
    final supabaseAuth = _FakeSupabaseAuth();
    final auth = AuthService(
      config: config,
      googleProvider: _NoopGoogleProvider(),
      supabaseAuth: supabaseAuth,
    );
    final provider = _ControlledEntitlementProvider();
    final entitlement = PlusEntitlementService(provider: provider);
    final coordinator = AuthEntitlementCoordinator(
      authService: auth,
      entitlementService: entitlement,
    );
    addTearDown(() async {
      entitlement.dispose();
      auth.dispose();
      await supabaseAuth.dispose();
    });

    coordinator.dispose();

    supabaseAuth.emit(userA);
    await Future<void>.delayed(Duration.zero);

    expect(provider.requestedUserIds, isEmpty);
  });

  test(
    'refreshIfDue throttles fresh backend state and refreshes stale or cached state on resume',
    () async {
      var now = DateTime.utc(2026, 12, 20, 12, 0);
      final supabaseAuth = _FakeSupabaseAuth()..user = userA;
      final auth = AuthService(
        config: config,
        googleProvider: _NoopGoogleProvider(),
        supabaseAuth: supabaseAuth,
      );
      final provider = _ControlledEntitlementProvider()
        ..onFetch = (uid) async => EntitlementSnapshot(
          state: EntitlementStateKind.plus,
          userId: uid,
          status: EntitlementStatus.active,
          source: EntitlementSource.backend,
          fetchedAt: now,
        );
      final entitlement = PlusEntitlementService(
        provider: provider,
        now: () => now,
      );
      final coordinator = AuthEntitlementCoordinator(
        authService: auth,
        entitlementService: entitlement,
      );
      addTearDown(() async {
        coordinator.dispose();
        entitlement.dispose();
        auth.dispose();
        await supabaseAuth.dispose();
      });

      await Future<void>.delayed(Duration.zero);
      expect(provider.requestedUserIds, ['user-a']);

      // Resume 1 hour later -> fresh backend snapshot, throttled.
      now = now.add(const Duration(hours: 1));
      await coordinator.refreshIfDue();
      expect(provider.requestedUserIds, ['user-a']);

      // Resume 6 hours later -> stale, triggers backend refresh.
      now = now.add(const Duration(hours: 5));
      await coordinator.refreshIfDue();
      expect(provider.requestedUserIds, ['user-a', 'user-a']);
    },
  );

  test(
    'refreshIfDue throttles fresh backend state and refreshes stale or cached state on resume',
    () async {
      var now = DateTime.utc(2026, 12, 20, 12, 0);
      final supabaseAuth = _FakeSupabaseAuth()..user = userA;
      final auth = AuthService(
        config: config,
        googleProvider: _NoopGoogleProvider(),
        supabaseAuth: supabaseAuth,
      );
      final provider = _ControlledEntitlementProvider()
        ..onFetch = (uid) async => EntitlementSnapshot(
          state: EntitlementStateKind.plus,
          userId: uid,
          status: EntitlementStatus.active,
          source: EntitlementSource.backend,
          fetchedAt: now,
        );
      final entitlement = PlusEntitlementService(
        provider: provider,
        now: () => now,
      );
      final coordinator = AuthEntitlementCoordinator(
        authService: auth,
        entitlementService: entitlement,
      );
      addTearDown(() async {
        coordinator.dispose();
        entitlement.dispose();
        auth.dispose();
        await supabaseAuth.dispose();
      });

      await Future<void>.delayed(Duration.zero);
      expect(provider.requestedUserIds, ['user-a']);

      // Resume 1 hour later -> fresh backend snapshot, throttled.
      now = now.add(const Duration(hours: 1));
      await coordinator.refreshIfDue();
      expect(provider.requestedUserIds, ['user-a']);

      // Resume 6 hours later -> stale, triggers backend refresh.
      now = now.add(const Duration(hours: 5));
      await coordinator.refreshIfDue();
      expect(provider.requestedUserIds, ['user-a', 'user-a']);
    },
  );

  testWidgets(
    'continuous foreground session schedules single delayed refresh at 6h threshold',
    (WidgetTester tester) async {
      var now = DateTime.utc(2026, 12, 20, 12, 0);
      final supabaseAuth = _FakeSupabaseAuth()..user = userA;
      final auth = AuthService(
        config: config,
        googleProvider: _NoopGoogleProvider(),
        supabaseAuth: supabaseAuth,
      );
      final provider = _ControlledEntitlementProvider()
        ..onFetch = (uid) async => EntitlementSnapshot(
          state: EntitlementStateKind.plus,
          userId: uid,
          status: EntitlementStatus.active,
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
      addTearDown(() async {
        coordinator.dispose();
        entitlement.dispose();
        auth.dispose();
        await supabaseAuth.dispose();
      });

      await tester.pump();
      expect(provider.requestedUserIds, ['user-a']);

      // Advance 5h 59m: no refresh yet.
      now = now.add(const Duration(hours: 5, minutes: 59));
      await tester.pump(const Duration(hours: 5, minutes: 59));
      expect(provider.requestedUserIds, ['user-a']);

      // Cross 6h threshold: single delayed refresh fires.
      now = now.add(const Duration(minutes: 1));
      await tester.pump(const Duration(minutes: 1));
      expect(provider.requestedUserIds, ['user-a', 'user-a']);
    },
  );

  testWidgets(
    'continuous foreground session schedules single delayed refresh at 6h threshold',
    (WidgetTester tester) async {
      var now = DateTime.utc(2026, 12, 20, 12, 0);
      final supabaseAuth = _FakeSupabaseAuth()..user = userA;
      final auth = AuthService(
        config: config,
        googleProvider: _NoopGoogleProvider(),
        supabaseAuth: supabaseAuth,
      );
      final provider = _ControlledEntitlementProvider()
        ..onFetch = (uid) async => EntitlementSnapshot(
          state: EntitlementStateKind.plus,
          userId: uid,
          status: EntitlementStatus.active,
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
      addTearDown(() async {
        coordinator.dispose();
        entitlement.dispose();
        auth.dispose();
        await supabaseAuth.dispose();
      });

      await tester.pump();
      expect(provider.requestedUserIds, ['user-a']);

      // Advance 5h 59m: no refresh yet.
      now = now.add(const Duration(hours: 5, minutes: 59));
      await tester.pump(const Duration(hours: 5, minutes: 59));
      expect(provider.requestedUserIds, ['user-a']);

      // Cross 6h threshold: single delayed refresh fires.
      now = now.add(const Duration(minutes: 1));
      await tester.pump(const Duration(minutes: 1));
      expect(provider.requestedUserIds, ['user-a', 'user-a']);
    },
  );
}

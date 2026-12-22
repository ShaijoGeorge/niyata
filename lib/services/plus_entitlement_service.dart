import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'supabase_service.dart';

/// Backend entitlement status values stored in `public.entitlements`.
enum EntitlementStatus { unknown, free, active, expired, revoked }

/// Client-side entitlement lifecycle and access state.
enum EntitlementStateKind { signedOut, loading, unknown, free, plus, error }

/// Origin of the current entitlement snapshot.
enum EntitlementSource { none, backend, cache }

/// Exception thrown when an authoritative backend response is malformed.
class MalformedEntitlementException implements Exception {
  final String message;
  const MalformedEntitlementException(this.message);

  @override
  String toString() => 'MalformedEntitlementException: $message';
}

/// Immutable entitlement snapshot with source, freshness, and error metadata.
@immutable
class EntitlementSnapshot {
  final EntitlementStateKind state;
  final String? userId;
  final EntitlementStatus status;
  final EntitlementSource source;
  final String? planCode;
  final DateTime? expiresAt;
  final DateTime? fetchedAt;
  final String? errorMessage;

  const EntitlementSnapshot({
    required this.state,
    this.userId,
    required this.status,
    this.source = EntitlementSource.none,
    this.planCode,
    this.expiresAt,
    this.fetchedAt,
    this.errorMessage,
  });

  const EntitlementSnapshot.signedOut()
    : this(
        state: EntitlementStateKind.signedOut,
        status: EntitlementStatus.unknown,
        source: EntitlementSource.none,
      );

  const EntitlementSnapshot.loading({required String userId})
    : this(
        state: EntitlementStateKind.loading,
        userId: userId,
        status: EntitlementStatus.unknown,
        source: EntitlementSource.none,
      );

  const EntitlementSnapshot.unknown({String? userId})
    : this(
        state: EntitlementStateKind.unknown,
        userId: userId,
        status: EntitlementStatus.unknown,
        source: EntitlementSource.none,
      );

  const EntitlementSnapshot.free({
    String? userId,
    DateTime? fetchedAt,
    EntitlementSource source = EntitlementSource.backend,
    EntitlementStatus status = EntitlementStatus.free,
  }) : this(
         state: EntitlementStateKind.free,
         userId: userId,
         status: status,
         source: source,
         fetchedAt: fetchedAt,
       );

  const EntitlementSnapshot.error({
    required String userId,
    required String errorMessage,
    EntitlementStatus status = EntitlementStatus.unknown,
  }) : this(
         state: EntitlementStateKind.error,
         userId: userId,
         status: status,
         source: EntitlementSource.none,
         errorMessage: errorMessage,
       );

  EntitlementSnapshot copyWith({
    EntitlementStateKind? state,
    String? userId,
    EntitlementStatus? status,
    EntitlementSource? source,
    String? planCode,
    DateTime? expiresAt,
    DateTime? fetchedAt,
    String? errorMessage,
  }) {
    return EntitlementSnapshot(
      state: state ?? this.state,
      userId: userId ?? this.userId,
      status: status ?? this.status,
      source: source ?? this.source,
      planCode: planCode ?? this.planCode,
      expiresAt: expiresAt ?? this.expiresAt,
      fetchedAt: fetchedAt ?? this.fetchedAt,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }

  /// Whether this entitlement is currently active relative to [now].
  bool isActiveAt(DateTime now) {
    if (state != EntitlementStateKind.plus) return false;
    if (status != EntitlementStatus.active) return false;
    final expiry = expiresAt;
    if (expiry != null && !expiry.isAfter(now)) return false;
    return true;
  }

  /// Whether a cached snapshot is still within the allowed offline grace window.
  bool isCacheValidAt(DateTime now, Duration maxAge) {
    final fetched = fetchedAt;
    if (fetched == null) return false;
    final age = now.difference(fetched);
    if (age.isNegative || age > maxAge) return false;
    final expiry = expiresAt;
    if (expiry != null && !expiry.isAfter(now)) return false;
    return true;
  }

  /// Parses a row returned by Supabase `public.entitlements`.
  ///
  /// Unrecognized backend status values map to [EntitlementStateKind.unknown]
  /// and never silently become Free or Plus. Malformed field types throw
  /// [MalformedEntitlementException].
  factory EntitlementSnapshot.fromRow(
    Map<String, dynamic> row, {
    required DateTime fetchedAt,
    String? expectedUserId,
  }) {
    final rawUserId = row['user_id'];
    if (rawUserId != null && rawUserId is! String) {
      throw const MalformedEntitlementException('Invalid user_id type.');
    }
    final userId = rawUserId as String? ?? expectedUserId;
    if (expectedUserId != null &&
        rawUserId is String &&
        rawUserId != expectedUserId) {
      throw const MalformedEntitlementException(
        'Entitlement user_id mismatch.',
      );
    }

    final rawStatus = row['status'];
    if (rawStatus is! String) {
      throw const MalformedEntitlementException('Missing or invalid status.');
    }

    final rawPlanCode = row['plan_code'];
    if (rawPlanCode != null && rawPlanCode is! String) {
      throw const MalformedEntitlementException('Invalid plan_code type.');
    }

    final rawExpiry = row['expires_at'];
    DateTime? expiresAt;
    if (rawExpiry != null) {
      if (rawExpiry is! String) {
        throw const MalformedEntitlementException('Invalid expires_at type.');
      }
      expiresAt = DateTime.tryParse(rawExpiry)?.toUtc();
      if (expiresAt == null) {
        throw const MalformedEntitlementException(
          'Unparseable expires_at timestamp.',
        );
      }
    }

    final EntitlementStatus status;
    final EntitlementStateKind state;

    switch (rawStatus) {
      case 'active':
        status = EntitlementStatus.active;
        final isExpired = expiresAt != null && !expiresAt.isAfter(fetchedAt);
        state = isExpired
            ? EntitlementStateKind.free
            : EntitlementStateKind.plus;
      case 'free':
        status = EntitlementStatus.free;
        state = EntitlementStateKind.free;
      case 'expired':
        status = EntitlementStatus.expired;
        state = EntitlementStateKind.free;
      case 'revoked':
        status = EntitlementStatus.revoked;
        state = EntitlementStateKind.free;
      default:
        status = EntitlementStatus.unknown;
        state = EntitlementStateKind.unknown;
    }

    return EntitlementSnapshot(
      state: state,
      userId: userId,
      status: status,
      source: EntitlementSource.backend,
      planCode: rawPlanCode as String?,
      expiresAt: expiresAt,
      fetchedAt: fetchedAt,
    );
  }
}

/// Fetches authoritative Plus entitlement status from the backend.
abstract class EntitlementProvider {
  Future<EntitlementSnapshot?> fetchEntitlement({required String userId});
}

/// Default provider reading the caller's own row from Supabase `entitlements`.
class SupabaseEntitlementProvider implements EntitlementProvider {
  final DateTime Function() _now;
  static const Duration _timeout = Duration(seconds: 8);

  SupabaseEntitlementProvider({DateTime Function()? now})
    : _now = now ?? DateTime.now;

  @override
  Future<EntitlementSnapshot?> fetchEntitlement({
    required String userId,
  }) async {
    final client = SupabaseService.client;
    if (client == null) return null;

    final row = await client
        .from('entitlements')
        .select('user_id, status, plan_code, expires_at')
        .eq('user_id', userId)
        .maybeSingle()
        .timeout(_timeout);

    final nowUtc = _now().toUtc();
    if (row == null) {
      return EntitlementSnapshot.free(userId: userId, fetchedAt: nowUtc);
    }
    return EntitlementSnapshot.fromRow(
      row,
      fetchedAt: nowUtc,
      expectedUserId: userId,
    );
  }
}

/// Account-scoped cache interface for offline entitlement convenience snapshots.
///
/// A local cache is never proof of purchase and expires after
/// [PlusEntitlementService.cacheTtl].
abstract class EntitlementCacheStore {
  Future<EntitlementSnapshot?> read(String userId);
  Future<void> write(EntitlementSnapshot snapshot);
  Future<void> clearForUser(String userId);
  Future<void> clear();
}

/// In-memory cache store scoped by user ID for unit tests.
class MemoryEntitlementCacheStore implements EntitlementCacheStore {
  final Map<String, EntitlementSnapshot> _entries = {};

  @override
  Future<EntitlementSnapshot?> read(String userId) async {
    final current = _entries[userId];
    if (current == null || current.userId != userId) return null;
    return current;
  }

  @override
  Future<void> write(EntitlementSnapshot snapshot) async {
    final userId = snapshot.userId;
    if (userId == null || userId.isEmpty) return;
    _entries[userId] = snapshot;
  }

  @override
  Future<void> clearForUser(String userId) async {
    _entries.remove(userId);
  }

  @override
  Future<void> clear() async {
    _entries.clear();
  }
}

/// Persistent, account-scoped cache backed by [SharedPreferences].
///
/// Stores only minimal non-secret entitlement metadata keyed per Supabase user
/// ID. Corrupted entries or storage failures are discarded safely.
class SharedPreferencesEntitlementCacheStore implements EntitlementCacheStore {
  static const int schemaVersion = 1;
  static const String _keyPrefix = 'entitlement_cache_v1_';

  String _keyFor(String userId) => '$_keyPrefix$userId';

  @override
  Future<EntitlementSnapshot?> read(String userId) async {
    if (userId.isEmpty) return null;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_keyFor(userId));
      if (raw == null || raw.isEmpty) return null;

      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        await clearForUser(userId);
        return null;
      }

      if (decoded['v'] != schemaVersion) {
        await clearForUser(userId);
        return null;
      }

      final cachedUserId = decoded['user_id'];
      if (cachedUserId is! String || cachedUserId != userId) {
        await clearForUser(userId);
        return null;
      }

      final rawStatus = decoded['status'];
      final rawFetchedAt = decoded['fetched_at'];
      if (rawStatus is! String || rawFetchedAt is! String) {
        await clearForUser(userId);
        return null;
      }

      final fetchedAt = DateTime.tryParse(rawFetchedAt)?.toUtc();
      if (fetchedAt == null) {
        await clearForUser(userId);
        return null;
      }

      final rawPlanCode = decoded['plan_code'];
      if (rawPlanCode != null && rawPlanCode is! String) {
        await clearForUser(userId);
        return null;
      }

      DateTime? expiresAt;
      final rawExpiry = decoded['expires_at'];
      if (rawExpiry != null) {
        if (rawExpiry is! String) {
          await clearForUser(userId);
          return null;
        }
        expiresAt = DateTime.tryParse(rawExpiry)?.toUtc();
        if (expiresAt == null) {
          await clearForUser(userId);
          return null;
        }
      }

      final EntitlementStatus status;
      final EntitlementStateKind state;
      switch (rawStatus) {
        case 'active':
          status = EntitlementStatus.active;
          state = EntitlementStateKind.plus;
        case 'free':
          status = EntitlementStatus.free;
          state = EntitlementStateKind.free;
        case 'expired':
          status = EntitlementStatus.expired;
          state = EntitlementStateKind.free;
        case 'revoked':
          status = EntitlementStatus.revoked;
          state = EntitlementStateKind.free;
        default:
          await clearForUser(userId);
          return null;
      }

      return EntitlementSnapshot(
        state: state,
        userId: userId,
        status: status,
        source: EntitlementSource.cache,
        planCode: rawPlanCode as String?,
        expiresAt: expiresAt,
        fetchedAt: fetchedAt,
      );
    } on FormatException catch (e) {
      debugPrint('Corrupted entitlement cache discarded: $e');
      await clearForUser(userId);
      return null;
    } catch (e) {
      debugPrint('Entitlement cache read failed: $e');
      return null;
    }
  }

  @override
  Future<void> write(EntitlementSnapshot snapshot) async {
    final userId = snapshot.userId;
    final fetchedAt = snapshot.fetchedAt;
    if (userId == null || userId.isEmpty || fetchedAt == null) return;
    if (snapshot.status != EntitlementStatus.active &&
        snapshot.status != EntitlementStatus.free) {
      return;
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      final payload = jsonEncode({
        'v': schemaVersion,
        'user_id': userId,
        'status': snapshot.status.name,
        if (snapshot.planCode != null) 'plan_code': snapshot.planCode,
        if (snapshot.expiresAt != null)
          'expires_at': snapshot.expiresAt!.toUtc().toIso8601String(),
        'fetched_at': fetchedAt.toUtc().toIso8601String(),
      });
      await prefs.setString(_keyFor(userId), payload);
    } catch (e) {
      debugPrint('Entitlement cache write failed: $e');
    }
  }

  @override
  Future<void> clearForUser(String userId) async {
    if (userId.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_keyFor(userId));
    } catch (e) {
      debugPrint('Entitlement cache clear failed: $e');
    }
  }

  @override
  Future<void> clear() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final keys = prefs.getKeys().where((k) => k.startsWith(_keyPrefix));
      for (final key in keys.toList()) {
        await prefs.remove(key);
      }
    } catch (e) {
      debugPrint('Entitlement cache clearAll failed: $e');
    }
  }
}

/// Resolves and caches trusted backend Plus entitlement status.
///
/// Authentication alone never grants Plus access.
class PlusEntitlementService extends ChangeNotifier {
  /// Maximum age for an offline cached verification snapshot (72 hours).
  static const Duration defaultCacheTtl = Duration(hours: 72);

  final EntitlementProvider _provider;
  final EntitlementCacheStore _cache;
  final DateTime Function() _now;
  final Duration cacheTtl;

  EntitlementSnapshot _snapshot = const EntitlementSnapshot.signedOut();
  bool _isRefreshing = false;
  bool _isDisposed = false;
  int _requestGeneration = 0;
  String? _activeUserId;
  Future<EntitlementSnapshot>? _inFlightRefresh;
  String? _inFlightUserId;

  PlusEntitlementService({
    EntitlementProvider? provider,
    EntitlementCacheStore? cache,
    DateTime Function()? now,
    this.cacheTtl = defaultCacheTtl,
  }) : _provider = provider ?? SupabaseEntitlementProvider(now: now),
       _cache = cache ?? SharedPreferencesEntitlementCacheStore(),
       _now = now ?? DateTime.now;

  EntitlementSnapshot get snapshot => _snapshot;
  bool get isRefreshing => _isRefreshing;

  /// Whether Plus access is currently verified and within both backend expiry
  /// and the verification freshness window ([cacheTtl]).
  bool get isPlusActive {
    final nowUtc = _now().toUtc();
    if (!_snapshot.isActiveAt(nowUtc)) return false;
    if (!_snapshot.isCacheValidAt(nowUtc, cacheTtl)) {
      return false;
    }
    return true;
  }

  /// Refreshes entitlement on lifecycle resume if the current snapshot is
  /// missing, errored, from offline cache, or older than [minRefreshInterval].
  Future<void> refreshIfDue({
    required String? userId,
    Duration minRefreshInterval = const Duration(hours: 6),
  }) async {
    if (userId == null || userId.isEmpty || _isRefreshing || _isDisposed) {
      return;
    }
    final nowUtc = _now().toUtc();
    final fetchedAt = _snapshot.fetchedAt;
    final needsRefresh =
        _snapshot.userId != userId ||
        _snapshot.source != EntitlementSource.backend ||
        _snapshot.state == EntitlementStateKind.error ||
        _snapshot.state == EntitlementStateKind.unknown ||
        fetchedAt == null ||
        nowUtc.difference(fetchedAt) >= minRefreshInterval;

    if (needsRefresh) {
      await refresh(userId: userId);
    }
  }

  bool _isStale(int generation, String userId) =>
      _isDisposed ||
      generation != _requestGeneration ||
      _activeUserId != userId;

  /// Refreshes entitlement status for [userId], or resets when signed out.
  ///
  /// Concurrent calls for the same [userId] reuse the active request to avoid
  /// duplicate backend calls. When the backend is unreachable, falls back to
  /// an account-scoped cached snapshot only if it is within [cacheTtl] and not
  /// expired.
  Future<EntitlementSnapshot> refresh({required String? userId}) {
    if (userId == null || userId.isEmpty) {
      return clear().then((_) => _snapshot);
    }

    final existing = _inFlightRefresh;
    if (existing != null && _inFlightUserId == userId && !_isDisposed) {
      return existing;
    }

    final future = _performRefresh(userId);
    _inFlightRefresh = future;
    _inFlightUserId = userId;
    return future;
  }

  Future<EntitlementSnapshot> _performRefresh(String userId) async {
    final int generation = ++_requestGeneration;
    if (_activeUserId != userId) {
      _activeUserId = userId;
      _snapshot = EntitlementSnapshot.loading(userId: userId);
    }

    _isRefreshing = true;
    _notify();

    try {
      final fetched = await _provider.fetchEntitlement(userId: userId);
      if (_isStale(generation, userId)) {
        return _snapshot;
      }

      if (fetched != null) {
        if (fetched.state == EntitlementStateKind.unknown ||
            fetched.state == EntitlementStateKind.error) {
          // Do not cache unrecognized/malformed backend states.
          _snapshot = fetched;
          return _snapshot;
        }

        if (fetched.status == EntitlementStatus.revoked ||
            fetched.status == EntitlementStatus.expired) {
          await _safeClearCacheForUser(userId);
          if (_isStale(generation, userId)) return _snapshot;
          _snapshot = fetched;
        } else {
          await _safeWriteCache(fetched);
          if (_isStale(generation, userId)) return _snapshot;
          _snapshot = fetched;
        }
        return _snapshot;
      }

      // Provider returned null (for example, Supabase not initialized).
      return await _fallbackToCache(userId, generation);
    } on MalformedEntitlementException catch (e) {
      debugPrint('Malformed entitlement response: ${e.message}');
      if (_isStale(generation, userId)) return _snapshot;
      _snapshot = EntitlementSnapshot.error(
        userId: userId,
        errorMessage: 'Unable to verify entitlement right now.',
      );
      return _snapshot;
    } on PostgrestException catch (e) {
      debugPrint('Entitlement query error: ${e.message}');
      return _fallbackToCache(
        userId,
        generation,
        errorMessage: 'Unable to verify entitlement right now.',
      );
    } on TimeoutException {
      return _fallbackToCache(
        userId,
        generation,
        errorMessage: 'Entitlement verification timed out.',
      );
    } catch (e) {
      debugPrint('Entitlement refresh failed: $e');
      return _fallbackToCache(
        userId,
        generation,
        errorMessage: 'Unable to verify entitlement right now.',
      );
    } finally {
      if (generation == _requestGeneration) {
        _inFlightRefresh = null;
        _inFlightUserId = null;
      }
      if (!_isDisposed && generation == _requestGeneration) {
        _isRefreshing = false;
        _notify();
      }
    }
  }

  /// Immediately clears active in-memory entitlement state on sign-out.
  ///
  /// Account-scoped persistent snapshots remain isolated per user ID so a
  /// signed-out session never retains Plus access and another account cannot
  /// read them.
  Future<void> clear() async {
    _requestGeneration += 1;
    _activeUserId = null;
    _inFlightRefresh = null;
    _inFlightUserId = null;
    _isRefreshing = false;
    _snapshot = const EntitlementSnapshot.signedOut();
    _notify();
  }

  Future<void> _safeWriteCache(EntitlementSnapshot snapshot) async {
    try {
      await _cache.write(snapshot);
    } catch (e) {
      debugPrint('Entitlement cache write ignored: $e');
    }
  }

  Future<void> _safeClearCacheForUser(String userId) async {
    try {
      await _cache.clearForUser(userId);
    } catch (e) {
      debugPrint('Entitlement cache clear ignored: $e');
    }
  }

  Future<EntitlementSnapshot> _fallbackToCache(
    String userId,
    int generation, {
    String? errorMessage,
  }) async {
    if (_isStale(generation, userId)) return _snapshot;
    final nowUtc = _now().toUtc();
    EntitlementSnapshot? cached;
    try {
      cached = await _cache.read(userId);
    } catch (e) {
      debugPrint('Entitlement cache read ignored: $e');
    }
    if (_isStale(generation, userId)) return _snapshot;

    if (cached != null && cached.isCacheValidAt(nowUtc, cacheTtl)) {
      _snapshot = cached.copyWith(source: EntitlementSource.cache);
      return _snapshot;
    }

    if (cached != null) {
      await _safeClearCacheForUser(userId);
      if (_isStale(generation, userId)) return _snapshot;
    }

    _snapshot = errorMessage != null
        ? EntitlementSnapshot.error(userId: userId, errorMessage: errorMessage)
        : EntitlementSnapshot.unknown(userId: userId);
    return _snapshot;
  }

  void _notify() {
    if (!_isDisposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}

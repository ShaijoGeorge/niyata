import 'dart:async';

import 'auth_service.dart';
import 'plus_entitlement_service.dart';

/// Connects [AuthService] session changes to [PlusEntitlementService].
///
/// Immediately synchronizes the initial session on creation so restored
/// sessions are never missed due to listener registration timing.
class AuthEntitlementCoordinator {
  static const Duration defaultRefreshInterval = Duration(hours: 6);

  final AuthService _authService;
  final PlusEntitlementService _entitlementService;
  final Duration refreshInterval;

  Timer? _refreshTimer;
  String? _lastUserId;
  bool _hasSyncedInitialState = false;
  bool _isDisposed = false;

  AuthEntitlementCoordinator({
    required AuthService authService,
    required PlusEntitlementService entitlementService,
    this.refreshInterval = defaultRefreshInterval,
  }) : _authService = authService,
       _entitlementService = entitlementService {
    _authService.addListener(_onAuthChanged);
    _syncCurrentUser();
  }

  void _onAuthChanged() {
    if (_isDisposed) return;
    _syncCurrentUser();
  }

  /// Triggers a throttled entitlement refresh when due (on resume or timer).
  Future<void> refreshIfDue() async {
    if (_isDisposed) return;
    final userId = _authService.currentUser?.id;
    if (userId == null || userId.isEmpty) {
      _cancelRefreshTimer();
      return;
    }
    await _entitlementService.refreshIfDue(
      userId: userId,
      minRefreshInterval: refreshInterval,
    );
    if (!_isDisposed && _authService.currentUser?.id == userId) {
      _scheduleForegroundRefresh();
    }
  }

  void _syncCurrentUser() {
    final currentUserId = _authService.currentUser?.id;

    if (!_hasSyncedInitialState) {
      _hasSyncedInitialState = true;
      _lastUserId = currentUserId;
      if (currentUserId == null || currentUserId.isEmpty) {
        _cancelRefreshTimer();
        unawaited(_entitlementService.clear());
      } else {
        unawaited(_entitlementService.refresh(userId: currentUserId));
        _scheduleForegroundRefresh();
      }
      return;
    }

    // Ignore repeated auth notifications (for example loading state flips)
    // when the active user identity has not changed.
    if (currentUserId == _lastUserId) return;

    _lastUserId = currentUserId;
    if (currentUserId == null || currentUserId.isEmpty) {
      _cancelRefreshTimer();
      unawaited(_entitlementService.clear());
    } else {
      unawaited(_entitlementService.refresh(userId: currentUserId));
      _scheduleForegroundRefresh();
    }
  }

  void _scheduleForegroundRefresh() {
    _cancelRefreshTimer();
    if (_isDisposed) return;
    final userId = _authService.currentUser?.id;
    if (userId == null || userId.isEmpty) return;
    _refreshTimer = Timer(refreshInterval, () {
      unawaited(refreshIfDue());
    });
  }

  void _cancelRefreshTimer() {
    _refreshTimer?.cancel();
    _refreshTimer = null;
  }

  void dispose() {
    if (_isDisposed) return;
    _isDisposed = true;
    _cancelRefreshTimer();
    _authService.removeListener(_onAuthChanged);
  }
}

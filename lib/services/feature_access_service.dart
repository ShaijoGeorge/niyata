import 'dart:async';

import 'package:flutter/foundation.dart';

import 'plus_entitlement_service.dart';

/// Implemented features evaluated by the central feature-access policy.
enum PlusFeature {
  additionalDateFormats,
  savedFocusPresets,
  hideWordmark,
  savedClockProfiles,
  customClockFont,
  customAppFont,
  customClockScale,
  additionalClockLayouts,
  millisecondsDisplay,
}

/// Product tier assigned to a feature in the central policy table.
enum FeatureTier { free, plus }

/// Detailed outcome of evaluating access to a [PlusFeature].
enum FeatureAccessStatus { allowed, requiresPlus, loading, unavailable }

/// Policy metadata for a [PlusFeature].
@immutable
class FeaturePolicy {
  final PlusFeature feature;
  final FeatureTier tier;
  final String description;

  const FeaturePolicy({
    required this.feature,
    required this.tier,
    required this.description,
  });
}

/// Result of evaluating a [PlusFeature] against current entitlement state.
@immutable
class FeatureAccessResult {
  final PlusFeature feature;
  final FeatureTier policyTier;
  final bool gatingEnforced;
  final FeatureAccessStatus status;
  final EntitlementStateKind entitlementState;

  const FeatureAccessResult({
    required this.feature,
    required this.policyTier,
    required this.gatingEnforced,
    required this.status,
    required this.entitlementState,
  });

  bool get isAllowed => status == FeatureAccessStatus.allowed;
  bool get isDenied => !isAllowed;
}

/// Centralized reactive access gate for Free and Plus features.
///
/// Consumes the shared [PlusEntitlementService] and notifies listeners when
/// effective feature access or underlying entitlement verification state
/// changes. While [enforceGating] is `false`, Plus-classified features remain
/// unlocked for pre-payment development without altering their Plus tier.
class FeatureAccessService extends ChangeNotifier {
  static const Map<PlusFeature, FeaturePolicy> policies = {
    PlusFeature.additionalDateFormats: FeaturePolicy(
      feature: PlusFeature.additionalDateFormats,
      tier: FeatureTier.plus,
      description: 'Additional locale-aware date formats',
    ),
    PlusFeature.savedFocusPresets: FeaturePolicy(
      feature: PlusFeature.savedFocusPresets,
      tier: FeatureTier.plus,
      description: 'Saved focus and break duration presets',
    ),
    PlusFeature.hideWordmark: FeaturePolicy(
      feature: PlusFeature.hideWordmark,
      tier: FeatureTier.plus,
      description: 'Hide NIYATA wordmark on the clock screen',
    ),
    PlusFeature.savedClockProfiles: FeaturePolicy(
      feature: PlusFeature.savedClockProfiles,
      tier: FeatureTier.plus,
      description: 'Save, manage, and apply clock appearance profiles',
    ),
    PlusFeature.customClockFont: FeaturePolicy(
      feature: PlusFeature.customClockFont,
      tier: FeatureTier.plus,
      description: 'Additional clock digit typography',
    ),
    PlusFeature.customAppFont: FeaturePolicy(
      feature: PlusFeature.customAppFont,
      tier: FeatureTier.free,
      description: 'Custom application UI typography',
    ),
    PlusFeature.customClockScale: FeaturePolicy(
      feature: PlusFeature.customClockScale,
      tier: FeatureTier.plus,
      description: 'User-controlled clock scale multiplier',
    ),
    PlusFeature.additionalClockLayouts: FeaturePolicy(
      feature: PlusFeature.additionalClockLayouts,
      tier: FeatureTier.plus,
      description: 'Additional clock layout styles',
    ),
    PlusFeature.millisecondsDisplay: FeaturePolicy(
      feature: PlusFeature.millisecondsDisplay,
      tier: FeatureTier.plus,
      description: 'Centisecond/millisecond readout on the clock display',
    ),
  };

  /// Compile-time Plus gating default: always `true` in release builds,
  /// `false` in debug builds unless `NIYATA_ENFORCE_PLUS_GATING=true`.
  static const bool defaultEnforceGating =
      kReleaseMode ||
      bool.fromEnvironment('NIYATA_ENFORCE_PLUS_GATING', defaultValue: false);

  /// Resolves effective gating enforcement, guaranteeing release builds cannot
  /// disable gating via compile-time defines or constructor overrides.
  static bool resolveEnforceGating({
    required bool isReleaseMode,
    bool envEnforceGating = false,
    bool? explicitOverride,
  }) => isReleaseMode || (explicitOverride ?? envEnforceGating);

  final PlusEntitlementService _entitlementService;
  final DateTime Function() _now;
  final bool enforceGating;

  Timer? _expiryTimer;
  bool _isDisposed = false;
  late (bool, EntitlementStateKind, String?) _lastSignature;

  FeatureAccessService({
    required PlusEntitlementService entitlementService,
    DateTime Function()? now,
    bool? enforceGating,
  }) : enforceGating = resolveEnforceGating(
         isReleaseMode: kReleaseMode,
         envEnforceGating: const bool.fromEnvironment(
           'NIYATA_ENFORCE_PLUS_GATING',
           defaultValue: false,
         ),
         explicitOverride: enforceGating,
       ),
       _entitlementService = entitlementService,
       _now = now ?? DateTime.now {
    _lastSignature = _captureSignature();
    _entitlementService.addListener(_onEntitlementChanged);
    _scheduleExpiryTimer();
  }

  PlusEntitlementService get entitlementService => _entitlementService;

  EntitlementStateKind get entitlementState =>
      _entitlementService.snapshot.state;

  bool get isPlusActive => _entitlementService.isPlusActive;

  DateTime nowUtc() => _now().toUtc();

  FeaturePolicy policyFor(PlusFeature feature) => policies[feature]!;

  /// Evaluates [feature] and distinguishes intended tier, gating enforcement,
  /// and effective access decision.
  FeatureAccessResult evaluate(PlusFeature feature) {
    final snapshot = _entitlementService.snapshot;
    final policy = policyFor(feature);

    if (policy.tier == FeatureTier.free || !enforceGating) {
      return FeatureAccessResult(
        feature: feature,
        policyTier: policy.tier,
        gatingEnforced: enforceGating,
        status: FeatureAccessStatus.allowed,
        entitlementState: snapshot.state,
      );
    }

    if (_entitlementService.isPlusActive) {
      return FeatureAccessResult(
        feature: feature,
        policyTier: policy.tier,
        gatingEnforced: enforceGating,
        status: FeatureAccessStatus.allowed,
        entitlementState: snapshot.state,
      );
    }

    final status = switch (snapshot.state) {
      EntitlementStateKind.loading => FeatureAccessStatus.loading,
      EntitlementStateKind.error ||
      EntitlementStateKind.unknown => FeatureAccessStatus.unavailable,
      EntitlementStateKind.signedOut ||
      EntitlementStateKind.free ||
      EntitlementStateKind.plus => FeatureAccessStatus.requiresPlus,
    };

    return FeatureAccessResult(
      feature: feature,
      policyTier: policy.tier,
      gatingEnforced: enforceGating,
      status: status,
      entitlementState: snapshot.state,
    );
  }

  bool canAccess(PlusFeature feature) => evaluate(feature).isAllowed;

  bool requiresPlus(PlusFeature feature) =>
      enforceGating &&
      policyFor(feature).tier == FeatureTier.plus &&
      !canAccess(feature);

  /// Re-checks whether an active entitlement or verification window has expired.
  void syncExpiry() {
    if (_isDisposed) return;
    _onEntitlementChanged();
  }

  (bool, EntitlementStateKind, String?) _captureSignature() {
    final snapshot = _entitlementService.snapshot;
    return (_entitlementService.isPlusActive, snapshot.state, snapshot.userId);
  }

  void _onEntitlementChanged() {
    if (_isDisposed) return;
    _scheduleExpiryTimer();

    final nextSignature = _captureSignature();
    if (nextSignature == _lastSignature) return;
    _lastSignature = nextSignature;
    notifyListeners();
  }

  void _scheduleExpiryTimer() {
    _expiryTimer?.cancel();
    _expiryTimer = null;

    if (!_entitlementService.isPlusActive) return;

    final snapshot = _entitlementService.snapshot;
    final nowUtc = _now().toUtc();
    DateTime? nextDeadline = snapshot.expiresAt?.toUtc();

    if (snapshot.fetchedAt != null) {
      final freshnessDeadline = snapshot.fetchedAt!.toUtc().add(
        _entitlementService.cacheTtl,
      );
      if (nextDeadline == null || freshnessDeadline.isBefore(nextDeadline)) {
        nextDeadline = freshnessDeadline;
      }
    }

    if (nextDeadline == null) return;
    final delay = nextDeadline.difference(nowUtc);
    if (delay <= Duration.zero) return;

    _expiryTimer = Timer(delay, syncExpiry);
  }

  @override
  void dispose() {
    if (_isDisposed) return;
    _isDisposed = true;
    _expiryTimer?.cancel();
    _expiryTimer = null;
    _entitlementService.removeListener(_onEntitlementChanged);
    super.dispose();
  }
}

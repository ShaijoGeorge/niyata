import 'package:flutter/foundation.dart';

/// Supported one-time NIYATA Plus plans.
class PlusPlanOption {
  static const String yearlyCode = 'plus_yearly';
  static const String lifetimeCode = 'plus_lifetime';

  final String planCode;
  final String title;
  final String priceLabel;
  final String periodLabel;
  final String summary;
  final String renewalNote;

  const PlusPlanOption({
    required this.planCode,
    required this.title,
    required this.priceLabel,
    required this.periodLabel,
    required this.summary,
    required this.renewalNote,
  });

  static const yearly = PlusPlanOption(
    planCode: yearlyCode,
    title: 'NIYATA Plus Yearly',
    priceLabel: '₹19',
    periodLabel: '/ year',
    summary: '12 months of Plus access',
    renewalNote: 'One-time payment • Manual renewal (no auto-debit)',
  );

  static const lifetime = PlusPlanOption(
    planCode: lifetimeCode,
    title: 'NIYATA Plus Lifetime',
    priceLabel: '₹49',
    periodLabel: '/ lifetime',
    summary: 'Permanent Plus access',
    renewalNote: 'One-time payment • Never expires',
  );

  static const List<PlusPlanOption> all = [yearly, lifetime];
}

/// Fine-grained checkout progress phases reported to the UI.
enum BillingLifecyclePhase {
  initializingOrder,
  openingCheckout,
  processingPayment,
  verifyingPayment,
}

/// Outcome of a billing operation.
enum BillingOutcome {
  unavailable,
  cancelled,
  pendingVerification,
  verified,
  failed,
}

/// Result returned by [BillingService] operations.
///
/// Client billing actions never grant Plus entitlements directly. The trusted
/// backend verifies any purchase and updates `public.entitlements`. A website
/// redirect or client callback must never activate Plus by itself.
@immutable
class BillingResult {
  final BillingOutcome outcome;
  final String message;
  final String? orderId;
  final String? paymentId;

  const BillingResult({
    required this.outcome,
    required this.message,
    this.orderId,
    this.paymentId,
  });
}

/// Abstract billing boundary for payment provider integration.
abstract class BillingService {
  bool get isAvailable;

  Future<BillingResult> startPurchase({
    required String planCode,
    ValueChanged<BillingLifecyclePhase>? onPhaseChanged,
  });

  Future<BillingResult> restorePurchases();

  void dispose();
}

/// Placeholder billing implementation when no payment backend is configured.
class UnconfiguredBillingService implements BillingService {
  const UnconfiguredBillingService();

  @override
  bool get isAvailable => false;

  @override
  Future<BillingResult> startPurchase({
    required String planCode,
    ValueChanged<BillingLifecyclePhase>? onPhaseChanged,
  }) async {
    return const BillingResult(
      outcome: BillingOutcome.unavailable,
      message: 'Purchases are not enabled yet.',
    );
  }

  @override
  Future<BillingResult> restorePurchases() async {
    return const BillingResult(
      outcome: BillingOutcome.unavailable,
      message: 'Purchase restoration is handled by your Niyata account.',
    );
  }

  @override
  void dispose() {}
}

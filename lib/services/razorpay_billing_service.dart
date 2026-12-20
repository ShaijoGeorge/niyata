import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'auth_service.dart';
import 'billing_service.dart';
import 'plus_entitlement_service.dart';
import 'supabase_service.dart';

/// Server-created Razorpay order payload returned by `razorpay-create-order`.
@immutable
class RazorpayOrderResponse {
  final String orderId;
  final int amountPaise;
  final String currency;
  final String planCode;
  final String keyId;

  const RazorpayOrderResponse({
    required this.orderId,
    required this.amountPaise,
    required this.currency,
    required this.planCode,
    required this.keyId,
  });
}

/// Exception thrown by [RazorpayBackendClient] with an HTTP-like status code.
class RazorpayBackendException implements Exception {
  final int statusCode;
  final String message;

  const RazorpayBackendException(this.statusCode, this.message);

  @override
  String toString() => 'RazorpayBackendException($statusCode): $message';
}

/// Backend operations executed via privileged Supabase Edge Functions.
abstract class RazorpayBackendClient {
  Future<RazorpayOrderResponse> createOrder({required String planCode});

  Future<void> verifyPayment({
    required String orderId,
    required String paymentId,
    required String signature,
  });
}

/// Supabase Edge Function client for Razorpay order creation and verification.
class SupabaseRazorpayBackendClient implements RazorpayBackendClient {
  final SupabaseClient Function() _clientProvider;

  SupabaseRazorpayBackendClient({SupabaseClient Function()? clientProvider})
    : _clientProvider = clientProvider ?? (() => SupabaseService.client!);

  @override
  Future<RazorpayOrderResponse> createOrder({required String planCode}) async {
    final client = _clientProvider();
    final response = await client.functions.invoke(
      'razorpay-create-order',
      body: {'plan_code': planCode},
    );
    if (response.status != 200) {
      throw RazorpayBackendException(
        response.status,
        _extractError(response.data, 'Unable to initialize payment order.'),
      );
    }

    final data = response.data;
    if (data is! Map) {
      throw const RazorpayBackendException(502, 'Invalid order response.');
    }
    final orderId = data['order_id'] as String?;
    final amountPaise = (data['amount_paise'] as num?)?.toInt();
    final currency = data['currency'] as String?;
    final returnedPlan = data['plan_code'] as String?;
    final keyId = data['key_id'] as String?;

    if (orderId == null ||
        orderId.isEmpty ||
        amountPaise == null ||
        amountPaise <= 0 ||
        currency == null ||
        returnedPlan == null ||
        keyId == null ||
        keyId.isEmpty) {
      throw const RazorpayBackendException(502, 'Incomplete order response.');
    }

    return RazorpayOrderResponse(
      orderId: orderId,
      amountPaise: amountPaise,
      currency: currency,
      planCode: returnedPlan,
      keyId: keyId,
    );
  }

  @override
  Future<void> verifyPayment({
    required String orderId,
    required String paymentId,
    required String signature,
  }) async {
    final client = _clientProvider();
    final response = await client.functions.invoke(
      'razorpay-verify-payment',
      body: {
        'razorpay_order_id': orderId,
        'razorpay_payment_id': paymentId,
        'razorpay_signature': signature,
      },
    );
    if (response.status != 200) {
      throw RazorpayBackendException(
        response.status,
        _extractError(response.data, 'Payment verification pending.'),
      );
    }
  }

  static String _extractError(Object? data, String fallback) {
    if (data is Map && data['error'] is String) {
      final msg = (data['error'] as String).trim();
      if (msg.isNotEmpty) return msg;
    }
    return fallback;
  }
}

/// Checkout SDK event payload abstraction for testability.
@immutable
class RazorpayCheckoutResult {
  final bool succeeded;
  final bool cancelled;
  final String? orderId;
  final String? paymentId;
  final String? signature;
  final String? errorMessage;

  const RazorpayCheckoutResult.success({
    required this.orderId,
    required this.paymentId,
    required this.signature,
  }) : succeeded = true,
       cancelled = false,
       errorMessage = null;

  const RazorpayCheckoutResult.cancelled([this.errorMessage])
    : succeeded = false,
      cancelled = true,
      orderId = null,
      paymentId = null,
      signature = null;

  const RazorpayCheckoutResult.failure(this.errorMessage)
    : succeeded = false,
      cancelled = false,
      orderId = null,
      paymentId = null,
      signature = null;
}

/// Thin wrapper over Razorpay Standard Checkout SDK.
abstract class RazorpayCheckoutClient {
  Future<RazorpayCheckoutResult> openCheckout(Map<String, Object?> options);

  void dispose();
}

class FlutterRazorpayCheckoutClient implements RazorpayCheckoutClient {
  Razorpay? _razorpay;
  Completer<RazorpayCheckoutResult>? _activeCompleter;

  @override
  Future<RazorpayCheckoutResult> openCheckout(Map<String, Object?> options) {
    final completer = Completer<RazorpayCheckoutResult>();
    _activeCompleter = completer;

    _razorpay?.clear();
    final razorpay = Razorpay();
    _razorpay = razorpay;

    razorpay.on(Razorpay.EVENT_PAYMENT_SUCCESS, (PaymentSuccessResponse res) {
      _complete(
        RazorpayCheckoutResult.success(
          orderId: res.orderId,
          paymentId: res.paymentId,
          signature: res.signature,
        ),
      );
    });
    razorpay.on(Razorpay.EVENT_PAYMENT_ERROR, (PaymentFailureResponse res) {
      if (res.code == Razorpay.PAYMENT_CANCELLED) {
        _complete(RazorpayCheckoutResult.cancelled(res.message));
      } else {
        _complete(RazorpayCheckoutResult.failure(res.message));
      }
    });
    razorpay.on(Razorpay.EVENT_EXTERNAL_WALLET, (ExternalWalletResponse res) {
      _complete(
        const RazorpayCheckoutResult.cancelled(
          'External wallet selected. Tap Refresh if payment completed.',
        ),
      );
    });

    try {
      razorpay.open(options);
    } catch (e) {
      _complete(RazorpayCheckoutResult.failure(e.toString()));
    }

    return completer.future;
  }

  void _complete(RazorpayCheckoutResult result) {
    final completer = _activeCompleter;
    _activeCompleter = null;
    _razorpay?.clear();
    _razorpay = null;
    if (completer != null && !completer.isCompleted) {
      completer.complete(result);
    }
  }

  @override
  void dispose() {
    _complete(const RazorpayCheckoutResult.cancelled());
  }
}

/// Razorpay-backed [BillingService] using Supabase Edge Functions for trust.
class RazorpayBillingService implements BillingService {
  final AuthService _authService;
  final PlusEntitlementService _entitlementService;
  final RazorpayBackendClient _backend;
  final RazorpayCheckoutClient _checkout;
  final bool Function() _isBackendConfigured;

  bool _isPurchaseInFlight = false;
  bool _isDisposed = false;

  RazorpayBillingService({
    required AuthService authService,
    required PlusEntitlementService entitlementService,
    RazorpayBackendClient? backend,
    RazorpayCheckoutClient? checkout,
    bool Function()? isBackendConfigured,
  }) : _authService = authService,
       _entitlementService = entitlementService,
       _backend = backend ?? SupabaseRazorpayBackendClient(),
       _checkout = checkout ?? FlutterRazorpayCheckoutClient(),
       _isBackendConfigured =
           isBackendConfigured ?? (() => SupabaseService.isInitialized);

  @override
  bool get isAvailable => _isBackendConfigured();

  @override
  Future<BillingResult> startPurchase({
    required String planCode,
    ValueChanged<BillingLifecyclePhase>? onPhaseChanged,
  }) async {
    if (_isDisposed || !_isBackendConfigured()) {
      return const BillingResult(
        outcome: BillingOutcome.unavailable,
        message: 'Payments are unavailable while offline or unconfigured.',
      );
    }

    final user = _authService.currentUser;
    if (user == null) {
      return const BillingResult(
        outcome: BillingOutcome.unavailable,
        message: 'Sign in first so Plus access can be linked to your account.',
      );
    }

    if (_isPurchaseInFlight) {
      return const BillingResult(
        outcome: BillingOutcome.pendingVerification,
        message: 'A purchase is already in progress.',
      );
    }

    _isPurchaseInFlight = true;
    try {
      onPhaseChanged?.call(BillingLifecyclePhase.initializingOrder);
      final order = await _backend.createOrder(planCode: planCode);

      if (_isDisposed) {
        return const BillingResult(
          outcome: BillingOutcome.cancelled,
          message: 'Checkout closed.',
        );
      }

      onPhaseChanged?.call(BillingLifecyclePhase.openingCheckout);
      final options = <String, Object?>{
        'key': order.keyId,
        'order_id': order.orderId,
        'amount': order.amountPaise,
        'currency': order.currency,
        'name': 'NIYATA',
        'description': planCode == PlusPlanOption.lifetimeCode
            ? 'NIYATA Plus Lifetime (One-time)'
            : 'NIYATA Plus Yearly (12 months, manual renewal)',
        if (user.email != null && user.email!.isNotEmpty)
          'prefill': {'email': user.email},
      };

      onPhaseChanged?.call(BillingLifecyclePhase.processingPayment);
      final checkoutResult = await _checkout.openCheckout(options);

      if (checkoutResult.cancelled) {
        return BillingResult(
          outcome: BillingOutcome.cancelled,
          message:
              'Checkout closed. If a payment was completed, tap Refresh to sync your status.',
          orderId: order.orderId,
        );
      }

      if (!checkoutResult.succeeded) {
        return BillingResult(
          outcome: BillingOutcome.failed,
          message:
              'Payment was not completed. If a charge went through, tap Refresh to check status.',
          orderId: order.orderId,
        );
      }

      final paymentId = checkoutResult.paymentId ?? '';
      final signature = checkoutResult.signature ?? '';
      final returnedOrderId = checkoutResult.orderId ?? order.orderId;
      if (paymentId.isEmpty || signature.isEmpty) {
        return BillingResult(
          outcome: BillingOutcome.pendingVerification,
          message:
              'Payment confirmation is pending. Tap Refresh to sync your Plus status.',
          orderId: order.orderId,
        );
      }

      onPhaseChanged?.call(BillingLifecyclePhase.verifyingPayment);
      try {
        await _backend.verifyPayment(
          orderId: returnedOrderId,
          paymentId: paymentId,
          signature: signature,
        );
      } on RazorpayBackendException catch (e) {
        if (e.statusCode == 409 || e.statusCode >= 500) {
          return BillingResult(
            outcome: BillingOutcome.pendingVerification,
            message:
                'Payment received and awaiting backend confirmation. Tap Refresh to sync Plus status.',
            orderId: returnedOrderId,
            paymentId: paymentId,
          );
        }
        return BillingResult(
          outcome: BillingOutcome.failed,
          message: e.message,
          orderId: returnedOrderId,
          paymentId: paymentId,
        );
      } catch (_) {
        return BillingResult(
          outcome: BillingOutcome.pendingVerification,
          message:
              'Network interrupted during verification. Tap Refresh to sync your Plus status.',
          orderId: returnedOrderId,
          paymentId: paymentId,
        );
      }

      await _entitlementService.refresh(userId: user.id);
      if (!_entitlementService.isPlusActive) {
        return BillingResult(
          outcome: BillingOutcome.pendingVerification,
          message:
              'Payment verified; entitlement sync is still pending. Tap Refresh shortly.',
          orderId: returnedOrderId,
          paymentId: paymentId,
        );
      }

      return BillingResult(
        outcome: BillingOutcome.verified,
        message: 'NIYATA Plus is now active on your account.',
        orderId: returnedOrderId,
        paymentId: paymentId,
      );
    } on RazorpayBackendException catch (e) {
      return BillingResult(
        outcome: e.statusCode == 409
            ? BillingOutcome.unavailable
            : BillingOutcome.failed,
        message: e.message,
      );
    } catch (_) {
      return const BillingResult(
        outcome: BillingOutcome.unavailable,
        message: 'Unable to reach the payment service right now.',
      );
    } finally {
      _isPurchaseInFlight = false;
    }
  }

  @override
  Future<BillingResult> restorePurchases() async {
    final user = _authService.currentUser;
    if (user == null) {
      return const BillingResult(
        outcome: BillingOutcome.unavailable,
        message: 'Sign in to restore account-linked Plus purchases.',
      );
    }
    final snapshot = await _entitlementService.refresh(userId: user.id);
    if (_entitlementService.isPlusActive) {
      return const BillingResult(
        outcome: BillingOutcome.verified,
        message: 'Plus entitlement is active on your account.',
      );
    }
    if (snapshot.state == EntitlementStateKind.error) {
      return const BillingResult(
        outcome: BillingOutcome.pendingVerification,
        message: 'Unable to reach server. Try refreshing again.',
      );
    }
    return const BillingResult(
      outcome: BillingOutcome.unavailable,
      message: 'No active Plus purchase found on this account.',
    );
  }

  @override
  void dispose() {
    _isDisposed = true;
    _checkout.dispose();
  }
}

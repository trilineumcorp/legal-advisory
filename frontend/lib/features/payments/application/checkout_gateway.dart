import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_cashfree_pg_sdk/api/cferrorresponse/cferrorresponse.dart';
import 'package:flutter_cashfree_pg_sdk/api/cfpayment/cfwebcheckoutpayment.dart';
import 'package:flutter_cashfree_pg_sdk/api/cfpaymentgateway/cfpaymentgatewayservice.dart';
import 'package:flutter_cashfree_pg_sdk/api/cfsession/cfsession.dart';
import 'package:flutter_cashfree_pg_sdk/utils/cfenums.dart';
import 'package:flutter_cashfree_pg_sdk/utils/cfexceptions.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/payments_repository.dart';

/// What checkout reported on the device. Never proof of payment: the app
/// always asks the server, which asks Cashfree (or has its verified webhook).
sealed class CheckoutResult {
  const CheckoutResult();
}

/// The SDK's `verifyPayment` callback: checkout finished for [orderId].
/// The payment may still have failed or be pending; only the server knows.
final class CheckoutSucceeded extends CheckoutResult {
  const CheckoutSucceeded({required this.orderId});

  final String orderId;
}

/// The SDK's `onError` callback: the payment failed or could not start.
final class CheckoutFailed extends CheckoutResult {
  const CheckoutFailed(this.message);

  final String message;
}

/// The user closed checkout.
final class CheckoutCancelled extends CheckoutResult {
  const CheckoutCancelled();
}

/// Opens the payment provider's checkout.
abstract interface class CheckoutGateway {
  /// Whether checkout works on this platform.
  bool get isSupported;

  Future<CheckoutResult> open(CheckoutOptions options);
}

/// Cashfree Web Checkout through the official Flutter SDK
/// (flutter_cashfree_pg_sdk), Android and iOS. The app only receives the
/// order's `payment_session_id` from the server; the Cashfree secret key never
/// reaches it, and card or UPI details are entered in Cashfree's own UI.
class CashfreeCheckoutGateway implements CheckoutGateway {
  CashfreeCheckoutGateway([CFPaymentGatewayService? service])
    : _service = service ?? CFPaymentGatewayService();

  final CFPaymentGatewayService _service;

  /// Error code the native SDKs report when the user leaves checkout.
  static const _cancelledCodes = {'action_cancelled', 'payment_cancelled', 'user_cancelled'};

  @override
  bool get isSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  /// The SDK environment for the server's checkout. Anything unexpected is
  /// refused rather than guessed.
  static CFEnvironment? environmentOf(String value) => switch (value) {
    'PRODUCTION' => CFEnvironment.PRODUCTION,
    'SANDBOX' => CFEnvironment.SANDBOX,
    _ => null,
  };

  /// Maps the SDK's error callback to a result.
  static CheckoutResult fromError(CFErrorResponse error) {
    final code = (error.getCode() ?? '').toLowerCase();
    if (_cancelledCodes.contains(code)) return const CheckoutCancelled();
    return const CheckoutFailed('The payment did not go through. You have not been charged.');
  }

  @override
  Future<CheckoutResult> open(CheckoutOptions options) {
    final environment = environmentOf(options.environment);
    if (options.provider != 'CASHFREE' || environment == null || options.paymentSessionId.isEmpty) {
      return Future.value(
        const CheckoutFailed('The payment could not be started. Please try again.'),
      );
    }
    final completer = Completer<CheckoutResult>();
    void finish(CheckoutResult r) {
      if (!completer.isCompleted) completer.complete(r);
    }

    try {
      final session = CFSessionBuilder()
          .setEnvironment(environment)
          .setOrderId(options.orderId)
          .setPaymentSessionId(options.paymentSessionId)
          .build();
      final payment = CFWebCheckoutPaymentBuilder().setSession(session).build();
      _service.setCallback(
        (orderId) => finish(CheckoutSucceeded(orderId: orderId)),
        (error, _) => finish(fromError(error)),
      );
      _service.doPayment(payment);
    } on CFException {
      finish(const CheckoutFailed('The payment could not be started. Please try again.'));
    }
    return completer.future;
  }
}

final checkoutGatewayProvider = Provider<CheckoutGateway>((ref) => CashfreeCheckoutGateway());

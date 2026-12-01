import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/envelope.dart';
import '../../../core/network/guard.dart';

part 'payments_repository.freezed.dart';
part 'payments_repository.g.dart';

/// Payment statuses (docs/PAYMENTS.md).
@JsonEnum(fieldRename: FieldRename.screamingSnake)
enum PaymentStatus {
  created,
  authorized,
  captured,
  failed,
  refundPending,
  refunded,
  @JsonValue('UNKNOWN')
  unknown,
}

/// What the Cashfree SDK needs to open checkout, issued by the server. The
/// amount is the booking total calculated on the server; the app only
/// displays it. No secret is included.
@freezed
abstract class CheckoutOptions with _$CheckoutOptions {
  const factory CheckoutOptions({
    @Default('CASHFREE') String provider,
    required String orderId,
    required String paymentSessionId,

    /// SANDBOX or PRODUCTION, chosen by the server.
    required String environment,
    required int amount,
    required String currency,
  }) = _CheckoutOptions;

  factory CheckoutOptions.fromJson(Map<String, dynamic> json) => _$CheckoutOptionsFromJson(json);
}

/// A payment as its payer sees it.
@freezed
abstract class Payment with _$Payment {
  const factory Payment({
    required String id,
    required String bookingId,
    @JsonKey(unknownEnumValue: PaymentStatus.unknown) required PaymentStatus status,
    required int amount,
    @Default(0) int refundedAmount,
    required String currency,
    String? method,
    @Default(0) int failedAttempts,
    CheckoutOptions? checkout,
  }) = _Payment;

  factory Payment.fromJson(Map<String, dynamic> json) => _$PaymentFromJson(json);
}

/// What the server learned from Cashfree about an order.
class VerifyResult {
  const VerifyResult(this.payment, {required this.pending});

  final Payment payment;

  /// Not settled yet: the payment is pending at Cashfree, or Cashfree could
  /// not be reached. The webhook or reconciliation completes it.
  final bool pending;
}

/// `/payments/*`. The server creates orders and decides when a booking is
/// paid; the app never marks anything paid.
class PaymentsRepository {
  const PaymentsRepository(this._dio);

  final Dio _dio;

  /// Creates (or returns the open) Cashfree order for a booking.
  Future<Payment> createOrder(String bookingId) => guardApi(() async {
    final res = await _dio.post<Object?>('/payments/orders', data: {'booking_id': bookingId});
    return Payment.fromJson(unwrapObject(res.data));
  });

  /// Asks the server for the order's real status after checkout returns. Only
  /// the order ID is sent: the server fetches the payments from Cashfree.
  Future<VerifyResult> verify({required String orderId}) => guardApi(() async {
    final res = await _dio.post<Object?>('/payments/verify', data: {'order_id': orderId});
    return VerifyResult(Payment.fromJson(unwrapObject(res.data)), pending: res.statusCode == 202);
  });
}

final paymentsRepositoryProvider = Provider<PaymentsRepository>(
  (ref) => PaymentsRepository(ref.watch(apiClientProvider)),
);

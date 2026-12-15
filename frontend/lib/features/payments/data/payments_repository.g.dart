// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'payments_repository.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_CheckoutOptions _$CheckoutOptionsFromJson(Map<String, dynamic> json) =>
    $checkedCreate(
      '_CheckoutOptions',
      json,
      ($checkedConvert) {
        final val = _CheckoutOptions(
          provider: $checkedConvert(
            'provider',
            (v) => v as String? ?? 'CASHFREE',
          ),
          orderId: $checkedConvert('order_id', (v) => v as String),
          paymentSessionId: $checkedConvert(
            'payment_session_id',
            (v) => v as String,
          ),
          environment: $checkedConvert('environment', (v) => v as String),
          amount: $checkedConvert('amount', (v) => (v as num).toInt()),
          currency: $checkedConvert('currency', (v) => v as String),
        );
        return val;
      },
      fieldKeyMap: const {
        'orderId': 'order_id',
        'paymentSessionId': 'payment_session_id',
      },
    );

Map<String, dynamic> _$CheckoutOptionsToJson(_CheckoutOptions instance) =>
    <String, dynamic>{
      'provider': instance.provider,
      'order_id': instance.orderId,
      'payment_session_id': instance.paymentSessionId,
      'environment': instance.environment,
      'amount': instance.amount,
      'currency': instance.currency,
    };

_Payment _$PaymentFromJson(Map<String, dynamic> json) => $checkedCreate(
  '_Payment',
  json,
  ($checkedConvert) {
    final val = _Payment(
      id: $checkedConvert('id', (v) => v as String),
      bookingId: $checkedConvert('booking_id', (v) => v as String),
      status: $checkedConvert(
        'status',
        (v) => $enumDecode(
          _$PaymentStatusEnumMap,
          v,
          unknownValue: PaymentStatus.unknown,
        ),
      ),
      amount: $checkedConvert('amount', (v) => (v as num).toInt()),
      refundedAmount: $checkedConvert(
        'refunded_amount',
        (v) => (v as num?)?.toInt() ?? 0,
      ),
      currency: $checkedConvert('currency', (v) => v as String),
      method: $checkedConvert('method', (v) => v as String?),
      failedAttempts: $checkedConvert(
        'failed_attempts',
        (v) => (v as num?)?.toInt() ?? 0,
      ),
      checkout: $checkedConvert(
        'checkout',
        (v) => v == null
            ? null
            : CheckoutOptions.fromJson(v as Map<String, dynamic>),
      ),
    );
    return val;
  },
  fieldKeyMap: const {
    'bookingId': 'booking_id',
    'refundedAmount': 'refunded_amount',
    'failedAttempts': 'failed_attempts',
  },
);

Map<String, dynamic> _$PaymentToJson(_Payment instance) => <String, dynamic>{
  'id': instance.id,
  'booking_id': instance.bookingId,
  'status': _$PaymentStatusEnumMap[instance.status]!,
  'amount': instance.amount,
  'refunded_amount': instance.refundedAmount,
  'currency': instance.currency,
  'method': instance.method,
  'failed_attempts': instance.failedAttempts,
  'checkout': instance.checkout?.toJson(),
};

const _$PaymentStatusEnumMap = {
  PaymentStatus.created: 'CREATED',
  PaymentStatus.authorized: 'AUTHORIZED',
  PaymentStatus.captured: 'CAPTURED',
  PaymentStatus.failed: 'FAILED',
  PaymentStatus.refundPending: 'REFUND_PENDING',
  PaymentStatus.refunded: 'REFUNDED',
  PaymentStatus.unknown: 'UNKNOWN',
};

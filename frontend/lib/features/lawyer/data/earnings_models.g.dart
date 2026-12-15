// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'earnings_models.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_LedgerBalances _$LedgerBalancesFromJson(
  Map<String, dynamic> json,
) => $checkedCreate('_LedgerBalances', json, ($checkedConvert) {
  final val = _LedgerBalances(
    pending: $checkedConvert('pending', (v) => (v as num?)?.toInt() ?? 0),
    available: $checkedConvert('available', (v) => (v as num?)?.toInt() ?? 0),
    inPayout: $checkedConvert('in_payout', (v) => (v as num?)?.toInt() ?? 0),
    total: $checkedConvert('total', (v) => (v as num?)?.toInt() ?? 0),
  );
  return val;
}, fieldKeyMap: const {'inPayout': 'in_payout'});

Map<String, dynamic> _$LedgerBalancesToJson(_LedgerBalances instance) =>
    <String, dynamic>{
      'pending': instance.pending,
      'available': instance.available,
      'in_payout': instance.inPayout,
      'total': instance.total,
    };

_LedgerTotals _$LedgerTotalsFromJson(Map<String, dynamic> json) =>
    $checkedCreate(
      '_LedgerTotals',
      json,
      ($checkedConvert) {
        final val = _LedgerTotals(
          bookingAmount: $checkedConvert(
            'booking_amount',
            (v) => (v as num?)?.toInt() ?? 0,
          ),
          platformFees: $checkedConvert(
            'platform_fees',
            (v) => (v as num?)?.toInt() ?? 0,
          ),
          refunds: $checkedConvert('refunds', (v) => (v as num?)?.toInt() ?? 0),
          adjustments: $checkedConvert(
            'adjustments',
            (v) => (v as num?)?.toInt() ?? 0,
          ),
          net: $checkedConvert('net', (v) => (v as num?)?.toInt() ?? 0),
          from: $checkedConvert('from', (v) => v as String?),
          to: $checkedConvert('to', (v) => v as String?),
        );
        return val;
      },
      fieldKeyMap: const {
        'bookingAmount': 'booking_amount',
        'platformFees': 'platform_fees',
      },
    );

Map<String, dynamic> _$LedgerTotalsToJson(_LedgerTotals instance) =>
    <String, dynamic>{
      'booking_amount': instance.bookingAmount,
      'platform_fees': instance.platformFees,
      'refunds': instance.refunds,
      'adjustments': instance.adjustments,
      'net': instance.net,
      'from': instance.from,
      'to': instance.to,
    };

_EarningsDashboard _$EarningsDashboardFromJson(Map<String, dynamic> json) =>
    $checkedCreate(
      '_EarningsDashboard',
      json,
      ($checkedConvert) {
        final val = _EarningsDashboard(
          currency: $checkedConvert('currency', (v) => v as String? ?? 'INR'),
          balances: $checkedConvert(
            'balances',
            (v) => v == null
                ? const LedgerBalances()
                : LedgerBalances.fromJson(v as Map<String, dynamic>),
          ),
          paidOut: $checkedConvert(
            'paid_out',
            (v) => (v as num?)?.toInt() ?? 0,
          ),
          period: $checkedConvert(
            'period',
            (v) => v == null
                ? const LedgerTotals()
                : LedgerTotals.fromJson(v as Map<String, dynamic>),
          ),
          lifetime: $checkedConvert(
            'lifetime',
            (v) => v == null
                ? const LedgerTotals()
                : LedgerTotals.fromJson(v as Map<String, dynamic>),
          ),
          releaseAfterDays: $checkedConvert(
            'release_after_days',
            (v) => (v as num?)?.toInt() ?? 7,
          ),
        );
        return val;
      },
      fieldKeyMap: const {
        'paidOut': 'paid_out',
        'releaseAfterDays': 'release_after_days',
      },
    );

Map<String, dynamic> _$EarningsDashboardToJson(_EarningsDashboard instance) =>
    <String, dynamic>{
      'currency': instance.currency,
      'balances': instance.balances.toJson(),
      'paid_out': instance.paidOut,
      'period': instance.period.toJson(),
      'lifetime': instance.lifetime.toJson(),
      'release_after_days': instance.releaseAfterDays,
    };

_LedgerTransaction _$LedgerTransactionFromJson(Map<String, dynamic> json) =>
    $checkedCreate(
      '_LedgerTransaction',
      json,
      ($checkedConvert) {
        final val = _LedgerTransaction(
          id: $checkedConvert('id', (v) => v as String),
          type: $checkedConvert(
            'type',
            (v) => $enumDecode(
              _$TransactionTypeEnumMap,
              v,
              unknownValue: TransactionType.unknown,
            ),
          ),
          amount: $checkedConvert('amount', (v) => (v as num).toInt()),
          bookingId: $checkedConvert('booking_id', (v) => v as String?),
          bookingReference: $checkedConvert(
            'booking_reference',
            (v) => v as String?,
          ),
          payoutId: $checkedConvert('payout_id', (v) => v as String?),
          description: $checkedConvert('description', (v) => v as String?),
          createdAt: $checkedConvert(
            'created_at',
            (v) => DateTime.parse(v as String),
          ),
        );
        return val;
      },
      fieldKeyMap: const {
        'bookingId': 'booking_id',
        'bookingReference': 'booking_reference',
        'payoutId': 'payout_id',
        'createdAt': 'created_at',
      },
    );

Map<String, dynamic> _$LedgerTransactionToJson(_LedgerTransaction instance) =>
    <String, dynamic>{
      'id': instance.id,
      'type': _$TransactionTypeEnumMap[instance.type]!,
      'amount': instance.amount,
      'booking_id': instance.bookingId,
      'booking_reference': instance.bookingReference,
      'payout_id': instance.payoutId,
      'description': instance.description,
      'created_at': instance.createdAt.toIso8601String(),
    };

const _$TransactionTypeEnumMap = {
  TransactionType.bookingAmount: 'BOOKING_AMOUNT',
  TransactionType.platformFee: 'PLATFORM_FEE',
  TransactionType.refund: 'REFUND',
  TransactionType.adjustment: 'ADJUSTMENT',
  TransactionType.payout: 'PAYOUT',
  TransactionType.payoutReversed: 'PAYOUT_REVERSED',
  TransactionType.unknown: 'UNKNOWN',
};

_LawyerPayout _$LawyerPayoutFromJson(Map<String, dynamic> json) =>
    $checkedCreate(
      '_LawyerPayout',
      json,
      ($checkedConvert) {
        final val = _LawyerPayout(
          id: $checkedConvert('id', (v) => v as String),
          amount: $checkedConvert('amount', (v) => (v as num).toInt()),
          currency: $checkedConvert('currency', (v) => v as String? ?? 'INR'),
          status: $checkedConvert(
            'status',
            (v) => $enumDecode(
              _$PayoutStatusEnumMap,
              v,
              unknownValue: PayoutStatus.unknown,
            ),
          ),
          utr: $checkedConvert('utr', (v) => v as String?),
          failureReason: $checkedConvert('failure_reason', (v) => v as String?),
          createdAt: $checkedConvert(
            'created_at',
            (v) => DateTime.parse(v as String),
          ),
          processingAt: $checkedConvert(
            'processing_at',
            (v) => v == null ? null : DateTime.parse(v as String),
          ),
          paidAt: $checkedConvert(
            'paid_at',
            (v) => v == null ? null : DateTime.parse(v as String),
          ),
          failedAt: $checkedConvert(
            'failed_at',
            (v) => v == null ? null : DateTime.parse(v as String),
          ),
          reversedAt: $checkedConvert(
            'reversed_at',
            (v) => v == null ? null : DateTime.parse(v as String),
          ),
        );
        return val;
      },
      fieldKeyMap: const {
        'failureReason': 'failure_reason',
        'createdAt': 'created_at',
        'processingAt': 'processing_at',
        'paidAt': 'paid_at',
        'failedAt': 'failed_at',
        'reversedAt': 'reversed_at',
      },
    );

Map<String, dynamic> _$LawyerPayoutToJson(_LawyerPayout instance) =>
    <String, dynamic>{
      'id': instance.id,
      'amount': instance.amount,
      'currency': instance.currency,
      'status': _$PayoutStatusEnumMap[instance.status]!,
      'utr': instance.utr,
      'failure_reason': instance.failureReason,
      'created_at': instance.createdAt.toIso8601String(),
      'processing_at': instance.processingAt?.toIso8601String(),
      'paid_at': instance.paidAt?.toIso8601String(),
      'failed_at': instance.failedAt?.toIso8601String(),
      'reversed_at': instance.reversedAt?.toIso8601String(),
    };

const _$PayoutStatusEnumMap = {
  PayoutStatus.pending: 'PENDING',
  PayoutStatus.processing: 'PROCESSING',
  PayoutStatus.completed: 'COMPLETED',
  PayoutStatus.failed: 'FAILED',
  PayoutStatus.reversed: 'REVERSED',
  PayoutStatus.unknown: 'UNKNOWN',
};

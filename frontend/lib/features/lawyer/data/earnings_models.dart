import 'package:freezed_annotation/freezed_annotation.dart';

part 'earnings_models.freezed.dart';
part 'earnings_models.g.dart';

// Everything here is computed by the server from its ledger; the app only
// shows it. Amounts are in paise.

/// What the lawyer is owed, by where it stands.
@freezed
abstract class LedgerBalances with _$LedgerBalances {
  const factory LedgerBalances({
    @Default(0) int pending,
    @Default(0) int available,
    @Default(0) int inPayout,
    @Default(0) int total,
  }) = _LedgerBalances;

  factory LedgerBalances.fromJson(Map<String, dynamic> json) => _$LedgerBalancesFromJson(json);
}

/// Earnings by kind. Platform fees and refunds are negative.
@freezed
abstract class LedgerTotals with _$LedgerTotals {
  const factory LedgerTotals({
    @Default(0) int bookingAmount,
    @Default(0) int platformFees,
    @Default(0) int refunds,
    @Default(0) int adjustments,
    @Default(0) int net,
    String? from,
    String? to,
  }) = _LedgerTotals;

  factory LedgerTotals.fromJson(Map<String, dynamic> json) => _$LedgerTotalsFromJson(json);
}

/// `GET /lawyer/earnings`.
@freezed
abstract class EarningsDashboard with _$EarningsDashboard {
  const factory EarningsDashboard({
    @Default('INR') String currency,
    @Default(LedgerBalances()) LedgerBalances balances,
    @Default(0) int paidOut,
    @Default(LedgerTotals()) LedgerTotals period,
    @Default(LedgerTotals()) LedgerTotals lifetime,
    @Default(7) int releaseAfterDays,
  }) = _EarningsDashboard;

  factory EarningsDashboard.fromJson(Map<String, dynamic> json) =>
      _$EarningsDashboardFromJson(json);
}

/// Kinds of transaction.
@JsonEnum(fieldRename: FieldRename.screamingSnake)
enum TransactionType {
  bookingAmount('Consultation fee'),
  platformFee('Platform fee'),
  refund('Refund to client'),
  adjustment('Adjustment'),
  payout('Payout'),
  payoutReversed('Payout returned'),
  @JsonValue('UNKNOWN')
  unknown('Other');

  const TransactionType(this.label);

  final String label;

  /// The value sent as `?type=`.
  String get code => switch (this) {
    bookingAmount => 'BOOKING_AMOUNT',
    platformFee => 'PLATFORM_FEE',
    refund => 'REFUND',
    adjustment => 'ADJUSTMENT',
    payout => 'PAYOUT',
    payoutReversed => 'PAYOUT_REVERSED',
    unknown => '',
  };
}

/// One line of the statement. Positive amounts add to what the lawyer is owed.
@freezed
abstract class LedgerTransaction with _$LedgerTransaction {
  const factory LedgerTransaction({
    required String id,
    @JsonKey(unknownEnumValue: TransactionType.unknown) required TransactionType type,
    required int amount,
    String? bookingId,
    String? bookingReference,
    String? payoutId,
    String? description,
    required DateTime createdAt,
  }) = _LedgerTransaction;

  factory LedgerTransaction.fromJson(Map<String, dynamic> json) =>
      _$LedgerTransactionFromJson(json);
}

@JsonEnum(fieldRename: FieldRename.screamingSnake)
enum PayoutStatus {
  pending('Pending'),
  processing('Processing'),
  completed('Paid'),
  failed('Failed'),
  reversed('Returned'),
  @JsonValue('UNKNOWN')
  unknown('Unknown');

  const PayoutStatus(this.label);

  final String label;
}

/// A payout to the lawyer's bank.
@freezed
abstract class LawyerPayout with _$LawyerPayout {
  const factory LawyerPayout({
    required String id,
    required int amount,
    @Default('INR') String currency,
    @JsonKey(unknownEnumValue: PayoutStatus.unknown) required PayoutStatus status,
    String? utr,
    String? failureReason,
    required DateTime createdAt,
    DateTime? processingAt,
    DateTime? paidAt,
    DateTime? failedAt,
    DateTime? reversedAt,
  }) = _LawyerPayout;

  factory LawyerPayout.fromJson(Map<String, dynamic> json) => _$LawyerPayoutFromJson(json);
}

import 'package:freezed_annotation/freezed_annotation.dart';

import '../../catalog/data/catalog_models.dart';
import '../../lawyers/data/lawyer_models.dart';

part 'booking_models.freezed.dart';
part 'booking_models.g.dart';

/// Booking statuses (docs/BOOKINGS.md). The server owns every transition.
@JsonEnum(fieldRename: FieldRename.screamingSnake)
enum BookingStatus {
  pending,
  paymentPending,
  confirmed,
  accepted,
  rejected,
  rescheduleRequested,
  inProgress,
  completed,
  cancelled,
  noShow,
  refundPending,
  refunded,
  @JsonValue('UNKNOWN')
  unknown;

  /// Value used by the API.
  String get wire => switch (this) {
    paymentPending => 'PAYMENT_PENDING',
    rescheduleRequested => 'RESCHEDULE_REQUESTED',
    inProgress => 'IN_PROGRESS',
    noShow => 'NO_SHOW',
    refundPending => 'REFUND_PENDING',
    _ => name.toUpperCase(),
  };

  String get label => switch (this) {
    pending => 'Awaiting payment',
    paymentPending => 'Payment in progress',
    confirmed => 'Paid · awaiting lawyer',
    accepted => 'Confirmed',
    rejected => 'Declined',
    rescheduleRequested => 'Reschedule requested',
    inProgress => 'In progress',
    completed => 'Completed',
    cancelled => 'Cancelled',
    noShow => 'Missed',
    refundPending => 'Refund in progress',
    refunded => 'Refunded',
    unknown => 'Updating',
  };

  /// Statuses of bookings that still lie ahead or are under way.
  static const active = [
    pending,
    paymentPending,
    confirmed,
    accepted,
    rescheduleRequested,
    inProgress,
  ];

  /// Statuses of finished bookings.
  static const past = [completed, cancelled, rejected, noShow, refundPending, refunded];

  bool get awaitsPayment => this == pending || this == paymentPending;
}

/// Who cancelled, why and when.
@freezed
abstract class BookingCancellation with _$BookingCancellation {
  const factory BookingCancellation({required String by, String? reason, required DateTime at}) =
      _BookingCancellation;

  factory BookingCancellation.fromJson(Map<String, dynamic> json) =>
      _$BookingCancellationFromJson(json);
}

/// An open request to move a booking.
@freezed
abstract class RescheduleRequest with _$RescheduleRequest {
  const factory RescheduleRequest({
    required DateTime startAt,
    required DateTime endAt,
    required String requestedBy,
    required DateTime requestedAt,
    String? reason,
  }) = _RescheduleRequest;

  factory RescheduleRequest.fromJson(Map<String, dynamic> json) =>
      _$RescheduleRequestFromJson(json);
}

/// A booking as the client sees it (`Booking`).
@freezed
abstract class Booking with _$Booking {
  const factory Booking({
    required String id,
    required String reference,
    @JsonKey(unknownEnumValue: BookingStatus.unknown) required BookingStatus status,
    required String lawyerId,
    required String lawyerName,

    /// Shown to the lawyer only.
    String? clientName,
    required String lawyerServiceId,
    required String serviceTitle,
    @JsonKey(fromJson: modeFromJson, toJson: modeToJson) required ConsultationMode mode,
    required DateTime startAt,
    required DateTime endAt,
    DateTime? holdExpiresAt,
    DateTime? acceptBy,
    required ClientPrice price,
    @Default(0) int refundAmount,
    BookingCancellation? cancellation,
    String? rejectionReason,
    RescheduleRequest? reschedule,
    @Default(0) int rescheduleCount,
    DateTime? paidAt,
    DateTime? acceptedAt,
    DateTime? startedAt,
    DateTime? completedAt,
    DateTime? refundedAt,
    @Default(<String>[]) List<String> allowedActions,
    required DateTime createdAt,
  }) = _Booking;

  const Booking._();

  factory Booking.fromJson(Map<String, dynamic> json) => _$BookingFromJson(json);

  bool can(String action) => allowedActions.contains(action);

  int get durationMinutes => endAt.difference(startAt).inMinutes;

  /// An unpaid hold the client can still pay for.
  bool canPayAt(DateTime now) =>
      status.awaitsPayment && holdExpiresAt != null && now.isBefore(holdExpiresAt!);
}

/// Allowed booking actions (from `allowed_actions`).
abstract final class BookingActions {
  static const cancel = 'cancel';
  static const reschedule = 'reschedule';
  static const respondReschedule = 'respond_reschedule';
  static const accept = 'accept';
  static const reject = 'reject';
  static const start = 'start';
  static const complete = 'complete';
}

/// Which bookings a list shows.
enum BookingsTab {
  upcoming('Upcoming'),
  past('Past');

  const BookingsTab(this.label);

  final String label;

  List<BookingStatus> get statuses => this == upcoming ? BookingStatus.active : BookingStatus.past;

  /// Soonest first for upcoming, most recent first for past.
  String get order => this == upcoming ? 'asc' : 'desc';
}

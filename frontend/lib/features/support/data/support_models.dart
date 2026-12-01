import 'package:freezed_annotation/freezed_annotation.dart';

part 'support_models.freezed.dart';
part 'support_models.g.dart';

// Support tickets and booking disputes, shaped like the API
// (backend/api/openapi.yaml, tag Support). Unknown codes parse as `unknown`
// so a newer server never breaks the app.

@JsonEnum(fieldRename: FieldRename.screamingSnake)
enum TicketCategory {
  booking('Booking', 'A booking, its time or the consultation'),
  payment('Payment', 'A charge or a payment that failed'),
  refund('Refund', 'A refund you expected'),
  lawyer('Lawyer', 'A lawyer or their conduct'),
  technical('Technical', 'The app, calls or files'),
  other('Something else', 'Anything else'),
  @JsonValue('UNKNOWN')
  unknown('Other', '');

  const TicketCategory(this.label, this.hint);

  final String label;
  final String hint;

  /// The categories someone can choose.
  static const choices = [booking, payment, refund, lawyer, technical, other];

  String get code => switch (this) {
    unknown => 'OTHER',
    _ => name.toUpperCase(),
  };
}

@JsonEnum(fieldRename: FieldRename.screamingSnake)
enum TicketStatus {
  open('Open'),
  inProgress('In progress'),
  waitingForUser('Waiting for you'),
  resolved('Resolved'),
  closed('Closed'),
  @JsonValue('UNKNOWN')
  unknown('Unknown');

  const TicketStatus(this.label);

  final String label;

  bool get isOpen => this == open || this == inProgress || this == waitingForUser;
}

@JsonEnum(fieldRename: FieldRename.screamingSnake)
enum AuthorType {
  requester,
  staff,
  system,
  @JsonValue('UNKNOWN')
  unknown,
}

/// A support ticket as its requester sees it.
@freezed
abstract class SupportTicket with _$SupportTicket {
  const factory SupportTicket({
    required String id,
    required String reference,
    @JsonKey(unknownEnumValue: TicketCategory.unknown) required TicketCategory category,
    required String subject,
    @JsonKey(unknownEnumValue: TicketStatus.unknown) required TicketStatus status,
    String? bookingId,
    @Default(false) bool hasDispute,
    required DateTime createdAt,
    required DateTime lastActivityAt,
  }) = _SupportTicket;

  factory SupportTicket.fromJson(Map<String, dynamic> json) => _$SupportTicketFromJson(json);
}

/// A file on a message (metadata only; the file is opened with a short-lived link).
@freezed
abstract class TicketAttachment with _$TicketAttachment {
  const factory TicketAttachment({
    required String id,
    required String filename,
    required String contentType,
    required int sizeBytes,
    required String status,
  }) = _TicketAttachment;

  factory TicketAttachment.fromJson(Map<String, dynamic> json) => _$TicketAttachmentFromJson(json);
}

@freezed
abstract class TicketMessage with _$TicketMessage {
  const factory TicketMessage({
    required String id,
    @JsonKey(unknownEnumValue: AuthorType.unknown) required AuthorType authorType,
    required String authorName,
    @Default('') String body,
    @Default(<TicketAttachment>[]) List<TicketAttachment> attachments,
    required DateTime createdAt,
  }) = _TicketMessage;

  factory TicketMessage.fromJson(Map<String, dynamic> json) => _$TicketMessageFromJson(json);
}

/// One entry of the ticket's activity (what happened, not what was said).
@freezed
abstract class TicketEvent with _$TicketEvent {
  const factory TicketEvent({
    required String id,
    required String actorType,
    required String actorName,
    required String action,
    String? from,
    String? to,
    required DateTime createdAt,
  }) = _TicketEvent;

  factory TicketEvent.fromJson(Map<String, dynamic> json) => _$TicketEventFromJson(json);
}

@JsonEnum(fieldRename: FieldRename.screamingSnake)
enum DisputeReason {
  lawyerNoShow('The lawyer did not attend'),
  consultationNotDelivered('The consultation did not happen as booked'),
  quality('The quality of the advice'),
  technicalProblem('A technical problem'),
  billing('A billing problem'),
  conduct("The lawyer's conduct"),
  other('Something else'),
  @JsonValue('UNKNOWN')
  unknown('Other');

  const DisputeReason(this.label);

  final String label;

  static const choices = [
    lawyerNoShow,
    consultationNotDelivered,
    quality,
    technicalProblem,
    billing,
    conduct,
    other,
  ];

  String get code => _screaming(name);
}

@JsonEnum(fieldRename: FieldRename.screamingSnake)
enum RequestedOutcome {
  fullRefund('A full refund'),
  partialRefund('A partial refund'),
  other('Something else'),
  @JsonValue('UNKNOWN')
  unknown('Other');

  const RequestedOutcome(this.label);

  final String label;

  static const choices = [fullRefund, partialRefund, other];

  String get code => _screaming(name);
}

@JsonEnum(fieldRename: FieldRename.screamingSnake)
enum DisputeStatus {
  open('Received'),
  underReview('Under review'),
  resolved('Decided'),
  withdrawn('Withdrawn'),
  @JsonValue('UNKNOWN')
  unknown('Unknown');

  const DisputeStatus(this.label);

  final String label;

  bool get isOpen => this == open || this == underReview;
}

@JsonEnum(fieldRename: FieldRename.screamingSnake)
enum DisputeOutcome {
  refundFull('Full refund'),
  refundPartial('Partial refund'),
  noRefund('No refund'),
  @JsonValue('UNKNOWN')
  unknown('Decided');

  const DisputeOutcome(this.label);

  final String label;
}

String _screaming(String camel) =>
    camel.replaceAllMapped(RegExp('[A-Z]'), (m) => '_${m[0]}').toUpperCase();

/// A booking dispute as the client or the lawyer sees it. The client gets the
/// support ticket; the lawyer gets their own statement.
@freezed
abstract class Dispute with _$Dispute {
  const factory Dispute({
    required String id,
    required String bookingId,
    String? ticketId,
    @JsonKey(unknownEnumValue: DisputeReason.unknown) required DisputeReason reason,
    required String description,
    @JsonKey(unknownEnumValue: RequestedOutcome.unknown) required RequestedOutcome requestedOutcome,
    @JsonKey(unknownEnumValue: DisputeStatus.unknown) required DisputeStatus status,
    String? lawyerResponse,
    @Default(false) bool lawyerResponded,
    DateTime? lawyerRespondedAt,
    @JsonKey(unknownEnumValue: DisputeOutcome.unknown) DisputeOutcome? outcome,
    @Default(0) int refundAmount,
    String? resolution,
    required DateTime createdAt,
    DateTime? decidedAt,
  }) = _Dispute;

  factory Dispute.fromJson(Map<String, dynamic> json) => _$DisputeFromJson(json);
}

/// A booking's dispute, or whether the client can raise one (the server decides).
@freezed
abstract class BookingDispute with _$BookingDispute {
  const factory BookingDispute({
    Dispute? dispute,
    @Default(false) bool canDispute,
    @Default('') String reason,
  }) = _BookingDispute;

  factory BookingDispute.fromJson(Map<String, dynamic> json) => _$BookingDisputeFromJson(json);
}

/// A ticket with its conversation, activity and dispute.
@freezed
abstract class TicketDetail with _$TicketDetail {
  const factory TicketDetail({
    required SupportTicket ticket,
    @Default(<TicketMessage>[]) List<TicketMessage> messages,
    @Default(<TicketEvent>[]) List<TicketEvent> events,
    Dispute? dispute,
  }) = _TicketDetail;

  factory TicketDetail.fromJson(Map<String, dynamic> json) => _$TicketDetailFromJson(json);
}

/// One page of the requester's tickets (offset pages).
@freezed
abstract class TicketPage with _$TicketPage {
  const factory TicketPage({
    @Default(<SupportTicket>[]) List<SupportTicket> items,
    required int page,
    required int pageSize,
    required int total,
  }) = _TicketPage;

  const TicketPage._();

  factory TicketPage.fromJson(Map<String, dynamic> json) => _$TicketPageFromJson(json);

  bool get hasMore => page * pageSize < total;
}

/// What a timeline entry says, in the requester's words.
String describeTicketEvent(TicketEvent e) {
  final who = e.actorType == 'REQUESTER' ? 'You' : e.actorName;
  String status(String? s) => TicketStatus.values
      .firstWhere((v) => _screaming(v.name) == s, orElse: () => TicketStatus.unknown)
      .label;
  return switch (e.action) {
    'CREATED' => '$who opened this request',
    'REPLIED' => '$who replied',
    'FILE_ATTACHED' => '$who attached ${e.to == '1' ? 'a file' : '${e.to ?? 'some'} files'}',
    'STATUS_CHANGED' => '$who changed the status to ${status(e.to)}',
    'DISPUTE_OPENED' => '$who opened a dispute',
    'DISPUTE_LAWYER_RESPONDED' => 'The lawyer responded to the dispute',
    'DISPUTE_REVIEW_STARTED' => 'Our team started reviewing the dispute',
    'DISPUTE_RESOLVED' => 'Our team decided the dispute',
    'DISPUTE_WITHDRAWN' => '$who withdrew the dispute',
    _ => '$who updated this request',
  };
}

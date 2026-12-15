// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'support_models.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_SupportTicket _$SupportTicketFromJson(Map<String, dynamic> json) =>
    $checkedCreate(
      '_SupportTicket',
      json,
      ($checkedConvert) {
        final val = _SupportTicket(
          id: $checkedConvert('id', (v) => v as String),
          reference: $checkedConvert('reference', (v) => v as String),
          category: $checkedConvert(
            'category',
            (v) => $enumDecode(
              _$TicketCategoryEnumMap,
              v,
              unknownValue: TicketCategory.unknown,
            ),
          ),
          subject: $checkedConvert('subject', (v) => v as String),
          status: $checkedConvert(
            'status',
            (v) => $enumDecode(
              _$TicketStatusEnumMap,
              v,
              unknownValue: TicketStatus.unknown,
            ),
          ),
          bookingId: $checkedConvert('booking_id', (v) => v as String?),
          hasDispute: $checkedConvert(
            'has_dispute',
            (v) => v as bool? ?? false,
          ),
          createdAt: $checkedConvert(
            'created_at',
            (v) => DateTime.parse(v as String),
          ),
          lastActivityAt: $checkedConvert(
            'last_activity_at',
            (v) => DateTime.parse(v as String),
          ),
        );
        return val;
      },
      fieldKeyMap: const {
        'bookingId': 'booking_id',
        'hasDispute': 'has_dispute',
        'createdAt': 'created_at',
        'lastActivityAt': 'last_activity_at',
      },
    );

Map<String, dynamic> _$SupportTicketToJson(_SupportTicket instance) =>
    <String, dynamic>{
      'id': instance.id,
      'reference': instance.reference,
      'category': _$TicketCategoryEnumMap[instance.category]!,
      'subject': instance.subject,
      'status': _$TicketStatusEnumMap[instance.status]!,
      'booking_id': instance.bookingId,
      'has_dispute': instance.hasDispute,
      'created_at': instance.createdAt.toIso8601String(),
      'last_activity_at': instance.lastActivityAt.toIso8601String(),
    };

const _$TicketCategoryEnumMap = {
  TicketCategory.booking: 'BOOKING',
  TicketCategory.payment: 'PAYMENT',
  TicketCategory.refund: 'REFUND',
  TicketCategory.lawyer: 'LAWYER',
  TicketCategory.technical: 'TECHNICAL',
  TicketCategory.other: 'OTHER',
  TicketCategory.unknown: 'UNKNOWN',
};

const _$TicketStatusEnumMap = {
  TicketStatus.open: 'OPEN',
  TicketStatus.inProgress: 'IN_PROGRESS',
  TicketStatus.waitingForUser: 'WAITING_FOR_USER',
  TicketStatus.resolved: 'RESOLVED',
  TicketStatus.closed: 'CLOSED',
  TicketStatus.unknown: 'UNKNOWN',
};

_TicketAttachment _$TicketAttachmentFromJson(Map<String, dynamic> json) =>
    $checkedCreate(
      '_TicketAttachment',
      json,
      ($checkedConvert) {
        final val = _TicketAttachment(
          id: $checkedConvert('id', (v) => v as String),
          filename: $checkedConvert('filename', (v) => v as String),
          contentType: $checkedConvert('content_type', (v) => v as String),
          sizeBytes: $checkedConvert('size_bytes', (v) => (v as num).toInt()),
          status: $checkedConvert('status', (v) => v as String),
        );
        return val;
      },
      fieldKeyMap: const {
        'contentType': 'content_type',
        'sizeBytes': 'size_bytes',
      },
    );

Map<String, dynamic> _$TicketAttachmentToJson(_TicketAttachment instance) =>
    <String, dynamic>{
      'id': instance.id,
      'filename': instance.filename,
      'content_type': instance.contentType,
      'size_bytes': instance.sizeBytes,
      'status': instance.status,
    };

_TicketMessage _$TicketMessageFromJson(Map<String, dynamic> json) =>
    $checkedCreate(
      '_TicketMessage',
      json,
      ($checkedConvert) {
        final val = _TicketMessage(
          id: $checkedConvert('id', (v) => v as String),
          authorType: $checkedConvert(
            'author_type',
            (v) => $enumDecode(
              _$AuthorTypeEnumMap,
              v,
              unknownValue: AuthorType.unknown,
            ),
          ),
          authorName: $checkedConvert('author_name', (v) => v as String),
          body: $checkedConvert('body', (v) => v as String? ?? ''),
          attachments: $checkedConvert(
            'attachments',
            (v) =>
                (v as List<dynamic>?)
                    ?.map(
                      (e) =>
                          TicketAttachment.fromJson(e as Map<String, dynamic>),
                    )
                    .toList() ??
                const <TicketAttachment>[],
          ),
          createdAt: $checkedConvert(
            'created_at',
            (v) => DateTime.parse(v as String),
          ),
        );
        return val;
      },
      fieldKeyMap: const {
        'authorType': 'author_type',
        'authorName': 'author_name',
        'createdAt': 'created_at',
      },
    );

Map<String, dynamic> _$TicketMessageToJson(_TicketMessage instance) =>
    <String, dynamic>{
      'id': instance.id,
      'author_type': _$AuthorTypeEnumMap[instance.authorType]!,
      'author_name': instance.authorName,
      'body': instance.body,
      'attachments': instance.attachments.map((e) => e.toJson()).toList(),
      'created_at': instance.createdAt.toIso8601String(),
    };

const _$AuthorTypeEnumMap = {
  AuthorType.requester: 'REQUESTER',
  AuthorType.staff: 'STAFF',
  AuthorType.system: 'SYSTEM',
  AuthorType.unknown: 'UNKNOWN',
};

_TicketEvent _$TicketEventFromJson(Map<String, dynamic> json) => $checkedCreate(
  '_TicketEvent',
  json,
  ($checkedConvert) {
    final val = _TicketEvent(
      id: $checkedConvert('id', (v) => v as String),
      actorType: $checkedConvert('actor_type', (v) => v as String),
      actorName: $checkedConvert('actor_name', (v) => v as String),
      action: $checkedConvert('action', (v) => v as String),
      from: $checkedConvert('from', (v) => v as String?),
      to: $checkedConvert('to', (v) => v as String?),
      createdAt: $checkedConvert(
        'created_at',
        (v) => DateTime.parse(v as String),
      ),
    );
    return val;
  },
  fieldKeyMap: const {
    'actorType': 'actor_type',
    'actorName': 'actor_name',
    'createdAt': 'created_at',
  },
);

Map<String, dynamic> _$TicketEventToJson(_TicketEvent instance) =>
    <String, dynamic>{
      'id': instance.id,
      'actor_type': instance.actorType,
      'actor_name': instance.actorName,
      'action': instance.action,
      'from': instance.from,
      'to': instance.to,
      'created_at': instance.createdAt.toIso8601String(),
    };

_Dispute _$DisputeFromJson(Map<String, dynamic> json) => $checkedCreate(
  '_Dispute',
  json,
  ($checkedConvert) {
    final val = _Dispute(
      id: $checkedConvert('id', (v) => v as String),
      bookingId: $checkedConvert('booking_id', (v) => v as String),
      ticketId: $checkedConvert('ticket_id', (v) => v as String?),
      reason: $checkedConvert(
        'reason',
        (v) => $enumDecode(
          _$DisputeReasonEnumMap,
          v,
          unknownValue: DisputeReason.unknown,
        ),
      ),
      description: $checkedConvert('description', (v) => v as String),
      requestedOutcome: $checkedConvert(
        'requested_outcome',
        (v) => $enumDecode(
          _$RequestedOutcomeEnumMap,
          v,
          unknownValue: RequestedOutcome.unknown,
        ),
      ),
      status: $checkedConvert(
        'status',
        (v) => $enumDecode(
          _$DisputeStatusEnumMap,
          v,
          unknownValue: DisputeStatus.unknown,
        ),
      ),
      lawyerResponse: $checkedConvert('lawyer_response', (v) => v as String?),
      lawyerResponded: $checkedConvert(
        'lawyer_responded',
        (v) => v as bool? ?? false,
      ),
      lawyerRespondedAt: $checkedConvert(
        'lawyer_responded_at',
        (v) => v == null ? null : DateTime.parse(v as String),
      ),
      outcome: $checkedConvert(
        'outcome',
        (v) => $enumDecodeNullable(
          _$DisputeOutcomeEnumMap,
          v,
          unknownValue: DisputeOutcome.unknown,
        ),
      ),
      refundAmount: $checkedConvert(
        'refund_amount',
        (v) => (v as num?)?.toInt() ?? 0,
      ),
      resolution: $checkedConvert('resolution', (v) => v as String?),
      createdAt: $checkedConvert(
        'created_at',
        (v) => DateTime.parse(v as String),
      ),
      decidedAt: $checkedConvert(
        'decided_at',
        (v) => v == null ? null : DateTime.parse(v as String),
      ),
    );
    return val;
  },
  fieldKeyMap: const {
    'bookingId': 'booking_id',
    'ticketId': 'ticket_id',
    'requestedOutcome': 'requested_outcome',
    'lawyerResponse': 'lawyer_response',
    'lawyerResponded': 'lawyer_responded',
    'lawyerRespondedAt': 'lawyer_responded_at',
    'refundAmount': 'refund_amount',
    'createdAt': 'created_at',
    'decidedAt': 'decided_at',
  },
);

Map<String, dynamic> _$DisputeToJson(_Dispute instance) => <String, dynamic>{
  'id': instance.id,
  'booking_id': instance.bookingId,
  'ticket_id': instance.ticketId,
  'reason': _$DisputeReasonEnumMap[instance.reason]!,
  'description': instance.description,
  'requested_outcome': _$RequestedOutcomeEnumMap[instance.requestedOutcome]!,
  'status': _$DisputeStatusEnumMap[instance.status]!,
  'lawyer_response': instance.lawyerResponse,
  'lawyer_responded': instance.lawyerResponded,
  'lawyer_responded_at': instance.lawyerRespondedAt?.toIso8601String(),
  'outcome': _$DisputeOutcomeEnumMap[instance.outcome],
  'refund_amount': instance.refundAmount,
  'resolution': instance.resolution,
  'created_at': instance.createdAt.toIso8601String(),
  'decided_at': instance.decidedAt?.toIso8601String(),
};

const _$DisputeReasonEnumMap = {
  DisputeReason.lawyerNoShow: 'LAWYER_NO_SHOW',
  DisputeReason.consultationNotDelivered: 'CONSULTATION_NOT_DELIVERED',
  DisputeReason.quality: 'QUALITY',
  DisputeReason.technicalProblem: 'TECHNICAL_PROBLEM',
  DisputeReason.billing: 'BILLING',
  DisputeReason.conduct: 'CONDUCT',
  DisputeReason.other: 'OTHER',
  DisputeReason.unknown: 'UNKNOWN',
};

const _$RequestedOutcomeEnumMap = {
  RequestedOutcome.fullRefund: 'FULL_REFUND',
  RequestedOutcome.partialRefund: 'PARTIAL_REFUND',
  RequestedOutcome.other: 'OTHER',
  RequestedOutcome.unknown: 'UNKNOWN',
};

const _$DisputeStatusEnumMap = {
  DisputeStatus.open: 'OPEN',
  DisputeStatus.underReview: 'UNDER_REVIEW',
  DisputeStatus.resolved: 'RESOLVED',
  DisputeStatus.withdrawn: 'WITHDRAWN',
  DisputeStatus.unknown: 'UNKNOWN',
};

const _$DisputeOutcomeEnumMap = {
  DisputeOutcome.refundFull: 'REFUND_FULL',
  DisputeOutcome.refundPartial: 'REFUND_PARTIAL',
  DisputeOutcome.noRefund: 'NO_REFUND',
  DisputeOutcome.unknown: 'UNKNOWN',
};

_BookingDispute _$BookingDisputeFromJson(Map<String, dynamic> json) =>
    $checkedCreate('_BookingDispute', json, ($checkedConvert) {
      final val = _BookingDispute(
        dispute: $checkedConvert(
          'dispute',
          (v) => v == null ? null : Dispute.fromJson(v as Map<String, dynamic>),
        ),
        canDispute: $checkedConvert('can_dispute', (v) => v as bool? ?? false),
        reason: $checkedConvert('reason', (v) => v as String? ?? ''),
      );
      return val;
    }, fieldKeyMap: const {'canDispute': 'can_dispute'});

Map<String, dynamic> _$BookingDisputeToJson(_BookingDispute instance) =>
    <String, dynamic>{
      'dispute': instance.dispute?.toJson(),
      'can_dispute': instance.canDispute,
      'reason': instance.reason,
    };

_TicketDetail _$TicketDetailFromJson(Map<String, dynamic> json) =>
    $checkedCreate('_TicketDetail', json, ($checkedConvert) {
      final val = _TicketDetail(
        ticket: $checkedConvert(
          'ticket',
          (v) => SupportTicket.fromJson(v as Map<String, dynamic>),
        ),
        messages: $checkedConvert(
          'messages',
          (v) =>
              (v as List<dynamic>?)
                  ?.map(
                    (e) => TicketMessage.fromJson(e as Map<String, dynamic>),
                  )
                  .toList() ??
              const <TicketMessage>[],
        ),
        events: $checkedConvert(
          'events',
          (v) =>
              (v as List<dynamic>?)
                  ?.map((e) => TicketEvent.fromJson(e as Map<String, dynamic>))
                  .toList() ??
              const <TicketEvent>[],
        ),
        dispute: $checkedConvert(
          'dispute',
          (v) => v == null ? null : Dispute.fromJson(v as Map<String, dynamic>),
        ),
      );
      return val;
    });

Map<String, dynamic> _$TicketDetailToJson(_TicketDetail instance) =>
    <String, dynamic>{
      'ticket': instance.ticket.toJson(),
      'messages': instance.messages.map((e) => e.toJson()).toList(),
      'events': instance.events.map((e) => e.toJson()).toList(),
      'dispute': instance.dispute?.toJson(),
    };

_TicketPage _$TicketPageFromJson(Map<String, dynamic> json) => $checkedCreate(
  '_TicketPage',
  json,
  ($checkedConvert) {
    final val = _TicketPage(
      items: $checkedConvert(
        'items',
        (v) =>
            (v as List<dynamic>?)
                ?.map((e) => SupportTicket.fromJson(e as Map<String, dynamic>))
                .toList() ??
            const <SupportTicket>[],
      ),
      page: $checkedConvert('page', (v) => (v as num).toInt()),
      pageSize: $checkedConvert('page_size', (v) => (v as num).toInt()),
      total: $checkedConvert('total', (v) => (v as num).toInt()),
    );
    return val;
  },
  fieldKeyMap: const {'pageSize': 'page_size'},
);

Map<String, dynamic> _$TicketPageToJson(_TicketPage instance) =>
    <String, dynamic>{
      'items': instance.items.map((e) => e.toJson()).toList(),
      'page': instance.page,
      'page_size': instance.pageSize,
      'total': instance.total,
    };

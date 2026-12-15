// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'booking_models.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_BookingCancellation _$BookingCancellationFromJson(Map<String, dynamic> json) =>
    $checkedCreate('_BookingCancellation', json, ($checkedConvert) {
      final val = _BookingCancellation(
        by: $checkedConvert('by', (v) => v as String),
        reason: $checkedConvert('reason', (v) => v as String?),
        at: $checkedConvert('at', (v) => DateTime.parse(v as String)),
      );
      return val;
    });

Map<String, dynamic> _$BookingCancellationToJson(
  _BookingCancellation instance,
) => <String, dynamic>{
  'by': instance.by,
  'reason': instance.reason,
  'at': instance.at.toIso8601String(),
};

_RescheduleRequest _$RescheduleRequestFromJson(Map<String, dynamic> json) =>
    $checkedCreate(
      '_RescheduleRequest',
      json,
      ($checkedConvert) {
        final val = _RescheduleRequest(
          startAt: $checkedConvert(
            'start_at',
            (v) => DateTime.parse(v as String),
          ),
          endAt: $checkedConvert('end_at', (v) => DateTime.parse(v as String)),
          requestedBy: $checkedConvert('requested_by', (v) => v as String),
          requestedAt: $checkedConvert(
            'requested_at',
            (v) => DateTime.parse(v as String),
          ),
          reason: $checkedConvert('reason', (v) => v as String?),
        );
        return val;
      },
      fieldKeyMap: const {
        'startAt': 'start_at',
        'endAt': 'end_at',
        'requestedBy': 'requested_by',
        'requestedAt': 'requested_at',
      },
    );

Map<String, dynamic> _$RescheduleRequestToJson(_RescheduleRequest instance) =>
    <String, dynamic>{
      'start_at': instance.startAt.toIso8601String(),
      'end_at': instance.endAt.toIso8601String(),
      'requested_by': instance.requestedBy,
      'requested_at': instance.requestedAt.toIso8601String(),
      'reason': instance.reason,
    };

_Booking _$BookingFromJson(Map<String, dynamic> json) => $checkedCreate(
  '_Booking',
  json,
  ($checkedConvert) {
    final val = _Booking(
      id: $checkedConvert('id', (v) => v as String),
      reference: $checkedConvert('reference', (v) => v as String),
      status: $checkedConvert(
        'status',
        (v) => $enumDecode(
          _$BookingStatusEnumMap,
          v,
          unknownValue: BookingStatus.unknown,
        ),
      ),
      lawyerId: $checkedConvert('lawyer_id', (v) => v as String),
      lawyerName: $checkedConvert('lawyer_name', (v) => v as String),
      clientName: $checkedConvert('client_name', (v) => v as String?),
      lawyerServiceId: $checkedConvert('lawyer_service_id', (v) => v as String),
      serviceTitle: $checkedConvert('service_title', (v) => v as String),
      mode: $checkedConvert('mode', (v) => modeFromJson(v)),
      startAt: $checkedConvert('start_at', (v) => DateTime.parse(v as String)),
      endAt: $checkedConvert('end_at', (v) => DateTime.parse(v as String)),
      holdExpiresAt: $checkedConvert(
        'hold_expires_at',
        (v) => v == null ? null : DateTime.parse(v as String),
      ),
      acceptBy: $checkedConvert(
        'accept_by',
        (v) => v == null ? null : DateTime.parse(v as String),
      ),
      price: $checkedConvert(
        'price',
        (v) => ClientPrice.fromJson(v as Map<String, dynamic>),
      ),
      refundAmount: $checkedConvert(
        'refund_amount',
        (v) => (v as num?)?.toInt() ?? 0,
      ),
      cancellation: $checkedConvert(
        'cancellation',
        (v) => v == null
            ? null
            : BookingCancellation.fromJson(v as Map<String, dynamic>),
      ),
      rejectionReason: $checkedConvert('rejection_reason', (v) => v as String?),
      reschedule: $checkedConvert(
        'reschedule',
        (v) => v == null
            ? null
            : RescheduleRequest.fromJson(v as Map<String, dynamic>),
      ),
      rescheduleCount: $checkedConvert(
        'reschedule_count',
        (v) => (v as num?)?.toInt() ?? 0,
      ),
      paidAt: $checkedConvert(
        'paid_at',
        (v) => v == null ? null : DateTime.parse(v as String),
      ),
      acceptedAt: $checkedConvert(
        'accepted_at',
        (v) => v == null ? null : DateTime.parse(v as String),
      ),
      startedAt: $checkedConvert(
        'started_at',
        (v) => v == null ? null : DateTime.parse(v as String),
      ),
      completedAt: $checkedConvert(
        'completed_at',
        (v) => v == null ? null : DateTime.parse(v as String),
      ),
      refundedAt: $checkedConvert(
        'refunded_at',
        (v) => v == null ? null : DateTime.parse(v as String),
      ),
      allowedActions: $checkedConvert(
        'allowed_actions',
        (v) =>
            (v as List<dynamic>?)?.map((e) => e as String).toList() ??
            const <String>[],
      ),
      createdAt: $checkedConvert(
        'created_at',
        (v) => DateTime.parse(v as String),
      ),
    );
    return val;
  },
  fieldKeyMap: const {
    'lawyerId': 'lawyer_id',
    'lawyerName': 'lawyer_name',
    'clientName': 'client_name',
    'lawyerServiceId': 'lawyer_service_id',
    'serviceTitle': 'service_title',
    'startAt': 'start_at',
    'endAt': 'end_at',
    'holdExpiresAt': 'hold_expires_at',
    'acceptBy': 'accept_by',
    'refundAmount': 'refund_amount',
    'rejectionReason': 'rejection_reason',
    'rescheduleCount': 'reschedule_count',
    'paidAt': 'paid_at',
    'acceptedAt': 'accepted_at',
    'startedAt': 'started_at',
    'completedAt': 'completed_at',
    'refundedAt': 'refunded_at',
    'allowedActions': 'allowed_actions',
    'createdAt': 'created_at',
  },
);

Map<String, dynamic> _$BookingToJson(_Booking instance) => <String, dynamic>{
  'id': instance.id,
  'reference': instance.reference,
  'status': _$BookingStatusEnumMap[instance.status]!,
  'lawyer_id': instance.lawyerId,
  'lawyer_name': instance.lawyerName,
  'client_name': instance.clientName,
  'lawyer_service_id': instance.lawyerServiceId,
  'service_title': instance.serviceTitle,
  'mode': modeToJson(instance.mode),
  'start_at': instance.startAt.toIso8601String(),
  'end_at': instance.endAt.toIso8601String(),
  'hold_expires_at': instance.holdExpiresAt?.toIso8601String(),
  'accept_by': instance.acceptBy?.toIso8601String(),
  'price': instance.price.toJson(),
  'refund_amount': instance.refundAmount,
  'cancellation': instance.cancellation?.toJson(),
  'rejection_reason': instance.rejectionReason,
  'reschedule': instance.reschedule?.toJson(),
  'reschedule_count': instance.rescheduleCount,
  'paid_at': instance.paidAt?.toIso8601String(),
  'accepted_at': instance.acceptedAt?.toIso8601String(),
  'started_at': instance.startedAt?.toIso8601String(),
  'completed_at': instance.completedAt?.toIso8601String(),
  'refunded_at': instance.refundedAt?.toIso8601String(),
  'allowed_actions': instance.allowedActions,
  'created_at': instance.createdAt.toIso8601String(),
};

const _$BookingStatusEnumMap = {
  BookingStatus.pending: 'PENDING',
  BookingStatus.paymentPending: 'PAYMENT_PENDING',
  BookingStatus.confirmed: 'CONFIRMED',
  BookingStatus.accepted: 'ACCEPTED',
  BookingStatus.rejected: 'REJECTED',
  BookingStatus.rescheduleRequested: 'RESCHEDULE_REQUESTED',
  BookingStatus.inProgress: 'IN_PROGRESS',
  BookingStatus.completed: 'COMPLETED',
  BookingStatus.cancelled: 'CANCELLED',
  BookingStatus.noShow: 'NO_SHOW',
  BookingStatus.refundPending: 'REFUND_PENDING',
  BookingStatus.refunded: 'REFUNDED',
  BookingStatus.unknown: 'UNKNOWN',
};

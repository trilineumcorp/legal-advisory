// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'consultation_models.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_ConsultationParticipant _$ConsultationParticipantFromJson(
  Map<String, dynamic> json,
) => $checkedCreate(
  '_ConsultationParticipant',
  json,
  ($checkedConvert) {
    final val = _ConsultationParticipant(
      role: $checkedConvert(
        'role',
        (v) => $enumDecode(
          _$ConsultationRoleEnumMap,
          v,
          unknownValue: ConsultationRole.unknown,
        ),
      ),
      name: $checkedConvert('name', (v) => v as String? ?? ''),
      isMe: $checkedConvert('is_me', (v) => v as bool? ?? false),
      inRoom: $checkedConvert('in_room', (v) => v as bool? ?? false),
      firstJoinedAt: $checkedConvert(
        'first_joined_at',
        (v) => v == null ? null : DateTime.parse(v as String),
      ),
      lastLeftAt: $checkedConvert(
        'last_left_at',
        (v) => v == null ? null : DateTime.parse(v as String),
      ),
      totalSeconds: $checkedConvert(
        'total_seconds',
        (v) => (v as num?)?.toInt() ?? 0,
      ),
      lateBySeconds: $checkedConvert(
        'late_by_seconds',
        (v) => (v as num?)?.toInt() ?? 0,
      ),
      leftEarlyBySeconds: $checkedConvert(
        'left_early_by_seconds',
        (v) => (v as num?)?.toInt() ?? 0,
      ),
    );
    return val;
  },
  fieldKeyMap: const {
    'isMe': 'is_me',
    'inRoom': 'in_room',
    'firstJoinedAt': 'first_joined_at',
    'lastLeftAt': 'last_left_at',
    'totalSeconds': 'total_seconds',
    'lateBySeconds': 'late_by_seconds',
    'leftEarlyBySeconds': 'left_early_by_seconds',
  },
);

Map<String, dynamic> _$ConsultationParticipantToJson(
  _ConsultationParticipant instance,
) => <String, dynamic>{
  'role': _$ConsultationRoleEnumMap[instance.role]!,
  'name': instance.name,
  'is_me': instance.isMe,
  'in_room': instance.inRoom,
  'first_joined_at': instance.firstJoinedAt?.toIso8601String(),
  'last_left_at': instance.lastLeftAt?.toIso8601String(),
  'total_seconds': instance.totalSeconds,
  'late_by_seconds': instance.lateBySeconds,
  'left_early_by_seconds': instance.leftEarlyBySeconds,
};

const _$ConsultationRoleEnumMap = {
  ConsultationRole.client: 'CLIENT',
  ConsultationRole.lawyer: 'LAWYER',
  ConsultationRole.unknown: 'UNKNOWN',
};

_ConsultationEvent _$ConsultationEventFromJson(Map<String, dynamic> json) =>
    $checkedCreate('_ConsultationEvent', json, ($checkedConvert) {
      final val = _ConsultationEvent(
        type: $checkedConvert('type', (v) => v as String),
        role: $checkedConvert(
          'role',
          (v) => $enumDecodeNullable(
            _$ConsultationRoleEnumMap,
            v,
            unknownValue: ConsultationRole.unknown,
          ),
        ),
        at: $checkedConvert('at', (v) => DateTime.parse(v as String)),
      );
      return val;
    });

Map<String, dynamic> _$ConsultationEventToJson(_ConsultationEvent instance) =>
    <String, dynamic>{
      'type': instance.type,
      'role': _$ConsultationRoleEnumMap[instance.role],
      'at': instance.at.toIso8601String(),
    };

_OfficeLocationAddress _$OfficeLocationAddressFromJson(
  Map<String, dynamic> json,
) => $checkedCreate('_OfficeLocationAddress', json, ($checkedConvert) {
  final val = _OfficeLocationAddress(
    line1: $checkedConvert('line1', (v) => v as String? ?? ''),
    line2: $checkedConvert('line2', (v) => v as String?),
    city: $checkedConvert('city', (v) => v as String? ?? ''),
    state: $checkedConvert('state', (v) => v as String? ?? ''),
    postalCode: $checkedConvert('postal_code', (v) => v as String? ?? ''),
  );
  return val;
}, fieldKeyMap: const {'postalCode': 'postal_code'});

Map<String, dynamic> _$OfficeLocationAddressToJson(
  _OfficeLocationAddress instance,
) => <String, dynamic>{
  'line1': instance.line1,
  'line2': instance.line2,
  'city': instance.city,
  'state': instance.state,
  'postal_code': instance.postalCode,
};

_GeoCoordinates _$GeoCoordinatesFromJson(Map<String, dynamic> json) =>
    $checkedCreate('_GeoCoordinates', json, ($checkedConvert) {
      final val = _GeoCoordinates(
        lat: $checkedConvert('lat', (v) => (v as num).toDouble()),
        lng: $checkedConvert('lng', (v) => (v as num).toDouble()),
      );
      return val;
    });

Map<String, dynamic> _$GeoCoordinatesToJson(_GeoCoordinates instance) =>
    <String, dynamic>{'lat': instance.lat, 'lng': instance.lng};

_ConsultationLocation _$ConsultationLocationFromJson(
  Map<String, dynamic> json,
) => $checkedCreate('_ConsultationLocation', json, ($checkedConvert) {
  final val = _ConsultationLocation(
    address: $checkedConvert(
      'address',
      (v) => OfficeLocationAddress.fromJson(v as Map<String, dynamic>),
    ),
    point: $checkedConvert(
      'point',
      (v) =>
          v == null ? null : GeoCoordinates.fromJson(v as Map<String, dynamic>),
    ),
  );
  return val;
});

Map<String, dynamic> _$ConsultationLocationToJson(
  _ConsultationLocation instance,
) => <String, dynamic>{
  'address': instance.address.toJson(),
  'point': instance.point?.toJson(),
};

_Consultation _$ConsultationFromJson(
  Map<String, dynamic> json,
) => $checkedCreate(
  '_Consultation',
  json,
  ($checkedConvert) {
    final val = _Consultation(
      bookingId: $checkedConvert('booking_id', (v) => v as String),
      reference: $checkedConvert('reference', (v) => v as String? ?? ''),
      mode: $checkedConvert('mode', (v) => modeFromJson(v)),
      status: $checkedConvert(
        'status',
        (v) => $enumDecode(
          _$ConsultationStatusEnumMap,
          v,
          unknownValue: ConsultationStatus.unknown,
        ),
      ),
      serviceTitle: $checkedConvert('service_title', (v) => v as String? ?? ''),
      startAt: $checkedConvert('start_at', (v) => DateTime.parse(v as String)),
      endAt: $checkedConvert('end_at', (v) => DateTime.parse(v as String)),
      opensAt: $checkedConvert('opens_at', (v) => DateTime.parse(v as String)),
      closesAt: $checkedConvert(
        'closes_at',
        (v) => DateTime.parse(v as String),
      ),
      canJoin: $checkedConvert('can_join', (v) => v as bool? ?? false),
      joinBlockedReason: $checkedConvert(
        'join_blocked_reason',
        (v) => $enumDecodeNullable(
          _$JoinBlockedEnumMap,
          v,
          unknownValue: JoinBlocked.unknown,
        ),
      ),
      canEnd: $checkedConvert('can_end', (v) => v as bool? ?? false),
      myRole: $checkedConvert(
        'my_role',
        (v) => $enumDecode(
          _$ConsultationRoleEnumMap,
          v,
          unknownValue: ConsultationRole.unknown,
        ),
      ),
      participants: $checkedConvert(
        'participants',
        (v) =>
            (v as List<dynamic>?)
                ?.map(
                  (e) => ConsultationParticipant.fromJson(
                    e as Map<String, dynamic>,
                  ),
                )
                .toList() ??
            const <ConsultationParticipant>[],
      ),
      timeline: $checkedConvert(
        'timeline',
        (v) =>
            (v as List<dynamic>?)
                ?.map(
                  (e) => ConsultationEvent.fromJson(e as Map<String, dynamic>),
                )
                .toList() ??
            const <ConsultationEvent>[],
      ),
      location: $checkedConvert(
        'location',
        (v) => v == null
            ? null
            : ConsultationLocation.fromJson(v as Map<String, dynamic>),
      ),
      underReview: $checkedConvert('under_review', (v) => v as bool? ?? false),
    );
    return val;
  },
  fieldKeyMap: const {
    'bookingId': 'booking_id',
    'serviceTitle': 'service_title',
    'startAt': 'start_at',
    'endAt': 'end_at',
    'opensAt': 'opens_at',
    'closesAt': 'closes_at',
    'canJoin': 'can_join',
    'joinBlockedReason': 'join_blocked_reason',
    'canEnd': 'can_end',
    'myRole': 'my_role',
    'underReview': 'under_review',
  },
);

Map<String, dynamic> _$ConsultationToJson(_Consultation instance) =>
    <String, dynamic>{
      'booking_id': instance.bookingId,
      'reference': instance.reference,
      'mode': modeToJson(instance.mode),
      'status': _$ConsultationStatusEnumMap[instance.status]!,
      'service_title': instance.serviceTitle,
      'start_at': instance.startAt.toIso8601String(),
      'end_at': instance.endAt.toIso8601String(),
      'opens_at': instance.opensAt.toIso8601String(),
      'closes_at': instance.closesAt.toIso8601String(),
      'can_join': instance.canJoin,
      'join_blocked_reason': _$JoinBlockedEnumMap[instance.joinBlockedReason],
      'can_end': instance.canEnd,
      'my_role': _$ConsultationRoleEnumMap[instance.myRole]!,
      'participants': instance.participants.map((e) => e.toJson()).toList(),
      'timeline': instance.timeline.map((e) => e.toJson()).toList(),
      'location': instance.location?.toJson(),
      'under_review': instance.underReview,
    };

const _$ConsultationStatusEnumMap = {
  ConsultationStatus.scheduled: 'SCHEDULED',
  ConsultationStatus.started: 'STARTED',
  ConsultationStatus.completed: 'COMPLETED',
  ConsultationStatus.cancelled: 'CANCELLED',
  ConsultationStatus.noShow: 'NO_SHOW',
  ConsultationStatus.unknown: 'UNKNOWN',
};

const _$JoinBlockedEnumMap = {
  JoinBlocked.notAccepted: 'NOT_ACCEPTED',
  JoinBlocked.tooEarly: 'TOO_EARLY',
  JoinBlocked.timePassed: 'TIME_PASSED',
  JoinBlocked.finished: 'FINISHED',
  JoinBlocked.unknown: 'UNKNOWN',
};

_LiveKitAccess _$LiveKitAccessFromJson(Map<String, dynamic> json) =>
    $checkedCreate(
      '_LiveKitAccess',
      json,
      ($checkedConvert) {
        final val = _LiveKitAccess(
          url: $checkedConvert('url', (v) => v as String),
          token: $checkedConvert('token', (v) => v as String),
          room: $checkedConvert('room', (v) => v as String),
          identity: $checkedConvert('identity', (v) => v as String),
          expiresAt: $checkedConvert(
            'expires_at',
            (v) => DateTime.parse(v as String),
          ),
          publishVideo: $checkedConvert(
            'publish_video',
            (v) => v as bool? ?? false,
          ),
        );
        return val;
      },
      fieldKeyMap: const {
        'expiresAt': 'expires_at',
        'publishVideo': 'publish_video',
      },
    );

Map<String, dynamic> _$LiveKitAccessToJson(_LiveKitAccess instance) =>
    <String, dynamic>{
      'url': instance.url,
      'token': instance.token,
      'room': instance.room,
      'identity': instance.identity,
      'expires_at': instance.expiresAt.toIso8601String(),
      'publish_video': instance.publishVideo,
    };

_ConsultationJoin _$ConsultationJoinFromJson(Map<String, dynamic> json) =>
    $checkedCreate('_ConsultationJoin', json, ($checkedConvert) {
      final val = _ConsultationJoin(
        kind: $checkedConvert('kind', (v) => v as String),
        livekit: $checkedConvert(
          'livekit',
          (v) => v == null
              ? null
              : LiveKitAccess.fromJson(v as Map<String, dynamic>),
        ),
        consultation: $checkedConvert(
          'consultation',
          (v) => Consultation.fromJson(v as Map<String, dynamic>),
        ),
      );
      return val;
    });

Map<String, dynamic> _$ConsultationJoinToJson(_ConsultationJoin instance) =>
    <String, dynamic>{
      'kind': instance.kind,
      'livekit': instance.livekit?.toJson(),
      'consultation': instance.consultation.toJson(),
    };

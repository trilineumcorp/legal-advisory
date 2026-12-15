// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'review_models.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_OwnReview _$OwnReviewFromJson(Map<String, dynamic> json) => $checkedCreate(
  '_OwnReview',
  json,
  ($checkedConvert) {
    final val = _OwnReview(
      id: $checkedConvert('id', (v) => v as String),
      bookingId: $checkedConvert('booking_id', (v) => v as String),
      rating: $checkedConvert('rating', (v) => (v as num).toInt()),
      professionalism: $checkedConvert(
        'professionalism',
        (v) => (v as num).toInt(),
      ),
      communication: $checkedConvert(
        'communication',
        (v) => (v as num).toInt(),
      ),
      timeliness: $checkedConvert('timeliness', (v) => (v as num).toInt()),
      comment: $checkedConvert('comment', (v) => v as String?),
      status: $checkedConvert(
        'status',
        (v) => $enumDecode(
          _$ReviewStatusEnumMap,
          v,
          unknownValue: ReviewStatus.unknown,
        ),
      ),
      canEdit: $checkedConvert('can_edit', (v) => v as bool? ?? false),
      editableUntil: $checkedConvert(
        'editable_until',
        (v) => DateTime.parse(v as String),
      ),
      editedAt: $checkedConvert(
        'edited_at',
        (v) => v == null ? null : DateTime.parse(v as String),
      ),
      createdAt: $checkedConvert(
        'created_at',
        (v) => DateTime.parse(v as String),
      ),
    );
    return val;
  },
  fieldKeyMap: const {
    'bookingId': 'booking_id',
    'canEdit': 'can_edit',
    'editableUntil': 'editable_until',
    'editedAt': 'edited_at',
    'createdAt': 'created_at',
  },
);

Map<String, dynamic> _$OwnReviewToJson(_OwnReview instance) =>
    <String, dynamic>{
      'id': instance.id,
      'booking_id': instance.bookingId,
      'rating': instance.rating,
      'professionalism': instance.professionalism,
      'communication': instance.communication,
      'timeliness': instance.timeliness,
      'comment': instance.comment,
      'status': _$ReviewStatusEnumMap[instance.status]!,
      'can_edit': instance.canEdit,
      'editable_until': instance.editableUntil.toIso8601String(),
      'edited_at': instance.editedAt?.toIso8601String(),
      'created_at': instance.createdAt.toIso8601String(),
    };

const _$ReviewStatusEnumMap = {
  ReviewStatus.visible: 'VISIBLE',
  ReviewStatus.hiddenPendingReview: 'HIDDEN_PENDING_REVIEW',
  ReviewStatus.hidden: 'HIDDEN',
  ReviewStatus.deleted: 'DELETED',
  ReviewStatus.unknown: 'UNKNOWN',
};

_BookingReview _$BookingReviewFromJson(Map<String, dynamic> json) =>
    $checkedCreate(
      '_BookingReview',
      json,
      ($checkedConvert) {
        final val = _BookingReview(
          review: $checkedConvert(
            'review',
            (v) => v == null
                ? null
                : OwnReview.fromJson(v as Map<String, dynamic>),
          ),
          canReview: $checkedConvert('can_review', (v) => v as bool? ?? false),
          blockedReason: $checkedConvert(
            'blocked_reason',
            (v) => $enumDecodeNullable(
              _$ReviewBlockedEnumMap,
              v,
              unknownValue: ReviewBlocked.unknown,
            ),
          ),
          reviewUntil: $checkedConvert(
            'review_until',
            (v) => v == null ? null : DateTime.parse(v as String),
          ),
        );
        return val;
      },
      fieldKeyMap: const {
        'canReview': 'can_review',
        'blockedReason': 'blocked_reason',
        'reviewUntil': 'review_until',
      },
    );

Map<String, dynamic> _$BookingReviewToJson(_BookingReview instance) =>
    <String, dynamic>{
      'review': instance.review?.toJson(),
      'can_review': instance.canReview,
      'blocked_reason': _$ReviewBlockedEnumMap[instance.blockedReason],
      'review_until': instance.reviewUntil?.toIso8601String(),
    };

const _$ReviewBlockedEnumMap = {
  ReviewBlocked.notCompleted: 'NOT_COMPLETED',
  ReviewBlocked.windowClosed: 'WINDOW_CLOSED',
  ReviewBlocked.unknown: 'UNKNOWN',
};

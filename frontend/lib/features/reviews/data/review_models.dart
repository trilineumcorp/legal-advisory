import 'package:freezed_annotation/freezed_annotation.dart';

part 'review_models.freezed.dart';
part 'review_models.g.dart';

/// Where a review is in moderation.
@JsonEnum(fieldRename: FieldRename.screamingSnake)
enum ReviewStatus {
  visible,

  /// Reported enough times to be hidden until a moderator decides.
  hiddenPendingReview,
  hidden,
  deleted,
  @JsonValue('UNKNOWN')
  unknown,
}

/// Why a booking cannot be reviewed.
@JsonEnum(fieldRename: FieldRename.screamingSnake)
enum ReviewBlocked {
  notCompleted,
  windowClosed,
  @JsonValue('UNKNOWN')
  unknown,
}

/// A review as its author sees it (`OwnReview`).
@freezed
abstract class OwnReview with _$OwnReview {
  const factory OwnReview({
    required String id,
    required String bookingId,
    required int rating,
    required int professionalism,
    required int communication,
    required int timeliness,
    String? comment,
    @JsonKey(unknownEnumValue: ReviewStatus.unknown) required ReviewStatus status,
    @Default(false) bool canEdit,
    required DateTime editableUntil,
    DateTime? editedAt,
    required DateTime createdAt,
  }) = _OwnReview;

  factory OwnReview.fromJson(Map<String, dynamic> json) => _$OwnReviewFromJson(json);
}

/// The caller's review of a booking, or whether they can write one
/// (`BookingReview`). The server decides.
@freezed
abstract class BookingReview with _$BookingReview {
  const factory BookingReview({
    OwnReview? review,
    @Default(false) bool canReview,
    @JsonKey(unknownEnumValue: ReviewBlocked.unknown) ReviewBlocked? blockedReason,
    DateTime? reviewUntil,
  }) = _BookingReview;

  factory BookingReview.fromJson(Map<String, dynamic> json) => _$BookingReviewFromJson(json);
}

/// The four ratings of a review.
class ReviewRatings {
  const ReviewRatings({
    required this.overall,
    required this.professionalism,
    required this.communication,
    required this.timeliness,
  });

  final int overall;
  final int professionalism;
  final int communication;
  final int timeliness;

  Map<String, Object?> toJson() => {
    'rating': overall,
    'professionalism': professionalism,
    'communication': communication,
    'timeliness': timeliness,
  };
}

/// Why a review is being reported.
enum ReviewReportReason {
  spam('SPAM', 'Spam or advertising'),
  abusive('ABUSIVE', 'Abusive or offensive'),
  falseInfo('FALSE_INFO', 'False information'),
  privacy('PRIVACY', 'Reveals private information'),
  other('OTHER', 'Something else');

  const ReviewReportReason(this.code, this.label);

  final String code;
  final String label;
}

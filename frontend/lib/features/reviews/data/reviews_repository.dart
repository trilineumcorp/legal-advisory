import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/envelope.dart';
import '../../../core/network/guard.dart';
import 'review_models.dart';

/// Writing, editing and reporting reviews. The server decides who may do what;
/// the reviewer and the lawyer come from the booking, never from the app.
class ReviewsRepository {
  const ReviewsRepository(this._dio);

  final Dio _dio;

  String _bookingPath(String bookingId) => '/bookings/${Uri.encodeComponent(bookingId)}/review';

  String _reviewPath(String reviewId) => '/reviews/${Uri.encodeComponent(reviewId)}';

  Future<BookingReview> forBooking(String bookingId) => guardApi(() async {
    final res = await _dio.get<Object?>(_bookingPath(bookingId));
    return BookingReview.fromJson(unwrapObject(res.data));
  });

  Future<OwnReview> create(String bookingId, ReviewRatings ratings, String comment) =>
      guardApi(() async {
        final res = await _dio.post<Object?>(
          _bookingPath(bookingId),
          data: {...ratings.toJson(), if (comment.trim().isNotEmpty) 'comment': comment.trim()},
        );
        return OwnReview.fromJson(unwrapObject(res.data));
      });

  /// An empty comment clears it.
  Future<OwnReview> edit(String reviewId, ReviewRatings ratings, String comment) =>
      guardApi(() async {
        final res = await _dio.patch<Object?>(
          _reviewPath(reviewId),
          data: {...ratings.toJson(), 'comment': comment.trim()},
        );
        return OwnReview.fromJson(unwrapObject(res.data));
      });

  Future<void> report(String reviewId, ReviewReportReason reason, String details) =>
      guardApi(() async {
        await _dio.post<Object?>(
          '${_reviewPath(reviewId)}/reports',
          data: {
            'reason_code': reason.code,
            if (details.trim().isNotEmpty) 'details': details.trim(),
          },
        );
      });
}

final reviewsRepositoryProvider = Provider<ReviewsRepository>(
  (ref) => ReviewsRepository(ref.watch(apiClientProvider)),
);

/// The caller's review of a booking, or whether they can write one.
final bookingReviewProvider = FutureProvider.autoDispose.family<BookingReview, String>(
  (ref, bookingId) => ref.watch(reviewsRepositoryProvider).forBooking(bookingId),
  retry: (_, _) => null,
);

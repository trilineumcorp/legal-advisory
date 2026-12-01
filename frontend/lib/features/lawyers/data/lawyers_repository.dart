import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/format/formatters.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/envelope.dart';
import '../../../core/network/guard.dart';
import '../../../core/pagination/paged.dart';
import 'lawyer_filters.dart';
import 'lawyer_models.dart';

/// Reviews page with the rating summary.
class ReviewsPage extends Paged<PublicReview> {
  const ReviewsPage(super.items, super.nextCursor, this.summary);

  final ReviewSummary summary;
}

/// The public lawyer directory (`/lawyers/*`). Only verified, active lawyers
/// are returned; private documents and contact details are never included.
class LawyersRepository {
  const LawyersRepository(this._dio);

  final Dio _dio;

  /// A page of search results.
  Future<Paged<PublicLawyer>> search(LawyerFilters filters, {String? cursor, int limit = 20}) =>
      guardApi(() async {
        final res = await _dio.get<Object?>(
          '/lawyers',
          queryParameters: {...filters.toQuery(), 'limit': limit, 'cursor': ?cursor},
        );
        return Paged.fromBody(res.data, PublicLawyer.fromJson);
      });

  /// A public profile by ID or slug.
  Future<LawyerProfile> profile(String idOrSlug) => guardApi(() async {
    final res = await _dio.get<Object?>('/lawyers/${Uri.encodeComponent(idOrSlug)}');
    return LawyerProfile.fromJson(unwrapObject(res.data));
  });

  /// Active services with client prices, cheapest first.
  Future<List<PublicService>> services(String idOrSlug) => guardApi(() async {
    final res = await _dio.get<Object?>('/lawyers/${Uri.encodeComponent(idOrSlug)}/services');
    return Paged.fromBody(res.data, PublicService.fromJson).items;
  });

  /// Visible reviews, newest first.
  Future<ReviewsPage> reviews(String idOrSlug, {String? cursor, int limit = 20}) =>
      guardApi(() async {
        final res = await _dio.get<Object?>(
          '/lawyers/${Uri.encodeComponent(idOrSlug)}/reviews',
          queryParameters: {'limit': limit, 'cursor': ?cursor},
        );
        final page = Paged.fromBody(res.data, PublicReview.fromJson);
        final summary = unwrapObject(res.data)['summary'];
        return ReviewsPage(
          page.items,
          page.nextCursor,
          summary is Map<String, dynamic> ? ReviewSummary.fromJson(summary) : const ReviewSummary(),
        );
      });

  /// Bookable slots for a service, computed on the server.
  Future<LawyerAvailability> availability(
    String idOrSlug, {
    required String serviceId,
    DateTime? from,
    int days = 14,
  }) => guardApi(() async {
    final res = await _dio.get<Object?>(
      '/lawyers/${Uri.encodeComponent(idOrSlug)}/availability',
      queryParameters: {
        'service_id': serviceId,
        'days': days,
        if (from != null) 'from': Fmt.isoDate(from),
      },
    );
    return LawyerAvailability.fromJson(unwrapObject(res.data));
  });
}

final lawyersRepositoryProvider = Provider<LawyersRepository>(
  (ref) => LawyersRepository(ref.watch(apiClientProvider)),
);

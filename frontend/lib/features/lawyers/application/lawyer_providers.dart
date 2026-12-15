import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/pagination/paged.dart';
import '../data/lawyer_filters.dart';
import '../data/lawyer_models.dart';
import '../data/lawyers_repository.dart';

/// Search results for a set of filters, one page at a time.
class LawyerSearchNotifier extends PagedNotifier<PublicLawyer> {
  LawyerSearchNotifier(this.filters);

  final LawyerFilters filters;

  @override
  Future<Paged<PublicLawyer>> fetch(String? cursor) =>
      ref.read(lawyersRepositoryProvider).search(filters, cursor: cursor);
}

final lawyerSearchProvider = AsyncNotifierProvider.autoDispose
    .family<LawyerSearchNotifier, PagedState<PublicLawyer>, LawyerFilters>(
      LawyerSearchNotifier.new,
    );

/// The server's recommended lawyers (featured, then rating) for the home
/// screen, in a city when one is given.
final recommendedLawyersProvider = FutureProvider.autoDispose.family<List<PublicLawyer>, String?>((
  ref,
  city,
) async {
  final page = await ref
      .watch(lawyersRepositoryProvider)
      .search(LawyerFilters(sort: LawyerSort.recommended, city: city), limit: 10);
  return page.items;
});

/// A public lawyer profile.
final lawyerProfileProvider = FutureProvider.autoDispose.family<LawyerProfile, String>(
  (ref, id) => ref.watch(lawyersRepositoryProvider).profile(id),
);

/// A lawyer's active services with client prices.
final lawyerServicesProvider = FutureProvider.autoDispose.family<List<PublicService>, String>(
  (ref, id) => ref.watch(lawyersRepositoryProvider).services(id),
);

/// A lawyer's reviews with the rating summary of the first page.
class LawyerReviewsNotifier extends PagedNotifier<PublicReview> {
  LawyerReviewsNotifier(this.lawyerId);

  final String lawyerId;

  /// Rating summary from the latest page.
  ReviewSummary summary = const ReviewSummary();

  @override
  Future<Paged<PublicReview>> fetch(String? cursor) async {
    final page = await ref.read(lawyersRepositoryProvider).reviews(lawyerId, cursor: cursor);
    summary = page.summary;
    return page;
  }
}

final lawyerReviewsProvider = AsyncNotifierProvider.autoDispose
    .family<LawyerReviewsNotifier, PagedState<PublicReview>, String>(LawyerReviewsNotifier.new);

/// The first few reviews, for the profile preview.
final reviewPreviewProvider = FutureProvider.autoDispose.family<ReviewsPage, String>(
  (ref, id) => ref.watch(lawyersRepositoryProvider).reviews(id, limit: 3),
);

/// Key for an availability query: lawyer, service and first day.
typedef AvailabilityKey = ({String lawyerId, String serviceId, DateTime from});

/// Bookable slots for 14 days from `from`, computed on the server.
final availabilityProvider = FutureProvider.autoDispose.family<LawyerAvailability, AvailabilityKey>(
  (ref, key) => ref
      .watch(lawyersRepositoryProvider)
      .availability(key.lawyerId, serviceId: key.serviceId, from: key.from),
);

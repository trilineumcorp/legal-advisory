import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../core/format/formatters.dart';
import '../../catalog/data/catalog_models.dart';

part 'lawyer_filters.freezed.dart';

/// Sort orders offered by `GET /lawyers`.
enum LawyerSort {
  recommended('recommended', 'Recommended'),
  relevance('relevance', 'Best match'),
  rating('rating', 'Highest rated'),
  experience('experience', 'Most experienced'),
  feeLow('fee_low', 'Fee: low to high'),
  feeHigh('fee_high', 'Fee: high to low'),
  newest('newest', 'Recently verified');

  const LawyerSort(this.wire, this.label);

  final String wire;
  final String label;
}

/// Filters for lawyer search. Every field maps to a query parameter of
/// `GET /lawyers`; the server applies them. Equality makes it usable as a
/// provider key, so each distinct search is cached separately.
@freezed
abstract class LawyerFilters with _$LawyerFilters {
  const factory LawyerFilters({
    /// Free text (at least 2 characters).
    String? query,

    /// Category slug, with its display name for chips.
    String? categorySlug,
    String? categoryName,

    /// Service slug from `GET /services`, with its display name.
    String? serviceSlug,
    String? serviceName,
    String? city,

    /// ISO 3166-2:IN code.
    String? state,

    /// ISO 639 code.
    String? language,
    int? minExperience,
    ConsultationMode? mode,

    /// Fees in paise.
    int? minFee,
    int? maxFee,
    double? minRating,

    /// Only lawyers with a free slot within this many days (1–14).
    int? availableWithinDays,

    /// Only lawyers with a free slot on this date.
    DateTime? availableOn,
    LawyerSort? sort,
  }) = _LawyerFilters;

  const LawyerFilters._();

  /// The free text the API accepts (2 to 100 characters), or null.
  String? get effectiveQuery {
    final q = query?.trim() ?? '';
    return q.length >= 2 ? (q.length > 100 ? q.substring(0, 100) : q) : null;
  }

  /// The sort the server will use when none is chosen.
  LawyerSort get effectiveSort =>
      sort ?? (effectiveQuery != null ? LawyerSort.relevance : LawyerSort.recommended);

  /// Query parameters for `GET /lawyers`.
  Map<String, Object> toQuery() => {
    'q': ?effectiveQuery,
    'category': ?categorySlug,
    'service': ?serviceSlug,
    if (city != null && city!.trim().isNotEmpty) 'city': city!.trim(),
    'state': ?state,
    'language': ?language,
    'min_experience': ?minExperience,
    'mode': ?mode?.wire,
    'min_fee': ?minFee,
    'max_fee': ?maxFee,
    'min_rating': ?minRating,
    // A specific date takes precedence over a day range.
    'available_on': ?(availableOn == null ? null : Fmt.isoDate(availableOn!)),
    if (availableOn == null) 'available_within_days': ?availableWithinDays,
    'sort': ?sort?.wire,
  };

  /// Number of refinements applied in the filter sheet (not text or category).
  int get refinementCount => [
    serviceSlug,
    city?.trim().isEmpty ?? true ? null : city,
    state,
    language,
    minExperience,
    mode,
    minFee ?? maxFee,
    minRating,
    availableOn ?? availableWithinDays,
  ].whereType<Object>().length;

  bool get isEmpty => this == const LawyerFilters();
}

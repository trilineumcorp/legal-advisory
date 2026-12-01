import 'package:freezed_annotation/freezed_annotation.dart';

import '../../catalog/data/catalog_models.dart';

part 'lawyer_models.freezed.dart';
part 'lawyer_models.g.dart';

/// What the client pays, calculated on the server (`ClientPrice`, paise).
@freezed
abstract class ClientPrice with _$ClientPrice {
  const factory ClientPrice({
    required int consultationFee,
    required int platformFee,
    required int tax,
    required int total,
    required String currency,
  }) = _ClientPrice;

  const ClientPrice._();

  factory ClientPrice.fromJson(Map<String, dynamic> json) => _$ClientPriceFromJson(json);

  Money get totalMoney => Money(amount: total, currency: currency);
}

/// `CategoryRef`.
@freezed
abstract class CategoryRef with _$CategoryRef {
  const factory CategoryRef({required String id, required String slug, required String name}) =
      _CategoryRef;

  factory CategoryRef.fromJson(Map<String, dynamic> json) => _$CategoryRefFromJson(json);
}

/// A lawyer's practice area.
@freezed
abstract class PracticeArea with _$PracticeArea {
  const factory PracticeArea({
    required CategoryRef category,
    @Default(false) bool isPrimary,
    int? yearsExperience,
  }) = _PracticeArea;

  factory PracticeArea.fromJson(Map<String, dynamic> json) => _$PracticeAreaFromJson(json);
}

/// A language a lawyer consults in (ISO 639 code).
@freezed
abstract class LawyerLanguage with _$LawyerLanguage {
  const factory LawyerLanguage({required String code, String? proficiency}) = _LawyerLanguage;

  factory LawyerLanguage.fromJson(Map<String, dynamic> json) => _$LawyerLanguageFromJson(json);
}

/// Average and count; shown once a lawyer has at least 3 reviews.
@freezed
abstract class LawyerRating with _$LawyerRating {
  const factory LawyerRating({required double average, required int count}) = _LawyerRating;

  factory LawyerRating.fromJson(Map<String, dynamic> json) => _$LawyerRatingFromJson(json);
}

/// A lawyer in search results (`PublicLawyer`). Only verified, active
/// lawyers are returned by the API.
@freezed
abstract class PublicLawyer with _$PublicLawyer {
  const factory PublicLawyer({
    required String id,
    required String slug,
    required String displayName,
    String? headline,
    String? city,
    String? state,
    @Default(0) int experienceYears,
    @JsonKey(fromJson: modesFromJson, toJson: modesToJson)
    @Default(<ConsultationMode>[])
    List<ConsultationMode> consultationModes,
    @Default(<PracticeArea>[]) List<PracticeArea> practiceAreas,
    @Default(<LawyerLanguage>[]) List<LawyerLanguage> languages,
    LawyerRating? rating,
    ClientPrice? priceFrom,
    double? distanceKm,
    @Default(false) bool verified,
  }) = _PublicLawyer;

  const PublicLawyer._();

  factory PublicLawyer.fromJson(Map<String, dynamic> json) => _$PublicLawyerFromJson(json);

  /// Primary practice areas first.
  List<PracticeArea> get sortedPracticeAreas =>
      [...practiceAreas]..sort((a, b) => (b.isPrimary ? 1 : 0) - (a.isPrimary ? 1 : 0));
}

/// A service a lawyer offers, with the server-calculated client price.
@freezed
abstract class PublicService with _$PublicService {
  const factory PublicService({
    required String id,
    required String legalServiceId,
    required String title,
    String? description,
    @JsonKey(fromJson: modeFromJson, toJson: modeToJson) required ConsultationMode mode,
    required int durationMinutes,
    required ClientPrice pricing,
  }) = _PublicService;

  factory PublicService.fromJson(Map<String, dynamic> json) => _$PublicServiceFromJson(json);
}

/// Rating summary with the count per star.
@freezed
abstract class ReviewSummary with _$ReviewSummary {
  const factory ReviewSummary({
    double? average,
    @Default(0) int count,
    @Default(<String, int>{}) Map<String, int> distribution,
    @Default(ReviewAspects()) ReviewAspects aspects,
  }) = _ReviewSummary;

  const ReviewSummary._();

  factory ReviewSummary.fromJson(Map<String, dynamic> json) => _$ReviewSummaryFromJson(json);

  int countFor(int stars) => distribution['$stars'] ?? 0;
}

/// Average of each detailed rating (null with no reviews).
@freezed
abstract class ReviewAspects with _$ReviewAspects {
  const factory ReviewAspects({
    double? professionalism,
    double? communication,
    double? timeliness,
  }) = _ReviewAspects;

  factory ReviewAspects.fromJson(Map<String, dynamic> json) => _$ReviewAspectsFromJson(json);
}

/// A public review. Reviewers are never identified.
@freezed
abstract class PublicReview with _$PublicReview {
  const factory PublicReview({
    required String id,
    required int rating,
    int? professionalism,
    int? communication,
    int? timeliness,
    String? comment,
    @Default('Verified client') String author,
    @Default(false) bool edited,
    String? lawyerResponse,
    DateTime? lawyerRespondedAt,
    required DateTime createdAt,
  }) = _PublicReview;

  factory PublicReview.fromJson(Map<String, dynamic> json) => _$PublicReviewFromJson(json);
}

/// The full public profile (`PublicLawyerProfile`).
@freezed
abstract class LawyerProfile with _$LawyerProfile {
  const factory LawyerProfile({
    required String id,
    required String slug,
    required String displayName,
    String? headline,
    String? city,
    String? state,
    @Default(0) int experienceYears,
    @JsonKey(fromJson: modesFromJson, toJson: modesToJson)
    @Default(<ConsultationMode>[])
    List<ConsultationMode> consultationModes,
    @Default(<PracticeArea>[]) List<PracticeArea> practiceAreas,
    @Default(<LawyerLanguage>[]) List<LawyerLanguage> languages,
    LawyerRating? rating,
    ClientPrice? priceFrom,
    @Default(false) bool verified,
    String? bio,
    String? barCouncilState,
    @Default(<String>[]) List<String> courts,
    DateTime? verifiedSince,
    @Default(<PublicService>[]) List<PublicService> services,
    @Default(ReviewSummary()) ReviewSummary reviews,
  }) = _LawyerProfile;

  const LawyerProfile._();

  factory LawyerProfile.fromJson(Map<String, dynamic> json) => _$LawyerProfileFromJson(json);

  /// The summary card view of this profile.
  PublicLawyer get summary => PublicLawyer(
    id: id,
    slug: slug,
    displayName: displayName,
    headline: headline,
    city: city,
    state: state,
    experienceYears: experienceYears,
    consultationModes: consultationModes,
    practiceAreas: practiceAreas,
    languages: languages,
    rating: rating,
    priceFrom: priceFrom,
    verified: verified,
  );
}

/// A bookable slot (UTC).
@freezed
abstract class Slot with _$Slot {
  const factory Slot({required DateTime startAt, required DateTime endAt}) = _Slot;

  factory Slot.fromJson(Map<String, dynamic> json) => _$SlotFromJson(json);
}

/// Slots of one day (the date is in the lawyer's time zone).
@freezed
abstract class SlotDay with _$SlotDay {
  const factory SlotDay({required String date, @Default(<Slot>[]) List<Slot> slots}) = _SlotDay;

  factory SlotDay.fromJson(Map<String, dynamic> json) => _$SlotDayFromJson(json);
}

/// `LawyerAvailability`.
@freezed
abstract class LawyerAvailability with _$LawyerAvailability {
  const factory LawyerAvailability({
    required String timezone,
    required int durationMinutes,
    @Default(<SlotDay>[]) List<SlotDay> days,
  }) = _LawyerAvailability;

  const LawyerAvailability._();

  factory LawyerAvailability.fromJson(Map<String, dynamic> json) =>
      _$LawyerAvailabilityFromJson(json);

  /// All slots grouped by the client's local date, in order.
  Map<DateTime, List<Slot>> get slotsByLocalDay {
    final out = <DateTime, List<Slot>>{};
    for (final day in days) {
      for (final s in day.slots) {
        final local = s.startAt.toLocal();
        (out[DateTime(local.year, local.month, local.day)] ??= []).add(s);
      }
    }
    for (final list in out.values) {
      list.sort((a, b) => a.startAt.compareTo(b.startAt));
    }
    return Map.fromEntries(out.entries.toList()..sort((a, b) => a.key.compareTo(b.key)));
  }
}

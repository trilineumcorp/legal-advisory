// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'lawyer_models.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_ClientPrice _$ClientPriceFromJson(Map<String, dynamic> json) => $checkedCreate(
  '_ClientPrice',
  json,
  ($checkedConvert) {
    final val = _ClientPrice(
      consultationFee: $checkedConvert(
        'consultation_fee',
        (v) => (v as num).toInt(),
      ),
      platformFee: $checkedConvert('platform_fee', (v) => (v as num).toInt()),
      tax: $checkedConvert('tax', (v) => (v as num).toInt()),
      total: $checkedConvert('total', (v) => (v as num).toInt()),
      currency: $checkedConvert('currency', (v) => v as String),
    );
    return val;
  },
  fieldKeyMap: const {
    'consultationFee': 'consultation_fee',
    'platformFee': 'platform_fee',
  },
);

Map<String, dynamic> _$ClientPriceToJson(_ClientPrice instance) =>
    <String, dynamic>{
      'consultation_fee': instance.consultationFee,
      'platform_fee': instance.platformFee,
      'tax': instance.tax,
      'total': instance.total,
      'currency': instance.currency,
    };

_CategoryRef _$CategoryRefFromJson(Map<String, dynamic> json) =>
    $checkedCreate('_CategoryRef', json, ($checkedConvert) {
      final val = _CategoryRef(
        id: $checkedConvert('id', (v) => v as String),
        slug: $checkedConvert('slug', (v) => v as String),
        name: $checkedConvert('name', (v) => v as String),
      );
      return val;
    });

Map<String, dynamic> _$CategoryRefToJson(_CategoryRef instance) =>
    <String, dynamic>{
      'id': instance.id,
      'slug': instance.slug,
      'name': instance.name,
    };

_PracticeArea _$PracticeAreaFromJson(Map<String, dynamic> json) =>
    $checkedCreate(
      '_PracticeArea',
      json,
      ($checkedConvert) {
        final val = _PracticeArea(
          category: $checkedConvert(
            'category',
            (v) => CategoryRef.fromJson(v as Map<String, dynamic>),
          ),
          isPrimary: $checkedConvert('is_primary', (v) => v as bool? ?? false),
          yearsExperience: $checkedConvert(
            'years_experience',
            (v) => (v as num?)?.toInt(),
          ),
        );
        return val;
      },
      fieldKeyMap: const {
        'isPrimary': 'is_primary',
        'yearsExperience': 'years_experience',
      },
    );

Map<String, dynamic> _$PracticeAreaToJson(_PracticeArea instance) =>
    <String, dynamic>{
      'category': instance.category.toJson(),
      'is_primary': instance.isPrimary,
      'years_experience': instance.yearsExperience,
    };

_LawyerLanguage _$LawyerLanguageFromJson(Map<String, dynamic> json) =>
    $checkedCreate('_LawyerLanguage', json, ($checkedConvert) {
      final val = _LawyerLanguage(
        code: $checkedConvert('code', (v) => v as String),
        proficiency: $checkedConvert('proficiency', (v) => v as String?),
      );
      return val;
    });

Map<String, dynamic> _$LawyerLanguageToJson(_LawyerLanguage instance) =>
    <String, dynamic>{
      'code': instance.code,
      'proficiency': instance.proficiency,
    };

_LawyerRating _$LawyerRatingFromJson(Map<String, dynamic> json) =>
    $checkedCreate('_LawyerRating', json, ($checkedConvert) {
      final val = _LawyerRating(
        average: $checkedConvert('average', (v) => (v as num).toDouble()),
        count: $checkedConvert('count', (v) => (v as num).toInt()),
      );
      return val;
    });

Map<String, dynamic> _$LawyerRatingToJson(_LawyerRating instance) =>
    <String, dynamic>{'average': instance.average, 'count': instance.count};

_PublicLawyer _$PublicLawyerFromJson(
  Map<String, dynamic> json,
) => $checkedCreate(
  '_PublicLawyer',
  json,
  ($checkedConvert) {
    final val = _PublicLawyer(
      id: $checkedConvert('id', (v) => v as String),
      slug: $checkedConvert('slug', (v) => v as String),
      displayName: $checkedConvert('display_name', (v) => v as String),
      headline: $checkedConvert('headline', (v) => v as String?),
      city: $checkedConvert('city', (v) => v as String?),
      state: $checkedConvert('state', (v) => v as String?),
      experienceYears: $checkedConvert(
        'experience_years',
        (v) => (v as num?)?.toInt() ?? 0,
      ),
      consultationModes: $checkedConvert(
        'consultation_modes',
        (v) => v == null ? const <ConsultationMode>[] : modesFromJson(v),
      ),
      practiceAreas: $checkedConvert(
        'practice_areas',
        (v) =>
            (v as List<dynamic>?)
                ?.map((e) => PracticeArea.fromJson(e as Map<String, dynamic>))
                .toList() ??
            const <PracticeArea>[],
      ),
      languages: $checkedConvert(
        'languages',
        (v) =>
            (v as List<dynamic>?)
                ?.map((e) => LawyerLanguage.fromJson(e as Map<String, dynamic>))
                .toList() ??
            const <LawyerLanguage>[],
      ),
      rating: $checkedConvert(
        'rating',
        (v) =>
            v == null ? null : LawyerRating.fromJson(v as Map<String, dynamic>),
      ),
      priceFrom: $checkedConvert(
        'price_from',
        (v) =>
            v == null ? null : ClientPrice.fromJson(v as Map<String, dynamic>),
      ),
      distanceKm: $checkedConvert(
        'distance_km',
        (v) => (v as num?)?.toDouble(),
      ),
      verified: $checkedConvert('verified', (v) => v as bool? ?? false),
    );
    return val;
  },
  fieldKeyMap: const {
    'displayName': 'display_name',
    'experienceYears': 'experience_years',
    'consultationModes': 'consultation_modes',
    'practiceAreas': 'practice_areas',
    'priceFrom': 'price_from',
    'distanceKm': 'distance_km',
  },
);

Map<String, dynamic> _$PublicLawyerToJson(_PublicLawyer instance) =>
    <String, dynamic>{
      'id': instance.id,
      'slug': instance.slug,
      'display_name': instance.displayName,
      'headline': instance.headline,
      'city': instance.city,
      'state': instance.state,
      'experience_years': instance.experienceYears,
      'consultation_modes': modesToJson(instance.consultationModes),
      'practice_areas': instance.practiceAreas.map((e) => e.toJson()).toList(),
      'languages': instance.languages.map((e) => e.toJson()).toList(),
      'rating': instance.rating?.toJson(),
      'price_from': instance.priceFrom?.toJson(),
      'distance_km': instance.distanceKm,
      'verified': instance.verified,
    };

_PublicService _$PublicServiceFromJson(Map<String, dynamic> json) =>
    $checkedCreate(
      '_PublicService',
      json,
      ($checkedConvert) {
        final val = _PublicService(
          id: $checkedConvert('id', (v) => v as String),
          legalServiceId: $checkedConvert(
            'legal_service_id',
            (v) => v as String,
          ),
          title: $checkedConvert('title', (v) => v as String),
          description: $checkedConvert('description', (v) => v as String?),
          mode: $checkedConvert('mode', (v) => modeFromJson(v)),
          durationMinutes: $checkedConvert(
            'duration_minutes',
            (v) => (v as num).toInt(),
          ),
          pricing: $checkedConvert(
            'pricing',
            (v) => ClientPrice.fromJson(v as Map<String, dynamic>),
          ),
        );
        return val;
      },
      fieldKeyMap: const {
        'legalServiceId': 'legal_service_id',
        'durationMinutes': 'duration_minutes',
      },
    );

Map<String, dynamic> _$PublicServiceToJson(_PublicService instance) =>
    <String, dynamic>{
      'id': instance.id,
      'legal_service_id': instance.legalServiceId,
      'title': instance.title,
      'description': instance.description,
      'mode': modeToJson(instance.mode),
      'duration_minutes': instance.durationMinutes,
      'pricing': instance.pricing.toJson(),
    };

_ReviewSummary _$ReviewSummaryFromJson(Map<String, dynamic> json) =>
    $checkedCreate('_ReviewSummary', json, ($checkedConvert) {
      final val = _ReviewSummary(
        average: $checkedConvert('average', (v) => (v as num?)?.toDouble()),
        count: $checkedConvert('count', (v) => (v as num?)?.toInt() ?? 0),
        distribution: $checkedConvert(
          'distribution',
          (v) =>
              (v as Map<String, dynamic>?)?.map(
                (k, e) => MapEntry(k, (e as num).toInt()),
              ) ??
              const <String, int>{},
        ),
        aspects: $checkedConvert(
          'aspects',
          (v) => v == null
              ? const ReviewAspects()
              : ReviewAspects.fromJson(v as Map<String, dynamic>),
        ),
      );
      return val;
    });

Map<String, dynamic> _$ReviewSummaryToJson(_ReviewSummary instance) =>
    <String, dynamic>{
      'average': instance.average,
      'count': instance.count,
      'distribution': instance.distribution,
      'aspects': instance.aspects.toJson(),
    };

_ReviewAspects _$ReviewAspectsFromJson(Map<String, dynamic> json) =>
    $checkedCreate('_ReviewAspects', json, ($checkedConvert) {
      final val = _ReviewAspects(
        professionalism: $checkedConvert(
          'professionalism',
          (v) => (v as num?)?.toDouble(),
        ),
        communication: $checkedConvert(
          'communication',
          (v) => (v as num?)?.toDouble(),
        ),
        timeliness: $checkedConvert(
          'timeliness',
          (v) => (v as num?)?.toDouble(),
        ),
      );
      return val;
    });

Map<String, dynamic> _$ReviewAspectsToJson(_ReviewAspects instance) =>
    <String, dynamic>{
      'professionalism': instance.professionalism,
      'communication': instance.communication,
      'timeliness': instance.timeliness,
    };

_PublicReview _$PublicReviewFromJson(
  Map<String, dynamic> json,
) => $checkedCreate(
  '_PublicReview',
  json,
  ($checkedConvert) {
    final val = _PublicReview(
      id: $checkedConvert('id', (v) => v as String),
      rating: $checkedConvert('rating', (v) => (v as num).toInt()),
      professionalism: $checkedConvert(
        'professionalism',
        (v) => (v as num?)?.toInt(),
      ),
      communication: $checkedConvert(
        'communication',
        (v) => (v as num?)?.toInt(),
      ),
      timeliness: $checkedConvert('timeliness', (v) => (v as num?)?.toInt()),
      comment: $checkedConvert('comment', (v) => v as String?),
      author: $checkedConvert(
        'author',
        (v) => v as String? ?? 'Verified client',
      ),
      edited: $checkedConvert('edited', (v) => v as bool? ?? false),
      lawyerResponse: $checkedConvert('lawyer_response', (v) => v as String?),
      lawyerRespondedAt: $checkedConvert(
        'lawyer_responded_at',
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
    'lawyerResponse': 'lawyer_response',
    'lawyerRespondedAt': 'lawyer_responded_at',
    'createdAt': 'created_at',
  },
);

Map<String, dynamic> _$PublicReviewToJson(_PublicReview instance) =>
    <String, dynamic>{
      'id': instance.id,
      'rating': instance.rating,
      'professionalism': instance.professionalism,
      'communication': instance.communication,
      'timeliness': instance.timeliness,
      'comment': instance.comment,
      'author': instance.author,
      'edited': instance.edited,
      'lawyer_response': instance.lawyerResponse,
      'lawyer_responded_at': instance.lawyerRespondedAt?.toIso8601String(),
      'created_at': instance.createdAt.toIso8601String(),
    };

_LawyerProfile _$LawyerProfileFromJson(
  Map<String, dynamic> json,
) => $checkedCreate(
  '_LawyerProfile',
  json,
  ($checkedConvert) {
    final val = _LawyerProfile(
      id: $checkedConvert('id', (v) => v as String),
      slug: $checkedConvert('slug', (v) => v as String),
      displayName: $checkedConvert('display_name', (v) => v as String),
      headline: $checkedConvert('headline', (v) => v as String?),
      city: $checkedConvert('city', (v) => v as String?),
      state: $checkedConvert('state', (v) => v as String?),
      experienceYears: $checkedConvert(
        'experience_years',
        (v) => (v as num?)?.toInt() ?? 0,
      ),
      consultationModes: $checkedConvert(
        'consultation_modes',
        (v) => v == null ? const <ConsultationMode>[] : modesFromJson(v),
      ),
      practiceAreas: $checkedConvert(
        'practice_areas',
        (v) =>
            (v as List<dynamic>?)
                ?.map((e) => PracticeArea.fromJson(e as Map<String, dynamic>))
                .toList() ??
            const <PracticeArea>[],
      ),
      languages: $checkedConvert(
        'languages',
        (v) =>
            (v as List<dynamic>?)
                ?.map((e) => LawyerLanguage.fromJson(e as Map<String, dynamic>))
                .toList() ??
            const <LawyerLanguage>[],
      ),
      rating: $checkedConvert(
        'rating',
        (v) =>
            v == null ? null : LawyerRating.fromJson(v as Map<String, dynamic>),
      ),
      priceFrom: $checkedConvert(
        'price_from',
        (v) =>
            v == null ? null : ClientPrice.fromJson(v as Map<String, dynamic>),
      ),
      verified: $checkedConvert('verified', (v) => v as bool? ?? false),
      bio: $checkedConvert('bio', (v) => v as String?),
      barCouncilState: $checkedConvert(
        'bar_council_state',
        (v) => v as String?,
      ),
      courts: $checkedConvert(
        'courts',
        (v) =>
            (v as List<dynamic>?)?.map((e) => e as String).toList() ??
            const <String>[],
      ),
      verifiedSince: $checkedConvert(
        'verified_since',
        (v) => v == null ? null : DateTime.parse(v as String),
      ),
      services: $checkedConvert(
        'services',
        (v) =>
            (v as List<dynamic>?)
                ?.map((e) => PublicService.fromJson(e as Map<String, dynamic>))
                .toList() ??
            const <PublicService>[],
      ),
      reviews: $checkedConvert(
        'reviews',
        (v) => v == null
            ? const ReviewSummary()
            : ReviewSummary.fromJson(v as Map<String, dynamic>),
      ),
    );
    return val;
  },
  fieldKeyMap: const {
    'displayName': 'display_name',
    'experienceYears': 'experience_years',
    'consultationModes': 'consultation_modes',
    'practiceAreas': 'practice_areas',
    'priceFrom': 'price_from',
    'barCouncilState': 'bar_council_state',
    'verifiedSince': 'verified_since',
  },
);

Map<String, dynamic> _$LawyerProfileToJson(_LawyerProfile instance) =>
    <String, dynamic>{
      'id': instance.id,
      'slug': instance.slug,
      'display_name': instance.displayName,
      'headline': instance.headline,
      'city': instance.city,
      'state': instance.state,
      'experience_years': instance.experienceYears,
      'consultation_modes': modesToJson(instance.consultationModes),
      'practice_areas': instance.practiceAreas.map((e) => e.toJson()).toList(),
      'languages': instance.languages.map((e) => e.toJson()).toList(),
      'rating': instance.rating?.toJson(),
      'price_from': instance.priceFrom?.toJson(),
      'verified': instance.verified,
      'bio': instance.bio,
      'bar_council_state': instance.barCouncilState,
      'courts': instance.courts,
      'verified_since': instance.verifiedSince?.toIso8601String(),
      'services': instance.services.map((e) => e.toJson()).toList(),
      'reviews': instance.reviews.toJson(),
    };

_Slot _$SlotFromJson(Map<String, dynamic> json) => $checkedCreate(
  '_Slot',
  json,
  ($checkedConvert) {
    final val = _Slot(
      startAt: $checkedConvert('start_at', (v) => DateTime.parse(v as String)),
      endAt: $checkedConvert('end_at', (v) => DateTime.parse(v as String)),
    );
    return val;
  },
  fieldKeyMap: const {'startAt': 'start_at', 'endAt': 'end_at'},
);

Map<String, dynamic> _$SlotToJson(_Slot instance) => <String, dynamic>{
  'start_at': instance.startAt.toIso8601String(),
  'end_at': instance.endAt.toIso8601String(),
};

_SlotDay _$SlotDayFromJson(Map<String, dynamic> json) =>
    $checkedCreate('_SlotDay', json, ($checkedConvert) {
      final val = _SlotDay(
        date: $checkedConvert('date', (v) => v as String),
        slots: $checkedConvert(
          'slots',
          (v) =>
              (v as List<dynamic>?)
                  ?.map((e) => Slot.fromJson(e as Map<String, dynamic>))
                  .toList() ??
              const <Slot>[],
        ),
      );
      return val;
    });

Map<String, dynamic> _$SlotDayToJson(_SlotDay instance) => <String, dynamic>{
  'date': instance.date,
  'slots': instance.slots.map((e) => e.toJson()).toList(),
};

_LawyerAvailability _$LawyerAvailabilityFromJson(Map<String, dynamic> json) =>
    $checkedCreate(
      '_LawyerAvailability',
      json,
      ($checkedConvert) {
        final val = _LawyerAvailability(
          timezone: $checkedConvert('timezone', (v) => v as String),
          durationMinutes: $checkedConvert(
            'duration_minutes',
            (v) => (v as num).toInt(),
          ),
          days: $checkedConvert(
            'days',
            (v) =>
                (v as List<dynamic>?)
                    ?.map((e) => SlotDay.fromJson(e as Map<String, dynamic>))
                    .toList() ??
                const <SlotDay>[],
          ),
        );
        return val;
      },
      fieldKeyMap: const {'durationMinutes': 'duration_minutes'},
    );

Map<String, dynamic> _$LawyerAvailabilityToJson(_LawyerAvailability instance) =>
    <String, dynamic>{
      'timezone': instance.timezone,
      'duration_minutes': instance.durationMinutes,
      'days': instance.days.map((e) => e.toJson()).toList(),
    };

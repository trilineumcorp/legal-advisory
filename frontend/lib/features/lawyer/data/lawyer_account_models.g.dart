// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'lawyer_account_models.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_OnboardingStepState _$OnboardingStepStateFromJson(Map<String, dynamic> json) =>
    $checkedCreate('_OnboardingStepState', json, ($checkedConvert) {
      final val = _OnboardingStepState(
        step: $checkedConvert(
          'step',
          (v) => $enumDecode(
            _$OnboardingStepEnumMap,
            v,
            unknownValue: OnboardingStep.unknown,
          ),
        ),
        complete: $checkedConvert('complete', (v) => v as bool? ?? false),
        editable: $checkedConvert('editable', (v) => v as bool? ?? true),
        missing: $checkedConvert(
          'missing',
          (v) =>
              (v as List<dynamic>?)?.map((e) => e as String).toList() ??
              const <String>[],
        ),
      );
      return val;
    });

Map<String, dynamic> _$OnboardingStepStateToJson(
  _OnboardingStepState instance,
) => <String, dynamic>{
  'step': _$OnboardingStepEnumMap[instance.step]!,
  'complete': instance.complete,
  'editable': instance.editable,
  'missing': instance.missing,
};

const _$OnboardingStepEnumMap = {
  OnboardingStep.personal: 'PERSONAL',
  OnboardingStep.professional: 'PROFESSIONAL',
  OnboardingStep.barEnrolment: 'BAR_ENROLMENT',
  OnboardingStep.practiceAreas: 'PRACTICE_AREAS',
  OnboardingStep.languages: 'LANGUAGES',
  OnboardingStep.jurisdiction: 'JURISDICTION',
  OnboardingStep.office: 'OFFICE',
  OnboardingStep.consultationTypes: 'CONSULTATION_TYPES',
  OnboardingStep.services: 'SERVICES',
  OnboardingStep.pricing: 'PRICING',
  OnboardingStep.availability: 'AVAILABILITY',
  OnboardingStep.documents: 'DOCUMENTS',
  OnboardingStep.submission: 'SUBMISSION',
  OnboardingStep.complete: 'COMPLETE',
  OnboardingStep.unknown: 'UNKNOWN',
};

_VerificationDecision _$VerificationDecisionFromJson(
  Map<String, dynamic> json,
) => $checkedCreate(
  '_VerificationDecision',
  json,
  ($checkedConvert) {
    final val = _VerificationDecision(
      attemptNo: $checkedConvert(
        'attempt_no',
        (v) => (v as num?)?.toInt() ?? 0,
      ),
      status: $checkedConvert('status', (v) => v as String? ?? ''),
      reason: $checkedConvert('reason', (v) => v as String?),
      decidedAt: $checkedConvert(
        'decided_at',
        (v) => v == null ? null : DateTime.parse(v as String),
      ),
    );
    return val;
  },
  fieldKeyMap: const {'attemptNo': 'attempt_no', 'decidedAt': 'decided_at'},
);

Map<String, dynamic> _$VerificationDecisionToJson(
  _VerificationDecision instance,
) => <String, dynamic>{
  'attempt_no': instance.attemptNo,
  'status': instance.status,
  'reason': instance.reason,
  'decided_at': instance.decidedAt?.toIso8601String(),
};

_Onboarding _$OnboardingFromJson(Map<String, dynamic> json) => $checkedCreate(
  '_Onboarding',
  json,
  ($checkedConvert) {
    final val = _Onboarding(
      verificationStatus: $checkedConvert(
        'verification_status',
        (v) => _statusFromJson(v),
      ),
      currentStep: $checkedConvert(
        'current_step',
        (v) => $enumDecode(
          _$OnboardingStepEnumMap,
          v,
          unknownValue: OnboardingStep.unknown,
        ),
      ),
      canSubmit: $checkedConvert('can_submit', (v) => v as bool? ?? false),
      steps: $checkedConvert(
        'steps',
        (v) =>
            (v as List<dynamic>?)
                ?.map(
                  (e) =>
                      OnboardingStepState.fromJson(e as Map<String, dynamic>),
                )
                .toList() ??
            const <OnboardingStepState>[],
      ),
      latestDecision: $checkedConvert(
        'latest_decision',
        (v) => v == null
            ? null
            : VerificationDecision.fromJson(v as Map<String, dynamic>),
      ),
    );
    return val;
  },
  fieldKeyMap: const {
    'verificationStatus': 'verification_status',
    'currentStep': 'current_step',
    'canSubmit': 'can_submit',
    'latestDecision': 'latest_decision',
  },
);

Map<String, dynamic> _$OnboardingToJson(_Onboarding instance) =>
    <String, dynamic>{
      'verification_status': _statusToJson(instance.verificationStatus),
      'current_step': _$OnboardingStepEnumMap[instance.currentStep]!,
      'can_submit': instance.canSubmit,
      'steps': instance.steps.map((e) => e.toJson()).toList(),
      'latest_decision': instance.latestDecision?.toJson(),
    };

_Education _$EducationFromJson(Map<String, dynamic> json) =>
    $checkedCreate('_Education', json, ($checkedConvert) {
      final val = _Education(
        degree: $checkedConvert('degree', (v) => v as String),
        institution: $checkedConvert('institution', (v) => v as String),
        year: $checkedConvert('year', (v) => (v as num).toInt()),
      );
      return val;
    });

Map<String, dynamic> _$EducationToJson(_Education instance) =>
    <String, dynamic>{
      'degree': instance.degree,
      'institution': instance.institution,
      'year': instance.year,
    };

_PersonalSection _$PersonalSectionFromJson(Map<String, dynamic> json) =>
    $checkedCreate('_PersonalSection', json, ($checkedConvert) {
      final val = _PersonalSection(
        displayName: $checkedConvert('display_name', (v) => v as String? ?? ''),
        gender: $checkedConvert('gender', (v) => v as String?),
      );
      return val;
    }, fieldKeyMap: const {'displayName': 'display_name'});

Map<String, dynamic> _$PersonalSectionToJson(_PersonalSection instance) =>
    <String, dynamic>{
      'display_name': instance.displayName,
      'gender': instance.gender,
    };

_ProfessionalSection _$ProfessionalSectionFromJson(Map<String, dynamic> json) =>
    $checkedCreate(
      '_ProfessionalSection',
      json,
      ($checkedConvert) {
        final val = _ProfessionalSection(
          headline: $checkedConvert('headline', (v) => v as String?),
          bio: $checkedConvert('bio', (v) => v as String?),
          experienceYears: $checkedConvert(
            'experience_years',
            (v) => (v as num?)?.toInt() ?? 0,
          ),
          education: $checkedConvert(
            'education',
            (v) =>
                (v as List<dynamic>?)
                    ?.map((e) => Education.fromJson(e as Map<String, dynamic>))
                    .toList() ??
                const <Education>[],
          ),
        );
        return val;
      },
      fieldKeyMap: const {'experienceYears': 'experience_years'},
    );

Map<String, dynamic> _$ProfessionalSectionToJson(
  _ProfessionalSection instance,
) => <String, dynamic>{
  'headline': instance.headline,
  'bio': instance.bio,
  'experience_years': instance.experienceYears,
  'education': instance.education.map((e) => e.toJson()).toList(),
};

_BarEnrolmentSection _$BarEnrolmentSectionFromJson(Map<String, dynamic> json) =>
    $checkedCreate(
      '_BarEnrolmentSection',
      json,
      ($checkedConvert) {
        final val = _BarEnrolmentSection(
          barCouncilState: $checkedConvert(
            'bar_council_state',
            (v) => v as String?,
          ),
          enrolmentNumber: $checkedConvert(
            'enrolment_number',
            (v) => v as String?,
          ),
          enrolmentDate: $checkedConvert('enrolment_date', (v) => v as String?),
        );
        return val;
      },
      fieldKeyMap: const {
        'barCouncilState': 'bar_council_state',
        'enrolmentNumber': 'enrolment_number',
        'enrolmentDate': 'enrolment_date',
      },
    );

Map<String, dynamic> _$BarEnrolmentSectionToJson(
  _BarEnrolmentSection instance,
) => <String, dynamic>{
  'bar_council_state': instance.barCouncilState,
  'enrolment_number': instance.enrolmentNumber,
  'enrolment_date': instance.enrolmentDate,
};

_JurisdictionSection _$JurisdictionSectionFromJson(Map<String, dynamic> json) =>
    $checkedCreate(
      '_JurisdictionSection',
      json,
      ($checkedConvert) {
        final val = _JurisdictionSection(
          courts: $checkedConvert(
            'courts',
            (v) =>
                (v as List<dynamic>?)?.map((e) => e as String).toList() ??
                const <String>[],
          ),
          practiceStates: $checkedConvert(
            'practice_states',
            (v) =>
                (v as List<dynamic>?)?.map((e) => e as String).toList() ??
                const <String>[],
          ),
        );
        return val;
      },
      fieldKeyMap: const {'practiceStates': 'practice_states'},
    );

Map<String, dynamic> _$JurisdictionSectionToJson(
  _JurisdictionSection instance,
) => <String, dynamic>{
  'courts': instance.courts,
  'practice_states': instance.practiceStates,
};

_OfficeAddress _$OfficeAddressFromJson(Map<String, dynamic> json) =>
    $checkedCreate('_OfficeAddress', json, ($checkedConvert) {
      final val = _OfficeAddress(
        line1: $checkedConvert('line1', (v) => v as String? ?? ''),
        line2: $checkedConvert('line2', (v) => v as String?),
        city: $checkedConvert('city', (v) => v as String? ?? ''),
        state: $checkedConvert('state', (v) => v as String? ?? ''),
        postalCode: $checkedConvert('postal_code', (v) => v as String? ?? ''),
      );
      return val;
    }, fieldKeyMap: const {'postalCode': 'postal_code'});

Map<String, dynamic> _$OfficeAddressToJson(_OfficeAddress instance) =>
    <String, dynamic>{
      'line1': instance.line1,
      'line2': instance.line2,
      'city': instance.city,
      'state': instance.state,
      'postal_code': instance.postalCode,
    };

_OfficeSection _$OfficeSectionFromJson(Map<String, dynamic> json) =>
    $checkedCreate('_OfficeSection', json, ($checkedConvert) {
      final val = _OfficeSection(
        address: $checkedConvert(
          'address',
          (v) => OfficeAddress.fromJson(v as Map<String, dynamic>),
        ),
        timezone: $checkedConvert(
          'timezone',
          (v) => v as String? ?? 'Asia/Kolkata',
        ),
        location: $checkedConvert(
          'location',
          (v) => (v as Map<String, dynamic>?)?.map(
            (k, e) => MapEntry(k, (e as num).toDouble()),
          ),
        ),
      );
      return val;
    });

Map<String, dynamic> _$OfficeSectionToJson(_OfficeSection instance) =>
    <String, dynamic>{
      'address': instance.address.toJson(),
      'timezone': instance.timezone,
      'location': instance.location,
    };

_OwnLawyerProfile _$OwnLawyerProfileFromJson(
  Map<String, dynamic> json,
) => $checkedCreate(
  '_OwnLawyerProfile',
  json,
  ($checkedConvert) {
    final val = _OwnLawyerProfile(
      id: $checkedConvert('id', (v) => v as String),
      slug: $checkedConvert('slug', (v) => v as String),
      verificationStatus: $checkedConvert(
        'verification_status',
        (v) => _statusFromJson(v),
      ),
      onboardingStep: $checkedConvert(
        'onboarding_step',
        (v) => $enumDecode(
          _$OnboardingStepEnumMap,
          v,
          unknownValue: OnboardingStep.unknown,
        ),
      ),
      verifiedAt: $checkedConvert(
        'verified_at',
        (v) => v == null ? null : DateTime.parse(v as String),
      ),
      personal: $checkedConvert(
        'personal',
        (v) => v == null
            ? const PersonalSection()
            : PersonalSection.fromJson(v as Map<String, dynamic>),
      ),
      professional: $checkedConvert(
        'professional',
        (v) => v == null
            ? const ProfessionalSection()
            : ProfessionalSection.fromJson(v as Map<String, dynamic>),
      ),
      barEnrolment: $checkedConvert(
        'bar_enrolment',
        (v) => v == null
            ? const BarEnrolmentSection()
            : BarEnrolmentSection.fromJson(v as Map<String, dynamic>),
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
      jurisdiction: $checkedConvert(
        'jurisdiction',
        (v) => v == null
            ? const JurisdictionSection()
            : JurisdictionSection.fromJson(v as Map<String, dynamic>),
      ),
      office: $checkedConvert(
        'office',
        (v) => v == null
            ? null
            : OfficeSection.fromJson(v as Map<String, dynamic>),
      ),
      consultationModes: $checkedConvert(
        'consultation_modes',
        (v) => v == null ? const <ConsultationMode>[] : modesFromJson(v),
      ),
      isAcceptingBookings: $checkedConvert(
        'is_accepting_bookings',
        (v) => v as bool? ?? false,
      ),
    );
    return val;
  },
  fieldKeyMap: const {
    'verificationStatus': 'verification_status',
    'onboardingStep': 'onboarding_step',
    'verifiedAt': 'verified_at',
    'barEnrolment': 'bar_enrolment',
    'practiceAreas': 'practice_areas',
    'consultationModes': 'consultation_modes',
    'isAcceptingBookings': 'is_accepting_bookings',
  },
);

Map<String, dynamic> _$OwnLawyerProfileToJson(_OwnLawyerProfile instance) =>
    <String, dynamic>{
      'id': instance.id,
      'slug': instance.slug,
      'verification_status': _statusToJson(instance.verificationStatus),
      'onboarding_step': _$OnboardingStepEnumMap[instance.onboardingStep]!,
      'verified_at': instance.verifiedAt?.toIso8601String(),
      'personal': instance.personal.toJson(),
      'professional': instance.professional.toJson(),
      'bar_enrolment': instance.barEnrolment.toJson(),
      'practice_areas': instance.practiceAreas.map((e) => e.toJson()).toList(),
      'languages': instance.languages.map((e) => e.toJson()).toList(),
      'jurisdiction': instance.jurisdiction.toJson(),
      'office': instance.office?.toJson(),
      'consultation_modes': modesToJson(instance.consultationModes),
      'is_accepting_bookings': instance.isAcceptingBookings,
    };

_LawyerPrice _$LawyerPriceFromJson(Map<String, dynamic> json) => $checkedCreate(
  '_LawyerPrice',
  json,
  ($checkedConvert) {
    final val = _LawyerPrice(
      consultationFee: $checkedConvert(
        'consultation_fee',
        (v) => (v as num).toInt(),
      ),
      platformFee: $checkedConvert(
        'platform_fee',
        (v) => (v as num?)?.toInt() ?? 0,
      ),
      tax: $checkedConvert('tax', (v) => (v as num?)?.toInt() ?? 0),
      total: $checkedConvert('total', (v) => (v as num).toInt()),
      currency: $checkedConvert('currency', (v) => v as String? ?? 'INR'),
      commissionRateBps: $checkedConvert(
        'commission_rate_bps',
        (v) => (v as num?)?.toInt() ?? 0,
      ),
      commission: $checkedConvert(
        'commission',
        (v) => (v as num?)?.toInt() ?? 0,
      ),
      lawyerEarnings: $checkedConvert(
        'lawyer_earnings',
        (v) => (v as num).toInt(),
      ),
    );
    return val;
  },
  fieldKeyMap: const {
    'consultationFee': 'consultation_fee',
    'platformFee': 'platform_fee',
    'commissionRateBps': 'commission_rate_bps',
    'lawyerEarnings': 'lawyer_earnings',
  },
);

Map<String, dynamic> _$LawyerPriceToJson(_LawyerPrice instance) =>
    <String, dynamic>{
      'consultation_fee': instance.consultationFee,
      'platform_fee': instance.platformFee,
      'tax': instance.tax,
      'total': instance.total,
      'currency': instance.currency,
      'commission_rate_bps': instance.commissionRateBps,
      'commission': instance.commission,
      'lawyer_earnings': instance.lawyerEarnings,
    };

_OwnService _$OwnServiceFromJson(Map<String, dynamic> json) => $checkedCreate(
  '_OwnService',
  json,
  ($checkedConvert) {
    final val = _OwnService(
      id: $checkedConvert('id', (v) => v as String),
      legalServiceId: $checkedConvert('legal_service_id', (v) => v as String),
      templateName: $checkedConvert('template_name', (v) => v as String? ?? ''),
      title: $checkedConvert('title', (v) => v as String),
      description: $checkedConvert('description', (v) => v as String?),
      mode: $checkedConvert('mode', (v) => modeFromJson(v)),
      durationMinutes: $checkedConvert(
        'duration_minutes',
        (v) => (v as num).toInt(),
      ),
      price: $checkedConvert(
        'price',
        (v) => Money.fromJson(v as Map<String, dynamic>),
      ),
      isActive: $checkedConvert('is_active', (v) => v as bool? ?? true),
      pricing: $checkedConvert(
        'pricing',
        (v) =>
            v == null ? null : LawyerPrice.fromJson(v as Map<String, dynamic>),
      ),
    );
    return val;
  },
  fieldKeyMap: const {
    'legalServiceId': 'legal_service_id',
    'templateName': 'template_name',
    'durationMinutes': 'duration_minutes',
    'isActive': 'is_active',
  },
);

Map<String, dynamic> _$OwnServiceToJson(_OwnService instance) =>
    <String, dynamic>{
      'id': instance.id,
      'legal_service_id': instance.legalServiceId,
      'template_name': instance.templateName,
      'title': instance.title,
      'description': instance.description,
      'mode': modeToJson(instance.mode),
      'duration_minutes': instance.durationMinutes,
      'price': instance.price.toJson(),
      'is_active': instance.isActive,
      'pricing': instance.pricing?.toJson(),
    };

_AvailabilityRule _$AvailabilityRuleFromJson(Map<String, dynamic> json) =>
    $checkedCreate('_AvailabilityRule', json, ($checkedConvert) {
      final val = _AvailabilityRule(
        id: $checkedConvert('id', (v) => v as String),
        weekday: $checkedConvert('weekday', (v) => (v as num).toInt()),
        start: $checkedConvert('start', (v) => v as String),
        end: $checkedConvert('end', (v) => v as String),
      );
      return val;
    });

Map<String, dynamic> _$AvailabilityRuleToJson(_AvailabilityRule instance) =>
    <String, dynamic>{
      'id': instance.id,
      'weekday': instance.weekday,
      'start': instance.start,
      'end': instance.end,
    };

_HoursRange _$HoursRangeFromJson(Map<String, dynamic> json) =>
    $checkedCreate('_HoursRange', json, ($checkedConvert) {
      final val = _HoursRange(
        start: $checkedConvert('start', (v) => v as String),
        end: $checkedConvert('end', (v) => v as String),
      );
      return val;
    });

Map<String, dynamic> _$HoursRangeToJson(_HoursRange instance) =>
    <String, dynamic>{'start': instance.start, 'end': instance.end};

_AvailabilityDateEntry _$AvailabilityDateEntryFromJson(
  Map<String, dynamic> json,
) => $checkedCreate('_AvailabilityDateEntry', json, ($checkedConvert) {
  final val = _AvailabilityDateEntry(
    date: $checkedConvert('date', (v) => v as String),
    kind: $checkedConvert('kind', (v) => v as String),
    hours: $checkedConvert(
      'hours',
      (v) =>
          (v as List<dynamic>?)
              ?.map((e) => HoursRange.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const <HoursRange>[],
    ),
    reason: $checkedConvert('reason', (v) => v as String?),
  );
  return val;
});

Map<String, dynamic> _$AvailabilityDateEntryToJson(
  _AvailabilityDateEntry instance,
) => <String, dynamic>{
  'date': instance.date,
  'kind': instance.kind,
  'hours': instance.hours.map((e) => e.toJson()).toList(),
  'reason': instance.reason,
};

_AvailabilityBlock _$AvailabilityBlockFromJson(Map<String, dynamic> json) =>
    $checkedCreate(
      '_AvailabilityBlock',
      json,
      ($checkedConvert) {
        final val = _AvailabilityBlock(
          id: $checkedConvert('id', (v) => v as String),
          startAt: $checkedConvert(
            'start_at',
            (v) => DateTime.parse(v as String),
          ),
          endAt: $checkedConvert('end_at', (v) => DateTime.parse(v as String)),
          reason: $checkedConvert('reason', (v) => v as String?),
        );
        return val;
      },
      fieldKeyMap: const {'startAt': 'start_at', 'endAt': 'end_at'},
    );

Map<String, dynamic> _$AvailabilityBlockToJson(_AvailabilityBlock instance) =>
    <String, dynamic>{
      'id': instance.id,
      'start_at': instance.startAt.toIso8601String(),
      'end_at': instance.endAt.toIso8601String(),
      'reason': instance.reason,
    };

_PublicHoliday _$PublicHolidayFromJson(Map<String, dynamic> json) =>
    $checkedCreate('_PublicHoliday', json, ($checkedConvert) {
      final val = _PublicHoliday(
        id: $checkedConvert('id', (v) => v as String),
        date: $checkedConvert('date', (v) => v as String),
        name: $checkedConvert('name', (v) => v as String),
        stateCode: $checkedConvert('state_code', (v) => v as String?),
      );
      return val;
    }, fieldKeyMap: const {'stateCode': 'state_code'});

Map<String, dynamic> _$PublicHolidayToJson(_PublicHoliday instance) =>
    <String, dynamic>{
      'id': instance.id,
      'date': instance.date,
      'name': instance.name,
      'state_code': instance.stateCode,
    };

_AvailabilityConfig _$AvailabilityConfigFromJson(
  Map<String, dynamic> json,
) => $checkedCreate(
  '_AvailabilityConfig',
  json,
  ($checkedConvert) {
    final val = _AvailabilityConfig(
      timezone: $checkedConvert(
        'timezone',
        (v) => v as String? ?? 'Asia/Kolkata',
      ),
      rules: $checkedConvert(
        'rules',
        (v) =>
            (v as List<dynamic>?)
                ?.map(
                  (e) => AvailabilityRule.fromJson(e as Map<String, dynamic>),
                )
                .toList() ??
            const <AvailabilityRule>[],
      ),
      minNoticeMinutes: $checkedConvert(
        'min_notice_minutes',
        (v) => (v as num?)?.toInt() ?? 0,
      ),
      bookingHorizonDays: $checkedConvert(
        'booking_horizon_days',
        (v) => (v as num?)?.toInt() ?? 30,
      ),
      bufferMinutes: $checkedConvert(
        'buffer_minutes',
        (v) => (v as num?)?.toInt() ?? 0,
      ),
      slotIntervalMinutes: $checkedConvert(
        'slot_interval_minutes',
        (v) => (v as num?)?.toInt() ?? 30,
      ),
      observePublicHolidays: $checkedConvert(
        'observe_public_holidays',
        (v) => v as bool? ?? true,
      ),
      dates: $checkedConvert(
        'dates',
        (v) =>
            (v as List<dynamic>?)
                ?.map(
                  (e) =>
                      AvailabilityDateEntry.fromJson(e as Map<String, dynamic>),
                )
                .toList() ??
            const <AvailabilityDateEntry>[],
      ),
      blocks: $checkedConvert(
        'blocks',
        (v) =>
            (v as List<dynamic>?)
                ?.map(
                  (e) => AvailabilityBlock.fromJson(e as Map<String, dynamic>),
                )
                .toList() ??
            const <AvailabilityBlock>[],
      ),
      holidays: $checkedConvert(
        'holidays',
        (v) =>
            (v as List<dynamic>?)
                ?.map((e) => PublicHoliday.fromJson(e as Map<String, dynamic>))
                .toList() ??
            const <PublicHoliday>[],
      ),
    );
    return val;
  },
  fieldKeyMap: const {
    'minNoticeMinutes': 'min_notice_minutes',
    'bookingHorizonDays': 'booking_horizon_days',
    'bufferMinutes': 'buffer_minutes',
    'slotIntervalMinutes': 'slot_interval_minutes',
    'observePublicHolidays': 'observe_public_holidays',
  },
);

Map<String, dynamic> _$AvailabilityConfigToJson(_AvailabilityConfig instance) =>
    <String, dynamic>{
      'timezone': instance.timezone,
      'rules': instance.rules.map((e) => e.toJson()).toList(),
      'min_notice_minutes': instance.minNoticeMinutes,
      'booking_horizon_days': instance.bookingHorizonDays,
      'buffer_minutes': instance.bufferMinutes,
      'slot_interval_minutes': instance.slotIntervalMinutes,
      'observe_public_holidays': instance.observePublicHolidays,
      'dates': instance.dates.map((e) => e.toJson()).toList(),
      'blocks': instance.blocks.map((e) => e.toJson()).toList(),
      'holidays': instance.holidays.map((e) => e.toJson()).toList(),
    };

_VerificationAttempt _$VerificationAttemptFromJson(Map<String, dynamic> json) =>
    $checkedCreate(
      '_VerificationAttempt',
      json,
      ($checkedConvert) {
        final val = _VerificationAttempt(
          id: $checkedConvert('id', (v) => v as String),
          attemptNo: $checkedConvert('attempt_no', (v) => (v as num).toInt()),
          status: $checkedConvert('status', (v) => v as String),
          submittedAt: $checkedConvert(
            'submitted_at',
            (v) => DateTime.parse(v as String),
          ),
          decidedAt: $checkedConvert(
            'decided_at',
            (v) => v == null ? null : DateTime.parse(v as String),
          ),
          reason: $checkedConvert('reason', (v) => v as String?),
        );
        return val;
      },
      fieldKeyMap: const {
        'attemptNo': 'attempt_no',
        'submittedAt': 'submitted_at',
        'decidedAt': 'decided_at',
      },
    );

Map<String, dynamic> _$VerificationAttemptToJson(
  _VerificationAttempt instance,
) => <String, dynamic>{
  'id': instance.id,
  'attempt_no': instance.attemptNo,
  'status': instance.status,
  'submitted_at': instance.submittedAt.toIso8601String(),
  'decided_at': instance.decidedAt?.toIso8601String(),
  'reason': instance.reason,
};

_VerificationInfo _$VerificationInfoFromJson(Map<String, dynamic> json) =>
    $checkedCreate(
      '_VerificationInfo',
      json,
      ($checkedConvert) {
        final val = _VerificationInfo(
          verificationStatus: $checkedConvert(
            'verification_status',
            (v) => _statusFromJson(v),
          ),
          attempts: $checkedConvert(
            'attempts',
            (v) =>
                (v as List<dynamic>?)
                    ?.map(
                      (e) => VerificationAttempt.fromJson(
                        e as Map<String, dynamic>,
                      ),
                    )
                    .toList() ??
                const <VerificationAttempt>[],
          ),
        );
        return val;
      },
      fieldKeyMap: const {'verificationStatus': 'verification_status'},
    );

Map<String, dynamic> _$VerificationInfoToJson(_VerificationInfo instance) =>
    <String, dynamic>{
      'verification_status': _statusToJson(instance.verificationStatus),
      'attempts': instance.attempts.map((e) => e.toJson()).toList(),
    };

_LawyerDocument _$LawyerDocumentFromJson(Map<String, dynamic> json) =>
    $checkedCreate(
      '_LawyerDocument',
      json,
      ($checkedConvert) {
        final val = _LawyerDocument(
          id: $checkedConvert('id', (v) => v as String),
          docType: $checkedConvert('doc_type', (v) => _docTypeFromJson(v)),
          status: $checkedConvert('status', (v) => v as String),
          mimeType: $checkedConvert('mime_type', (v) => v as String),
          sizeBytes: $checkedConvert('size_bytes', (v) => (v as num).toInt()),
          originalFilename: $checkedConvert(
            'original_filename',
            (v) => v as String?,
          ),
          verificationId: $checkedConvert(
            'verification_id',
            (v) => v as String?,
          ),
          createdAt: $checkedConvert(
            'created_at',
            (v) => DateTime.parse(v as String),
          ),
        );
        return val;
      },
      fieldKeyMap: const {
        'docType': 'doc_type',
        'mimeType': 'mime_type',
        'sizeBytes': 'size_bytes',
        'originalFilename': 'original_filename',
        'verificationId': 'verification_id',
        'createdAt': 'created_at',
      },
    );

Map<String, dynamic> _$LawyerDocumentToJson(_LawyerDocument instance) =>
    <String, dynamic>{
      'id': instance.id,
      'doc_type': _docTypeToJson(instance.docType),
      'status': instance.status,
      'mime_type': instance.mimeType,
      'size_bytes': instance.sizeBytes,
      'original_filename': instance.originalFilename,
      'verification_id': instance.verificationId,
      'created_at': instance.createdAt.toIso8601String(),
    };

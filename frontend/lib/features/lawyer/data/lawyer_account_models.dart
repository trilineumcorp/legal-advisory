import 'package:freezed_annotation/freezed_annotation.dart';

import '../../catalog/data/catalog_models.dart';
import '../../lawyers/data/lawyer_models.dart';

part 'lawyer_account_models.freezed.dart';
part 'lawyer_account_models.g.dart';

/// Verification status of a lawyer profile. Only APPROVED lawyers are
/// discoverable and can receive bookings (enforced by the server).
@JsonEnum(fieldRename: FieldRename.screamingSnake)
enum VerificationStatus {
  draft,
  submitted,
  underReview,
  moreInformationRequired,
  approved,
  rejected,
  suspended,
  @JsonValue('UNKNOWN')
  unknown;

  static VerificationStatus parse(String? value) => switch (value) {
    'DRAFT' => draft,
    'SUBMITTED' => submitted,
    'UNDER_REVIEW' => underReview,
    // Older name of MORE_INFORMATION_REQUIRED (before migration 000016).
    'MORE_INFORMATION_REQUIRED' || 'CHANGES_REQUESTED' => moreInformationRequired,
    'APPROVED' => approved,
    'REJECTED' => rejected,
    'SUSPENDED' => suspended,
    _ => unknown,
  };

  String get label => switch (this) {
    draft => 'Not submitted',
    submitted => 'Submitted',
    underReview => 'Under review',
    moreInformationRequired => 'More information needed',
    approved => 'Verified',
    rejected => 'Not approved',
    suspended => 'Suspended',
    unknown => 'Updating',
  };

  bool get isApproved => this == approved;

  /// Waiting for the verification team.
  bool get isInReview => this == submitted || this == underReview;

  /// The lawyer may submit (again).
  bool get canSubmit => this == draft || this == moreInformationRequired || this == rejected;
}

/// Onboarding steps, in order (`GET /lawyer/onboarding`).
@JsonEnum(fieldRename: FieldRename.screamingSnake)
enum OnboardingStep {
  personal,
  professional,
  barEnrolment,
  practiceAreas,
  languages,
  jurisdiction,
  office,
  consultationTypes,
  services,
  pricing,
  availability,
  documents,
  submission,
  complete,
  @JsonValue('UNKNOWN')
  unknown;

  String get label => switch (this) {
    personal => 'Personal details',
    professional => 'Professional details',
    barEnrolment => 'Bar Council enrolment',
    practiceAreas => 'Practice areas',
    languages => 'Languages',
    jurisdiction => 'Courts & states',
    office => 'Office address',
    consultationTypes => 'Consultation types',
    services => 'Services',
    pricing => 'Pricing',
    availability => 'Availability',
    documents => 'Documents',
    submission => 'Submit for verification',
    complete => 'Complete',
    unknown => 'Step',
  };
}

/// One onboarding step's state.
@freezed
abstract class OnboardingStepState with _$OnboardingStepState {
  const factory OnboardingStepState({
    @JsonKey(unknownEnumValue: OnboardingStep.unknown) required OnboardingStep step,
    @Default(false) bool complete,
    @Default(true) bool editable,
    @Default(<String>[]) List<String> missing,
  }) = _OnboardingStepState;

  factory OnboardingStepState.fromJson(Map<String, dynamic> json) =>
      _$OnboardingStepStateFromJson(json);
}

/// The last verification decision.
@freezed
abstract class VerificationDecision with _$VerificationDecision {
  const factory VerificationDecision({
    @Default(0) int attemptNo,
    @Default('') String status,
    String? reason,
    DateTime? decidedAt,
  }) = _VerificationDecision;

  factory VerificationDecision.fromJson(Map<String, dynamic> json) =>
      _$VerificationDecisionFromJson(json);
}

VerificationStatus _statusFromJson(Object? v) => VerificationStatus.parse(v as String?);
String _statusToJson(VerificationStatus s) => s.name;

/// `GET /lawyer/onboarding`.
@freezed
abstract class Onboarding with _$Onboarding {
  const factory Onboarding({
    @JsonKey(fromJson: _statusFromJson, toJson: _statusToJson)
    required VerificationStatus verificationStatus,
    @JsonKey(unknownEnumValue: OnboardingStep.unknown) required OnboardingStep currentStep,
    @Default(false) bool canSubmit,
    @Default(<OnboardingStepState>[]) List<OnboardingStepState> steps,
    VerificationDecision? latestDecision,
  }) = _Onboarding;

  const Onboarding._();

  factory Onboarding.fromJson(Map<String, dynamic> json) => _$OnboardingFromJson(json);

  /// Steps that must be completed before submission.
  List<OnboardingStepState> get requiredSteps => [
    for (final s in steps)
      if (s.step != OnboardingStep.submission && s.step != OnboardingStep.complete) s,
  ];

  int get completedCount => requiredSteps.where((s) => s.complete).length;

  double get progress => requiredSteps.isEmpty ? 0 : completedCount / requiredSteps.length;

  OnboardingStepState? stateOf(OnboardingStep step) {
    for (final s in steps) {
      if (s.step == step) return s;
    }
    return null;
  }
}

/// An education entry.
@freezed
abstract class Education with _$Education {
  const factory Education({
    required String degree,
    required String institution,
    required int year,
  }) = _Education;

  factory Education.fromJson(Map<String, dynamic> json) => _$EducationFromJson(json);
}

@freezed
abstract class PersonalSection with _$PersonalSection {
  const factory PersonalSection({@Default('') String displayName, String? gender}) =
      _PersonalSection;

  factory PersonalSection.fromJson(Map<String, dynamic> json) => _$PersonalSectionFromJson(json);
}

@freezed
abstract class ProfessionalSection with _$ProfessionalSection {
  const factory ProfessionalSection({
    String? headline,
    String? bio,
    @Default(0) int experienceYears,
    @Default(<Education>[]) List<Education> education,
  }) = _ProfessionalSection;

  factory ProfessionalSection.fromJson(Map<String, dynamic> json) =>
      _$ProfessionalSectionFromJson(json);
}

@freezed
abstract class BarEnrolmentSection with _$BarEnrolmentSection {
  const factory BarEnrolmentSection({
    String? barCouncilState,
    String? enrolmentNumber,
    String? enrolmentDate,
  }) = _BarEnrolmentSection;

  factory BarEnrolmentSection.fromJson(Map<String, dynamic> json) =>
      _$BarEnrolmentSectionFromJson(json);
}

@freezed
abstract class JurisdictionSection with _$JurisdictionSection {
  const factory JurisdictionSection({
    @Default(<String>[]) List<String> courts,
    @Default(<String>[]) List<String> practiceStates,
  }) = _JurisdictionSection;

  factory JurisdictionSection.fromJson(Map<String, dynamic> json) =>
      _$JurisdictionSectionFromJson(json);
}

@freezed
abstract class OfficeAddress with _$OfficeAddress {
  const factory OfficeAddress({
    @Default('') String line1,
    String? line2,
    @Default('') String city,
    @Default('') String state,
    @Default('') String postalCode,
  }) = _OfficeAddress;

  factory OfficeAddress.fromJson(Map<String, dynamic> json) => _$OfficeAddressFromJson(json);
}

@freezed
abstract class OfficeSection with _$OfficeSection {
  const factory OfficeSection({
    required OfficeAddress address,
    @Default('Asia/Kolkata') String timezone,
    Map<String, double>? location,
  }) = _OfficeSection;

  factory OfficeSection.fromJson(Map<String, dynamic> json) => _$OfficeSectionFromJson(json);
}

/// `GET /lawyer/profile`: the lawyer's own view of every section.
@freezed
abstract class OwnLawyerProfile with _$OwnLawyerProfile {
  const factory OwnLawyerProfile({
    required String id,
    required String slug,
    @JsonKey(fromJson: _statusFromJson, toJson: _statusToJson)
    required VerificationStatus verificationStatus,
    @JsonKey(unknownEnumValue: OnboardingStep.unknown) required OnboardingStep onboardingStep,
    DateTime? verifiedAt,
    @Default(PersonalSection()) PersonalSection personal,
    @Default(ProfessionalSection()) ProfessionalSection professional,
    @Default(BarEnrolmentSection()) BarEnrolmentSection barEnrolment,
    @Default(<PracticeArea>[]) List<PracticeArea> practiceAreas,
    @Default(<LawyerLanguage>[]) List<LawyerLanguage> languages,
    @Default(JurisdictionSection()) JurisdictionSection jurisdiction,
    OfficeSection? office,
    @JsonKey(fromJson: modesFromJson, toJson: modesToJson)
    @Default(<ConsultationMode>[])
    List<ConsultationMode> consultationModes,
    @Default(false) bool isAcceptingBookings,
  }) = _OwnLawyerProfile;

  factory OwnLawyerProfile.fromJson(Map<String, dynamic> json) => _$OwnLawyerProfileFromJson(json);
}

/// What a client pays and what the lawyer earns, calculated by the server.
@freezed
abstract class LawyerPrice with _$LawyerPrice {
  const factory LawyerPrice({
    required int consultationFee,
    @Default(0) int platformFee,
    @Default(0) int tax,
    required int total,
    @Default('INR') String currency,
    @Default(0) int commissionRateBps,
    @Default(0) int commission,
    required int lawyerEarnings,
  }) = _LawyerPrice;

  const LawyerPrice._();

  factory LawyerPrice.fromJson(Map<String, dynamic> json) => _$LawyerPriceFromJson(json);

  /// "15%" (basis points to percent, up to two decimals).
  String get commissionPercent {
    final pct = commissionRateBps / 100;
    return pct == pct.roundToDouble() ? '${pct.round()}%' : '${pct.toStringAsFixed(2)}%';
  }
}

/// One of the lawyer's services (`LawyerService`).
@freezed
abstract class OwnService with _$OwnService {
  const factory OwnService({
    required String id,
    required String legalServiceId,
    @Default('') String templateName,
    required String title,
    String? description,
    @JsonKey(fromJson: modeFromJson, toJson: modeToJson) required ConsultationMode mode,
    required int durationMinutes,
    required Money price,
    @Default(true) bool isActive,
    LawyerPrice? pricing,
  }) = _OwnService;

  factory OwnService.fromJson(Map<String, dynamic> json) => _$OwnServiceFromJson(json);
}

/// Weekly hours.
@freezed
abstract class AvailabilityRule with _$AvailabilityRule {
  const factory AvailabilityRule({
    required String id,
    required int weekday,
    required String start,
    required String end,
  }) = _AvailabilityRule;

  factory AvailabilityRule.fromJson(Map<String, dynamic> json) => _$AvailabilityRuleFromJson(json);
}

@freezed
abstract class HoursRange with _$HoursRange {
  const factory HoursRange({required String start, required String end}) = _HoursRange;

  factory HoursRange.fromJson(Map<String, dynamic> json) => _$HoursRangeFromJson(json);
}

/// A custom or blocked date.
@freezed
abstract class AvailabilityDateEntry with _$AvailabilityDateEntry {
  const factory AvailabilityDateEntry({
    required String date,
    required String kind,
    @Default(<HoursRange>[]) List<HoursRange> hours,
    String? reason,
  }) = _AvailabilityDateEntry;

  const AvailabilityDateEntry._();

  factory AvailabilityDateEntry.fromJson(Map<String, dynamic> json) =>
      _$AvailabilityDateEntryFromJson(json);

  bool get blocked => kind == 'BLOCKED';
}

/// A blocked slot.
@freezed
abstract class AvailabilityBlock with _$AvailabilityBlock {
  const factory AvailabilityBlock({
    required String id,
    required DateTime startAt,
    required DateTime endAt,
    String? reason,
  }) = _AvailabilityBlock;

  factory AvailabilityBlock.fromJson(Map<String, dynamic> json) =>
      _$AvailabilityBlockFromJson(json);
}

@freezed
abstract class PublicHoliday with _$PublicHoliday {
  const factory PublicHoliday({
    required String id,
    required String date,
    required String name,
    String? stateCode,
  }) = _PublicHoliday;

  factory PublicHoliday.fromJson(Map<String, dynamic> json) => _$PublicHolidayFromJson(json);
}

/// `GET /lawyer/availability`.
@freezed
abstract class AvailabilityConfig with _$AvailabilityConfig {
  const factory AvailabilityConfig({
    @Default('Asia/Kolkata') String timezone,
    @Default(<AvailabilityRule>[]) List<AvailabilityRule> rules,
    @Default(0) int minNoticeMinutes,
    @Default(30) int bookingHorizonDays,
    @Default(0) int bufferMinutes,
    @Default(30) int slotIntervalMinutes,
    @Default(true) bool observePublicHolidays,
    @Default(<AvailabilityDateEntry>[]) List<AvailabilityDateEntry> dates,
    @Default(<AvailabilityBlock>[]) List<AvailabilityBlock> blocks,
    @Default(<PublicHoliday>[]) List<PublicHoliday> holidays,
  }) = _AvailabilityConfig;

  const AvailabilityConfig._();

  factory AvailabilityConfig.fromJson(Map<String, dynamic> json) =>
      _$AvailabilityConfigFromJson(json);

  /// Rules for an ISO weekday (1 = Monday), earliest first.
  List<AvailabilityRule> rulesOn(int weekday) => [
    for (final r in rules)
      if (r.weekday == weekday) r,
  ]..sort((a, b) => a.start.compareTo(b.start));
}

/// One verification attempt.
@freezed
abstract class VerificationAttempt with _$VerificationAttempt {
  const factory VerificationAttempt({
    required String id,
    required int attemptNo,
    required String status,
    required DateTime submittedAt,
    DateTime? decidedAt,
    String? reason,
  }) = _VerificationAttempt;

  factory VerificationAttempt.fromJson(Map<String, dynamic> json) =>
      _$VerificationAttemptFromJson(json);
}

/// `GET /lawyer/verification`.
@freezed
abstract class VerificationInfo with _$VerificationInfo {
  const factory VerificationInfo({
    @JsonKey(fromJson: _statusFromJson, toJson: _statusToJson)
    required VerificationStatus verificationStatus,
    @Default(<VerificationAttempt>[]) List<VerificationAttempt> attempts,
  }) = _VerificationInfo;

  factory VerificationInfo.fromJson(Map<String, dynamic> json) => _$VerificationInfoFromJson(json);
}

/// Verification document types.
enum DocumentType {
  barEnrolmentCert('BAR_ENROLMENT_CERT', 'Bar enrolment certificate'),
  barIdCard('BAR_ID_CARD', 'Bar Council ID card'),
  govtId('GOVT_ID', 'Government ID'),
  certOfPractice('CERT_OF_PRACTICE', 'Certificate of practice'),
  photo('PHOTO', 'Recent photograph'),
  other('OTHER', 'Other document');

  const DocumentType(this.wire, this.label);

  final String wire;
  final String label;

  static DocumentType parse(String? v) =>
      values.firstWhere((t) => t.wire == v, orElse: () => DocumentType.other);
}

DocumentType _docTypeFromJson(Object? v) => DocumentType.parse(v as String?);
String _docTypeToJson(DocumentType t) => t.wire;

/// A verification document (metadata only; files stay private).
@freezed
abstract class LawyerDocument with _$LawyerDocument {
  const factory LawyerDocument({
    required String id,
    @JsonKey(fromJson: _docTypeFromJson, toJson: _docTypeToJson) required DocumentType docType,
    required String status,
    required String mimeType,
    required int sizeBytes,
    String? originalFilename,
    String? verificationId,
    required DateTime createdAt,
  }) = _LawyerDocument;

  factory LawyerDocument.fromJson(Map<String, dynamic> json) => _$LawyerDocumentFromJson(json);
}

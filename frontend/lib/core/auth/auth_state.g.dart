// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'auth_state.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_LawyerSummary _$LawyerSummaryFromJson(Map<String, dynamic> json) =>
    $checkedCreate(
      '_LawyerSummary',
      json,
      ($checkedConvert) {
        final val = _LawyerSummary(
          profileId: $checkedConvert('profile_id', (v) => v as String?),
          verificationStatus: $checkedConvert(
            'verification_status',
            (v) => v as String?,
          ),
          onboardingStep: $checkedConvert(
            'onboarding_step',
            (v) => v as String?,
          ),
        );
        return val;
      },
      fieldKeyMap: const {
        'profileId': 'profile_id',
        'verificationStatus': 'verification_status',
        'onboardingStep': 'onboarding_step',
      },
    );

Map<String, dynamic> _$LawyerSummaryToJson(_LawyerSummary instance) =>
    <String, dynamic>{
      'profile_id': instance.profileId,
      'verification_status': instance.verificationStatus,
      'onboarding_step': instance.onboardingStep,
    };

_SessionUser _$SessionUserFromJson(Map<String, dynamic> json) => $checkedCreate(
  '_SessionUser',
  json,
  ($checkedConvert) {
    final val = _SessionUser(
      id: $checkedConvert('id', (v) => v as String),
      fullName: $checkedConvert('full_name', (v) => v as String),
      roles: $checkedConvert(
        'roles',
        (v) => (v as List<dynamic>)
            .map(
              (e) => $enumDecode(
                _$UserRoleEnumMap,
                e,
                unknownValue: UserRole.unknown,
              ),
            )
            .toList(),
      ),
      phone: $checkedConvert('phone', (v) => v as String?),
      email: $checkedConvert('email', (v) => v as String?),
      accountType: $checkedConvert('account_type', (v) => v as String?),
      lawyer: $checkedConvert(
        'lawyer',
        (v) => v == null
            ? null
            : LawyerSummary.fromJson(v as Map<String, dynamic>),
      ),
    );
    return val;
  },
  fieldKeyMap: const {'fullName': 'full_name', 'accountType': 'account_type'},
);

Map<String, dynamic> _$SessionUserToJson(_SessionUser instance) =>
    <String, dynamic>{
      'id': instance.id,
      'full_name': instance.fullName,
      'roles': instance.roles.map((e) => _$UserRoleEnumMap[e]!).toList(),
      'phone': instance.phone,
      'email': instance.email,
      'account_type': instance.accountType,
      'lawyer': instance.lawyer?.toJson(),
    };

const _$UserRoleEnumMap = {
  UserRole.client: 'CLIENT',
  UserRole.lawyer: 'LAWYER',
  UserRole.admin: 'ADMIN',
  UserRole.superAdmin: 'SUPER_ADMIN',
  UserRole.support: 'SUPPORT',
  UserRole.unknown: 'UNKNOWN',
};

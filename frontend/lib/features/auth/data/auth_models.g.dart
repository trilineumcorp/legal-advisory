// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'auth_models.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_PhoneVerification _$PhoneVerificationFromJson(Map<String, dynamic> json) =>
    $checkedCreate(
      '_PhoneVerification',
      json,
      ($checkedConvert) {
        final val = _PhoneVerification(
          verificationToken: $checkedConvert(
            'verification_token',
            (v) => v as String,
          ),
          expiresIn: $checkedConvert('expires_in', (v) => (v as num).toInt()),
          purpose: $checkedConvert(
            'purpose',
            (v) => $enumDecode(
              _$OtpPurposeEnumMap,
              v,
              unknownValue: OtpPurpose.login,
            ),
          ),
        );
        return val;
      },
      fieldKeyMap: const {
        'verificationToken': 'verification_token',
        'expiresIn': 'expires_in',
      },
    );

Map<String, dynamic> _$PhoneVerificationToJson(_PhoneVerification instance) =>
    <String, dynamic>{
      'verification_token': instance.verificationToken,
      'expires_in': instance.expiresIn,
      'purpose': _$OtpPurposeEnumMap[instance.purpose]!,
    };

const _$OtpPurposeEnumMap = {
  OtpPurpose.register: 'REGISTER',
  OtpPurpose.login: 'LOGIN',
  OtpPurpose.passwordReset: 'PASSWORD_RESET',
};

_TokenPair _$TokenPairFromJson(Map<String, dynamic> json) => $checkedCreate(
  '_TokenPair',
  json,
  ($checkedConvert) {
    final val = _TokenPair(
      accessToken: $checkedConvert('access_token', (v) => v as String),
      refreshToken: $checkedConvert('refresh_token', (v) => v as String),
      expiresIn: $checkedConvert('expires_in', (v) => (v as num).toInt()),
      expiresAt: $checkedConvert(
        'expires_at',
        (v) => DateTime.parse(v as String),
      ),
      refreshExpiresAt: $checkedConvert(
        'refresh_expires_at',
        (v) => DateTime.parse(v as String),
      ),
      sessionId: $checkedConvert('session_id', (v) => v as String),
    );
    return val;
  },
  fieldKeyMap: const {
    'accessToken': 'access_token',
    'refreshToken': 'refresh_token',
    'expiresIn': 'expires_in',
    'expiresAt': 'expires_at',
    'refreshExpiresAt': 'refresh_expires_at',
    'sessionId': 'session_id',
  },
);

Map<String, dynamic> _$TokenPairToJson(_TokenPair instance) =>
    <String, dynamic>{
      'access_token': instance.accessToken,
      'refresh_token': instance.refreshToken,
      'expires_in': instance.expiresIn,
      'expires_at': instance.expiresAt.toIso8601String(),
      'refresh_expires_at': instance.refreshExpiresAt.toIso8601String(),
      'session_id': instance.sessionId,
    };

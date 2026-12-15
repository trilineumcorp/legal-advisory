// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'profile_models.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_Address _$AddressFromJson(Map<String, dynamic> json) =>
    $checkedCreate('_Address', json, ($checkedConvert) {
      final val = _Address(
        line1: $checkedConvert('line1', (v) => v as String?),
        line2: $checkedConvert('line2', (v) => v as String?),
        city: $checkedConvert('city', (v) => v as String),
        state: $checkedConvert('state', (v) => v as String),
        postalCode: $checkedConvert('postal_code', (v) => v as String?),
        country: $checkedConvert('country', (v) => v as String? ?? 'IN'),
      );
      return val;
    }, fieldKeyMap: const {'postalCode': 'postal_code'});

Map<String, dynamic> _$AddressToJson(_Address instance) => <String, dynamic>{
  'line1': instance.line1,
  'line2': instance.line2,
  'city': instance.city,
  'state': instance.state,
  'postal_code': instance.postalCode,
  'country': instance.country,
};

_Avatar _$AvatarFromJson(Map<String, dynamic> json) =>
    $checkedCreate('_Avatar', json, ($checkedConvert) {
      final val = _Avatar(
        url: $checkedConvert('url', (v) => v as String),
        expiresAt: $checkedConvert(
          'expires_at',
          (v) => DateTime.parse(v as String),
        ),
      );
      return val;
    }, fieldKeyMap: const {'expiresAt': 'expires_at'});

Map<String, dynamic> _$AvatarToJson(_Avatar instance) => <String, dynamic>{
  'url': instance.url,
  'expires_at': instance.expiresAt.toIso8601String(),
};

_ClientProfile _$ClientProfileFromJson(Map<String, dynamic> json) =>
    $checkedCreate(
      '_ClientProfile',
      json,
      ($checkedConvert) {
        final val = _ClientProfile(
          address: $checkedConvert(
            'address',
            (v) =>
                v == null ? null : Address.fromJson(v as Map<String, dynamic>),
          ),
          preferredLanguages: $checkedConvert(
            'preferred_languages',
            (v) =>
                (v as List<dynamic>?)?.map((e) => e as String).toList() ??
                const <String>[],
          ),
          dateOfBirth: $checkedConvert('date_of_birth', (v) => v as String?),
          gender: $checkedConvert('gender', (v) => v as String?),
          avatar: $checkedConvert(
            'avatar',
            (v) =>
                v == null ? null : Avatar.fromJson(v as Map<String, dynamic>),
          ),
          completed: $checkedConvert('completed', (v) => v as bool? ?? false),
        );
        return val;
      },
      fieldKeyMap: const {
        'preferredLanguages': 'preferred_languages',
        'dateOfBirth': 'date_of_birth',
      },
    );

Map<String, dynamic> _$ClientProfileToJson(_ClientProfile instance) =>
    <String, dynamic>{
      'address': instance.address?.toJson(),
      'preferred_languages': instance.preferredLanguages,
      'date_of_birth': instance.dateOfBirth,
      'gender': instance.gender,
      'avatar': instance.avatar?.toJson(),
      'completed': instance.completed,
    };

_NotificationPreferences _$NotificationPreferencesFromJson(
  Map<String, dynamic> json,
) => $checkedCreate('_NotificationPreferences', json, ($checkedConvert) {
  final val = _NotificationPreferences(
    push: $checkedConvert('push', (v) => v as bool? ?? true),
    email: $checkedConvert('email', (v) => v as bool? ?? true),
    sms: $checkedConvert('sms', (v) => v as bool? ?? true),
    marketing: $checkedConvert('marketing', (v) => v as bool? ?? false),
  );
  return val;
});

Map<String, dynamic> _$NotificationPreferencesToJson(
  _NotificationPreferences instance,
) => <String, dynamic>{
  'push': instance.push,
  'email': instance.email,
  'sms': instance.sms,
  'marketing': instance.marketing,
};

_DeletionInfo _$DeletionInfoFromJson(Map<String, dynamic> json) =>
    $checkedCreate(
      '_DeletionInfo',
      json,
      ($checkedConvert) {
        final val = _DeletionInfo(
          requestedAt: $checkedConvert(
            'requested_at',
            (v) => DateTime.parse(v as String),
          ),
          scheduledFor: $checkedConvert(
            'scheduled_for',
            (v) => DateTime.parse(v as String),
          ),
        );
        return val;
      },
      fieldKeyMap: const {
        'requestedAt': 'requested_at',
        'scheduledFor': 'scheduled_for',
      },
    );

Map<String, dynamic> _$DeletionInfoToJson(_DeletionInfo instance) =>
    <String, dynamic>{
      'requested_at': instance.requestedAt.toIso8601String(),
      'scheduled_for': instance.scheduledFor.toIso8601String(),
    };

_Me _$MeFromJson(Map<String, dynamic> json) => $checkedCreate(
  '_Me',
  json,
  ($checkedConvert) {
    final val = _Me(
      id: $checkedConvert('id', (v) => v as String),
      fullName: $checkedConvert('full_name', (v) => v as String),
      phone: $checkedConvert('phone', (v) => v as String?),
      email: $checkedConvert('email', (v) => v as String?),
      phoneVerified: $checkedConvert(
        'phone_verified',
        (v) => v as bool? ?? false,
      ),
      emailVerified: $checkedConvert(
        'email_verified',
        (v) => v as bool? ?? false,
      ),
      locale: $checkedConvert('locale', (v) => v as String? ?? 'en-IN'),
      timezone: $checkedConvert(
        'timezone',
        (v) => v as String? ?? 'Asia/Kolkata',
      ),
      status: $checkedConvert('status', (v) => v as String),
      profile: $checkedConvert(
        'profile',
        (v) => v == null
            ? null
            : ClientProfile.fromJson(v as Map<String, dynamic>),
      ),
      notificationPreferences: $checkedConvert(
        'notification_preferences',
        (v) => v == null
            ? const NotificationPreferences()
            : NotificationPreferences.fromJson(v as Map<String, dynamic>),
      ),
      deletion: $checkedConvert(
        'deletion',
        (v) =>
            v == null ? null : DeletionInfo.fromJson(v as Map<String, dynamic>),
      ),
    );
    return val;
  },
  fieldKeyMap: const {
    'fullName': 'full_name',
    'phoneVerified': 'phone_verified',
    'emailVerified': 'email_verified',
    'notificationPreferences': 'notification_preferences',
  },
);

Map<String, dynamic> _$MeToJson(_Me instance) => <String, dynamic>{
  'id': instance.id,
  'full_name': instance.fullName,
  'phone': instance.phone,
  'email': instance.email,
  'phone_verified': instance.phoneVerified,
  'email_verified': instance.emailVerified,
  'locale': instance.locale,
  'timezone': instance.timezone,
  'status': instance.status,
  'profile': instance.profile?.toJson(),
  'notification_preferences': instance.notificationPreferences.toJson(),
  'deletion': instance.deletion?.toJson(),
};

_DeviceSession _$DeviceSessionFromJson(Map<String, dynamic> json) =>
    $checkedCreate(
      '_DeviceSession',
      json,
      ($checkedConvert) {
        final val = _DeviceSession(
          id: $checkedConvert('id', (v) => v as String),
          deviceId: $checkedConvert('device_id', (v) => v as String?),
          userAgent: $checkedConvert('user_agent', (v) => v as String?),
          ip: $checkedConvert('ip', (v) => v as String?),
          startedAt: $checkedConvert(
            'started_at',
            (v) => DateTime.parse(v as String),
          ),
          lastUsedAt: $checkedConvert(
            'last_used_at',
            (v) => DateTime.parse(v as String),
          ),
          expiresAt: $checkedConvert(
            'expires_at',
            (v) => DateTime.parse(v as String),
          ),
          current: $checkedConvert('current', (v) => v as bool? ?? false),
        );
        return val;
      },
      fieldKeyMap: const {
        'deviceId': 'device_id',
        'userAgent': 'user_agent',
        'startedAt': 'started_at',
        'lastUsedAt': 'last_used_at',
        'expiresAt': 'expires_at',
      },
    );

Map<String, dynamic> _$DeviceSessionToJson(_DeviceSession instance) =>
    <String, dynamic>{
      'id': instance.id,
      'device_id': instance.deviceId,
      'user_agent': instance.userAgent,
      'ip': instance.ip,
      'started_at': instance.startedAt.toIso8601String(),
      'last_used_at': instance.lastUsedAt.toIso8601String(),
      'expires_at': instance.expiresAt.toIso8601String(),
      'current': instance.current,
    };

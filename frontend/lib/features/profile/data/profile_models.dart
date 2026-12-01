import 'package:freezed_annotation/freezed_annotation.dart';

part 'profile_models.freezed.dart';
part 'profile_models.g.dart';

/// Address in a client profile.
@freezed
abstract class Address with _$Address {
  const factory Address({
    String? line1,
    String? line2,
    required String city,
    required String state,
    String? postalCode,
    @Default('IN') String country,
  }) = _Address;

  factory Address.fromJson(Map<String, dynamic> json) => _$AddressFromJson(json);
}

/// A presigned avatar URL (valid for 15 minutes).
@freezed
abstract class Avatar with _$Avatar {
  const factory Avatar({required String url, required DateTime expiresAt}) = _Avatar;

  factory Avatar.fromJson(Map<String, dynamic> json) => _$AvatarFromJson(json);
}

/// The client profile part of `GET /me`.
@freezed
abstract class ClientProfile with _$ClientProfile {
  const factory ClientProfile({
    Address? address,
    @Default(<String>[]) List<String> preferredLanguages,
    String? dateOfBirth,
    String? gender,
    Avatar? avatar,
    @Default(false) bool completed,
  }) = _ClientProfile;

  factory ClientProfile.fromJson(Map<String, dynamic> json) => _$ClientProfileFromJson(json);
}

/// Notification channels.
@freezed
abstract class NotificationPreferences with _$NotificationPreferences {
  const factory NotificationPreferences({
    @Default(true) bool push,
    @Default(true) bool email,
    @Default(true) bool sms,
    @Default(false) bool marketing,
  }) = _NotificationPreferences;

  factory NotificationPreferences.fromJson(Map<String, dynamic> json) =>
      _$NotificationPreferencesFromJson(json);
}

/// A pending account deletion.
@freezed
abstract class DeletionInfo with _$DeletionInfo {
  const factory DeletionInfo({required DateTime requestedAt, required DateTime scheduledFor}) =
      _DeletionInfo;

  factory DeletionInfo.fromJson(Map<String, dynamic> json) => _$DeletionInfoFromJson(json);
}

/// `GET /me` for a client account.
@freezed
abstract class Me with _$Me {
  const factory Me({
    required String id,
    required String fullName,
    String? phone,
    String? email,
    @Default(false) bool phoneVerified,
    @Default(false) bool emailVerified,
    @Default('en-IN') String locale,
    @Default('Asia/Kolkata') String timezone,
    required String status,
    ClientProfile? profile,
    @Default(NotificationPreferences()) NotificationPreferences notificationPreferences,
    DeletionInfo? deletion,
  }) = _Me;

  factory Me.fromJson(Map<String, dynamic> json) => _$MeFromJson(json);
}

/// A signed-in device (`Session`).
@freezed
abstract class DeviceSession with _$DeviceSession {
  const factory DeviceSession({
    required String id,
    String? deviceId,
    String? userAgent,
    String? ip,
    required DateTime startedAt,
    required DateTime lastUsedAt,
    required DateTime expiresAt,
    @Default(false) bool current,
  }) = _DeviceSession;

  factory DeviceSession.fromJson(Map<String, dynamic> json) => _$DeviceSessionFromJson(json);
}

/// `/me` with its version for optimistic concurrency.
class VersionedMe {
  const VersionedMe(this.me, this.etag);

  final Me me;

  /// Sent back as `If-Match` so a stale form cannot overwrite newer changes.
  final String? etag;
}

/// Values the profile form submits (`UpdateMeRequest`).
class ProfileUpdate {
  const ProfileUpdate({
    required this.fullName,
    required this.city,
    required this.state,
    required this.locale,
    required this.timezone,
    this.line1,
    this.line2,
    this.postalCode,
    this.preferredLanguages = const [],
    this.dateOfBirth,
    this.gender,
  });

  final String fullName;
  final String city;
  final String state;
  final String locale;
  final String timezone;
  final String? line1;
  final String? line2;
  final String? postalCode;
  final List<String> preferredLanguages;

  /// YYYY-MM-DD.
  final String? dateOfBirth;

  /// FEMALE, MALE, NON_BINARY or UNDISCLOSED.
  final String? gender;

  static String? _opt(String? v) => (v == null || v.trim().isEmpty) ? null : v.trim();

  /// The request body. PUT /me replaces the profile, so every field is sent.
  Map<String, Object?> toJson() => {
    'full_name': fullName.trim(),
    'locale': locale,
    'timezone': timezone,
    'profile': {
      'address': {
        'line1': _opt(line1),
        'line2': _opt(line1) == null ? null : _opt(line2),
        'city': city.trim(),
        'state': state.trim(),
        'postal_code': _opt(postalCode),
        'country': 'IN',
      },
      'preferred_languages': preferredLanguages,
      'date_of_birth': dateOfBirth,
      'gender': gender,
    },
  };
}

import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../core/auth/auth_state.dart';

part 'auth_models.freezed.dart';
part 'auth_models.g.dart';

/// Why a phone number is being verified. Each purpose yields a token that
/// works only for that purpose.
@JsonEnum(fieldRename: FieldRename.screamingSnake)
enum OtpPurpose {
  register,
  login,
  passwordReset;

  /// Value sent to the API.
  String get wire => switch (this) {
    register => 'REGISTER',
    login => 'LOGIN',
    passwordReset => 'PASSWORD_RESET',
  };
}

/// The two account types that can register in the app. Staff accounts are
/// created by administrators, never here.
enum AccountType { client, lawyer }

/// Result of `POST /auth/otp/verify`: proof of control of a phone number,
/// valid for a few minutes and usable once.
@freezed
abstract class PhoneVerification with _$PhoneVerification {
  const factory PhoneVerification({
    required String verificationToken,

    /// Seconds.
    required int expiresIn,
    @JsonKey(unknownEnumValue: OtpPurpose.login) required OtpPurpose purpose,
  }) = _PhoneVerification;

  factory PhoneVerification.fromJson(Map<String, dynamic> json) =>
      _$PhoneVerificationFromJson(json);
}

/// `TokenPair` from the API. The refresh token goes to secure storage only.
@freezed
abstract class TokenPair with _$TokenPair {
  const factory TokenPair({
    required String accessToken,
    required String refreshToken,

    /// Seconds until the access token expires.
    required int expiresIn,
    required DateTime expiresAt,
    required DateTime refreshExpiresAt,
    required String sessionId,
  }) = _TokenPair;

  factory TokenPair.fromJson(Map<String, dynamic> json) => _$TokenPairFromJson(json);
}

/// `AuthResult`: a token pair plus the signed-in user.
class AuthResult {
  const AuthResult({required this.tokens, required this.user});

  factory AuthResult.fromJson(Map<String, dynamic> json) => AuthResult(
    tokens: TokenPair.fromJson(json),
    user: SessionUser.fromJson(json['user'] as Map<String, dynamic>),
  );

  final TokenPair tokens;
  final SessionUser user;
}

/// Details entered on the registration form.
class RegistrationDetails {
  const RegistrationDetails({
    required this.fullName,
    required this.password,
    required this.termsVersion,
    this.email,
  });

  final String fullName;
  final String? email;
  final String password;
  final String termsVersion;
}

import 'package:freezed_annotation/freezed_annotation.dart';

import 'user_role.dart';

part 'auth_state.freezed.dart';
part 'auth_state.g.dart';

/// Lawyer profile summary from the API (`LawyerSummary`).
@freezed
abstract class LawyerSummary with _$LawyerSummary {
  const factory LawyerSummary({
    String? profileId,

    /// DRAFT, SUBMITTED, UNDER_REVIEW, CHANGES_REQUESTED, APPROVED, REJECTED or SUSPENDED.
    String? verificationStatus,

    /// PERSONAL, PROFESSIONAL, DOCUMENTS, REVIEW or DONE.
    String? onboardingStep,
  }) = _LawyerSummary;

  factory LawyerSummary.fromJson(Map<String, dynamic> json) => _$LawyerSummaryFromJson(json);
}

/// The signed-in user as returned by sign-in (`user`) and `GET /api/v1/me`.
///
/// Roles always come from the server. The app uses them to choose an
/// experience, never to authorize anything.
@freezed
abstract class SessionUser with _$SessionUser {
  const factory SessionUser({
    required String id,
    required String fullName,
    @JsonKey(unknownEnumValue: UserRole.unknown) required List<UserRole> roles,
    String? phone,
    String? email,

    /// CLIENT, LAWYER or STAFF.
    String? accountType,
    LawyerSummary? lawyer,
  }) = _SessionUser;

  const SessionUser._();

  factory SessionUser.fromJson(Map<String, dynamic> json) => _$SessionUserFromJson(json);

  AppExperience get experience => AppExperience.fromRoles(roles);

  /// First name for greetings.
  String get firstName {
    final parts = fullName.trim().split(RegExp(r'\s+'));
    return parts.isEmpty || parts.first.isEmpty ? fullName : parts.first;
  }
}

/// Why the user is signed out. Drives the message on the sign-in screen.
enum SessionEndReason {
  /// The user signed out.
  signedOut,

  /// The session expired or its refresh token was rejected.
  expired,

  /// The server ended the session (signed out elsewhere, password changed).
  revoked,

  /// The account was suspended.
  suspended,

  /// A staff account tried to use the mobile app.
  staffAccount,

  /// An account type this app version cannot serve.
  unsupportedAccount,

  /// The password was reset; every session was signed out.
  passwordReset,
}

/// Authentication state driving routing.
@freezed
sealed class AuthState with _$AuthState {
  /// Session restore has not finished yet (splash screen).
  const factory AuthState.unknown() = AuthUnknown;

  const factory AuthState.unauthenticated({SessionEndReason? reason}) = AuthUnauthenticated;

  const factory AuthState.authenticated(SessionUser user) = AuthAuthenticated;
}

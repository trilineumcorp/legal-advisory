import '../auth/auth_state.dart';
import '../auth/user_role.dart';
import '../constants/app_constants.dart';

/// Pure routing guard: given the auth state and the requested location,
/// returns where the user must go instead, or null to allow navigation.
///
/// * While the session is being restored, only the splash screen shows.
/// * Signed-out users see the introduction once per launch, then only
///   `/auth/*`. Signed-in users never see it.
/// * Staff and unsupported accounts are signed out and see an explanation.
/// * Signed-in users stay inside the tree of their experience: a client can
///   never reach `/lawyer/*` and the other way round.
///
/// Guards are a UX convenience. Every permission is enforced by the backend.
String? resolveRedirect(AuthState auth, String location, {required bool onboardingSeen}) {
  bool under(String prefix) => location == prefix || location.startsWith('$prefix/');

  return switch (auth) {
    AuthUnknown() => location == AppRoutes.splash ? null : AppRoutes.splash,
    AuthUnauthenticated(:final reason) => _signedOut(
      reason,
      location,
      under,
      onboardingSeen: onboardingSeen,
    ),
    AuthAuthenticated(:final user) => switch (user.experience) {
      AppExperience.client => under(AppRoutes.clientHome) ? null : AppRoutes.clientHome,
      AppExperience.lawyer => under(AppRoutes.lawyerHome) ? null : AppRoutes.lawyerHome,
      // The controller never signs these in; this is a safety net.
      AppExperience.staffUnsupported || AppExperience.unsupported =>
        location == AppRoutes.accessRestricted ? null : AppRoutes.accessRestricted,
    },
  };
}

String? _signedOut(
  SessionEndReason? reason,
  String location,
  bool Function(String) under, {
  required bool onboardingSeen,
}) {
  final restricted =
      reason == SessionEndReason.staffAccount || reason == SessionEndReason.unsupportedAccount;
  if (restricted) {
    return location == AppRoutes.accessRestricted ? null : AppRoutes.accessRestricted;
  }
  if (location == AppRoutes.accessRestricted) return AppRoutes.login;
  if (!onboardingSeen) {
    return location == AppRoutes.onboarding ? null : AppRoutes.onboarding;
  }
  return under(AppRoutes.auth) ? null : AppRoutes.login;
}

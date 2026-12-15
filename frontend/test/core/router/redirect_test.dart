import 'package:flutter_test/flutter_test.dart';
import 'package:legal_advisory/core/auth/auth_state.dart';
import 'package:legal_advisory/core/auth/user_role.dart';
import 'package:legal_advisory/core/constants/app_constants.dart';
import 'package:legal_advisory/core/router/redirect.dart';

AuthState signedIn(List<UserRole> roles) =>
    AuthState.authenticated(SessionUser(id: 'u1', fullName: 'Test User', roles: roles));

String? go(AuthState auth, String location, {bool onboardingSeen = true}) =>
    resolveRedirect(auth, location, onboardingSeen: onboardingSeen);

void main() {
  group('resolveRedirect', () {
    test('unknown state always shows splash', () {
      expect(go(const AuthState.unknown(), AppRoutes.clientHome), AppRoutes.splash);
      expect(go(const AuthState.unknown(), AppRoutes.login), AppRoutes.splash);
      expect(go(const AuthState.unknown(), AppRoutes.splash), isNull);
    });

    test('signed-out users see the introduction until they finish it', () {
      const state = AuthState.unauthenticated();
      expect(go(state, AppRoutes.login, onboardingSeen: false), AppRoutes.onboarding);
      expect(go(state, AppRoutes.splash, onboardingSeen: false), AppRoutes.onboarding);
      expect(go(state, AppRoutes.onboarding, onboardingSeen: false), isNull);
      expect(go(state, AppRoutes.onboarding), AppRoutes.login);
    });

    test('signed-in users never see the introduction', () {
      final client = signedIn([UserRole.client]);
      expect(go(client, AppRoutes.splash, onboardingSeen: false), AppRoutes.clientHome);
      expect(go(client, AppRoutes.onboarding, onboardingSeen: false), AppRoutes.clientHome);
      final lawyer = signedIn([UserRole.lawyer]);
      expect(go(lawyer, AppRoutes.splash, onboardingSeen: false), AppRoutes.lawyerHome);
    });

    test('signed-out users are confined to /auth', () {
      const state = AuthState.unauthenticated();
      expect(go(state, AppRoutes.lawyerHome), AppRoutes.login);
      expect(go(state, '/client/bookings'), AppRoutes.login);
      expect(go(state, AppRoutes.splash), AppRoutes.login);
      for (final allowed in [
        AppRoutes.login,
        AppRoutes.register,
        AppRoutes.registerDetails,
        AppRoutes.otp,
        AppRoutes.forgotPassword,
        AppRoutes.resetPassword,
      ]) {
        expect(go(state, allowed), isNull, reason: allowed);
      }
    });

    test('the restricted screen is shown only for refused accounts', () {
      for (final reason in [SessionEndReason.staffAccount, SessionEndReason.unsupportedAccount]) {
        final state = AuthState.unauthenticated(reason: reason);
        expect(go(state, AppRoutes.login), AppRoutes.accessRestricted);
        expect(go(state, AppRoutes.clientHome), AppRoutes.accessRestricted);
        expect(go(state, AppRoutes.accessRestricted), isNull);
      }
      expect(go(const AuthState.unauthenticated(), AppRoutes.accessRestricted), AppRoutes.login);
      expect(
        go(const AuthState.unauthenticated(reason: SessionEndReason.expired), AppRoutes.login),
        isNull,
      );
    });

    test('clients are confined to /client', () {
      final state = signedIn([UserRole.client]);
      expect(go(state, AppRoutes.login), AppRoutes.clientHome);
      expect(go(state, AppRoutes.splash), AppRoutes.clientHome);
      expect(go(state, AppRoutes.lawyerHome), AppRoutes.clientHome);
      expect(go(state, '/lawyer/earnings'), AppRoutes.clientHome);
      expect(go(state, AppRoutes.accessRestricted), AppRoutes.clientHome);
      expect(go(state, '/client/bookings'), isNull);
    });

    test('lawyers are confined to /lawyer', () {
      final state = signedIn([UserRole.lawyer]);
      expect(go(state, AppRoutes.clientHome), AppRoutes.lawyerHome);
      expect(go(state, AppRoutes.register), AppRoutes.lawyerHome);
      expect(go(state, '/lawyer/earnings'), isNull);
    });

    test('prefix matching does not leak across similarly named paths', () {
      final state = signedIn([UserRole.client]);
      expect(go(state, '/clientele'), AppRoutes.clientHome);
      expect(go(const AuthState.unauthenticated(), '/authority'), AppRoutes.login);
    });

    test('staff and unknown roles never reach an experience', () {
      for (final roles in [
        [UserRole.admin],
        [UserRole.superAdmin],
        [UserRole.support],
        [UserRole.client, UserRole.support],
        [UserRole.lawyer, UserRole.admin],
        [UserRole.unknown],
        <UserRole>[],
      ]) {
        expect(
          go(signedIn(roles), AppRoutes.clientHome),
          AppRoutes.accessRestricted,
          reason: 'roles: $roles',
        );
      }
    });
  });

  group('SessionUser JSON', () {
    test('parses API roles and tolerates unknown roles', () {
      final user = SessionUser.fromJson({
        'id': 'u1',
        'full_name': 'Asha Rao',
        'roles': ['LAWYER', 'SOMETHING_NEW'],
        'account_type': 'LAWYER',
        'lawyer': {'profile_id': 'p1', 'verification_status': 'UNDER_REVIEW'},
      });
      expect(user.fullName, 'Asha Rao');
      expect(user.firstName, 'Asha');
      expect(user.roles, [UserRole.lawyer, UserRole.unknown]);
      expect(user.experience, AppExperience.lawyer);
      expect(user.lawyer?.verificationStatus, 'UNDER_REVIEW');
    });

    test('maps SUPER_ADMIN', () {
      final user = SessionUser.fromJson({
        'id': 'u2',
        'full_name': 'Ops',
        'roles': ['SUPER_ADMIN'],
      });
      expect(user.roles.single, UserRole.superAdmin);
      expect(user.experience, AppExperience.staffUnsupported);
    });
  });
}

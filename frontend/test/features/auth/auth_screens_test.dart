import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legal_advisory/core/auth/auth_state.dart';
import 'package:legal_advisory/core/router/app_router.dart';
import 'package:legal_advisory/core/storage/token_storage.dart';
import 'package:legal_advisory/features/auth/application/auth_controller.dart';
import 'package:legal_advisory/features/auth/presentation/access_restricted_screen.dart';
import 'package:legal_advisory/features/auth/presentation/forgot_password_screen.dart';
import 'package:legal_advisory/features/auth/presentation/login_screen.dart';
import 'package:legal_advisory/features/auth/presentation/otp_screen.dart';
import 'package:legal_advisory/features/auth/presentation/register_details_screen.dart';
import 'package:legal_advisory/features/auth/presentation/register_screen.dart';
import 'package:legal_advisory/features/auth/presentation/reset_password_screen.dart';
import 'package:legal_advisory/features/auth/presentation/splash_screen.dart';
import 'package:legal_advisory/features/home/presentation/client_home_screen.dart';
import 'package:legal_advisory/features/home/presentation/lawyer_home_screen.dart';
import 'package:legal_advisory/features/onboarding/application/onboarding_controller.dart';
import 'package:legal_advisory/features/onboarding/presentation/onboarding_screen.dart';

import '../../helpers/fake_api.dart';
import '../../helpers/lawyer_fixtures.dart';
import '../../helpers/test_app.dart';

Finder byKey(String key) => find.byKey(Key(key));

/// The editable text inside a custom field widget.
Finder input(String key) => find.descendant(of: byKey(key), matching: find.byType(EditableText));

Future<void> tapAndSettle(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> type(WidgetTester tester, Finder finder, String text) async {
  await tester.ensureVisible(finder);
  await tester.enterText(finder, text);
  await tester.pump();
}

/// Sign-in opens on the one-time code; "Sign in with password" switches.
Future<void> usePassword(WidgetTester tester) async {
  if (byKey('identifierField').evaluate().isEmpty) {
    await tapAndSettle(tester, byKey('loginMethodToggle'));
  }
}

/// Types a number, accepts the terms and sends the code.
Future<void> sendLoginCode(WidgetTester tester, {String phone = '9876543210'}) async {
  await type(tester, input('phoneField'), phone);
  await tapAndSettle(tester, find.byType(Checkbox));
  await tapAndSettle(tester, byKey('loginSubmit'));
}

Future<void> signInWithPassword(WidgetTester tester, {String password = 'my secret 123'}) async {
  await usePassword(tester);
  await type(tester, byKey('identifierField'), '98765 43210');
  await type(tester, input('passwordField'), password);
  await tapAndSettle(tester, byKey('loginSubmit'));
}

void main() {
  group('introduction at launch', () {
    Finder slide(int index) => byKey('onboardingSlide-$index');
    final getStarted = byKey('onboardingGetStarted');

    /// The blue progress bar and the dashes of the slide [index].
    Rect bar(WidgetTester tester, int index) =>
        tester.getRect(find.descendant(of: slide(index), matching: byKey('onboardingProgressBar')));
    Rect dash(WidgetTester tester, int index, int dash) =>
        tester.getRect(find.descendant(of: slide(index), matching: byKey('onboardingDash-$dash')));

    testWidgets('Get Started leads through the three slides to sign-in', (tester) async {
      final container = await pumpApp(tester, FakeApi(), onboardingSeen: false);
      expect(find.byType(OnboardingScreen), findsOneWidget);

      for (var i = 0; i < 3; i++) {
        expect(slide(i), findsOneWidget);
        expect(find.text('Skip'), findsOneWidget);
        expect(find.text('Get Started'), findsOneWidget);
        expect(bar(tester, i), rectMoreOrLessEquals(dash(tester, i, i)), reason: 'slide $i');
        await tapAndSettle(tester, getStarted);
      }

      expect(find.byType(LoginScreen), findsOneWidget);
      expect(container.read(onboardingSeenProvider), isTrue);

      // The introduction cannot be reached again during this launch.
      container.read(appRouterProvider).go('/welcome');
      await tester.pumpAndSettle();
      expect(find.byType(OnboardingScreen), findsNothing);
      expect(find.byType(LoginScreen), findsOneWidget);
    });

    testWidgets('the blue bar slides to the next dash as the page moves', (tester) async {
      await pumpApp(tester, FakeApi(), onboardingSeen: false);
      await tester.tap(getStarted);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 225));

      final moving = bar(tester, 0);
      expect(moving.left, greaterThan(dash(tester, 0, 0).left + 1));
      expect(moving.left, lessThan(dash(tester, 0, 1).left - 1));

      await tester.pumpAndSettle();
      expect(bar(tester, 1), rectMoreOrLessEquals(dash(tester, 1, 1)));
    });

    for (var start = 0; start < 3; start++) {
      testWidgets('Skip on slide ${start + 1} goes straight to sign-in', (tester) async {
        final container = await pumpApp(tester, FakeApi(), onboardingSeen: false);
        for (var i = 0; i < start; i++) {
          await tapAndSettle(tester, getStarted);
        }
        expect(slide(start), findsOneWidget);

        await tapAndSettle(tester, byKey('onboardingSkip'));

        expect(find.byType(LoginScreen), findsOneWidget);
        expect(container.read(onboardingSeenProvider), isTrue);
      });
    }

    testWidgets('signed-in users go straight to their home at launch', (tester) async {
      final api = FakeApi()
        ..reply('POST', '/auth/refresh', 200, ok(tokenJson(access: 'a2', refresh: 'r2')))
        ..reply('GET', '/me', 200, ok(userJson()));
      await pumpApp(
        tester,
        api,
        tokens: InMemoryTokenStorage(refreshToken: 'r1'),
        onboardingSeen: false,
      );
      expect(find.byType(OnboardingScreen), findsNothing);
      expect(find.byType(ClientHomeScreen), findsOneWidget);
    });

    testWidgets('back returns to the previous slide', (tester) async {
      await pumpApp(tester, FakeApi(), onboardingSeen: false);
      await tapAndSettle(tester, getStarted);
      await tapAndSettle(tester, getStarted);
      expect(slide(2), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(slide(1), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(slide(0), findsOneWidget);
      expect(find.byType(OnboardingScreen), findsOneWidget);
    });

    testWidgets('slides can also be swiped', (tester) async {
      await pumpApp(tester, FakeApi(), onboardingSeen: false);
      await tester.fling(find.byType(PageView), const Offset(-300, 0), 1000);
      await tester.pumpAndSettle();
      expect(slide(1), findsOneWidget);
    });
  });

  group('sign-in', () {
    testWidgets('a client signs in with a password and reaches the client home', (tester) async {
      final api = FakeApi()..reply('POST', '/auth/login', 200, ok(authResultJson()));
      final tokens = InMemoryTokenStorage();
      await pumpApp(tester, api, tokens: tokens);
      expect(find.byType(LoginScreen), findsOneWidget);

      await signInWithPassword(tester);

      expect(find.byType(ClientHomeScreen), findsOneWidget);
      expect(find.textContaining('Asha'), findsWidgets);
      final sent = api.sent('/auth/login').single;
      expect(sent.body?['identifier'], '+919876543210', reason: 'normalised to E.164');
      expect(sent.authorization, isNull);
      expect(await tokens.readRefreshToken(), 'refresh-1');
    });

    testWidgets('a lawyer reaches the lawyer home with the server verification status', (
      tester,
    ) async {
      final api = FakeApi()
        ..reply(
          'POST',
          '/auth/login',
          200,
          ok(
            authResultJson(
              user: userJson(
                roles: ['LAWYER'],
                fullName: 'Meera Iyer',
                lawyer: {'profile_id': 'p1', 'verification_status': 'UNDER_REVIEW'},
              ),
            ),
          ),
        )
        ..reply('GET', '/lawyer/onboarding', 200, ok(onboardingJson(status: 'UNDER_REVIEW')));
      await pumpApp(tester, api);
      await signInWithPassword(tester);
      expect(find.byType(LawyerHomeScreen), findsOneWidget);
      expect(tester.widget<Text>(byKey('verificationLabel')).data, 'Under review');
      expect(find.textContaining('Meera'), findsWidgets);
    });

    testWidgets('a staff account is refused with an explanation', (tester) async {
      final api = FakeApi()
        ..reply(
          'POST',
          '/auth/login',
          403,
          apiError('MFA_REQUIRED', 'Staff accounts must sign in through the admin console.'),
        );
      await pumpApp(tester, api);
      await signInWithPassword(tester);

      expect(find.byType(AccessRestrictedScreen), findsOneWidget);
      expect(find.text('Staff accounts use the admin console'), findsOneWidget);
      await tapAndSettle(tester, byKey('restrictedBack'));
      expect(find.byType(LoginScreen), findsOneWidget);
    });

    testWidgets('wrong credentials show the server message and keep the form', (tester) async {
      final api = FakeApi()
        ..reply(
          'POST',
          '/auth/login',
          401,
          apiError('INVALID_CREDENTIALS', 'The phone number, email or password is incorrect.'),
        );
      await pumpApp(tester, api);
      await signInWithPassword(tester);
      expect(find.text('The phone number, email or password is incorrect.'), findsOneWidget);
      expect(find.byType(LoginScreen), findsOneWidget);
    });

    testWidgets('lockout shows how long to wait', (tester) async {
      final api = FakeApi()
        ..on(
          'POST',
          '/auth/login',
          (_) => FakeResponse(
            429,
            apiError('TOO_MANY_ATTEMPTS', 'Too many attempts. Please wait and try again.'),
            headers: {'retry-after': '900'},
          ),
        );
      await pumpApp(tester, api);
      await signInWithPassword(tester);
      expect(find.textContaining('Try again in 15 minutes.'), findsOneWidget);
    });

    testWidgets('network and server failures are explained and can be retried', (tester) async {
      final api = FakeApi()..offline = true;
      await pumpApp(tester, api);
      await signInWithPassword(tester);
      expect(find.text('You appear to be offline'), findsOneWidget);

      api
        ..offline = false
        ..reply('POST', '/auth/login', 500, apiError('INTERNAL_ERROR', 'stack trace here'));
      await tapAndSettle(tester, find.text('Try again'));
      expect(find.text('Service unavailable'), findsOneWidget);
      expect(find.textContaining('stack trace'), findsNothing);

      api.reply('POST', '/auth/login', 200, ok(authResultJson()));
      await tapAndSettle(tester, find.text('Try again'));
      expect(find.byType(ClientHomeScreen), findsOneWidget);
    });

    testWidgets('form validation runs before any request', (tester) async {
      final api = FakeApi();
      await pumpApp(tester, api);
      await usePassword(tester);
      await type(tester, byKey('identifierField'), '123');
      await tapAndSettle(tester, byKey('loginSubmit'));
      expect(find.text('Enter a valid mobile number or email.'), findsOneWidget);
      expect(find.text('Enter your password.'), findsOneWidget);
      expect(api.requests, isEmpty);
    });

    testWidgets('Send OTP waits for a number and the terms; the number is validated', (
      tester,
    ) async {
      final api = FakeApi();
      await pumpApp(tester, api);
      expect(find.text('Login/Signup'), findsOneWidget);
      FilledButton send() => tester.widget<FilledButton>(
        find.descendant(of: byKey('loginSubmit'), matching: find.byType(FilledButton)),
      );
      expect(send().onPressed, isNull, reason: 'nothing typed yet');

      await type(tester, input('phoneField'), '12345');
      expect(send().onPressed, isNull, reason: 'terms not accepted');
      await tapAndSettle(tester, find.byType(Checkbox));
      expect(send().onPressed, isNotNull);

      await tapAndSettle(tester, byKey('loginSubmit'));
      expect(find.byType(OtpScreen), findsNothing);
      expect(api.requests, isEmpty, reason: 'an invalid number is never sent');

      // The password form is one tap away, and back.
      await usePassword(tester);
      expect(byKey('passwordField'), findsOneWidget);
      expect(find.text('Forgot password?'), findsOneWidget);
      await tapAndSettle(tester, byKey('loginMethodToggle'));
      expect(byKey('phoneField'), findsOneWidget);
    });

    testWidgets('sign in with an SMS code', (tester) async {
      final api = FakeApi()
        ..reply('POST', '/auth/otp/send', 202, ok({'expires_in': 300}))
        ..reply('POST', '/auth/otp/verify', 200, ok(verificationJson('LOGIN', token: 'vt-login')))
        ..reply('POST', '/auth/login/otp', 200, ok(authResultJson()));
      await pumpApp(tester, api);

      await sendLoginCode(tester);
      expect(find.byType(OtpScreen), findsOneWidget);
      expect(find.text('OTP Verification'), findsOneWidget);
      expect(find.text('+91 98•••••210'), findsOneWidget);
      expect(
        find.textContaining(RegExp(r'^00:(29|30)$')),
        findsOneWidget,
        reason: 'time until a resend is allowed',
      );
      FilledButton verify() => tester.widget<FilledButton>(
        find.descendant(of: byKey('otpSubmit'), matching: find.byType(FilledButton)),
      );
      await type(tester, byKey('otpField'), '12345');
      expect(verify().onPressed, isNull, reason: 'enabled only with every digit');

      await type(tester, byKey('otpField'), '123456'); // submits automatically
      await tester.pumpAndSettle();

      expect(find.byType(ClientHomeScreen), findsOneWidget);
      expect(api.sent('/auth/otp/send').single.body, {
        'phone': '+919876543210',
        'purpose': 'LOGIN',
      });
      expect(api.sent('/auth/login/otp').single.body?['verification_token'], 'vt-login');
    });

    testWidgets('a wrong code is reported and cleared', (tester) async {
      final api = FakeApi()
        ..reply('POST', '/auth/otp/send', 202, ok({'expires_in': 300}))
        ..reply(
          'POST',
          '/auth/otp/verify',
          400,
          apiError('INVALID_OTP', 'The code is incorrect or has expired.'),
        );
      await pumpApp(tester, api);
      await sendLoginCode(tester);
      await type(tester, byKey('otpField'), '111111');
      await tester.pumpAndSettle();

      expect(find.text('The code is incorrect or has expired.'), findsOneWidget);
      expect(tester.widget<TextField>(byKey('otpField')).controller?.text, isEmpty);
      expect(find.byType(OtpScreen), findsOneWidget);
    });
  });

  group('registration', () {
    testWidgets('a lawyer verifies their number and creates an account', (tester) async {
      final api = FakeApi()
        ..reply('POST', '/auth/otp/send', 202, ok({'expires_in': 300}))
        ..reply('POST', '/auth/otp/verify', 200, ok(verificationJson('REGISTER', token: 'vt-reg')))
        ..reply(
          'POST',
          '/auth/register/lawyer',
          201,
          ok(
            authResultJson(
              user: userJson(
                roles: ['LAWYER'],
                fullName: 'Meera Iyer',
                lawyer: {'profile_id': 'p1', 'verification_status': 'DRAFT'},
              ),
            ),
          ),
        )
        ..reply('GET', '/lawyer/onboarding', 200, ok(onboardingJson(done: {})));
      await pumpApp(tester, api);

      await tapAndSettle(tester, find.text('Create an account'));
      expect(find.byType(RegisterScreen), findsOneWidget);
      await tapAndSettle(tester, byKey('typeLawyer'));
      await type(tester, input('phoneField'), '98765 43210');
      await tapAndSettle(tester, byKey('registerContinue'));

      expect(find.byType(OtpScreen), findsOneWidget);
      await type(tester, byKey('otpField'), '123456');
      await tester.pumpAndSettle();

      expect(find.byType(RegisterDetailsScreen), findsOneWidget);
      expect(find.text('Your professional account'), findsOneWidget);
      await type(tester, byKey('nameField'), 'Meera Iyer');
      await type(tester, byKey('emailField'), 'Meera@Example.com');
      await type(tester, input('newPasswordField'), 'a long passphrase');
      await type(tester, input('confirmPasswordField'), 'a long passphrase');

      // Terms must be accepted first.
      await tapAndSettle(tester, byKey('registerSubmit'));
      expect(find.text('Please accept the terms to continue.'), findsOneWidget);
      expect(api.sent('/auth/register/lawyer'), isEmpty);

      await tapAndSettle(tester, find.byType(Checkbox));
      await tapAndSettle(tester, byKey('registerSubmit'));

      expect(find.byType(LawyerHomeScreen), findsOneWidget);
      expect(tester.widget<Text>(byKey('verificationLabel')).data, 'Not submitted');
      expect(byKey('onboardingProgress'), findsOneWidget);
      expect(api.sent('/auth/otp/send').single.body?['purpose'], 'REGISTER');
      final body = api.sent('/auth/register/lawyer').single.body!;
      expect(body['verification_token'], 'vt-reg');
      expect(body['email'], 'meera@example.com');
      expect(body['terms_version'], isNotEmpty);
      expect(body.containsKey('role'), isFalse, reason: 'the app never sends a role');
    });

    testWidgets('a weak password is reported on the password field', (tester) async {
      final api = FakeApi()
        ..reply('POST', '/auth/otp/send', 202, ok({'expires_in': 300}))
        ..reply('POST', '/auth/otp/verify', 200, ok(verificationJson('REGISTER')))
        ..reply(
          'POST',
          '/auth/register/client',
          422,
          apiError(
            'WEAK_PASSWORD',
            'The password does not meet the requirements.',
            fields: [
              {'field': 'password', 'code': 'too_common', 'message': 'is too common'},
            ],
          ),
        );
      await pumpApp(tester, api);
      await tapAndSettle(tester, find.text('Create an account'));
      await type(tester, input('phoneField'), '9876543210');
      await tapAndSettle(tester, byKey('registerContinue'));
      await type(tester, byKey('otpField'), '123456');
      await tester.pumpAndSettle();

      await type(tester, byKey('nameField'), 'Asha Rao');
      await type(tester, input('newPasswordField'), 'password1234');
      await type(tester, input('confirmPasswordField'), 'password1234');
      await tapAndSettle(tester, find.byType(Checkbox));
      await tapAndSettle(tester, byKey('registerSubmit'));

      expect(find.text('Is too common.'), findsOneWidget);
      expect(find.byType(RegisterDetailsScreen), findsOneWidget);
      expect(api.sent('/auth/register/client').single.body?.containsKey('email'), isFalse);
    });

    testWidgets('an expired verification sends the user back to verify again', (tester) async {
      final api = FakeApi()
        ..reply('POST', '/auth/otp/send', 202, ok({'expires_in': 300}))
        ..reply('POST', '/auth/otp/verify', 200, ok(verificationJson('REGISTER')))
        ..reply(
          'POST',
          '/auth/register/client',
          400,
          apiError('INVALID_VERIFICATION_TOKEN', 'The verification has expired.'),
        );
      await pumpApp(tester, api);
      await tapAndSettle(tester, find.text('Create an account'));
      await type(tester, input('phoneField'), '9876543210');
      await tapAndSettle(tester, byKey('registerContinue'));
      await type(tester, byKey('otpField'), '123456');
      await tester.pumpAndSettle();
      await type(tester, byKey('nameField'), 'Asha Rao');
      await type(tester, input('newPasswordField'), 'a long passphrase');
      await type(tester, input('confirmPasswordField'), 'a long passphrase');
      await tapAndSettle(tester, find.byType(Checkbox));
      await tapAndSettle(tester, byKey('registerSubmit'));

      expect(find.text('Verification expired'), findsOneWidget);
      await tapAndSettle(tester, find.text('Start again'));
      expect(find.byType(RegisterScreen), findsOneWidget);
    });
  });

  testWidgets('password reset ends with a confirmation on the sign-in screen', (tester) async {
    final api = FakeApi()
      ..reply('POST', '/auth/password/forgot', 202, ok({'expires_in': 300}))
      ..reply(
        'POST',
        '/auth/otp/verify',
        200,
        ok(verificationJson('PASSWORD_RESET', token: 'vt-r')),
      )
      ..reply('POST', '/auth/password/reset', 200, ok(null));
    await pumpApp(tester, api);

    await tapAndSettle(tester, find.text('Forgot password?'));
    expect(find.byType(ForgotPasswordScreen), findsOneWidget);
    await type(tester, input('phoneField'), '9876543210');
    await tapAndSettle(tester, byKey('forgotSubmit'));
    await type(tester, byKey('otpField'), '654321');
    await tester.pumpAndSettle();

    expect(find.byType(ResetPasswordScreen), findsOneWidget);
    await type(tester, input('newPasswordField'), 'a brand new passphrase');
    await type(tester, input('confirmPasswordField'), 'a brand new passphrase');
    await tapAndSettle(tester, byKey('resetSubmit'));

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.text('Password updated'), findsOneWidget);
    expect(api.sent('/auth/password/forgot').single.body, {'phone': '+919876543210'});
    expect(api.sent('/auth/otp/verify').single.body?['purpose'], 'PASSWORD_RESET');
    expect(api.sent('/auth/password/reset').single.body, {
      'verification_token': 'vt-r',
      'new_password': 'a brand new passphrase',
    });
  });

  group('session', () {
    testWidgets('a stored session is restored at launch', (tester) async {
      final api = FakeApi()
        ..reply('POST', '/auth/refresh', 200, ok(tokenJson(access: 'a2', refresh: 'r2')))
        ..reply('GET', '/me', 200, ok(userJson()));
      final tokens = InMemoryTokenStorage(refreshToken: 'r1');
      await pumpApp(tester, api, tokens: tokens);
      expect(find.byType(ClientHomeScreen), findsOneWidget);
      expect(await tokens.readRefreshToken(), 'r2');
    });

    testWidgets('an expired session at launch explains why sign-in is needed', (tester) async {
      final api = FakeApi()
        ..reply('POST', '/auth/refresh', 401, apiError('INVALID_REFRESH_TOKEN', 'Sign in again.'));
      await pumpApp(tester, api, tokens: InMemoryTokenStorage(refreshToken: 'old'));
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.text('Session expired'), findsOneWidget);
      await tapAndSettle(tester, find.byTooltip('Dismiss'));
      expect(find.text('Session expired'), findsNothing);
    });

    testWidgets('offline at launch: the session is kept and can be retried', (tester) async {
      final api = FakeApi()..offline = true;
      final tokens = InMemoryTokenStorage(refreshToken: 'r1');
      await pumpApp(tester, api, tokens: tokens);
      expect(find.byType(SplashScreen), findsOneWidget);
      expect(find.text('You appear to be offline'), findsOneWidget);
      expect(await tokens.readRefreshToken(), 'r1');

      api
        ..offline = false
        ..reply('POST', '/auth/refresh', 200, ok(tokenJson(refresh: 'r2')))
        ..reply('GET', '/me', 200, ok(userJson()));
      await tapAndSettle(tester, find.text('Try again'));
      expect(find.byType(ClientHomeScreen), findsOneWidget);
    });

    testWidgets('sign out ends the server session and returns to sign-in', (tester) async {
      final api = FakeApi()
        ..reply('POST', '/auth/login', 200, ok(authResultJson(access: 'a1')))
        ..reply('POST', '/auth/logout', 200, ok(null));
      final tokens = InMemoryTokenStorage();
      await pumpApp(tester, api, tokens: tokens);
      await signInWithPassword(tester);

      await tapAndSettle(tester, byKey('accountMenu'));
      await tapAndSettle(tester, byKey('signOutItem'));
      expect(find.text('Sign out?'), findsOneWidget);
      await tapAndSettle(tester, byKey('confirmSignOut'));

      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.byKey(const Key('reasonBanner')), findsNothing);
      expect(api.sent('/auth/logout').single.authorization, 'Bearer a1');
      expect(await tokens.readRefreshToken(), isNull);
      expect(tokens.accessToken, isNull);
    });

    testWidgets('a session revoked elsewhere is detected on resume', (tester) async {
      final api = FakeApi()
        ..reply('POST', '/auth/login', 200, ok(authResultJson()))
        ..reply('GET', '/me', 401, apiError('SESSION_REVOKED', 'This session has ended.'));
      final container = await pumpApp(tester, api);
      await signInWithPassword(tester);
      expect(find.byType(ClientHomeScreen), findsOneWidget);

      tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();

      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.text('Signed out'), findsOneWidget);
      expect(
        container.read(authControllerProvider),
        const AuthState.unauthenticated(reason: SessionEndReason.revoked),
      );
    });

    testWidgets('a client can never open the lawyer experience', (tester) async {
      final api = FakeApi()..reply('POST', '/auth/login', 200, ok(authResultJson()));
      final container = await pumpApp(tester, api);
      await signInWithPassword(tester);
      container.read(appRouterProvider).go('/lawyer');
      await tester.pumpAndSettle();
      expect(find.byType(LawyerHomeScreen), findsNothing);
      expect(find.byType(ClientHomeScreen), findsOneWidget);
    });
  });
}

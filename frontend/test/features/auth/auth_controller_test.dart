import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legal_advisory/core/auth/auth_state.dart';
import 'package:legal_advisory/core/errors/api_error.dart';
import 'package:legal_advisory/core/errors/app_exception.dart';
import 'package:legal_advisory/core/storage/token_storage.dart';
import 'package:legal_advisory/features/auth/application/auth_controller.dart';
import 'package:legal_advisory/features/auth/application/token_refresher.dart';
import 'package:legal_advisory/features/auth/data/auth_models.dart';
import 'package:legal_advisory/features/auth/data/auth_repository.dart';

import '../../helpers/fake_api.dart';
import '../../helpers/test_app.dart';

Future<(ProviderContainer, InMemoryTokenStorage)> setUpContainer(
  FakeApi api, {
  String? refreshToken,
}) async {
  final tokens = InMemoryTokenStorage(refreshToken: refreshToken);
  final container = testContainer(await testOverrides(api, tokens: tokens));
  addTearDown(container.dispose);
  return (container, tokens);
}

AuthController controller(ProviderContainer c) => c.read(authControllerProvider.notifier);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('restoreSession', () {
    test('without a stored token the user is signed out', () async {
      final api = FakeApi();
      final (c, _) = await setUpContainer(api);
      await controller(c).restoreSession();
      expect(c.read(authControllerProvider), const AuthState.unauthenticated());
      expect(api.requests, isEmpty);
    });

    test('rotates the refresh token, then loads the user', () async {
      final api = FakeApi()
        ..reply('POST', '/auth/refresh', 200, ok(tokenJson(access: 'a2', refresh: 'r2')))
        ..reply('GET', '/me', 200, ok(userJson(roles: ['LAWYER'])));
      final (c, tokens) = await setUpContainer(api, refreshToken: 'r1');
      await controller(c).restoreSession();

      expect(api.sent('/auth/refresh').single.body, {
        'refresh_token': 'r1',
        'device_id': 'test-device',
      });
      expect(api.sent('/me', method: 'GET').single.authorization, 'Bearer a2');
      expect(await tokens.readRefreshToken(), 'r2', reason: 'the rotated token is stored');
      expect(tokens.accessToken, 'a2');
      final state = c.read(authControllerProvider) as AuthAuthenticated;
      expect(state.user.fullName, 'Asha Rao');
    });

    test('a rejected refresh token signs out with "expired"', () async {
      final api = FakeApi()
        ..reply('POST', '/auth/refresh', 401, apiError('INVALID_REFRESH_TOKEN', 'Sign in.'));
      final (c, tokens) = await setUpContainer(api, refreshToken: 'stale');
      await controller(c).restoreSession();
      expect(
        c.read(authControllerProvider),
        const AuthState.unauthenticated(reason: SessionEndReason.expired),
      );
      expect(await tokens.readRefreshToken(), isNull);
    });

    test('offline: stays on splash and keeps the tokens', () async {
      final api = FakeApi()..offline = true;
      final (c, tokens) = await setUpContainer(api, refreshToken: 'r1');
      await expectLater(controller(c).restoreSession(), throwsA(isA<NetworkException>()));
      expect(c.read(authControllerProvider), const AuthState.unknown());
      expect(await tokens.readRefreshToken(), 'r1');
    });

    test('server errors on refresh keep the tokens too', () async {
      final api = FakeApi()
        ..reply('POST', '/auth/refresh', 503, apiError('SERVICE_UNAVAILABLE', 'Later.'));
      final (c, tokens) = await setUpContainer(api, refreshToken: 'r1');
      await expectLater(controller(c).restoreSession(), throwsA(isA<ApiException>()));
      expect(await tokens.readRefreshToken(), 'r1');
    });
  });

  group('sign-in', () {
    test('stores the refresh token and enters the role experience', () async {
      final api = FakeApi()
        ..reply('POST', '/auth/login', 200, ok(authResultJson(access: 'a1', refresh: 'r1')));
      final (c, tokens) = await setUpContainer(api);
      await controller(c).signInWithPassword(identifier: '+919876543210', password: 'secret-pass');

      final sent = api.sent('/auth/login').single;
      expect(sent.authorization, isNull, reason: 'public endpoint');
      expect(sent.body, {
        'identifier': '+919876543210',
        'password': 'secret-pass',
        'device_id': 'test-device',
      });
      expect(await tokens.readRefreshToken(), 'r1');
      expect(tokens.accessToken, 'a1');
      expect(c.read(authControllerProvider), isA<AuthAuthenticated>());
    });

    test('a staff user is signed straight out and refused', () async {
      final api = FakeApi()
        ..reply(
          'POST',
          '/auth/login/otp',
          200,
          ok(authResultJson(user: userJson(roles: ['ADMIN']))),
        )
        ..reply('POST', '/auth/logout', 200, ok(null));
      final (c, tokens) = await setUpContainer(api);
      await controller(c).signInWithOtp('vt');

      expect(
        c.read(authControllerProvider),
        const AuthState.unauthenticated(reason: SessionEndReason.staffAccount),
      );
      expect(api.sent('/auth/logout').single.authorization, 'Bearer access-1');
      expect(await tokens.readRefreshToken(), isNull);
      expect(tokens.accessToken, isNull);
    });

    test('roles the app does not know are refused', () async {
      final api = FakeApi()
        ..reply('POST', '/auth/login', 200, ok(authResultJson(user: userJson(roles: ['AUDITOR']))))
        ..reply('POST', '/auth/logout', 200, ok(null));
      final (c, _) = await setUpContainer(api);
      await controller(c).signInWithPassword(identifier: 'a@b.co', password: 'x');
      expect(
        c.read(authControllerProvider),
        const AuthState.unauthenticated(reason: SessionEndReason.unsupportedAccount),
      );
    });

    test('registration posts to the endpoint of the account type', () async {
      final api = FakeApi()
        ..reply(
          'POST',
          '/auth/register/lawyer',
          201,
          ok(authResultJson(user: userJson(roles: ['LAWYER']))),
        );
      final (c, _) = await setUpContainer(api);
      await controller(c).register(
        type: AccountType.lawyer,
        verificationToken: 'vt-9',
        details: const RegistrationDetails(
          fullName: 'Adv. Meera Iyer',
          email: 'meera@example.com',
          password: 'long enough password',
          termsVersion: '2026-10',
        ),
      );
      expect(api.sent('/auth/register/lawyer').single.body, {
        'verification_token': 'vt-9',
        'full_name': 'Adv. Meera Iyer',
        'email': 'meera@example.com',
        'password': 'long enough password',
        'terms_version': '2026-10',
        'device_id': 'test-device',
      });
      expect(api.sent('/auth/register/client'), isEmpty);
    });
  });

  group('sign-out and session end', () {
    test('sign-out clears tokens even when the server is unreachable', () async {
      final api = FakeApi()..reply('POST', '/auth/login', 200, ok(authResultJson()));
      final (c, tokens) = await setUpContainer(api);
      await controller(c).signInWithPassword(identifier: 'a@b.co', password: 'x');
      api.offline = true;
      await controller(c).signOut();
      expect(await tokens.readRefreshToken(), isNull);
      expect(tokens.accessToken, isNull);
      expect(
        c.read(authControllerProvider),
        const AuthState.unauthenticated(reason: SessionEndReason.signedOut),
      );
    });

    test('a revoked session found while refreshing the user signs out', () async {
      final api = FakeApi()
        ..reply('POST', '/auth/login', 200, ok(authResultJson()))
        ..reply('GET', '/me', 401, apiError('SESSION_REVOKED', 'This session has ended.'));
      final (c, tokens) = await setUpContainer(api);
      await controller(c).signInWithPassword(identifier: 'a@b.co', password: 'x');
      await controller(c).refreshUser();
      expect(
        c.read(authControllerProvider),
        const AuthState.unauthenticated(reason: SessionEndReason.revoked),
      );
      expect(await tokens.readRefreshToken(), isNull);
    });

    test('refreshing the user offline keeps the session', () async {
      final api = FakeApi()..reply('POST', '/auth/login', 200, ok(authResultJson()));
      final (c, _) = await setUpContainer(api);
      await controller(c).signInWithPassword(identifier: 'a@b.co', password: 'x');
      api.offline = true;
      await controller(c).refreshUser();
      expect(c.read(authControllerProvider), isA<AuthAuthenticated>());
    });

    test('an expired access token is refreshed transparently', () async {
      var meCalls = 0;
      final api = FakeApi()
        ..reply('POST', '/auth/login', 200, ok(authResultJson(access: 'old', refresh: 'r1')))
        ..reply('POST', '/auth/refresh', 200, ok(tokenJson(access: 'new', refresh: 'r2')))
        ..on('GET', '/me', (r) {
          meCalls++;
          return r.authorization == 'Bearer old'
              ? FakeResponse(401, apiError('TOKEN_EXPIRED', 'Expired.'))
              : FakeResponse(200, ok(userJson(fullName: 'Asha Rao Updated')));
        });
      final (c, tokens) = await setUpContainer(api);
      await controller(c).signInWithPassword(identifier: 'a@b.co', password: 'x');
      await controller(c).refreshUser();
      expect(meCalls, 2);
      expect(await tokens.readRefreshToken(), 'r2');
      expect(
        (c.read(authControllerProvider) as AuthAuthenticated).user.fullName,
        'Asha Rao Updated',
      );
    });
  });

  group('TokenRefresher', () {
    test('concurrent callers share one refresh request', () async {
      final api = FakeApi()
        ..reply('POST', '/auth/refresh', 200, ok(tokenJson(access: 'a2', refresh: 'r2')));
      final (c, _) = await setUpContainer(api, refreshToken: 'r1');
      final refresher = c.read(sessionRefresherProvider);
      final results = await Future.wait([refresher.refresh(), refresher.refresh()]);
      expect(results, ['a2', 'a2']);
      expect(api.sent('/auth/refresh'), hasLength(1));
    });

    test('classifies rejections and transient failures', () {
      bool rejects(int status, String code) => TokenRefresher.isSessionRejection(
        ApiException(status, ApiError(code: code, message: '')),
      );
      expect(rejects(401, 'INVALID_REFRESH_TOKEN'), isTrue);
      expect(rejects(401, 'SESSION_REVOKED'), isTrue);
      expect(rejects(403, 'ACCOUNT_SUSPENDED'), isTrue);
      expect(rejects(429, 'RATE_LIMITED'), isFalse);
      expect(rejects(503, 'SERVICE_UNAVAILABLE'), isFalse);
    });
  });

  test('repository maps failures to AppException', () async {
    final api = FakeApi()
      ..reply('POST', '/auth/otp/verify', 400, apiError('INVALID_OTP', 'The code is incorrect.'))
      ..reply('POST', '/auth/otp/send', 200, {'success': true, 'data': 'unexpected'});
    final (c, _) = await setUpContainer(api);
    final repo = c.read(authRepositoryProvider);
    await expectLater(
      repo.verifyOtp(phone: '+919876543210', purpose: OtpPurpose.login, code: '000000'),
      throwsA(isA<ApiException>().having((e) => e.code, 'code', 'INVALID_OTP')),
    );
    expect(api.sent('/auth/otp/verify').single.body, {
      'phone': '+919876543210',
      'purpose': 'LOGIN',
      'code': '000000',
    });
    // sendOtp ignores the body; a malformed verification response is unexpected.
    api.reply('POST', '/auth/otp/verify', 200, ok({'nope': true}));
    await expectLater(
      repo.verifyOtp(phone: '+919876543210', purpose: OtpPurpose.login, code: '123456'),
      throwsA(isA<UnexpectedException>()),
    );
  });
}

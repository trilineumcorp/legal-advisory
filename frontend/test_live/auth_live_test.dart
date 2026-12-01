// Live smoke test of the app's auth layer against a running backend.
//
// Not part of `flutter test`: it needs the API on localhost:8080 in
// development mode (OTP codes are read from the API's log).
//
//   LA_API_LOG=/path/to/api.log flutter test test_live/auth_live_test.dart
@Tags(['live'])
library;

import 'dart:io';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legal_advisory/core/auth/auth_state.dart';
import 'package:legal_advisory/core/auth/user_role.dart';
import 'package:legal_advisory/core/config/app_config.dart';
import 'package:legal_advisory/core/errors/app_exception.dart';
import 'package:legal_advisory/core/errors/error_messages.dart';
import 'package:legal_advisory/core/storage/token_storage.dart';
import 'package:legal_advisory/features/auth/application/auth_controller.dart';
import 'package:legal_advisory/features/auth/application/auth_flow.dart';
import 'package:legal_advisory/features/auth/application/token_refresher.dart';
import 'package:legal_advisory/features/auth/data/auth_models.dart';
import 'package:legal_advisory/features/auth/data/auth_repository.dart';

final _log = Platform.environment['LA_API_LOG'];
final _rand = Random();

String _phone() => '+9197${List.generate(8, (_) => _rand.nextInt(10)).join()}';

/// Waits for the API to log the code sent to [phone] for [purpose].
Future<String> _codeFor(String phone, String purpose) async {
  // The API masks numbers in logs: +91******1571.
  final masked = RegExp(
    'phone=${RegExp.escape(phone.substring(0, 3))}\\*+${phone.substring(phone.length - 4)} ',
  );
  for (var i = 0; i < 50; i++) {
    final lines = File(_log!).readAsLinesSync().reversed;
    for (final line in lines) {
      if (line.contains('dev_otp_code=') &&
          line.contains('purpose=$purpose') &&
          masked.hasMatch(line)) {
        return RegExp(r'dev_otp_code=(\d{6})').firstMatch(line)!.group(1)!;
      }
    }
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
  throw StateError('no $purpose code logged for $phone');
}

void main() {
  final skip = _log == null ? 'set LA_API_LOG to the API log file' : null;
  late ProviderContainer c;
  late InMemoryTokenStorage tokens;

  setUp(() {
    tokens = InMemoryTokenStorage();
    c = ProviderContainer(
      overrides: [
        appConfigProvider.overrideWithValue(
          AppConfig.validated(
            environment: AppEnvironment.development,
            apiBaseUrl: 'http://localhost:8080',
          ),
        ),
        tokenStorageProvider.overrideWithValue(tokens),
      ],
    );
  });
  tearDown(() => c.dispose());

  AuthController auth() => c.read(authControllerProvider.notifier);
  AuthFlowController flow() => c.read(authFlowProvider.notifier);

  test(
    'client: register, refresh, sign out, password sign-in, OTP sign-in, reset',
    () async {
      final phone = _phone();
      const password = 'Quiet harbour lantern 42';

      // Register with a verified phone number.
      await flow().start(purpose: OtpPurpose.register, phone: phone);
      // A second code within 30 s is refused with a wait time.
      try {
        await flow().resend();
        fail('resend inside the cooldown should be refused');
      } on AppException catch (e) {
        expect((e as ApiException).status, 429);
        expect(describeError(e).message, contains('Try again in'));
      }
      final verification = await flow().verify(await _codeFor(phone, 'REGISTER'));
      expect(verification.purpose, OtpPurpose.register);
      await auth().register(
        type: AccountType.client,
        verificationToken: flow().token!,
        details: const RegistrationDetails(
          fullName: 'Live Test Client',
          password: password,
          termsVersion: '2026-10',
        ),
      );
      var state = c.read(authControllerProvider) as AuthAuthenticated;
      expect(state.user.roles, [UserRole.client]);
      expect(state.user.phone, phone);
      final firstRefresh = await tokens.readRefreshToken();

      // GET /me through the authenticated client.
      await auth().refreshUser();
      expect(c.read(authControllerProvider), isA<AuthAuthenticated>());

      // Refresh rotates the refresh token.
      expect(await c.read(sessionRefresherProvider).refresh(), isNotNull);
      expect(await tokens.readRefreshToken(), isNot(firstRefresh));

      // Sign out ends the server session: the stored token no longer refreshes.
      final beforeLogout = await tokens.readRefreshToken();
      await auth().signOut();
      expect(await tokens.readRefreshToken(), isNull);
      await expectLater(
        c.read(authRepositoryProvider).refresh(refreshToken: beforeLogout!, deviceId: 'x'),
        throwsA(isA<ApiException>().having((e) => e.status, 'status', 401)),
      );

      // Wrong and right passwords.
      await expectLater(
        auth().signInWithPassword(identifier: phone, password: 'wrong password!'),
        throwsA(isA<ApiException>().having((e) => e.code, 'code', 'INVALID_CREDENTIALS')),
      );
      await auth().signInWithPassword(identifier: phone, password: password);
      expect(c.read(authControllerProvider), isA<AuthAuthenticated>());
      final passwordSession = await tokens.readRefreshToken();

      // OTP sign-in (after the per-number cooldown).
      await Future<void>.delayed(const Duration(seconds: 31));
      await flow().start(purpose: OtpPurpose.login, phone: phone);
      await flow().verify(await _codeFor(phone, 'LOGIN'));
      await auth().signInWithOtp(flow().token!);
      flow().clear();
      expect(c.read(authControllerProvider), isA<AuthAuthenticated>());

      // Password reset signs out every session.
      await Future<void>.delayed(const Duration(seconds: 31));
      await flow().start(purpose: OtpPurpose.passwordReset, phone: phone);
      await flow().verify(await _codeFor(phone, 'PASSWORD_RESET'));
      await c
          .read(authRepositoryProvider)
          .resetPassword(verificationToken: flow().token!, newPassword: 'Another calm meadow 77');
      await expectLater(
        c.read(authRepositoryProvider).refresh(refreshToken: passwordSession!, deviceId: 'x'),
        throwsA(isA<ApiException>()),
      );
      // The current session is gone too.
      expect(await c.read(sessionRefresherProvider).refresh(), isNull);
      await auth().signInWithPassword(identifier: phone, password: 'Another calm meadow 77');
      state = c.read(authControllerProvider) as AuthAuthenticated;
      expect(state.user.fullName, 'Live Test Client');
    },
    skip: skip,
    timeout: const Timeout(Duration(minutes: 3)),
  );

  test('lawyer: registration returns the lawyer profile summary', () async {
    final phone = _phone();
    await flow().start(purpose: OtpPurpose.register, phone: phone, accountType: AccountType.lawyer);
    await flow().verify(await _codeFor(phone, 'REGISTER'));
    await auth().register(
      type: AccountType.lawyer,
      verificationToken: flow().token!,
      details: RegistrationDetails(
        fullName: 'Live Test Lawyer',
        email: 'live-${phone.substring(4)}@example.com',
        password: 'Granite river compass 19',
        termsVersion: '2026-10',
      ),
    );
    final user = (c.read(authControllerProvider) as AuthAuthenticated).user;
    expect(user.experience, AppExperience.lawyer);
    expect(user.lawyer?.verificationStatus, 'DRAFT');

    // Restore at launch with only the refresh token, like a cold start.
    final stored = await tokens.readRefreshToken();
    tokens.accessToken = null;
    final fresh = ProviderContainer(
      overrides: [
        appConfigProvider.overrideWithValue(c.read(appConfigProvider)),
        tokenStorageProvider.overrideWithValue(InMemoryTokenStorage(refreshToken: stored)),
      ],
    );
    addTearDown(fresh.dispose);
    await fresh.read(authControllerProvider.notifier).restoreSession();
    final restored = fresh.read(authControllerProvider) as AuthAuthenticated;
    expect(restored.user.id, user.id);
    expect(restored.user.lawyer?.profileId, isNotNull);
  }, skip: skip);
}

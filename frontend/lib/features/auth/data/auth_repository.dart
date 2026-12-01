import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:json_annotation/json_annotation.dart';

import '../../../core/auth/auth_state.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/auth_interceptor.dart';
import '../../../core/network/envelope.dart';
import 'auth_models.dart';

/// Calls the backend auth API (`/api/v1/auth/*` and `GET /api/v1/me`).
///
/// Public endpoints are sent without a bearer token. Every failure surfaces
/// as an [AppException]. Nothing here logs request or response bodies:
/// they carry passwords, codes and tokens.
class AuthRepository {
  const AuthRepository(this._dio);

  final Dio _dio;

  static final _public = Options(extra: {AuthInterceptor.skipAuthKey: true});

  /// Sends an SMS code. The response is the same whether or not an account
  /// exists, so it never reveals who is registered.
  Future<void> sendOtp({required String phone, required OtpPurpose purpose}) => _guard(() async {
    await _dio.post<Object?>(
      '/auth/otp/send',
      data: {'phone': phone, 'purpose': purpose.wire},
      options: _public,
    );
  });

  /// Requests a password reset code (`PASSWORD_RESET`).
  Future<void> forgotPassword({required String phone}) => _guard(() async {
    await _dio.post<Object?>('/auth/password/forgot', data: {'phone': phone}, options: _public);
  });

  /// Exchanges a code for a single-use verification token.
  Future<PhoneVerification> verifyOtp({
    required String phone,
    required OtpPurpose purpose,
    required String code,
  }) => _guard(() async {
    final res = await _dio.post<Object?>(
      '/auth/otp/verify',
      data: {'phone': phone, 'purpose': purpose.wire, 'code': code},
      options: _public,
    );
    return PhoneVerification.fromJson(unwrapObject(res.data));
  });

  /// Creates an account. The account type is chosen by the endpoint; the
  /// app never sends a role.
  Future<AuthResult> register({
    required AccountType type,
    required String verificationToken,
    required RegistrationDetails details,
    required String deviceId,
  }) => _guard(() async {
    final path = type == AccountType.lawyer ? '/auth/register/lawyer' : '/auth/register/client';
    final res = await _dio.post<Object?>(
      path,
      data: {
        'verification_token': verificationToken,
        'full_name': details.fullName,
        'email': ?details.email,
        'password': details.password,
        'terms_version': details.termsVersion,
        'device_id': deviceId,
      },
      options: _public,
    );
    return AuthResult.fromJson(unwrapObject(res.data));
  });

  /// Signs in with a phone number or email and a password.
  Future<AuthResult> loginWithPassword({
    required String identifier,
    required String password,
    required String deviceId,
  }) => _guard(() async {
    final res = await _dio.post<Object?>(
      '/auth/login',
      data: {'identifier': identifier, 'password': password, 'device_id': deviceId},
      options: _public,
    );
    return AuthResult.fromJson(unwrapObject(res.data));
  });

  /// Signs in with a `LOGIN` verification token.
  Future<AuthResult> loginWithOtp({required String verificationToken, required String deviceId}) =>
      _guard(() async {
        final res = await _dio.post<Object?>(
          '/auth/login/otp',
          data: {'verification_token': verificationToken, 'device_id': deviceId},
          options: _public,
        );
        return AuthResult.fromJson(unwrapObject(res.data));
      });

  /// Sets a new password with a `PASSWORD_RESET` verification token. The
  /// server signs out every session of the account.
  Future<void> resetPassword({required String verificationToken, required String newPassword}) =>
      _guard(() async {
        await _dio.post<Object?>(
          '/auth/password/reset',
          data: {'verification_token': verificationToken, 'new_password': newPassword},
          options: _public,
        );
      });

  /// Rotates the refresh token. The old one stops working immediately.
  Future<TokenPair> refresh({required String refreshToken, required String deviceId}) =>
      _guard(() async {
        final res = await _dio.post<Object?>(
          '/auth/refresh',
          data: {'refresh_token': refreshToken, 'device_id': deviceId},
          options: _public,
        );
        return TokenPair.fromJson(unwrapObject(res.data));
      });

  /// The signed-in user, with roles as the server sees them.
  Future<SessionUser> me() => _guard(() async {
    final res = await _dio.get<Object?>('/me');
    return SessionUser.fromJson(unwrapObject(res.data));
  });

  /// Ends the current session on the server.
  Future<void> logout() => _guard(() async {
    await _dio.post<Object?>('/auth/logout');
  });

  static Future<T> _guard<T>(Future<T> Function() fn) async {
    try {
      return await fn();
    } on FormatException {
      throw const UnexpectedException();
    } on TypeError {
      throw const UnexpectedException();
    } on CheckedFromJsonException {
      throw const UnexpectedException();
    } catch (e) {
      throw AppException.from(e);
    }
  }
}

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(ref.watch(apiClientProvider)),
);

/// Repository on the client without the auth interceptor, used only to
/// refresh tokens (the interceptor itself depends on the refresher).
final publicAuthRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(ref.watch(publicApiClientProvider)),
);

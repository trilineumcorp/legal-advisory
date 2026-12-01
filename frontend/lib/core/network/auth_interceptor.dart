import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../auth/auth_state.dart';
import '../errors/api_error.dart';
import '../storage/token_storage.dart';

/// Obtains a new access token using the stored refresh token.
///
/// Contract:
/// * returns the new access token on success;
/// * returns null when the session is definitively over (the refresh token
///   was rejected); the user must sign in again;
/// * throws on transient failures (no network, server error), which must
///   not end the session.
abstract interface class SessionRefresher {
  Future<String?> refresh();
}

/// Used when no refresher is configured.
class NoSessionRefresher implements SessionRefresher {
  const NoSessionRefresher();

  @override
  Future<String?> refresh() async => null;
}

/// Attaches the bearer token, transparently refreshes it once when the API
/// reports `TOKEN_EXPIRED`, and reports sessions the server has ended.
///
/// Concurrent 401s share a single refresh call (single flight), so rotating
/// refresh tokens are never presented twice — a reused refresh token would
/// revoke the whole session on the server.
class AuthInterceptor extends Interceptor {
  AuthInterceptor({
    required TokenStorage tokens,
    required SessionRefresher refresher,
    required Dio retryClient,
    this.onSessionEnded,
  }) : _tokens = tokens,
       _refresher = refresher,
       _retryClient = retryClient;

  /// Set on requests that must not carry a token (login, OTP, refresh).
  static const skipAuthKey = 'skipAuth';
  static const _retriedKey = 'authRetried';
  static const _sentTokenKey = 'authSentToken';

  final TokenStorage _tokens;
  final SessionRefresher _refresher;
  final Dio _retryClient;

  /// Called when the server has ended the session; the app signs out.
  final void Function(SessionEndReason reason)? onSessionEnded;

  Future<String?>? _inFlightRefresh;

  /// Exposes the retry client so tests can install a fake transport.
  @visibleForTesting
  Dio get retryClientForTesting => _retryClient;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final token = _tokens.accessToken;
    if (options.extra[skipAuthKey] != true && token != null) {
      options.headers['Authorization'] = 'Bearer $token';
      options.extra[_sentTokenKey] = true;
    }
    handler.next(options);
  }

  @override
  Future<void> onError(DioException err, ErrorInterceptorHandler handler) async {
    final options = err.requestOptions;
    if (options.extra[skipAuthKey] == true || options.extra[_sentTokenKey] != true) {
      handler.next(err);
      return;
    }
    final status = err.response?.statusCode;
    final code = parseErrorEnvelope(err.response?.data)?.code;

    if (status == 401 && code == ApiErrorCodes.tokenExpired && options.extra[_retriedKey] != true) {
      await _refreshAndRetry(err, handler);
      return;
    }
    final ended = switch ((status, code)) {
      (401, ApiErrorCodes.sessionRevoked) => SessionEndReason.revoked,
      (403, ApiErrorCodes.accountSuspended) => SessionEndReason.suspended,
      // A token the server no longer accepts at all (e.g. signing keys rotated).
      (401, ApiErrorCodes.unauthenticated) => SessionEndReason.expired,
      // Still expired straight after a successful refresh: give up.
      (401, ApiErrorCodes.tokenExpired) => SessionEndReason.expired,
      _ => null,
    };
    if (ended != null) onSessionEnded?.call(ended);
    handler.next(err);
  }

  Future<void> _refreshAndRetry(DioException err, ErrorInterceptorHandler handler) async {
    final String? newToken;
    try {
      newToken = await _refreshOnce();
    } on Object {
      // Offline or server trouble: keep the session and surface the error;
      // the next request tries again.
      handler.next(err);
      return;
    }
    if (newToken == null) {
      onSessionEnded?.call(SessionEndReason.expired);
      handler.next(err);
      return;
    }
    final options = err.requestOptions;
    try {
      options.extra[_retriedKey] = true;
      options.headers['Authorization'] = 'Bearer $newToken';
      handler.resolve(await _retryClient.fetch<dynamic>(options));
    } on DioException catch (retryError) {
      handler.next(retryError);
    }
  }

  Future<String?> _refreshOnce() {
    final pending = _inFlightRefresh;
    if (pending != null) return pending;
    final future = _refresher.refresh().whenComplete(() => _inFlightRefresh = null);
    return _inFlightRefresh = future;
  }
}

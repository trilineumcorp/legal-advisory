import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/api_error.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/network/auth_interceptor.dart';
import '../../../core/storage/token_storage.dart';
import '../data/auth_repository.dart';

/// Rotates the refresh token (`POST /auth/refresh`).
///
/// Single flight: concurrent callers (the interceptor, session restore) share
/// one request. Refresh tokens rotate, and presenting a rotated token again
/// makes the server revoke the whole session.
class TokenRefresher implements SessionRefresher {
  TokenRefresher(this._repository, this._tokens);

  final AuthRepository _repository;
  final TokenStorage _tokens;
  Future<String?>? _inFlight;

  @override
  Future<String?> refresh() {
    final pending = _inFlight;
    if (pending != null) return pending;
    final future = _refresh().whenComplete(() => _inFlight = null);
    return _inFlight = future;
  }

  Future<String?> _refresh() async {
    final refreshToken = await _tokens.readRefreshToken();
    if (refreshToken == null || refreshToken.isEmpty) {
      _tokens.accessToken = null;
      return null;
    }
    try {
      final pair = await _repository.refresh(
        refreshToken: refreshToken,
        deviceId: await _tokens.deviceId(),
      );
      // Persist the new refresh token before using the access token: the old
      // refresh token is already unusable on the server.
      await _tokens.writeRefreshToken(pair.refreshToken);
      _tokens.accessToken = pair.accessToken;
      return pair.accessToken;
    } on ApiException catch (e) {
      if (isSessionRejection(e)) {
        await _tokens.clear();
        return null;
      }
      rethrow; // rate limited or server trouble: transient
    }
  }

  /// Whether the server refused the refresh token itself (sign in again),
  /// as opposed to a transient failure.
  static bool isSessionRejection(ApiException e) =>
      e.status == 401 ||
      e.code == ApiErrorCodes.invalidRefreshToken ||
      e.code == ApiErrorCodes.sessionRevoked ||
      e.code == ApiErrorCodes.accountSuspended ||
      // A malformed or oversized stored token fails validation.
      e.code == ApiErrorCodes.validationFailed;
}

final sessionRefresherProvider = Provider<SessionRefresher>(
  (ref) => TokenRefresher(ref.watch(publicAuthRepositoryProvider), ref.watch(tokenStorageProvider)),
);

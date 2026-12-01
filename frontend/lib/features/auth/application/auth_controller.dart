import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/auth_state.dart';
import '../../../core/auth/user_role.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/storage/token_storage.dart';
import '../data/auth_models.dart';
import '../data/auth_repository.dart';
import 'token_refresher.dart';

/// Owns the app-wide [AuthState]: restoring the session at launch, signing
/// in, registering, signing out and reacting when the server ends a session.
///
/// The backend decides who the user is and what they may do. Roles come
/// from the sign-in response or `GET /me`, never from local input.
class AuthController extends Notifier<AuthState> {
  /// How long sign-out waits for the server before clearing local tokens.
  static const logoutTimeout = Duration(seconds: 5);

  @override
  AuthState build() => const AuthState.unknown();

  AuthRepository get _repository => ref.read(authRepositoryProvider);
  TokenStorage get _tokens => ref.read(tokenStorageProvider);

  /// Restores a stored session at launch: rotates the refresh token, then
  /// loads the user.
  ///
  /// Throws an [AppException] when the server cannot be reached; the state
  /// stays [AuthUnknown] and the tokens are kept, so the splash screen can
  /// offer a retry without signing the user out.
  Future<void> restoreSession() async {
    final stored = await _tokens.readRefreshToken();
    if (stored == null || stored.isEmpty) {
      state = const AuthState.unauthenticated();
      return;
    }
    final accessToken = await ref.read(sessionRefresherProvider).refresh();
    if (accessToken == null) {
      state = const AuthState.unauthenticated(reason: SessionEndReason.expired);
      return;
    }
    final user = await _repository.me();
    await _enter(user);
  }

  /// Signs in with a phone number or email and a password.
  Future<void> signInWithPassword({required String identifier, required String password}) async {
    final result = await _repository.loginWithPassword(
      identifier: identifier,
      password: password,
      deviceId: await _tokens.deviceId(),
    );
    await _establish(result);
  }

  /// Signs in with a `LOGIN` verification token from the OTP screen.
  Future<void> signInWithOtp(String verificationToken) async {
    final result = await _repository.loginWithOtp(
      verificationToken: verificationToken,
      deviceId: await _tokens.deviceId(),
    );
    await _establish(result);
  }

  /// Registers a client or lawyer account and signs it in.
  Future<void> register({
    required AccountType type,
    required String verificationToken,
    required RegistrationDetails details,
  }) async {
    final result = await _repository.register(
      type: type,
      verificationToken: verificationToken,
      details: details,
      deviceId: await _tokens.deviceId(),
    );
    await _establish(result);
  }

  /// Reloads the user from the server, for example when the app returns to
  /// the foreground. A session the server has ended signs the user out
  /// (through the API client); transient failures are ignored.
  Future<void> refreshUser() async {
    if (state is! AuthAuthenticated) return;
    try {
      final user = await _repository.me();
      if (state is AuthAuthenticated) await _enter(user);
    } on AppException {
      // Offline or server trouble: keep the session.
    }
  }

  /// Signs out: ends the session on the server (best effort) and always
  /// removes the local tokens.
  Future<void> signOut() async {
    try {
      await _repository.logout().timeout(logoutTimeout);
    } on Object {
      // The refresh token is deleted below either way; the server session
      // expires on its own.
    }
    await _tokens.clear();
    state = const AuthState.unauthenticated(reason: SessionEndReason.signedOut);
  }

  /// Called by the API client when the server ends the session (expired,
  /// revoked, account suspended).
  void sessionEnded(SessionEndReason reason) {
    if (state is AuthUnauthenticated) return;
    unawaited(_tokens.clear());
    state = AuthState.unauthenticated(reason: reason);
  }

  /// A staff account tried to sign in (the server answered `MFA_REQUIRED`).
  void staffSignInRefused() {
    state = const AuthState.unauthenticated(reason: SessionEndReason.staffAccount);
  }

  /// After a password reset the server has signed out every session.
  void passwordResetCompleted() {
    state = const AuthState.unauthenticated(reason: SessionEndReason.passwordReset);
  }

  /// Dismisses the sign-out reason (banner or access-restricted screen).
  void clearReason() {
    if (state case AuthUnauthenticated(reason: != null)) {
      state = const AuthState.unauthenticated();
    }
  }

  Future<void> _establish(AuthResult result) async {
    // Store the refresh token first: if the app is killed now, the session
    // can still be restored.
    await _tokens.writeRefreshToken(result.tokens.refreshToken);
    _tokens.accessToken = result.tokens.accessToken;
    await _enter(result.user);
  }

  Future<void> _enter(SessionUser user) async {
    switch (user.experience) {
      case AppExperience.client:
      case AppExperience.lawyer:
        state = AuthState.authenticated(user);
      case AppExperience.staffUnsupported:
        await _refuse(SessionEndReason.staffAccount);
      case AppExperience.unsupported:
        await _refuse(SessionEndReason.unsupportedAccount);
    }
  }

  /// Ends a session the mobile app must not keep (staff or unknown roles).
  Future<void> _refuse(SessionEndReason reason) async {
    try {
      await _repository.logout().timeout(logoutTimeout);
    } on Object {
      // Local tokens are removed regardless.
    }
    await _tokens.clear();
    state = AuthState.unauthenticated(reason: reason);
  }
}

final authControllerProvider = NotifierProvider<AuthController, AuthState>(AuthController.new);

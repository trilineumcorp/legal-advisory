/// App-wide constants that are not environment specific.
abstract final class AppConstants {
  static const appName = 'Legal Advisory';
  static const tagline = 'Verified lawyers, whenever you need them';

  /// Header carrying the app version so the API can require updates.
  static const appVersionHeader = 'X-App-Version';

  /// Header used to make retried writes safe (bookings, payments, messages).
  static const idempotencyKeyHeader = 'Idempotency-Key';

  /// Version of the Terms of Service and Privacy Policy the registration
  /// screen presents. Recorded with the account as consent; bump it when the
  /// published documents change.
  static const termsVersion = '2026-10';

  /// Length of the SMS verification code.
  static const otpLength = 6;

  /// Minimum wait between code requests for one number (server: 30 s).
  static const otpResendCooldown = Duration(seconds: 30);

  /// Password length limits enforced by the API.
  static const passwordMinLength = 10;
  static const passwordMaxLength = 128;

  /// Country code assumed for 10-digit numbers.
  static const defaultCountryCode = '+91';
}

/// Keys used in secure storage.
abstract final class StorageKeys {
  static const refreshToken = 'auth.refresh_token';
  static const deviceId = 'auth.device_id';
}

/// Keys used in shared preferences (non-sensitive values only).
abstract final class PreferenceKeys {
  static const onboardingSeen = 'onboarding.seen.v1';
}

/// Route paths. Kept in one place so redirects and links stay consistent.
abstract final class AppRoutes {
  static const splash = '/splash';
  static const onboarding = '/welcome';

  static const auth = '/auth';
  static const login = '/auth/login';
  static const register = '/auth/register';
  static const registerDetails = '/auth/register/details';
  static const otp = '/auth/otp';
  static const forgotPassword = '/auth/forgot-password';
  static const resetPassword = '/auth/reset-password';

  /// Staff and unsupported accounts (signed out, with an explanation).
  static const accessRestricted = '/auth/restricted';

  static const clientHome = '/client';
  static const lawyerHome = '/lawyer';
}

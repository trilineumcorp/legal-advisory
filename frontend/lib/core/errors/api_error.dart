import 'package:freezed_annotation/freezed_annotation.dart';

part 'api_error.freezed.dart';
part 'api_error.g.dart';

/// The `error` object of the API's error envelope:
///
/// ```json
/// {"success": false, "error": {"code": "...", "message": "...", "details": {}}}
/// ```
///
/// See backend/api/openapi.yaml (`ErrorEnvelope`).
@freezed
abstract class ApiError with _$ApiError {
  const factory ApiError({
    required String code,
    required String message,
    @Default(<String, dynamic>{}) Map<String, dynamic> details,
  }) = _ApiError;

  const ApiError._();

  factory ApiError.fromJson(Map<String, dynamic> json) => _$ApiErrorFromJson(json);

  /// Invalid fields for `VALIDATION_FAILED` (from `details.fields`).
  List<FieldError> get fieldErrors {
    final raw = details['fields'];
    if (raw is! List) return const [];
    return [
      for (final f in raw)
        if (f is Map<String, dynamic>) FieldError.fromJson(f),
    ];
  }
}

/// One invalid input field inside `details.fields`.
@freezed
abstract class FieldError with _$FieldError {
  const factory FieldError({required String field, required String code, String? message}) =
      _FieldError;

  factory FieldError.fromJson(Map<String, dynamic> json) => _$FieldErrorFromJson(json);
}

/// Machine-readable error codes the app reacts to.
abstract final class ApiErrorCodes {
  static const unauthenticated = 'UNAUTHENTICATED';
  static const tokenExpired = 'TOKEN_EXPIRED';
  static const forbidden = 'FORBIDDEN';
  static const notFound = 'NOT_FOUND';
  static const validationFailed = 'VALIDATION_FAILED';
  static const rateLimited = 'RATE_LIMITED';
  static const serviceUnavailable = 'SERVICE_UNAVAILABLE';
  static const internal = 'INTERNAL_ERROR';
  static const appUpdateRequired = 'APP_UPDATE_REQUIRED';

  // Auth module (backend/internal/auth/errors.go).
  static const invalidCredentials = 'INVALID_CREDENTIALS';
  static const sessionRevoked = 'SESSION_REVOKED';
  static const invalidRefreshToken = 'INVALID_REFRESH_TOKEN';
  static const accountSuspended = 'ACCOUNT_SUSPENDED';
  static const mfaRequired = 'MFA_REQUIRED';
  static const tooManyAttempts = 'TOO_MANY_ATTEMPTS';
  static const accountExists = 'ACCOUNT_EXISTS';
  static const emailAlreadyRegistered = 'EMAIL_ALREADY_REGISTERED';
  static const accountNotFound = 'ACCOUNT_NOT_FOUND';
  static const invalidOtp = 'INVALID_OTP';
  static const invalidVerificationToken = 'INVALID_VERIFICATION_TOKEN';
  static const weakPassword = 'WEAK_PASSWORD';
}

/// Extracts the `error` object from an API error envelope, or null when the
/// body is not one (e.g. an HTML page from a proxy).
ApiError? parseErrorEnvelope(Object? body) {
  if (body is! Map<String, dynamic> || body['success'] != false) return null;
  final error = body['error'];
  if (error is! Map<String, dynamic> || error['code'] is! String) return null;
  try {
    return ApiError.fromJson(error);
  } on Object {
    return null;
  }
}

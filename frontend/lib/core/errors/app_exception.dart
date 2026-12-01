import 'package:dio/dio.dart';

import 'api_error.dart';

/// Every failure surfaced to features is an [AppException].
sealed class AppException implements Exception {
  const AppException(this.message);

  /// Safe, user-presentable message. Never contains server internals.
  final String message;

  /// Maps any error from the network layer into an [AppException].
  static AppException from(Object error) {
    if (error is AppException) return error;
    if (error is DioException) return _fromDio(error);
    return const UnexpectedException();
  }

  static AppException _fromDio(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
      case DioExceptionType.connectionError:
        return const NetworkException();
      case DioExceptionType.cancel:
        return const CancelledException();
      case DioExceptionType.badResponse:
        final response = e.response;
        final status = response?.statusCode ?? 0;
        final requestId = response?.headers.value('x-request-id');
        final retryAfter = _retryAfter(response?.headers.value('retry-after'));
        final error = parseErrorEnvelope(response?.data);
        if (error != null) {
          return ApiException(status, error, requestId: requestId, retryAfter: retryAfter);
        }
        // Not an API envelope (e.g. a proxy error page): never show its content.
        return ApiException(
          status,
          const ApiError(code: 'HTTP_ERROR', message: 'Something went wrong. Please try again.'),
          requestId: requestId,
          retryAfter: retryAfter,
        );
      case DioExceptionType.badCertificate:
      case DioExceptionType.unknown:
        return const UnexpectedException();
    }
  }

  /// Parses a Retry-After header given in seconds (the API's format).
  static Duration? _retryAfter(String? value) {
    final seconds = int.tryParse(value?.trim() ?? '');
    return seconds == null || seconds < 0 ? null : Duration(seconds: seconds);
  }

  @override
  String toString() => '$runtimeType: $message';
}

/// The API returned an error response.
final class ApiException extends AppException {
  ApiException(this.status, this.error, {this.requestId, this.retryAfter}) : super(error.message);

  /// HTTP status code.
  final int status;
  final ApiError error;

  /// Value of the X-Request-Id response header, for support requests.
  final String? requestId;

  /// How long to wait before retrying (from Retry-After on 429 and 503).
  final Duration? retryAfter;

  String get code => error.code;

  /// The server failed (5xx); the request itself may have been fine.
  bool get isServerError => status >= 500;
}

/// No connectivity, DNS failure or timeout.
final class NetworkException extends AppException {
  const NetworkException() : super('Check your internet connection and try again.');
}

/// The request was cancelled by the app.
final class CancelledException extends AppException {
  const CancelledException() : super('The request was cancelled.');
}

/// Anything not otherwise classified.
final class UnexpectedException extends AppException {
  const UnexpectedException() : super('Something went wrong. Please try again.');
}

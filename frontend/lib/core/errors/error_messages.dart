import 'api_error.dart';
import 'app_exception.dart';

/// What a screen shows for a failure.
class ErrorDisplay {
  const ErrorDisplay({
    required this.title,
    required this.message,
    this.fieldErrors = const {},
    this.retryable = false,
  });

  final String title;
  final String message;

  /// Messages for individual form fields, keyed by the API field name
  /// (e.g. `password`, `email`).
  final Map<String, String> fieldErrors;

  /// Whether trying again unchanged may succeed (network or server trouble).
  final bool retryable;
}

/// Turns any failure into safe, user-facing text.
///
/// API messages for client errors (4xx) are written for end users by the
/// backend and are shown as they are. Server errors (5xx) and anything that
/// is not an API error get generic text, so internals never reach the UI.
ErrorDisplay describeError(Object error) {
  final e = AppException.from(error);
  return switch (e) {
    NetworkException() => const ErrorDisplay(
      title: 'You appear to be offline',
      message: 'Check your internet connection and try again.',
      retryable: true,
    ),
    CancelledException() => const ErrorDisplay(
      title: 'Cancelled',
      message: 'The request was cancelled.',
      retryable: true,
    ),
    UnexpectedException() => const ErrorDisplay(
      title: 'Something went wrong',
      message: 'Please try again.',
      retryable: true,
    ),
    ApiException() => _describeApi(e),
  };
}

ErrorDisplay _describeApi(ApiException e) {
  if (e.isServerError) {
    return ErrorDisplay(
      title: 'Service unavailable',
      message: e.status == 503 && e.code == ApiErrorCodes.serviceUnavailable
          ? _withWait(e.message, e.retryAfter)
          : 'Our servers are having trouble. Please try again in a moment.',
      retryable: true,
    );
  }
  if (e.status == 429) {
    return ErrorDisplay(
      title: 'Please wait',
      message: _withWait(e.message, e.retryAfter),
      retryable: true,
    );
  }
  final fields = <String, String>{for (final f in e.error.fieldErrors) f.field: _fieldMessage(f)};
  return ErrorDisplay(
    title: switch (e.code) {
      ApiErrorCodes.validationFailed || ApiErrorCodes.weakPassword => 'Check your details',
      ApiErrorCodes.accountSuspended => 'Account suspended',
      ApiErrorCodes.mfaRequired => 'Staff account',
      _ => 'Could not continue',
    },
    message: e.code == 'HTTP_ERROR' ? 'Something went wrong. Please try again.' : e.message,
    fieldErrors: fields,
  );
}

String _fieldMessage(FieldError f) {
  final m = f.message?.trim();
  if (m == null || m.isEmpty) return 'Check this field.';
  // The API phrases field messages as a predicate ("must be ..."); make it a sentence.
  final sentence = m[0].toUpperCase() + m.substring(1);
  return sentence.endsWith('.') ? sentence : '$sentence.';
}

String _withWait(String message, Duration? retryAfter) {
  if (retryAfter == null || retryAfter <= Duration.zero) return message;
  return '$message Try again in ${formatWait(retryAfter)}.';
}

/// Human wait time: "45 seconds", "3 minutes", "2 hours".
String formatWait(Duration d) {
  if (d.inSeconds < 60) {
    final s = d.inSeconds < 1 ? 1 : d.inSeconds;
    return '$s second${s == 1 ? '' : 's'}';
  }
  if (d.inMinutes < 60) {
    final m = (d.inSeconds / 60).ceil();
    return '$m minute${m == 1 ? '' : 's'}';
  }
  final h = (d.inMinutes / 60).ceil();
  return '$h hour${h == 1 ? '' : 's'}';
}

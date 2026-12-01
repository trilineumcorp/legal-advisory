import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legal_advisory/core/errors/api_error.dart';
import 'package:legal_advisory/core/errors/app_exception.dart';
import 'package:legal_advisory/core/errors/error_messages.dart';

ApiException api(int status, String code, String message, {Duration? retryAfter}) => ApiException(
  status,
  ApiError(code: code, message: message),
  retryAfter: retryAfter,
);

void main() {
  test('network failures ask the user to check the connection', () {
    final d = describeError(
      DioException.connectionError(requestOptions: RequestOptions(), reason: 'x'),
    );
    expect(d.title, 'You appear to be offline');
    expect(d.retryable, isTrue);
  });

  test('server errors never show server text', () {
    final d = describeError(api(500, 'INTERNAL_ERROR', 'pq: relation "users" does not exist'));
    expect(d.message, isNot(contains('relation')));
    expect(d.retryable, isTrue);
  });

  test('client errors show the API message written for users', () {
    final d = describeError(
      api(401, 'INVALID_CREDENTIALS', 'The phone number, email or password is incorrect.'),
    );
    expect(d.message, 'The phone number, email or password is incorrect.');
    expect(d.retryable, isFalse);
  });

  test('rate limits say how long to wait', () {
    final d = describeError(
      api(429, 'TOO_MANY_ATTEMPTS', 'Too many attempts.', retryAfter: const Duration(minutes: 15)),
    );
    expect(d.message, 'Too many attempts. Try again in 15 minutes.');
    expect(formatWait(const Duration(seconds: 1)), '1 second');
    expect(formatWait(const Duration(seconds: 61)), '2 minutes');
    expect(formatWait(const Duration(hours: 24)), '24 hours');
  });

  test('field errors are mapped by field name', () {
    final e = ApiException(
      422,
      const ApiError(
        code: 'WEAK_PASSWORD',
        message: 'The password does not meet the requirements.',
        details: {
          'fields': [
            {'field': 'password', 'code': 'too_common', 'message': 'is too common'},
          ],
        },
      ),
    );
    final d = describeError(e);
    expect(d.title, 'Check your details');
    expect(d.fieldErrors, {'password': 'Is too common.'});
  });

  test('a non-API error body is never shown', () {
    final e = DioException.badResponse(
      statusCode: 404,
      requestOptions: RequestOptions(),
      response: Response(
        requestOptions: RequestOptions(),
        statusCode: 404,
        data: '<html>nginx</html>',
      ),
    );
    expect(describeError(e).message, 'Something went wrong. Please try again.');
  });

  test('Retry-After is read from the response', () {
    final e = DioException.badResponse(
      statusCode: 429,
      requestOptions: RequestOptions(),
      response: Response(
        requestOptions: RequestOptions(),
        statusCode: 429,
        headers: Headers.fromMap({
          'retry-after': ['30'],
        }),
        data: {
          'success': false,
          'error': {'code': 'RATE_LIMITED', 'message': 'Too many requests.'},
        },
      ),
    );
    final ex = AppException.from(e) as ApiException;
    expect(ex.retryAfter, const Duration(seconds: 30));
  });
}

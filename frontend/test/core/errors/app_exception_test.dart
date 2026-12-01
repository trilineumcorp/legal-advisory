import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legal_advisory/core/errors/api_error.dart';
import 'package:legal_advisory/core/errors/app_exception.dart';

DioException badResponse(int status, Object? data, {String? requestId}) {
  final options = RequestOptions(path: '/x');
  return DioException(
    requestOptions: options,
    type: DioExceptionType.badResponse,
    response: Response<dynamic>(
      requestOptions: options,
      statusCode: status,
      data: data,
      headers: Headers.fromMap({
        if (requestId != null) 'x-request-id': [requestId],
      }),
    ),
  );
}

void main() {
  test('parses the error envelope into ApiException', () {
    final e = AppException.from(
      badResponse(422, {
        'success': false,
        'error': {
          'code': 'VALIDATION_FAILED',
          'message': 'One or more fields are invalid.',
          'details': {
            'fields': [
              {'field': 'phone', 'code': 'e164', 'message': 'must be a phone number'},
            ],
          },
        },
      }, requestId: 'req-1'),
    );
    expect(e, isA<ApiException>());
    final api = e as ApiException;
    expect(api.status, 422);
    expect(api.code, ApiErrorCodes.validationFailed);
    expect(api.requestId, 'req-1');
    expect(api.error.fieldErrors.single.field, 'phone');
    expect(api.message, 'One or more fields are invalid.');
  });

  test('details default to an empty map', () {
    final e =
        AppException.from(
              badResponse(404, {
                'success': false,
                'error': {'code': 'NOT_FOUND', 'message': 'Not found.'},
              }),
            )
            as ApiException;
    expect(e.error.details, isEmpty);
    expect(e.error.fieldErrors, isEmpty);
  });

  test('non-envelope error bodies become a generic ApiException', () {
    final e = AppException.from(badResponse(502, '<html>Bad gateway</html>')) as ApiException;
    expect(e.status, 502);
    expect(e.code, 'HTTP_ERROR');
    expect(e.message, isNot(contains('html')));
  });

  test('a success envelope is never mistaken for an error', () {
    expect(parseErrorEnvelope({'success': true, 'data': <String, dynamic>{}}), isNull);
  });

  test('timeouts and connection errors become NetworkException', () {
    for (final type in [
      DioExceptionType.connectionTimeout,
      DioExceptionType.receiveTimeout,
      DioExceptionType.connectionError,
    ]) {
      final e = AppException.from(DioException(requestOptions: RequestOptions(), type: type));
      expect(e, isA<NetworkException>(), reason: type.name);
    }
  });

  test('unknown errors never expose their text', () {
    final e = AppException.from(StateError('internal detail'));
    expect(e, isA<UnexpectedException>());
    expect(e.message, isNot(contains('internal detail')));
  });
}

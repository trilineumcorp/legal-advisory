import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legal_advisory/core/auth/auth_state.dart';
import 'package:legal_advisory/core/network/api_client.dart';
import 'package:legal_advisory/core/network/auth_interceptor.dart';
import 'package:legal_advisory/core/storage/token_storage.dart';

import '../../helpers/fake_api.dart';
import '../../helpers/test_app.dart';

/// Answers 401 TOKEN_EXPIRED to [expiredToken] and 200 to anything else,
/// unless a route is registered.
FakeApi fakeApi(String expiredToken) {
  final api = FakeApi();
  for (final path in ['/a', '/b', '/c', '/me']) {
    api.on(
      'GET',
      path,
      (r) => r.authorization == 'Bearer $expiredToken'
          ? FakeResponse(401, apiError('TOKEN_EXPIRED', 'Your session has expired.'))
          : FakeResponse(200, ok(<String, Object?>{})),
    );
  }
  return api;
}

class FakeRefresher implements SessionRefresher {
  FakeRefresher(this.result, {this.error});

  final String? result;
  final Object? error;
  int calls = 0;

  @override
  Future<String?> refresh() async {
    calls++;
    await Future<void>.delayed(const Duration(milliseconds: 10));
    if (error != null) throw error!;
    return result;
  }
}

Dio clientWith(
  FakeApi api,
  TokenStorage tokens,
  SessionRefresher refresher, {
  void Function(SessionEndReason)? onEnded,
}) => buildApiClient(
  config: testConfig,
  tokens: tokens,
  refresher: refresher,
  onSessionEnded: onEnded,
  adapter: api,
);

void main() {
  test('uses the versioned base URL', () {
    expect(testConfig.apiV1Url, 'http://localhost:8080/api/v1');
  });

  test('attaches the bearer token', () async {
    final api = fakeApi('expired');
    final dio = clientWith(api, InMemoryTokenStorage(accessToken: 'good'), FakeRefresher(null));
    await dio.get<dynamic>('/me');
    expect(api.requests.single.authorization, 'Bearer good');
  });

  test('skipAuth requests carry no token', () async {
    final api = fakeApi('expired')..reply('POST', '/auth/otp/send', 202, ok(<String, Object?>{}));
    final dio = clientWith(api, InMemoryTokenStorage(accessToken: 'good'), FakeRefresher(null));
    await dio.post<dynamic>(
      '/auth/otp/send',
      options: Options(extra: {AuthInterceptor.skipAuthKey: true}),
    );
    expect(api.requests.single.authorization, isNull);
  });

  test('concurrent expired requests share one refresh and are retried', () async {
    final api = fakeApi('expired');
    final tokens = InMemoryTokenStorage(accessToken: 'expired');
    final refresher = FakeRefresher('fresh');
    // The refresher updates the stored token, as TokenRefresher does.
    final dio = clientWith(api, tokens, _Storing(refresher, tokens));

    final responses = await Future.wait([
      dio.get<dynamic>('/a'),
      dio.get<dynamic>('/b'),
      dio.get<dynamic>('/c'),
    ]);

    expect(responses.map((r) => r.statusCode), everyElement(200));
    expect(
      refresher.calls,
      1,
      reason: 'refresh tokens rotate; a second refresh would revoke the session',
    );
    expect(api.requests.where((r) => r.authorization == 'Bearer fresh'), hasLength(3));
  });

  test('a rejected refresh ends the session as expired', () async {
    final api = fakeApi('expired');
    final ended = <SessionEndReason>[];
    final dio = clientWith(
      api,
      InMemoryTokenStorage(accessToken: 'expired'),
      FakeRefresher(null),
      onEnded: ended.add,
    );
    await expectLater(
      dio.get<dynamic>('/me'),
      throwsA(isA<DioException>().having((e) => e.response?.statusCode, 'status', 401)),
    );
    expect(ended, [SessionEndReason.expired]);
  });

  test('a transient refresh failure keeps the session', () async {
    final api = fakeApi('expired');
    final ended = <SessionEndReason>[];
    final dio = clientWith(
      api,
      InMemoryTokenStorage(accessToken: 'expired'),
      FakeRefresher(null, error: Exception('offline')),
      onEnded: ended.add,
    );
    await expectLater(dio.get<dynamic>('/me'), throwsA(isA<DioException>()));
    expect(ended, isEmpty, reason: 'a network blip must not sign the user out');
  });

  test('revoked sessions and suspended accounts end the session', () async {
    final cases = {
      (401, 'SESSION_REVOKED'): SessionEndReason.revoked,
      (403, 'ACCOUNT_SUSPENDED'): SessionEndReason.suspended,
      (401, 'UNAUTHENTICATED'): SessionEndReason.expired,
    };
    for (final MapEntry(key: (status, code), value: reason) in cases.entries) {
      final api = FakeApi()..reply('GET', '/me', status, apiError(code, 'No.'));
      final ended = <SessionEndReason>[];
      final dio = clientWith(
        api,
        InMemoryTokenStorage(accessToken: 'token'),
        FakeRefresher('unused'),
        onEnded: ended.add,
      );
      await expectLater(dio.get<dynamic>('/me'), throwsA(isA<DioException>()));
      expect(ended, [reason], reason: code);
    }
  });

  test('errors on requests without a token never end a session', () async {
    final api = FakeApi()
      ..reply('POST', '/auth/login', 401, apiError('INVALID_CREDENTIALS', 'Wrong.'))
      ..reply('GET', '/categories', 401, apiError('UNAUTHENTICATED', 'No.'));
    final ended = <SessionEndReason>[];
    final dio = clientWith(api, InMemoryTokenStorage(), FakeRefresher(null), onEnded: ended.add);
    await expectLater(
      dio.post<dynamic>(
        '/auth/login',
        options: Options(extra: {AuthInterceptor.skipAuthKey: true}),
      ),
      throwsA(isA<DioException>()),
    );
    await expectLater(dio.get<dynamic>('/categories'), throwsA(isA<DioException>()));
    expect(ended, isEmpty);
  });

  test('other errors pass through untouched', () async {
    final api = FakeApi()..reply('GET', '/me', 500, apiError('INTERNAL_ERROR', 'Boom.'));
    final ended = <SessionEndReason>[];
    final dio = clientWith(
      api,
      InMemoryTokenStorage(accessToken: 'token'),
      FakeRefresher('x'),
      onEnded: ended.add,
    );
    await expectLater(
      dio.get<dynamic>('/me'),
      throwsA(isA<DioException>().having((e) => e.response?.statusCode, 'status', 500)),
    );
    expect(ended, isEmpty);
  });
}

/// Wraps a refresher and stores the new access token like the real one.
class _Storing implements SessionRefresher {
  _Storing(this.inner, this.tokens);

  final SessionRefresher inner;
  final TokenStorage tokens;

  @override
  Future<String?> refresh() async {
    final token = await inner.refresh();
    tokens.accessToken = token;
    return token;
  }
}

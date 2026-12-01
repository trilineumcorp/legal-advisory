import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

/// A recorded request.
class SentRequest {
  SentRequest(
    this.method,
    this.path,
    this.body,
    this.authorization, {
    this.query = const {},
    this.headers = const {},
  });

  final String method;
  final String path;
  final Map<String, dynamic>? body;
  final String? authorization;

  /// Query parameters as strings.
  final Map<String, String> query;
  final Map<String, dynamic> headers;

  @override
  String toString() => '$method $path';
}

/// A canned response.
class FakeResponse {
  const FakeResponse(this.status, this.body, {this.headers = const {}});

  final int status;
  final Object? body;
  final Map<String, String> headers;
}

typedef FakeHandler = FakeResponse Function(SentRequest request);

/// Fake HTTP transport for the API. Tests register handlers per
/// `METHOD /path` (relative to /api/v1); every request is recorded.
/// Unregistered routes answer 404.
class FakeApi implements HttpClientAdapter {
  final _handlers = <String, FakeHandler>{};
  final requests = <SentRequest>[];

  /// When true every request fails as if the device were offline.
  bool offline = false;

  void on(String method, String path, FakeHandler handler) => _handlers['$method $path'] = handler;

  void reply(String method, String path, int status, Object? body) =>
      on(method, path, (_) => FakeResponse(status, body));

  /// Requests sent to [path] (optionally only with [method]).
  List<SentRequest> sent(String path, {String method = 'POST'}) =>
      requests.where((r) => r.path == path && r.method == method).toList();

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.path;
    final data = options.data;
    final request = SentRequest(
      options.method,
      path,
      data is Map<String, dynamic> ? data : null,
      options.headers['Authorization'] as String?,
      query: options.queryParameters.map((k, v) => MapEntry(k, '$v')),
      headers: Map.of(options.headers),
    );
    requests.add(request);
    if (offline) {
      throw DioException.connectionError(requestOptions: options, reason: 'offline');
    }
    final handler = _handlers['${options.method} $path'];
    final res = handler?.call(request) ?? FakeResponse(404, apiError('NOT_FOUND', 'Not found.'));
    return ResponseBody.fromString(
      res.body is String ? res.body! as String : jsonEncode(res.body),
      res.status,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
        for (final h in res.headers.entries) h.key: [h.value],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Map<String, Object?> ok(Object? data) => {'success': true, 'data': data};

Map<String, Object?> apiError(
  String code,
  String message, {
  List<Map<String, String>> fields = const [],
}) => {
  'success': false,
  'error': {
    'code': code,
    'message': message,
    'details': {if (fields.isNotEmpty) 'fields': fields},
  },
};

/// A `User` / `Me` object as the API returns it.
Map<String, Object?> userJson({
  String id = 'u-1',
  String fullName = 'Asha Rao',
  List<String> roles = const ['CLIENT'],
  String? email,
  String phone = '+919876543210',
  Map<String, Object?>? lawyer,
}) => {
  'id': id,
  'full_name': fullName,
  'phone': phone,
  'email': email,
  'account_type': roles.contains('LAWYER')
      ? 'LAWYER'
      : roles.contains('CLIENT')
      ? 'CLIENT'
      : 'STAFF',
  'roles': roles,
  'status': 'ACTIVE',
  'phone_verified': true,
  'email_verified': false,
  'locale': 'en-IN',
  'timezone': 'Asia/Kolkata',
  'created_at': '2026-10-01T10:00:00Z',
  'lawyer': lawyer,
  // Fields only on GET /me; ignored by the app.
  'profile': null,
  'notification_preferences': {'email': true, 'sms': true, 'push': true},
  'deletion': null,
};

Map<String, Object?> tokenJson({String access = 'access-1', String refresh = 'refresh-1'}) => {
  'access_token': access,
  'token_type': 'Bearer',
  'expires_in': 900,
  'expires_at': '2026-10-09T10:15:00Z',
  'refresh_token': refresh,
  'refresh_expires_at': '2026-11-08T10:00:00Z',
  'session_id': '0192f5a6-0000-7000-8000-000000000001',
};

Map<String, Object?> authResultJson({
  Map<String, Object?>? user,
  String access = 'access-1',
  String refresh = 'refresh-1',
}) => {...tokenJson(access: access, refresh: refresh), 'user': user ?? userJson()};

Map<String, Object?> verificationJson(String purpose, {String token = 'vt-1'}) => {
  'verification_token': token,
  'expires_in': 600,
  'purpose': purpose,
};

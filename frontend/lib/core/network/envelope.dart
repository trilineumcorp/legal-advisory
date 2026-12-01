import '../errors/app_exception.dart';

/// Returns the `data` of a success envelope
/// (`{"success": true, "data": ..., "message": "..."}`), or throws an
/// [UnexpectedException] when the body is not one.
Object? unwrapData(Object? body) {
  if (body is Map<String, dynamic> && body['success'] == true && body.containsKey('data')) {
    return body['data'];
  }
  throw const UnexpectedException();
}

/// Like [unwrapData] for endpoints whose data is a JSON object.
Map<String, dynamic> unwrapObject(Object? body) {
  final data = unwrapData(body);
  if (data is Map<String, dynamic>) return data;
  throw const UnexpectedException();
}

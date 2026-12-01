import 'package:json_annotation/json_annotation.dart';

import '../errors/app_exception.dart';

/// Runs an API call and turns every failure into an [AppException]:
/// transport and HTTP errors via [AppException.from], and responses that do
/// not match the expected shape as [UnexpectedException].
Future<T> guardApi<T>(Future<T> Function() fn) async {
  try {
    return await fn();
  } on AppException {
    rethrow;
  } on FormatException {
    throw const UnexpectedException();
  } on TypeError {
    throw const UnexpectedException();
  } on CheckedFromJsonException {
    throw const UnexpectedException();
  } catch (e) {
    throw AppException.from(e);
  }
}

import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/api_error.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/auth_interceptor.dart';
import '../../../core/network/envelope.dart';
import '../../../core/network/guard.dart';
import '../../../core/pagination/paged.dart';
import 'profile_models.dart';

/// The signed-in user's account (`/me/*`, `/auth/logout-all`).
class ProfileRepository {
  const ProfileRepository(this._dio, this._uploads);

  final Dio _dio;

  /// Plain client for presigned storage uploads: no base URL, no bearer
  /// token (the URL itself is the short-lived authorization).
  final Dio _uploads;

  /// Largest avatar the API accepts.
  static const maxAvatarBytes = 5 * 1024 * 1024;

  Future<VersionedMe> me() => guardApi(() async {
    final res = await _dio.get<Object?>('/me');
    return VersionedMe(Me.fromJson(unwrapObject(res.data)), res.headers.value('etag'));
  });

  /// Replaces the editable profile. With [etag], a concurrent change made
  /// elsewhere is reported as 412 instead of being overwritten.
  Future<VersionedMe> update(ProfileUpdate update, {String? etag}) => guardApi(() async {
    final res = await _dio.put<Object?>(
      '/me',
      data: update.toJson(),
      options: Options(headers: {'If-Match': ?etag}),
    );
    return VersionedMe(Me.fromJson(unwrapObject(res.data)), res.headers.value('etag'));
  });

  Future<NotificationPreferences> updateNotifications(NotificationPreferences prefs) =>
      guardApi(() async {
        final res = await _dio.put<Object?>('/me/notification-preferences', data: prefs.toJson());
        return NotificationPreferences.fromJson(unwrapObject(res.data));
      });

  /// Uploads a new profile photo: asks for a presigned URL, uploads the bytes
  /// straight to private storage, then confirms (the server checks the image).
  Future<void> uploadAvatar(Uint8List bytes, String contentType) => guardApi(() async {
    if (bytes.length > maxAvatarBytes) {
      throw ApiException(
        422,
        const ApiError(code: 'INVALID_IMAGE', message: 'Choose a photo smaller than 5 MB.'),
      );
    }
    final res = await _dio.post<Object?>(
      '/me/avatar/upload-url',
      data: {'content_type': contentType, 'size_bytes': bytes.length},
    );
    final data = unwrapObject(res.data);
    final upload = data['upload'] as Map<String, dynamic>;
    final headers = (upload['headers'] as Map<String, dynamic>? ?? const {}).map(
      (k, v) => MapEntry(k, v.toString()),
    );
    await _uploads.request<void>(
      upload['url'] as String,
      data: Stream.value(bytes),
      options: Options(
        method: upload['method'] as String? ?? 'PUT',
        headers: {...headers, Headers.contentLengthHeader: bytes.length},
        responseType: ResponseType.plain,
      ),
    );
    await _dio.post<Object?>('/me/avatar/complete', data: {'upload_id': data['upload_id']});
  });

  Future<void> removeAvatar() => guardApi(() async {
    await _dio.delete<Object?>('/me/avatar');
  });

  /// Devices signed in to this account.
  Future<List<DeviceSession>> sessions() => guardApi(() async {
    final res = await _dio.get<Object?>('/me/sessions');
    return Paged.fromBody(res.data, DeviceSession.fromJson).items;
  });

  Future<void> revokeSession(String id) => guardApi(() async {
    await _dio.delete<Object?>('/me/sessions/${Uri.encodeComponent(id)}');
  });

  /// Ends every session of the account, including this one.
  Future<void> signOutEverywhere() => guardApi(() async {
    await _dio.post<Object?>('/auth/logout-all');
  });

  /// Schedules the account for deletion (password required).
  Future<DeletionInfo> requestDeletion({required String password, String? reason}) =>
      guardApi(() async {
        final res = await _dio.post<Object?>(
          '/me/deletion-request',
          data: {
            'current_password': password,
            if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
          },
        );
        return DeletionInfo.fromJson(unwrapObject(res.data));
      });

  Future<void> cancelDeletion() => guardApi(() async {
    await _dio.delete<Object?>('/me/deletion-request');
  });
}

final avatarUploadClientProvider = Provider<Dio>((ref) {
  final dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 15),
      sendTimeout: const Duration(seconds: 60),
      receiveTimeout: const Duration(seconds: 30),
      extra: {AuthInterceptor.skipAuthKey: true},
    ),
  );
  final adapter = ref.watch(httpClientAdapterProvider);
  if (adapter != null) dio.httpClientAdapter = adapter;
  ref.onDispose(dio.close);
  return dio;
});

final profileRepositoryProvider = Provider<ProfileRepository>(
  (ref) => ProfileRepository(ref.watch(apiClientProvider), ref.watch(avatarUploadClientProvider)),
);

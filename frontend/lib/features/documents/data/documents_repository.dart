import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/api_error.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/files/picked_file.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/envelope.dart';
import '../../../core/network/guard.dart';
import '../../profile/data/profile_repository.dart';
import 'document_models.dart';

/// Documents shared on a booking (`/documents`, `/bookings/{id}/documents`).
/// Files go straight to private storage through presigned URLs; the API
/// only issues the URLs, checks the files and keeps their metadata.
class DocumentsRepository {
  const DocumentsRepository(this._dio, this._uploads);

  final Dio _dio;

  /// Plain client for presigned storage uploads (no bearer token).
  final Dio _uploads;

  /// Largest file the API accepts.
  static const maxBytes = 10 * 1024 * 1024;

  String _doc(String id) => '/documents/${Uri.encodeComponent(id)}';

  Future<DocumentList> list(String bookingId) => guardApi(() async {
    final res = await _dio.get<Object?>('/bookings/${Uri.encodeComponent(bookingId)}/documents');
    return DocumentList.fromJson(unwrapObject(res.data));
  });

  /// Asks for upload permission, uploads the bytes straight to storage,
  /// then asks the server to check and record the file. The returned
  /// document may still be SCANNING if the virus scan could not run yet.
  Future<BookingDocument> upload(String bookingId, PickedFile file) => guardApi(() async {
    if (file.bytes.length > maxBytes) {
      throw ApiException(
        422,
        const ApiError(code: 'INVALID_DOCUMENT', message: 'Choose a file smaller than 10 MB.'),
      );
    }
    final res = await _dio.post<Object?>(
      '/documents/upload-url',
      data: {
        'booking_id': bookingId,
        'content_type': file.contentType,
        'size_bytes': file.bytes.length,
        'filename': file.name,
      },
    );
    final data = unwrapObject(res.data);
    final id = data['document_id'] as String;
    final upload = data['upload'] as Map<String, dynamic>;
    final headers = (upload['headers'] as Map<String, dynamic>? ?? const {}).map(
      (k, v) => MapEntry(k, v.toString()),
    );
    await _uploads.request<void>(
      upload['url'] as String,
      data: Stream.value(file.bytes),
      options: Options(
        method: upload['method'] as String? ?? 'PUT',
        headers: {...headers, Headers.contentLengthHeader: file.bytes.length},
        responseType: ResponseType.plain,
      ),
    );
    final done = await _dio.post<Object?>('${_doc(id)}/complete');
    return BookingDocument.fromJson(unwrapObject(done.data));
  });

  /// A link valid for five minutes; every link issued is logged.
  Future<Uri> downloadUrl(String documentId) => guardApi(() async {
    final res = await _dio.get<Object?>('${_doc(documentId)}/download-url');
    return Uri.parse(unwrapObject(res.data)['url'] as String);
  });

  Future<void> delete(String documentId) => guardApi(() async {
    await _dio.delete<Object?>(_doc(documentId));
  });
}

final documentsRepositoryProvider = Provider<DocumentsRepository>(
  (ref) => DocumentsRepository(ref.watch(apiClientProvider), ref.watch(avatarUploadClientProvider)),
);

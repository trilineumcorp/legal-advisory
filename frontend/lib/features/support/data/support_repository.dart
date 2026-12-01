import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/api_error.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/files/picked_file.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/envelope.dart';
import '../../../core/network/guard.dart';
import '../../profile/data/profile_repository.dart';
import 'support_models.dart';

/// Support tickets (`/support/tickets`) and booking disputes
/// (`/bookings/{id}/dispute`). The server decides what the caller may see and
/// do; files go straight to private storage through presigned URLs.
class SupportRepository {
  const SupportRepository(this._dio, this._uploads);

  final Dio _dio;

  /// Plain client for presigned storage uploads (no bearer token).
  final Dio _uploads;

  static const maxBytes = 10 * 1024 * 1024;
  static const maxFilesPerMessage = 5;

  String _ticket(String id) => '/support/tickets/${Uri.encodeComponent(id)}';
  String _dispute(String bookingId) => '/bookings/${Uri.encodeComponent(bookingId)}/dispute';

  Future<TicketPage> list({bool openOnly = false, int page = 1}) => guardApi(() async {
    final res = await _dio.get<Object?>(
      '/support/tickets',
      queryParameters: {'page': page, 'page_size': 20, if (openOnly) 'status': 'ALL_OPEN'},
    );
    return TicketPage.fromJson(unwrapObject(res.data));
  });

  Future<TicketDetail> get(String id) => guardApi(() async {
    final res = await _dio.get<Object?>(_ticket(id));
    return TicketDetail.fromJson(unwrapObject(res.data));
  });

  Future<TicketDetail> create({
    required TicketCategory category,
    required String subject,
    required String message,
    String? bookingId,
  }) => guardApi(() async {
    final res = await _dio.post<Object?>(
      '/support/tickets',
      data: {
        'category': category.code,
        'subject': subject.trim(),
        'message': message.trim(),
        'booking_id': ?bookingId,
      },
    );
    return TicketDetail.fromJson(unwrapObject(res.data));
  });

  /// Uploads [files] (if any), then sends the message with them.
  Future<TicketDetail> reply(String ticketId, String body, {List<PickedFile> files = const []}) =>
      guardApi(() async {
        if (files.length > maxFilesPerMessage) {
          throw ApiException(
            422,
            const ApiError(
              code: 'ATTACHMENT_INVALID',
              message: 'Attach at most 5 files to one message.',
            ),
          );
        }
        final ids = <String>[];
        for (final f in files) {
          ids.add(await _upload(ticketId, f));
        }
        final res = await _dio.post<Object?>(
          '${_ticket(ticketId)}/messages',
          data: {'body': body.trim(), 'document_ids': ids},
        );
        return TicketDetail.fromJson(unwrapObject(res.data));
      });

  Future<TicketDetail> close(String ticketId) => guardApi(() async {
    final res = await _dio.post<Object?>('${_ticket(ticketId)}/close');
    return TicketDetail.fromJson(unwrapObject(res.data));
  });

  Future<String> _upload(String ticketId, PickedFile file) async {
    if (file.bytes.length > maxBytes) {
      throw ApiException(
        422,
        const ApiError(code: 'INVALID_DOCUMENT', message: 'Choose files smaller than 10 MB.'),
      );
    }
    final res = await _dio.post<Object?>(
      '${_ticket(ticketId)}/attachments/upload-url',
      data: {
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
    await _dio.post<Object?>(
      '${_ticket(ticketId)}/attachments/${Uri.encodeComponent(id)}/complete',
    );
    return id;
  }

  /// A link valid for five minutes; every link issued is logged.
  Future<Uri> attachmentUrl(String ticketId, String documentId) => guardApi(() async {
    final res = await _dio.get<Object?>(
      '${_ticket(ticketId)}/attachments/${Uri.encodeComponent(documentId)}/download-url',
    );
    return Uri.parse(unwrapObject(res.data)['url'] as String);
  });

  // Disputes.

  Future<BookingDispute> bookingDispute(String bookingId) => guardApi(() async {
    final res = await _dio.get<Object?>(_dispute(bookingId));
    return BookingDispute.fromJson(unwrapObject(res.data));
  });

  Future<Dispute> openDispute(
    String bookingId, {
    required DisputeReason reason,
    required String description,
    required RequestedOutcome outcome,
  }) => guardApi(() async {
    final res = await _dio.post<Object?>(
      _dispute(bookingId),
      data: {
        'reason': reason.code,
        'description': description.trim(),
        'requested_outcome': outcome.code,
      },
    );
    return Dispute.fromJson(unwrapObject(res.data));
  });

  Future<Dispute> respond(String bookingId, String statement) => guardApi(() async {
    final res = await _dio.post<Object?>(
      '${_dispute(bookingId)}/response',
      data: {'statement': statement.trim()},
    );
    return Dispute.fromJson(unwrapObject(res.data));
  });

  Future<Dispute> withdraw(String bookingId) => guardApi(() async {
    final res = await _dio.post<Object?>('${_dispute(bookingId)}/withdraw');
    return Dispute.fromJson(unwrapObject(res.data));
  });
}

final supportRepositoryProvider = Provider<SupportRepository>(
  (ref) => SupportRepository(ref.watch(apiClientProvider), ref.watch(avatarUploadClientProvider)),
);

/// The caller's tickets: open ones, or all.
final supportTicketsProvider = FutureProvider.autoDispose.family<TicketPage, bool>(
  (ref, openOnly) => ref.watch(supportRepositoryProvider).list(openOnly: openOnly),
  retry: (_, _) => null,
);

final supportTicketProvider = FutureProvider.autoDispose.family<TicketDetail, String>(
  (ref, id) => ref.watch(supportRepositoryProvider).get(id),
  retry: (_, _) => null,
);

final bookingDisputeProvider = FutureProvider.autoDispose.family<BookingDispute, String>(
  (ref, bookingId) => ref.watch(supportRepositoryProvider).bookingDispute(bookingId),
  retry: (_, _) => null,
);

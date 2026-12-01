import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/api_error.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/envelope.dart';
import '../../../core/network/guard.dart';
import '../../../core/pagination/paged.dart';
import '../../profile/data/profile_repository.dart';
import 'chat_models.dart';

/// Booking chat (`/conversations`, `/bookings/{id}/conversation`). The
/// server decides who may read and write; the app never sends a role.
class ChatRepository {
  const ChatRepository(this._dio, this._uploads);

  final Dio _dio;

  /// Plain client for presigned storage uploads (no bearer token).
  final Dio _uploads;

  /// Largest attachment the API accepts.
  static const maxAttachmentBytes = 10 * 1024 * 1024;

  String _conv(String id) => '/conversations/${Uri.encodeComponent(id)}';

  /// The conversation of a booking (created on first open).
  Future<Conversation> forBooking(String bookingId) => guardApi(() async {
    final res = await _dio.get<Object?>('/bookings/${Uri.encodeComponent(bookingId)}/conversation');
    return Conversation.fromJson(unwrapObject(res.data));
  });

  Future<Paged<Conversation>> inbox({String? cursor, int limit = 20}) => guardApi(() async {
    final res = await _dio.get<Object?>(
      '/conversations',
      queryParameters: {'limit': limit, 'cursor': ?cursor},
    );
    return Paged.fromBody(res.data, Conversation.fromJson);
  });

  Future<UnreadTotals> unreadTotals() => guardApi(() async {
    final res = await _dio.get<Object?>('/conversations/unread');
    return UnreadTotals.fromJson(unwrapObject(res.data));
  });

  /// History, oldest first: the newest page by default, older with
  /// [before], newer with [after] (catching up after a reconnect).
  Future<MessagePage> messages(
    String conversationId, {
    String? before,
    String? after,
    int limit = 30,
  }) => guardApi(() async {
    final res = await _dio.get<Object?>(
      '${_conv(conversationId)}/messages',
      queryParameters: {'limit': limit, 'before': ?before, 'after': ?after},
    );
    return MessagePage.fromJson(unwrapObject(res.data));
  });

  /// Sends text. [clientMessageId] makes retries safe: sending the same ID
  /// again returns the stored message instead of a duplicate.
  Future<ChatMessage> sendText(String conversationId, String clientMessageId, String body) =>
      _send(conversationId, {'client_message_id': clientMessageId, 'kind': 'TEXT', 'body': body});

  /// Sends an uploaded attachment, with an optional caption.
  Future<ChatMessage> sendDocument(
    String conversationId,
    String clientMessageId,
    String documentId, {
    String? caption,
  }) => _send(conversationId, {
    'client_message_id': clientMessageId,
    'kind': 'DOCUMENT',
    'document_id': documentId,
    if (caption != null && caption.trim().isNotEmpty) 'body': caption.trim(),
  });

  Future<ChatMessage> _send(String conversationId, Map<String, Object?> body) => guardApi(() async {
    final res = await _dio.post<Object?>('${_conv(conversationId)}/messages', data: body);
    return ChatMessage.fromJson(unwrapObject(res.data));
  });

  Future<ReadState> markRead(String conversationId, String messageId) => guardApi(() async {
    final res = await _dio.post<Object?>(
      '${_conv(conversationId)}/read',
      data: {'last_read_message_id': messageId},
    );
    return ReadState.fromJson(unwrapObject(res.data));
  });

  /// Uploads a file straight to private storage through a presigned URL and
  /// returns its document ID, ready to send.
  Future<String> uploadAttachment(
    String conversationId, {
    required Uint8List bytes,
    required String contentType,
    required String filename,
  }) => guardApi(() async {
    if (bytes.length > maxAttachmentBytes) {
      throw ApiException(
        422,
        const ApiError(code: 'INVALID_DOCUMENT', message: 'Choose a file smaller than 10 MB.'),
      );
    }
    final res = await _dio.post<Object?>(
      '${_conv(conversationId)}/attachments',
      data: {'content_type': contentType, 'size_bytes': bytes.length, 'filename': filename},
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
    return data['document_id'] as String;
  });

  /// A short-lived link to a file sent in the conversation.
  Future<Uri> attachmentUrl(String conversationId, String documentId) => guardApi(() async {
    final res = await _dio.get<Object?>(
      '${_conv(conversationId)}/attachments/${Uri.encodeComponent(documentId)}/url',
    );
    return Uri.parse(unwrapObject(res.data)['url'] as String);
  });
}

final chatRepositoryProvider = Provider<ChatRepository>(
  (ref) => ChatRepository(ref.watch(apiClientProvider), ref.watch(avatarUploadClientProvider)),
);

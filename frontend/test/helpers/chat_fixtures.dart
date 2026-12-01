import 'dart:async';
import 'dart:convert';

import 'package:legal_advisory/features/chat/realtime/chat_realtime.dart';

import 'fake_api.dart';

// Chat fixtures shaped like the API schemas in backend/api/openapi.yaml.
// Test data only.

const clientUserId = 'u-1';
const lawyerUserId = 'u-lw';

Map<String, Object?> chatMessageJson({
  String id = 'm-1',
  String conversationId = 'cv-1',
  String role = 'LAWYER',
  String? body = 'Hello',
  String kind = 'TEXT',
  Map<String, Object?>? attachment,
  String? clientMessageId,
  DateTime? at,
}) => {
  'id': id,
  'conversation_id': conversationId,
  'sender_id': role == 'CLIENT' ? clientUserId : lawyerUserId,
  'sender_role': role,
  'kind': kind,
  'body': body,
  'attachment': attachment,
  'client_message_id': ?clientMessageId,
  'created_at': (at ?? DateTime.utc(2026, 10, 30, 10)).toIso8601String(),
};

Map<String, Object?> attachmentJson({
  String id = 'doc-1',
  String filename = 'lease.pdf',
  String contentType = 'application/pdf',
}) => {
  'id': id,
  'filename': filename,
  'content_type': contentType,
  'size_bytes': 20480,
  'is_image': contentType.startsWith('image/'),
};

Map<String, Object?> conversationJson({
  String id = 'cv-1',
  String bookingId = 'bk-1',
  String myRole = 'CLIENT',
  String status = 'OPEN',
  String? readOnlyReason,
  int unread = 0,
  String? lawyerLastRead,
  String? clientLastRead,
  Map<String, Object?>? lastMessage,
}) => {
  'id': id,
  'booking': {
    'id': bookingId,
    'reference': 'LA-BK-${bookingId.toUpperCase()}',
    'status': 'ACCEPTED',
    'service_title': 'Family law consultation',
    'mode': 'VIDEO',
    'start_at': '2026-11-03T06:30:00Z',
    'end_at': '2026-11-03T07:00:00Z',
  },
  'status': status,
  'can_send': status == 'OPEN',
  'read_only_reason': readOnlyReason,
  'closes_at': null,
  'my_role': myRole,
  'participants': [
    {
      'user_id': clientUserId,
      'role': 'CLIENT',
      'name': 'Asha Rao',
      'last_read_message_id': clientLastRead,
    },
    {
      'user_id': lawyerUserId,
      'role': 'LAWYER',
      'name': 'Adv. Meera Iyer',
      'last_read_message_id': lawyerLastRead,
    },
  ],
  'unread_count': unread,
  'last_message': lastMessage,
  'last_message_at': lastMessage?['created_at'],
  'created_at': '2026-10-29T10:00:00Z',
};

Map<String, Object?> messagePageJson(List<Object?> items, {bool hasMore = false, String? next}) => {
  'items': items,
  'has_more': hasMore,
  'next_cursor': next,
};

/// Registers a booking's conversation and its first page of history.
void stubChat(
  FakeApi api, {
  Map<String, Object?>? conversation,
  List<Object?> messages = const [],
  bool hasMore = false,
}) {
  final conv = conversation ?? conversationJson();
  final id = conv['id']! as String;
  final bookingId = (conv['booking']! as Map)['id'] as String;
  api
    ..reply('GET', '/bookings/$bookingId/conversation', 200, ok(conv))
    ..reply(
      'GET',
      '/conversations/$id/messages',
      200,
      ok(messagePageJson(messages, hasMore: hasMore, next: hasMore ? 'm-old' : null)),
    )
    ..on(
      'POST',
      '/conversations/$id/read',
      (r) => FakeResponse(
        200,
        ok({
          'conversation_id': id,
          'last_read_message_id': r.body!['last_read_message_id'],
          'unread_count': 0,
        }),
      ),
    );
}

/// A scripted WebSocket server: records connections and what the app
/// sends, and lets tests push frames and close sockets.
class FakeSocketServer {
  final links = <FakeLink>[];

  /// When true, connecting fails as if the network were down.
  bool refuse = false;

  /// Answer an auth frame with "ready" automatically.
  bool autoReady = true;

  /// Answer a ping with "pong", like the real server.
  bool autoPong = true;

  /// Expiry reported in "ready" frames.
  DateTime expiresAt = DateTime.now().add(const Duration(minutes: 15));

  int attempts = 0;

  Future<SocketLink> connect(Uri uri) async {
    attempts++;
    if (refuse) throw StateError('network down');
    final link = FakeLink(this, uri);
    links.add(link);
    return link;
  }

  FakeLink get last => links.last;
}

class FakeLink implements SocketLink {
  FakeLink(this.server, this.uri);

  final FakeSocketServer server;
  final Uri uri;
  final _frames = StreamController<Object?>();
  final sent = <Map<String, dynamic>>[];
  int? _closeCode;
  bool closedByClient = false;

  @override
  Stream<Object?> get frames => _frames.stream;

  @override
  int? get closeCode => _closeCode;

  @override
  void send(String data) {
    final frame = jsonDecode(data) as Map<String, dynamic>;
    sent.add(frame);
    if (frame['type'] == 'auth' && server.autoReady) ready();
    if (frame['type'] == 'ping' && server.autoPong) push('pong');
  }

  @override
  Future<void> close() async {
    closedByClient = true;
    if (!_frames.isClosed) await _frames.close();
  }

  bool get isOpen => !_frames.isClosed;

  /// Tokens the app authenticated with on this socket.
  List<String> get authTokens => [
    for (final f in sent)
      if (f['type'] == 'auth') f['token'] as String,
  ];

  int get pings => sent.where((f) => f['type'] == 'ping').length;

  void push(String type, [Object? data]) {
    if (_frames.isClosed) return;
    _frames.add(jsonEncode({'type': type, 'data': ?data}));
  }

  void ready() => push('ready', {
    'user_id': clientUserId,
    'expires_at': server.expiresAt.toUtc().toIso8601String(),
    'heartbeat_seconds': 25,
  });

  void message(Map<String, Object?> message) => push('message.created', message);

  /// The server closes the socket (null code = connection lost).
  void serverClose([int? code]) {
    _closeCode = code;
    if (!_frames.isClosed) unawaited(_frames.close());
  }
}

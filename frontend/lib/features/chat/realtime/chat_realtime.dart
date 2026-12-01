import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../../../core/config/app_config.dart';
import '../../../core/storage/token_storage.dart';
import '../../auth/application/token_refresher.dart';
import '../data/chat_models.dart';

/// One open WebSocket. Production uses web_socket_channel; tests drive a
/// fake through [socketConnectorProvider].
abstract interface class SocketLink {
  /// Text frames from the server; done when the socket closes.
  Stream<Object?> get frames;

  void send(String data);

  Future<void> close();

  /// The server's close code once [frames] is done (null if none).
  int? get closeCode;
}

/// Opens a socket to [uri] (completes once connected).
typedef SocketConnector = Future<SocketLink> Function(Uri uri);

final socketConnectorProvider = Provider<SocketConnector>((ref) => _connectChannel);

Future<SocketLink> _connectChannel(Uri uri) async {
  final channel = WebSocketChannel.connect(uri);
  await channel.ready;
  return _ChannelLink(channel);
}

class _ChannelLink implements SocketLink {
  _ChannelLink(this._channel);

  final WebSocketChannel _channel;

  @override
  Stream<Object?> get frames => _channel.stream;

  @override
  void send(String data) => _channel.sink.add(data);

  @override
  Future<void> close() => _channel.sink.close();

  @override
  int? get closeCode => _channel.closeCode;
}

/// Events from the server, and a marker after each reconnection.
sealed class ChatEvent {
  const ChatEvent();
}

class MessageCreated extends ChatEvent {
  const MessageCreated(this.message);

  final ChatMessage message;
}

class ConversationRead extends ChatEvent {
  const ConversationRead({
    required this.conversationId,
    required this.userId,
    required this.lastReadMessageId,
  });

  final String conversationId;
  final String userId;
  final String lastReadMessageId;
}

/// The socket is back after a disconnect: anything sent meanwhile must be
/// fetched with the REST API.
class Reconnected extends ChatEvent {
  const Reconnected();
}

/// Connection state shown in the chat.
enum RealtimeStatus {
  connecting,
  connected,

  /// Lost; retrying with backoff. Messages still send over REST.
  reconnecting,

  /// Not retrying (signed out, refused or replaced by another connection).
  unavailable,
}

/// Close codes from the server (docs/CHAT.md §5).
abstract final class CloseCodes {
  static const unauthenticated = 4001;
  static const tokenExpired = 4002;
  static const forbidden = 4003;
  static const sessionEnded = 4004;
  static const replaced = 4005;
}

/// Timing of the realtime client.
class RealtimeTiming {
  const RealtimeTiming({
    this.readyTimeout = const Duration(seconds: 10),
    this.heartbeat = const Duration(seconds: 25),
    this.silenceLimit = const Duration(seconds: 70),
    this.firstRetry = const Duration(seconds: 1),
    this.maxRetry = const Duration(seconds: 30),
    this.reauthLead = const Duration(seconds: 60),
  });

  final Duration readyTimeout;

  /// How often the client pings.
  final Duration heartbeat;

  /// A socket with no frame for this long is considered dead.
  final Duration silenceLimit;

  /// Backoff: first delay, doubled per attempt up to [maxRetry].
  final Duration firstRetry;
  final Duration maxRetry;

  /// Re-authenticate this long before the access token expires.
  final Duration reauthLead;

  /// Delay before reconnect attempt [attempt] (1-based), with up to 20%
  /// jitter so many clients do not reconnect at the same moment.
  Duration backoff(int attempt, Random random) {
    final base = firstRetry * pow(2, min(attempt - 1, 10)).toInt();
    final capped = base > maxRetry ? maxRetry : base;
    return capped + capped * (random.nextDouble() * 0.2);
  }
}

final realtimeTimingProvider = Provider<RealtimeTiming>((ref) => const RealtimeTiming());

/// The chat socket of the signed-in user. It connects while any chat
/// screen listens to it and closes when the last one goes away.
///
/// Messages are always sent with the REST API; the socket only delivers
/// events. After every reconnect a [Reconnected] event tells listeners to
/// catch up with `?after=`.
class ChatRealtime extends Notifier<RealtimeStatus> {
  final _events = StreamController<ChatEvent>.broadcast();
  final _random = Random();

  SocketLink? _link;
  StreamSubscription<Object?>? _sub;
  Timer? _retryTimer;
  Timer? _readyTimer;
  Timer? _heartbeat;
  Timer? _reauthTimer;
  // Heartbeat ticks since the last frame from the server.
  int _silentTicks = 0;
  int _attempt = 0;
  bool _everConnected = false;
  // True from sending auth on a new socket until its first "ready";
  // later "ready" frames answer a re-authentication.
  bool _awaitingReady = false;
  bool _disposed = false;
  int _generation = 0;

  Stream<ChatEvent> get events => _events.stream;

  RealtimeTiming get _timing => ref.read(realtimeTimingProvider);

  @override
  RealtimeStatus build() {
    ref.onDispose(() {
      _disposed = true;
      _teardown();
      _retryTimer?.cancel();
      unawaited(_events.close());
    });
    scheduleMicrotask(_connect);
    return RealtimeStatus.connecting;
  }

  Uri get _uri {
    final api = Uri.parse(ref.read(appConfigProvider).apiV1Url);
    return api.replace(scheme: api.scheme == 'https' ? 'wss' : 'ws', path: '${api.path}/ws');
  }

  /// Reconnects now (for example when the app returns to the foreground).
  void resume() {
    if (_disposed || state == RealtimeStatus.connected || state == RealtimeStatus.connecting) {
      return;
    }
    _retryTimer?.cancel();
    _attempt = 0;
    unawaited(_connect());
  }

  /// Opens a socket. [freshToken] refreshes the access token first (the
  /// server said the current one expired).
  Future<void> _connect({bool freshToken = false}) async {
    if (_disposed) return;
    final generation = ++_generation;
    state = _everConnected ? RealtimeStatus.reconnecting : RealtimeStatus.connecting;
    String? token = freshToken ? null : ref.read(tokenStorageProvider).accessToken;
    try {
      token ??= await ref.read(sessionRefresherProvider).refresh();
    } on Object {
      return _scheduleRetry(generation);
    }
    if (token == null) {
      state = RealtimeStatus.unavailable; // signed out
      return;
    }
    final SocketLink link;
    try {
      link = await ref.read(socketConnectorProvider)(_uri);
    } on Object {
      return _scheduleRetry(generation);
    }
    if (_disposed || generation != _generation) {
      unawaited(link.close());
      return;
    }
    _link = link;
    _silentTicks = 0;
    _sub = link.frames.listen(
      (f) => _onFrame(generation, f),
      onDone: () => _onClosed(generation, link.closeCode),
      onError: (Object _) {},
      cancelOnError: false,
    );
    _awaitingReady = true;
    link.send(jsonEncode({'type': 'auth', 'token': token}));
    _readyTimer = Timer(_timing.readyTimeout, () => _drop(generation));
  }

  void _onFrame(int generation, Object? raw) {
    if (generation != _generation || raw is! String) return;
    _silentTicks = 0;
    final Map<String, dynamic> frame;
    try {
      frame = jsonDecode(raw) as Map<String, dynamic>;
    } on Object {
      return;
    }
    final data = frame['data'];
    switch (frame['type']) {
      case 'ready':
        _readyTimer?.cancel();
        final expires = DateTime.tryParse(
          (data as Map<String, dynamic>?)?['expires_at'] as String? ?? '',
        );
        _scheduleReauth(generation, expires);
        if (!_awaitingReady) return; // answer to a re-authentication
        _awaitingReady = false;
        final wasReconnect = _everConnected;
        _attempt = 0;
        _everConnected = true;
        state = RealtimeStatus.connected;
        _startHeartbeat(generation);
        if (wasReconnect) _events.add(const Reconnected());
      case 'message.created' when data is Map<String, dynamic>:
        try {
          _events.add(MessageCreated(ChatMessage.fromJson(data)));
        } on Object {
          // A frame this version cannot read; the REST catch-up covers it.
        }
      case 'conversation.read' when data is Map<String, dynamic>:
        final conv = data['conversation_id'],
            user = data['user_id'],
            last = data['last_read_message_id'];
        if (conv is String && user is String && last is String) {
          _events.add(
            ConversationRead(conversationId: conv, userId: user, lastReadMessageId: last),
          );
        }
    }
  }

  void _startHeartbeat(int generation) {
    _heartbeat?.cancel();
    _heartbeat = Timer.periodic(_timing.heartbeat, (_) {
      _silentTicks++;
      if (_timing.heartbeat * _silentTicks > _timing.silenceLimit) {
        _drop(generation);
        return;
      }
      _link?.send('{"type":"ping"}');
    });
  }

  void _scheduleReauth(int generation, DateTime? expiresAt) {
    _reauthTimer?.cancel();
    if (expiresAt == null) return;
    var wait = expiresAt.difference(DateTime.now()) - _timing.reauthLead;
    if (wait < const Duration(seconds: 5)) wait = const Duration(seconds: 5);
    _reauthTimer = Timer(wait, () async {
      if (generation != _generation) return;
      String? token;
      try {
        token = await ref.read(sessionRefresherProvider).refresh();
      } on Object {
        return; // offline: the server closes at expiry and we reconnect
      }
      if (token == null || generation != _generation) return;
      _link?.send(jsonEncode({'type': 'auth', 'token': token}));
    });
  }

  void _onClosed(int generation, int? code) {
    if (generation != _generation || _disposed) return;
    _teardown();
    switch (code) {
      case CloseCodes.unauthenticated ||
          CloseCodes.forbidden ||
          CloseCodes.sessionEnded ||
          CloseCodes.replaced:
        state = RealtimeStatus.unavailable;
      case CloseCodes.tokenExpired:
        // Reconnect at once with a refreshed token.
        _attempt = 0;
        unawaited(_connect(freshToken: true));
      default:
        _scheduleRetry(generation);
    }
  }

  /// Closes a socket that stopped answering; reconnects through [_onClosed].
  void _drop(int generation) {
    if (generation != _generation) return;
    final link = _link;
    _teardown();
    unawaited(link?.close());
    _scheduleRetry(generation);
  }

  void _scheduleRetry(int generation) {
    if (_disposed || generation != _generation) return;
    _attempt++;
    state = RealtimeStatus.reconnecting;
    _retryTimer?.cancel();
    _retryTimer = Timer(_timing.backoff(_attempt, _random), () => unawaited(_connect()));
  }

  void _teardown() {
    _readyTimer?.cancel();
    _heartbeat?.cancel();
    _reauthTimer?.cancel();
    unawaited(_sub?.cancel());
    _sub = null;
    final link = _link;
    _link = null;
    if (link != null) unawaited(link.close());
  }
}

final chatRealtimeProvider = NotifierProvider.autoDispose<ChatRealtime, RealtimeStatus>(
  ChatRealtime.new,
);

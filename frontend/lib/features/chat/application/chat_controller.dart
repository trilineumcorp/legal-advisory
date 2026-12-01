import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/files/picked_file.dart';
import '../../../core/pagination/paged.dart';
import '../data/chat_models.dart';
import '../data/chat_repository.dart';
import '../realtime/chat_realtime.dart';

/// A message the app is still sending (or failed to send).
@immutable
class PendingMessage {
  const PendingMessage({
    required this.clientId,
    required this.createdAt,
    this.body,
    this.file,
    this.documentId,
    this.failed = false,
    this.error,
  });

  /// Sent as client_message_id: retrying with it never makes a duplicate.
  final String clientId;
  final DateTime createdAt;
  final String? body;

  /// An attachment still to upload (kept for a retry).
  final PickedFile? file;

  /// Set once the attachment is uploaded, so a retry only sends.
  final String? documentId;
  final bool failed;
  final String? error;

  PendingMessage copyWith({bool? failed, String? error, String? documentId}) => PendingMessage(
    clientId: clientId,
    createdAt: createdAt,
    body: body,
    file: file,
    documentId: documentId ?? this.documentId,
    failed: failed ?? this.failed,
    error: error,
  );
}

/// One booking's conversation on screen.
@immutable
class ChatThreadState {
  const ChatThreadState({
    required this.conversation,
    required this.messages,
    this.pending = const [],
    this.hasOlder = false,
    this.loadingOlder = false,
  });

  final Conversation conversation;

  /// Stored messages, oldest first, without duplicates.
  final List<ChatMessage> messages;
  final List<PendingMessage> pending;
  final bool hasOlder;
  final bool loadingOlder;

  ChatThreadState copyWith({
    Conversation? conversation,
    List<ChatMessage>? messages,
    List<PendingMessage>? pending,
    bool? hasOlder,
    bool? loadingOlder,
  }) => ChatThreadState(
    conversation: conversation ?? this.conversation,
    messages: messages ?? this.messages,
    pending: pending ?? this.pending,
    hasOlder: hasOlder ?? this.hasOlder,
    loadingOlder: loadingOlder ?? this.loadingOlder,
  );

  /// My newest message the other participant has read (for "Seen").
  String? get seenMessageId {
    final read = conversation.other?.lastReadMessageId;
    if (read == null) return null;
    final readIndex = messages.indexWhere((m) => m.id == read);
    if (readIndex < 0) return null;
    for (var i = readIndex; i >= 0; i--) {
      if (messages[i].senderRole == conversation.myRole) return messages[i].id;
    }
    return null;
  }
}

/// A random client_message_id (letters, digits, - and _).
String newClientMessageId([Random? random]) {
  final r = random ?? Random.secure();
  return base64Url.encode(List<int>.generate(15, (_) => r.nextInt(256))).replaceAll('=', '');
}

/// Adds or replaces messages, keeping them ordered and unique.
List<ChatMessage> mergeMessages(List<ChatMessage> current, Iterable<ChatMessage> incoming) {
  final byId = {for (final m in current) m.id: m};
  for (final m in incoming) {
    byId[m.id] = m;
  }
  final out = byId.values.toList()
    ..sort((a, b) {
      final t = a.createdAt.compareTo(b.createdAt);
      return t != 0 ? t : a.id.compareTo(b.id);
    });
  return out;
}

/// The conversation of a booking: history, live updates, sending.
class ChatThread extends AsyncNotifier<ChatThreadState> {
  ChatThread(this.bookingId);

  final String bookingId;

  // Events that arrive while the first page loads.
  final _early = <ChatEvent>[];
  bool _markingRead = false;

  ChatRepository get _repo => ref.read(chatRepositoryProvider);

  @override
  Future<ChatThreadState> build() async {
    // Keep the socket open while this conversation is on screen.
    ref.listen(chatRealtimeProvider, (_, _) {});
    final sub = ref.read(chatRealtimeProvider.notifier).events.listen(_onEvent);
    ref.onDispose(sub.cancel);

    final conversation = await _repo.forBooking(bookingId);
    final page = await _repo.messages(conversation.id);
    var initial = ChatThreadState(
      conversation: conversation,
      messages: mergeMessages(const [], page.items),
      hasOlder: page.hasMore,
    );
    for (final e in _early) {
      initial = _apply(initial, e);
    }
    _early.clear();
    return initial;
  }

  void _onEvent(ChatEvent e) {
    final current = state.value;
    if (current == null) {
      _early.add(e);
      return;
    }
    if (e is Reconnected) {
      unawaited(catchUp());
      return;
    }
    state = AsyncData(_apply(current, e));
  }

  ChatThreadState _apply(ChatThreadState s, ChatEvent e) {
    switch (e) {
      case MessageCreated(:final message) when message.conversationId == s.conversation.id:
        return _received(s, [message]);
      case ConversationRead(:final conversationId, :final userId, :final lastReadMessageId)
          when conversationId == s.conversation.id:
        return s.copyWith(
          conversation: s.conversation.copyWith(
            participants: [
              for (final p in s.conversation.participants)
                p.userId == userId ? p.copyWith(lastReadMessageId: lastReadMessageId) : p,
            ],
          ),
        );
      default:
        return s;
    }
  }

  /// Merges stored messages and drops the pending copies they confirm.
  ChatThreadState _received(ChatThreadState s, List<ChatMessage> messages) {
    final confirmed = {for (final m in messages) ?m.clientMessageId};
    return s.copyWith(
      messages: mergeMessages(s.messages, messages),
      pending: [
        for (final p in s.pending)
          if (!confirmed.contains(p.clientId)) p,
      ],
    );
  }

  /// Fetches everything after the newest message (after a reconnect or
  /// when the app returns), and the conversation's current status.
  Future<void> catchUp() async {
    final current = state.value;
    if (current == null) return;
    try {
      final convId = current.conversation.id;
      final found = <ChatMessage>[];
      if (current.messages.isEmpty) {
        found.addAll((await _repo.messages(convId)).items);
      } else {
        var after = current.messages.last.id;
        while (true) {
          final page = await _repo.messages(convId, after: after, limit: 100);
          found.addAll(page.items);
          if (!page.hasMore || page.items.isEmpty) break;
          after = page.items.last.id;
        }
      }
      // Status (read-only?), read positions and unread count may have changed.
      final fresh = await _repo.forBooking(bookingId);
      if (!ref.mounted) return;
      final latest = state.value ?? current;
      state = AsyncData(_received(latest, found).copyWith(conversation: fresh));
    } on Object {
      // Offline: the next reconnect or resume tries again.
    }
  }

  /// Loads the page before the oldest message.
  Future<void> loadOlder() async {
    final current = state.value;
    if (current == null || !current.hasOlder || current.loadingOlder || current.messages.isEmpty) {
      return;
    }
    state = AsyncData(current.copyWith(loadingOlder: true));
    try {
      final page = await _repo.messages(current.conversation.id, before: current.messages.first.id);
      if (!ref.mounted) return;
      final s = state.value ?? current;
      state = AsyncData(
        s.copyWith(
          messages: mergeMessages(s.messages, page.items),
          hasOlder: page.hasMore,
          loadingOlder: false,
        ),
      );
    } on Object {
      if (!ref.mounted) return;
      state = AsyncData((state.value ?? current).copyWith(loadingOlder: false));
      rethrow;
    }
  }

  /// Sends text (shown at once, confirmed by the server).
  Future<void> sendText(String text) async {
    final body = text.trim();
    final current = state.value;
    if (body.isEmpty || current == null) return;
    final p = PendingMessage(clientId: newClientMessageId(), createdAt: DateTime.now(), body: body);
    state = AsyncData(current.copyWith(pending: [...current.pending, p]));
    await _deliver(p);
  }

  /// Uploads and sends a file, with an optional caption.
  Future<void> sendFile(PickedFile file, {String? caption}) async {
    final current = state.value;
    if (current == null) return;
    final p = PendingMessage(
      clientId: newClientMessageId(),
      createdAt: DateTime.now(),
      body: caption?.trim().isEmpty ?? true ? null : caption!.trim(),
      file: file,
    );
    state = AsyncData(current.copyWith(pending: [...current.pending, p]));
    await _deliver(p);
  }

  /// Sends a failed message again with the same client_message_id.
  Future<void> retry(String clientId) async {
    final current = state.value;
    final p = current?.pending.where((x) => x.clientId == clientId).firstOrNull;
    if (current == null || p == null) return;
    final again = p.copyWith(failed: false);
    _replacePending(again);
    await _deliver(again);
  }

  /// Removes a failed message that will not be sent.
  void discard(String clientId) {
    final current = state.value;
    if (current == null) return;
    state = AsyncData(
      current.copyWith(
        pending: [
          for (final p in current.pending)
            if (p.clientId != clientId) p,
        ],
      ),
    );
  }

  Future<void> _deliver(PendingMessage p) async {
    final convId = state.value!.conversation.id;
    var pending = p;
    try {
      final ChatMessage sent;
      if (pending.file == null) {
        sent = await _repo.sendText(convId, pending.clientId, pending.body!);
      } else {
        var docId = pending.documentId;
        if (docId == null) {
          final f = pending.file!;
          docId = await _repo.uploadAttachment(
            convId,
            bytes: f.bytes,
            contentType: f.contentType,
            filename: f.name,
          );
          pending = pending.copyWith(documentId: docId);
          if (ref.mounted) _replacePending(pending);
        }
        sent = await _repo.sendDocument(convId, pending.clientId, docId, caption: pending.body);
      }
      if (!ref.mounted) return;
      state = AsyncData(_received(state.value!, [sent]));
    } on Object catch (e) {
      if (!ref.mounted) return;
      final ex = AppException.from(e);
      _replacePending(pending.copyWith(failed: true, error: ex.message));
      if (ex is ApiException && ex.code == 'CONVERSATION_READ_ONLY') unawaited(catchUp());
    }
  }

  void _replacePending(PendingMessage p) {
    final current = state.value;
    if (current == null) return;
    state = AsyncData(
      current.copyWith(
        pending: [for (final x in current.pending) x.clientId == p.clientId ? p : x],
      ),
    );
  }

  /// Marks everything up to the newest message read, if anything new came
  /// from the other participant.
  Future<void> markRead() async {
    final s = state.value;
    if (s == null || _markingRead || s.messages.isEmpty) return;
    final newest = s.messages.last;
    final fromOther = newest.senderRole != s.conversation.myRole;
    final unseen = fromOther && s.conversation.me?.lastReadMessageId != newest.id;
    if (!unseen && s.conversation.unreadCount == 0) return;
    _markingRead = true;
    try {
      final read = await _repo.markRead(s.conversation.id, newest.id);
      if (!ref.mounted) return;
      final latest = state.value ?? s;
      state = AsyncData(
        latest.copyWith(
          conversation: latest.conversation.copyWith(
            unreadCount: read.unreadCount,
            participants: [
              for (final p in latest.conversation.participants)
                p.role == latest.conversation.myRole
                    ? p.copyWith(lastReadMessageId: read.lastReadMessageId)
                    : p,
            ],
          ),
        ),
      );
    } on Object {
      // Not critical: retried with the next message.
    } finally {
      _markingRead = false;
    }
  }
}

final chatThreadProvider = AsyncNotifierProvider.autoDispose
    .family<ChatThread, ChatThreadState, String>(ChatThread.new, retry: noRetry);

/// The signed-in user's conversations, refreshed as messages arrive.
class ChatInbox extends PagedNotifier<Conversation> {
  @override
  Future<PagedState<Conversation>> build() {
    ref.listen(chatRealtimeProvider, (_, _) {});
    final sub = ref.read(chatRealtimeProvider.notifier).events.listen((e) {
      if (e is MessageCreated || e is Reconnected) ref.invalidateSelf();
    });
    ref.onDispose(sub.cancel);
    return super.build();
  }

  @override
  Future<Paged<Conversation>> fetch(String? cursor) =>
      ref.read(chatRepositoryProvider).inbox(cursor: cursor);
}

final chatInboxProvider = AsyncNotifierProvider.autoDispose<ChatInbox, PagedState<Conversation>>(
  ChatInbox.new,
);

/// Unread totals for the Messages badge (refreshed when chat screens close).
final unreadTotalsProvider = FutureProvider.autoDispose<UnreadTotals>(
  (ref) => ref.watch(chatRepositoryProvider).unreadTotals(),
);

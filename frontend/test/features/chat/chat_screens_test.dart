import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legal_advisory/core/files/attachment_picker.dart';
import 'package:legal_advisory/core/files/picked_file.dart';
import 'package:legal_advisory/features/chat/application/chat_controller.dart';
import 'package:legal_advisory/features/chat/data/chat_models.dart';
import 'package:legal_advisory/features/chat/presentation/chat_screen.dart';
import 'package:legal_advisory/features/chat/presentation/messages_screen.dart';

import '../../helpers/chat_fixtures.dart';
import '../../helpers/client_fixtures.dart';
import '../../helpers/fake_api.dart';
import '../../helpers/lawyer_fixtures.dart';
import '../../helpers/widget_helpers.dart';

/// Opens the client's chat for bk-1 with a fake socket server.
Future<FakeSocketServer> openChat(
  WidgetTester tester,
  FakeApi api, {
  Map<String, Object?>? conversation,
  List<Object?> messages = const [],
  bool hasMore = false,
  AttachmentPicker? picker,
}) async {
  stubClientHome(api);
  stubChat(api, conversation: conversation, messages: messages, hasMore: hasMore);
  final server = FakeSocketServer();
  await pumpClient(
    tester,
    api,
    sockets: server.connect,
    extra: [if (picker != null) attachmentPickerProvider.overrideWithValue(picker)],
  );
  await router(tester).push(tester, '/client/bookings/bk-1/chat');
  return server;
}

/// Leaves the chat so its socket and timers are released before the test ends.
Future<void> closeChat(WidgetTester tester) async {
  await router(tester).go(tester, '/client');
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  group('data', () {
    test('merging keeps messages ordered and unique', () {
      ChatMessage m(String id, int minute, [String body = 'x']) => ChatMessage.fromJson(
        chatMessageJson(id: id, body: body, at: DateTime.utc(2026, 10, 30, 10, minute)),
      );
      final merged = mergeMessages([m('b', 2), m('a', 1)], [m('c', 3), m('b', 2, 'edited')]);
      expect(merged.map((x) => x.id), ['a', 'b', 'c']);
      expect(merged[1].body, 'edited');
    });

    test('client message IDs are unique and accepted by the API', () {
      final ids = {for (var i = 0; i < 200; i++) newClientMessageId()};
      expect(ids, hasLength(200));
      for (final id in ids) {
        expect(id, matches(RegExp(r'^[A-Za-z0-9_-]{8,64}$')));
      }
    });

    test('the inbox preview describes attachments', () {
      ChatMessage m(Map<String, Object?> j) => ChatMessage.fromJson(j);
      expect(previewOf(null), 'No messages yet');
      expect(previewOf(m(chatMessageJson(body: 'Hello'))), 'Hello');
      expect(
        previewOf(m(chatMessageJson(kind: 'DOCUMENT', body: null, attachment: attachmentJson()))),
        'PDF',
      );
      expect(
        previewOf(
          m(
            chatMessageJson(
              kind: 'DOCUMENT',
              body: 'page 2',
              attachment: attachmentJson(contentType: 'image/png', filename: 'a.png'),
            ),
          ),
        ),
        'Photo · page 2',
      );
    });

    test('"Seen" marks my newest message the other side has read', () {
      final conv = conversationJson(lawyerLastRead: 'm-2');
      final s = ChatThreadState(
        conversation: Conversation.fromJson(conv),
        messages: [
          ChatMessage.fromJson(chatMessageJson(id: 'm-1', role: 'CLIENT')),
          ChatMessage.fromJson(
            chatMessageJson(id: 'm-2', role: 'LAWYER', at: DateTime.utc(2026, 10, 30, 11)),
          ),
          ChatMessage.fromJson(
            chatMessageJson(id: 'm-3', role: 'CLIENT', at: DateTime.utc(2026, 10, 30, 12)),
          ),
        ],
      );
      expect(s.seenMessageId, 'm-1');
    });
  });

  group('chat screen', () {
    testWidgets('shows the history and sends a message with an idempotency key', (tester) async {
      final api = FakeApi();
      api.on('POST', '/conversations/cv-1/messages', (r) {
        return FakeResponse(
          201,
          ok(
            chatMessageJson(
              id: 'm-new',
              role: 'CLIENT',
              body: r.body!['body'] as String,
              clientMessageId: r.body!['client_message_id'] as String,
              at: DateTime.utc(2026, 10, 30, 11),
            ),
          ),
        );
      });
      await openChat(tester, api, messages: [chatMessageJson(body: 'Please share the agreement.')]);

      expect(find.text('Adv. Meera Iyer'), findsWidgets);
      expect(find.text('Please share the agreement.'), findsOneWidget);
      // Opening the chat marks the lawyer's message read.
      expect(api.sent('/conversations/cv-1/read').single.body, {'last_read_message_id': 'm-1'});

      await tester.enterText(byKey('composer'), '  Sending it now  ');
      await tapAndSettle(tester, byKey('send'));
      final sent = api.sent('/conversations/cv-1/messages').single.body!;
      expect(sent['kind'], 'TEXT');
      expect(sent['body'], 'Sending it now');
      expect(sent['client_message_id'], matches(RegExp(r'^[A-Za-z0-9_-]{8,64}$')));
      expect(byKey('msg-m-new'), findsOneWidget);
      expect(find.byWidgetPredicate((w) => w.key.toString().contains('pending-')), findsNothing);
      await closeChat(tester);
    });

    testWidgets('a failed send can be retried with the same client message ID', (tester) async {
      final api = FakeApi();
      var fail = true;
      api.on('POST', '/conversations/cv-1/messages', (r) {
        if (fail) return FakeResponse(503, apiError('SERVICE_UNAVAILABLE', 'Try again shortly.'));
        return FakeResponse(
          201,
          ok(
            chatMessageJson(
              id: 'm-ok',
              role: 'CLIENT',
              body: r.body!['body'] as String,
              clientMessageId: r.body!['client_message_id'] as String,
            ),
          ),
        );
      });
      await openChat(tester, api);

      await tester.enterText(byKey('composer'), 'Are you available?');
      await tapAndSettle(tester, byKey('send'));
      expect(find.textContaining('Try again shortly.'), findsOneWidget);
      final retry = find.byWidgetPredicate((w) => w.key.toString().contains('retry-'));
      expect(retry, findsOneWidget);

      fail = false;
      await tapAndSettle(tester, retry);
      final ids = api
          .sent('/conversations/cv-1/messages')
          .map((r) => r.body!['client_message_id'])
          .toSet();
      expect(ids, hasLength(1), reason: 'the retry reuses the client message ID');
      expect(byKey('msg-m-ok'), findsOneWidget);
      await closeChat(tester);
    });

    testWidgets('live messages appear and are marked read; "Seen" follows read receipts', (
      tester,
    ) async {
      final api = FakeApi();
      final server = await openChat(
        tester,
        api,
        messages: [chatMessageJson(id: 'm-1', role: 'CLIENT', body: 'Hi')],
      );
      expect(byKey('seen'), findsNothing);

      server.last.push('conversation.read', {
        'conversation_id': 'cv-1',
        'user_id': lawyerUserId,
        'last_read_message_id': 'm-1',
      });
      await tester.pumpAndSettle();
      expect(byKey('seen'), findsOneWidget);

      server.last.message(
        chatMessageJson(id: 'm-2', body: 'I have read it.', at: DateTime.utc(2026, 10, 30, 12)),
      );
      await tester.pumpAndSettle();
      expect(find.text('I have read it.'), findsOneWidget);
      expect(api.sent('/conversations/cv-1/read').last.body, {'last_read_message_id': 'm-2'});
      // A message for another conversation is ignored.
      server.last.message(chatMessageJson(id: 'm-x', conversationId: 'cv-9', body: 'elsewhere'));
      await tester.pumpAndSettle();
      expect(find.text('elsewhere'), findsNothing);
      await closeChat(tester);
    });

    testWidgets('after a reconnect it fetches what was missed', (tester) async {
      final api = FakeApi();
      final server = await openChat(tester, api, messages: [chatMessageJson(id: 'm-1')]);
      api.on('GET', '/conversations/cv-1/messages', (r) {
        if (r.query['after'] == 'm-1') {
          return FakeResponse(
            200,
            ok(
              messagePageJson([
                chatMessageJson(
                  id: 'm-2',
                  body: 'Sent while you were away',
                  at: DateTime.utc(2026, 10, 30, 12),
                ),
              ]),
            ),
          );
        }
        return FakeResponse(200, ok(messagePageJson([chatMessageJson(id: 'm-1')])));
      });

      server.last.serverClose(); // connection lost
      await tester.pump();
      await tester.pump();
      expect(byKey('reconnecting'), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(byKey('reconnecting'), findsNothing);
      expect(api.requests.any((r) => r.query['after'] == 'm-1'), isTrue);
      expect(find.text('Sent while you were away'), findsOneWidget);
      await closeChat(tester);
    });

    testWidgets('older messages load on request', (tester) async {
      final api = FakeApi();
      await openChat(
        tester,
        api,
        messages: [chatMessageJson(id: 'm-5', body: 'newest')],
        hasMore: true,
      );
      api.on('GET', '/conversations/cv-1/messages', (r) {
        if (r.query['before'] == 'm-5') {
          return FakeResponse(
            200,
            ok(
              messagePageJson([
                chatMessageJson(id: 'm-4', body: 'older', at: DateTime.utc(2026, 10, 30, 9)),
              ]),
            ),
          );
        }
        return FakeResponse(200, ok(messagePageJson([])));
      });
      await tapAndSettle(tester, byKey('loadOlder'));
      expect(find.text('older'), findsOneWidget);
      expect(byKey('loadOlder'), findsNothing);
      await closeChat(tester);
    });

    testWidgets('a read-only chat shows why and has no composer', (tester) async {
      final api = FakeApi();
      await openChat(
        tester,
        api,
        conversation: conversationJson(
          status: 'READ_ONLY',
          readOnlyReason: 'This booking has ended, so the chat is read-only.',
        ),
        messages: [chatMessageJson()],
      );
      expect(byKey('chatReadOnly'), findsOneWidget);
      expect(find.textContaining('This booking has ended'), findsOneWidget);
      expect(byKey('composer'), findsNothing);
      await closeChat(tester);
    });

    testWidgets('an unpaid booking explains that chat opens after payment', (tester) async {
      final api = FakeApi();
      stubClientHome(api);
      api.reply(
        'GET',
        '/bookings/bk-1/conversation',
        409,
        apiError('CHAT_NOT_AVAILABLE', 'Chat opens once the booking is paid.'),
      );
      await pumpClient(tester, api, sockets: FakeSocketServer().connect);
      await router(tester).push(tester, '/client/bookings/bk-1/chat');
      expect(byKey('chatNotAvailable'), findsOneWidget);
      await closeChat(tester);
    });

    testWidgets('an attachment is uploaded to storage, then sent by document ID', (tester) async {
      final api = FakeApi()
        ..reply(
          'POST',
          '/conversations/cv-1/attachments',
          201,
          ok({
            'document_id': 'doc-7',
            'upload': {
              'url': 'https://storage.test/private/doc-7',
              'method': 'PUT',
              'headers': {'Content-Type': 'application/pdf'},
              'expires_at': '2026-10-31T10:15:00Z',
            },
          }),
        )
        ..reply('PUT', 'https://storage.test/private/doc-7', 200, '')
        ..on(
          'POST',
          '/conversations/cv-1/messages',
          (r) => FakeResponse(
            201,
            ok(
              chatMessageJson(
                id: 'm-doc',
                role: 'CLIENT',
                kind: 'DOCUMENT',
                body: r.body!['body'] as String?,
                attachment: attachmentJson(id: 'doc-7', filename: 'lease.pdf'),
                clientMessageId: r.body!['client_message_id'] as String,
              ),
            ),
          ),
        );
      await openChat(
        tester,
        api,
        picker: () async => PickedFile(
          bytes: Uint8List.fromList([0x25, 0x50, 0x44, 0x46, 0x2D, 1, 2, 3]),
          name: 'lease.pdf',
          contentType: 'application/pdf',
        ),
      );

      await tester.enterText(byKey('composer'), 'Page 3 matters');
      await tapAndSettle(tester, byKey('attach'));
      expect(api.sent('/conversations/cv-1/attachments').single.body, {
        'content_type': 'application/pdf',
        'size_bytes': 8,
        'filename': 'lease.pdf',
      });
      final put = api.requests.singleWhere((r) => r.path == 'https://storage.test/private/doc-7');
      expect(put.authorization, isNull, reason: 'the storage upload never carries the API token');
      final send = api.sent('/conversations/cv-1/messages').single.body!;
      expect(send['kind'], 'DOCUMENT');
      expect(send['document_id'], 'doc-7');
      expect(send['body'], 'Page 3 matters');
      expect(byKey('attachment-doc-7'), findsOneWidget);
      await closeChat(tester);
    });

    testWidgets('files over 10 MB are refused before uploading', (tester) async {
      final api = FakeApi();
      await openChat(
        tester,
        api,
        picker: () async => PickedFile(
          bytes: Uint8List(10 * 1024 * 1024 + 1),
          name: 'huge.pdf',
          contentType: 'application/pdf',
        ),
      );
      await tapAndSettle(tester, byKey('attach'));
      expect(find.text('Choose a file smaller than 10 MB.'), findsOneWidget);
      expect(api.sent('/conversations/cv-1/attachments'), isEmpty);
      await closeChat(tester);
    });
  });

  group('messages inbox', () {
    testWidgets('lists conversations with unread counts and opens the chat', (tester) async {
      final api = FakeApi();
      stubClientHome(api);
      stubChat(api);
      api
        ..reply(
          'GET',
          '/conversations',
          200,
          ok(
            page([
              conversationJson(
                unread: 2,
                lastMessage: chatMessageJson(body: 'Can we move to 4 pm?'),
              ),
            ]),
          ),
        )
        ..reply('GET', '/conversations/unread', 200, ok({'conversations': 1, 'messages': 2}));
      final server = FakeSocketServer();
      await pumpClient(tester, api, sockets: server.connect);

      await router(tester).go(tester, '/client/account');
      expect(byKey('messagesBadge'), findsOneWidget);
      await tapAndSettle(tester, byKey('linkMessages'));
      expect(find.byType(MessagesScreen), findsOneWidget);
      expect(byKey('unread-cv-1'), findsOneWidget);
      expect(find.textContaining('Can we move to 4 pm?'), findsOneWidget);

      await tapAndSettle(tester, byKey('conversation-cv-1'));
      expect(find.byType(ChatScreen), findsOneWidget);
      await closeChat(tester);
    });

    testWidgets('a lawyer reaches messages from the account hub', (tester) async {
      final api = FakeApi();
      stubLawyerHome(api);
      api
        ..reply('GET', '/conversations', 200, ok(page([])))
        ..reply('GET', '/conversations/unread', 200, ok({'conversations': 0, 'messages': 0}));
      await pumpLawyer(tester, api, sockets: FakeSocketServer().connect);
      await router(tester).go(tester, '/lawyer/account');
      await tapIn(tester, byKey('linkMessages'), within: find.byType(Scaffold).last);
      expect(byKey('noConversations'), findsOneWidget);
      await router(tester).go(tester, '/lawyer');
      await tester.pump(const Duration(seconds: 1));
    });
  });
}

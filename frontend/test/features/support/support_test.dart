import 'dart:typed_data';
import 'dart:ui' show Size;

import 'package:flutter_test/flutter_test.dart';
import 'package:legal_advisory/core/auth/user_role.dart';
import 'package:legal_advisory/core/files/attachment_picker.dart';
import 'package:legal_advisory/core/files/picked_file.dart';
import 'package:legal_advisory/features/notifications/application/deep_links.dart';
import 'package:legal_advisory/features/support/data/support_models.dart';

import '../../helpers/client_fixtures.dart';
import '../../helpers/fake_api.dart';
import '../../helpers/lawyer_fixtures.dart';
import '../../helpers/widget_helpers.dart';

// Fixtures shaped like the API schemas (backend/api/openapi.yaml, tag Support).

Map<String, Object?> ticketJson({
  String id = 't-1',
  String status = 'OPEN',
  bool dispute = false,
}) => {
  'id': id,
  'reference': 'LA-ST-ABCD2345',
  'category': 'PAYMENT',
  'subject': 'Charged twice',
  'status': status,
  'booking_id': null,
  'has_dispute': dispute,
  'created_at': '2026-11-10T10:00:00Z',
  'last_activity_at': '2026-11-10T12:00:00Z',
};

Map<String, Object?> messageJson(
  String id, {
  String author = 'REQUESTER',
  String name = 'Asha',
  String body = 'My card was charged twice.',
  List<Map<String, Object?>> files = const [],
}) => {
  'id': id,
  'author_type': author,
  'author_name': name,
  'internal': false,
  'body': body,
  'attachments': files,
  'created_at': '2026-11-10T10:00:00Z',
};

Map<String, Object?> detailJson({
  String status = 'OPEN',
  List<Map<String, Object?>>? messages,
  Map<String, Object?>? dispute,
}) => {
  'ticket': ticketJson(status: status, dispute: dispute != null),
  'messages': messages ?? [messageJson('m-1')],
  'events': [
    {
      'id': 'e-1',
      'actor_type': 'REQUESTER',
      'actor_name': 'Asha',
      'action': 'CREATED',
      'from': null,
      'to': 'OPEN',
      'internal': false,
      'created_at': '2026-11-10T10:00:00Z',
    },
  ],
  'dispute': dispute,
};

Map<String, Object?> disputeJson({String status = 'OPEN', String? outcome, String? response}) => {
  'id': 'dp-1',
  'booking_id': 'bk-1',
  'ticket_id': 't-1',
  'reason': 'LAWYER_NO_SHOW',
  'description': 'The lawyer joined twenty minutes late and left after five minutes.',
  'requested_outcome': 'FULL_REFUND',
  'status': status,
  'lawyer_response': response,
  'lawyer_responded': response != null,
  'lawyer_responded_at': response == null ? null : '2026-11-11T10:00:00Z',
  'outcome': outcome,
  'refund_amount': outcome == 'REFUND_PARTIAL' ? 75000 : 0,
  'resolution': outcome == null ? null : 'Half of the consultation was lost; we refund half.',
  'created_at': '2026-11-10T10:00:00Z',
  'decided_at': outcome == null ? null : '2026-11-12T10:00:00Z',
};

PickedFile pdf() => PickedFile(
  bytes: Uint8List.fromList([0x25, 0x50, 0x44, 0x46, 0x2D, 0x20, 0x20]),
  name: 'statement.pdf',
  contentType: 'application/pdf',
);

void stubTicketUpload(FakeApi api) {
  api
    ..reply(
      'POST',
      '/support/tickets/t-1/attachments/upload-url',
      201,
      ok({
        'document_id': 'doc-1',
        'upload': {
          'url': 'https://storage.test/private/doc-1',
          'method': 'PUT',
          'headers': {'Content-Type': 'application/pdf'},
          'expires_at': '2026-11-10T10:15:00Z',
        },
      }),
    )
    ..reply('PUT', 'https://storage.test/private/doc-1', 200, '')
    ..reply(
      'POST',
      '/support/tickets/t-1/attachments/doc-1/complete',
      200,
      ok({
        'id': 'doc-1',
        'filename': 'statement.pdf',
        'content_type': 'application/pdf',
        'size_bytes': 7,
        'status': 'AVAILABLE',
      }),
    );
}

void main() {
  group('models', () {
    test('parse, tolerating values the app does not know yet', () {
      final d = TicketDetail.fromJson({
        ...detailJson(),
        'ticket': {...ticketJson(), 'status': 'ESCALATED', 'category': 'LEGAL'},
        'dispute': {...disputeJson(), 'reason': 'NEW_REASON', 'outcome': 'SOMETHING'},
      });
      expect(d.ticket.status, TicketStatus.unknown);
      expect(d.ticket.category, TicketCategory.unknown);
      expect(d.dispute!.reason, DisputeReason.unknown);
      expect(d.dispute!.outcome, DisputeOutcome.unknown);
      expect(DisputeReason.lawyerNoShow.code, 'LAWYER_NO_SHOW');
      expect(RequestedOutcome.partialRefund.code, 'PARTIAL_REFUND');
      expect(TicketCategory.lawyer.code, 'LAWYER');
    });

    test('timeline entries read as sentences', () {
      final e = TicketEvent.fromJson({
        'id': 'e',
        'actor_type': 'STAFF',
        'actor_name': 'Support team',
        'action': 'STATUS_CHANGED',
        'from': 'OPEN',
        'to': 'WAITING_FOR_USER',
        'created_at': '2026-11-10T10:00:00Z',
      });
      expect(describeTicketEvent(e), 'Support team changed the status to Waiting for you');
    });
  });

  test('support notifications open the request or the dispute', () {
    expect(
      routeForNotification('SUPPORT_UPDATE', {'ticket_id': 't-1'}, AppExperience.client),
      '/client/account/support/requests/t-1',
    );
    expect(
      routeForNotification('DISPUTE_UPDATE', {'booking_id': 'bk-1'}, AppExperience.client),
      '/client/bookings/bk-1/dispute',
    );
    expect(
      routeForNotification('DISPUTE_UPDATE', {'booking_id': 'bk-1'}, AppExperience.lawyer),
      '/lawyer/bookings/bk-1/dispute',
    );
    expect(
      routeForNotification('SUPPORT_UPDATE', {'ticket_id': '../../evil'}, AppExperience.client),
      '/client/notifications',
    );
  });

  testWidgets('a client sends a request with a file', (tester) async {
    final api = FakeApi();
    stubClientHome(api);
    stubTicketUpload(api);
    api
      ..reply('POST', '/support/tickets', 201, ok(detailJson()))
      ..reply('POST', '/support/tickets/t-1/messages', 201, ok(detailJson()))
      ..reply('GET', '/support/tickets/t-1', 200, ok(detailJson()));
    await pumpClient(
      tester,
      api,
      extra: [attachmentPickerProvider.overrideWithValue(() async => pdf())],
    );
    await router(tester).push(tester, '/client/account/support');
    await tapAndSettle(tester, byKey('contactSupport'));

    expect(buttonWithText(tester, 'Send request').enabled, isFalse);
    await tester.tap(byKey('category-PAYMENT'));
    await tester.enterText(byKey('ticketSubject'), 'Charged twice');
    await tester.enterText(
      byKey('ticketMessage'),
      '  My card was charged twice for one booking.  ',
    );
    await tapAndSettle(tester, byKey('attachFile'));
    expect(find.text('statement.pdf'), findsOneWidget);
    await tester.ensureVisible(byKey('sendTicket'));
    await tapAndSettle(tester, byKey('sendTicket'));

    expect(api.sent('/support/tickets').single.body, {
      'category': 'PAYMENT',
      'subject': 'Charged twice',
      'message': 'My card was charged twice for one booking.',
    });
    expect(api.sent('https://storage.test/private/doc-1', method: 'PUT'), hasLength(1));
    expect(api.sent('/support/tickets/t-1/messages').single.body, {
      'body': '',
      'document_ids': ['doc-1'],
    });
    // The new request opens.
    expect(find.text('LA-ST-ABCD2345'), findsOneWidget);
  });

  testWidgets('a request shows our replies as the support team and takes a reply', (tester) async {
    final api = FakeApi();
    stubClientHome(api);
    api
      ..reply(
        'GET',
        '/support/tickets/t-1',
        200,
        ok(
          detailJson(
            status: 'WAITING_FOR_USER',
            messages: [
              messageJson('m-1'),
              messageJson(
                'm-2',
                author: 'STAFF',
                name: 'Support team',
                body: 'Which card did you use?',
              ),
            ],
          ),
        ),
      )
      ..reply('POST', '/support/tickets/t-1/messages', 201, ok(detailJson()));
    await pumpClient(tester, api);
    await router(tester).push(tester, '/client/account/support/requests/t-1');

    expect(byKey('waitingForYou'), findsOneWidget);
    expect(find.textContaining('Support team ·'), findsOneWidget);
    expect(find.textContaining('You ·'), findsOneWidget);
    await tester.enterText(byKey('ticketReply'), 'The one ending in 4242.');
    await tapAndSettle(tester, byKey('sendReply'));
    expect(api.sent('/support/tickets/t-1/messages').single.body, {
      'body': 'The one ending in 4242.',
      'document_ids': <String>[],
    });
  });

  testWidgets('a closed request cannot be replied to', (tester) async {
    final api = FakeApi();
    stubClientHome(api);
    api.reply('GET', '/support/tickets/t-1', 200, ok(detailJson(status: 'CLOSED')));
    await pumpClient(tester, api);
    await router(tester).push(tester, '/client/account/support/requests/t-1');
    expect(byKey('ticketClosed'), findsOneWidget);
    expect(byKey('ticketReply'), findsNothing);
    expect(byKey('ticketMenu'), findsNothing);
  });

  testWidgets('a client disputes a booking and follows it', (tester) async {
    tester.view
      ..physicalSize = const Size(800, 2400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api = FakeApi();
    stubClientHome(api);
    var opened = false;
    api
      ..on(
        'GET',
        '/bookings/bk-1/dispute',
        (_) => FakeResponse(
          200,
          ok(
            opened
                ? {'dispute': disputeJson(), 'can_dispute': false, 'reason': ''}
                : {'dispute': null, 'can_dispute': true, 'reason': ''},
          ),
        ),
      )
      ..on('POST', '/bookings/bk-1/dispute', (_) {
        opened = true;
        return FakeResponse(201, ok(disputeJson()));
      });
    await pumpClient(tester, api);
    await router(tester).push(tester, '/client/bookings/bk-1/dispute');

    await tester.tap(byKey('reason-LAWYER_NO_SHOW'));
    await tester.enterText(byKey('disputeDescription'), 'Too short');
    await tester.pump();
    expect(buttonWithText(tester, 'Send dispute').enabled, isFalse);
    await tester.enterText(
      byKey('disputeDescription'),
      'The lawyer joined twenty minutes late and left after five minutes.',
    );
    await tester.ensureVisible(byKey('outcome-FULL_REFUND'));
    await tester.tap(byKey('outcome-FULL_REFUND'));
    await tester.pump();
    await tester.ensureVisible(byKey('submitDispute'));
    expect(buttonWithText(tester, 'Send dispute').enabled, isTrue);
    await tapAndSettle(tester, byKey('submitDispute'));

    expect(api.sent('/bookings/bk-1/dispute').single.body, {
      'reason': 'LAWYER_NO_SHOW',
      'description': 'The lawyer joined twenty minutes late and left after five minutes.',
      'requested_outcome': 'FULL_REFUND',
    });
    expect(find.text('Received'), findsOneWidget);
    expect(byKey('openDisputeTicket'), findsOneWidget);
    expect(byKey('withdrawDispute'), findsOneWidget);
  });

  testWidgets('the client sees the decision', (tester) async {
    final api = FakeApi();
    stubClientHome(api);
    api.reply(
      'GET',
      '/bookings/bk-1/dispute',
      200,
      ok({
        'dispute': disputeJson(status: 'RESOLVED', outcome: 'REFUND_PARTIAL'),
        'can_dispute': false,
        'reason': '',
      }),
    );
    await pumpClient(tester, api);
    await router(tester).push(tester, '/client/bookings/bk-1/dispute');
    expect(byKey('disputeDecision'), findsOneWidget);
    expect(find.textContaining('Partial refund of'), findsOneWidget);
    expect(find.textContaining('we refund half'), findsOneWidget);
    expect(byKey('withdrawDispute'), findsNothing);
  });

  testWidgets("a lawyer answers a dispute once and sees the client's claim", (tester) async {
    final api = FakeApi();
    stubLawyerHome(api);
    var answered = false;
    api
      ..on(
        'GET',
        '/bookings/bk-1/dispute',
        (_) => FakeResponse(
          200,
          ok({
            'dispute': disputeJson(
              response: answered ? 'My connection dropped; I offered to reschedule.' : null,
            )..remove('ticket_id'),
            'can_dispute': false,
            'reason': '',
          }),
        ),
      )
      ..on('POST', '/bookings/bk-1/dispute/response', (_) {
        answered = true;
        return FakeResponse(
          200,
          ok(disputeJson(response: 'My connection dropped; I offered to reschedule.')),
        );
      });
    await pumpLawyer(tester, api);
    await router(tester).push(tester, '/lawyer/bookings/bk-1/dispute');

    expect(find.textContaining('twenty minutes late'), findsOneWidget);
    await tester.enterText(
      byKey('lawyerStatement'),
      'My connection dropped; I offered to reschedule.',
    );
    await tester.pump();
    await tester.ensureVisible(byKey('sendStatement'));
    await tapAndSettle(tester, byKey('sendStatement'));
    expect(api.sent('/bookings/bk-1/dispute/response').single.body, {
      'statement': 'My connection dropped; I offered to reschedule.',
    });
    expect(byKey('lawyerStatement'), findsNothing);
    expect(find.text('Your response'), findsOneWidget);
  });
}

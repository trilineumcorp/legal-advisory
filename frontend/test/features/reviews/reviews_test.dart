import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legal_advisory/features/lawyers/data/lawyer_models.dart';
import 'package:legal_advisory/features/reviews/data/review_models.dart';

import '../../helpers/client_fixtures.dart';
import '../../helpers/fake_api.dart';
import '../../helpers/lawyer_fixtures.dart';
import '../../helpers/widget_helpers.dart';

// Fixtures shaped like the API schemas in backend/api/openapi.yaml.

Map<String, Object?> ownReviewJson({
  String status = 'VISIBLE',
  bool canEdit = true,
  int rating = 4,
  String? comment = 'Clear advice.',
}) => {
  'id': 'r-1',
  'booking_id': 'bk-1',
  'rating': rating,
  'professionalism': 5,
  'communication': 4,
  'timeliness': 3,
  'comment': comment,
  'status': status,
  'can_edit': canEdit,
  'editable_until': '2026-11-08T10:00:00Z',
  'edited_at': null,
  'created_at': '2026-11-01T10:00:00Z',
};

Map<String, Object?> stateJson({
  Map<String, Object?>? review,
  bool canReview = false,
  String? blocked,
}) => {
  'review': review,
  'can_review': canReview,
  'blocked_reason': blocked,
  'review_until': canReview ? '2026-12-01T10:00:00Z' : null,
};

Map<String, Object?> summaryJson() => {
  'average': 4.5,
  'count': 2,
  'distribution': {'1': 0, '2': 0, '3': 0, '4': 1, '5': 1},
  'aspects': {'professionalism': 4.5, 'communication': 4.0, 'timeliness': 3.5},
};

Future<void> openForm(WidgetTester tester, FakeApi api, Map<String, Object?> state) async {
  // Tall enough for the whole form, so its lazily built list holds every field.
  tester.view
    ..physicalSize = const Size(800, 2400)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  stubClientHome(api);
  api.reply('GET', '/bookings/bk-1/review', 200, ok(state));
  await pumpClient(tester, api);
  await router(tester).push(tester, '/client/bookings/bk-1/review');
}

Future<void> rateAll(WidgetTester tester) async {
  for (final f in ['overall', 'professionalism', 'communication', 'timeliness']) {
    await tester.tap(byKey('star-$f-4'));
    await tester.pump();
  }
}

bool submitEnabled(WidgetTester tester) =>
    tester.widget<ButtonStyleButton>(byKey('submitReview')).enabled;

void main() {
  group('models', () {
    test('parse, tolerating values the app does not know yet', () {
      final s = BookingReview.fromJson(
        stateJson(
          review: ownReviewJson(status: 'SOMETHING_NEW'),
          blocked: 'ANOTHER_REASON',
        ),
      );
      expect(s.review!.status, ReviewStatus.unknown);
      expect(s.blockedReason, ReviewBlocked.unknown);
    });

    test('a summary without aspects still parses', () {
      final s = ReviewSummary.fromJson({
        'average': 4.0,
        'count': 1,
        'distribution': <String, int>{},
      });
      expect(s.aspects.professionalism, isNull);
    });
  });

  group('writing a review', () {
    testWidgets('all four ratings are needed; the request carries no parties', (tester) async {
      final api = FakeApi();
      await openForm(tester, api, stateJson(canReview: true));
      api
        ..reply('POST', '/bookings/bk-1/review', 201, ok(ownReviewJson()))
        ..reply('GET', '/bookings/bk-1', 200, ok(bookingJson(id: 'bk-1', status: 'COMPLETED')));

      expect(submitEnabled(tester), isFalse);
      await tester.tap(byKey('star-overall-4'));
      await tester.pump();
      expect(submitEnabled(tester), isFalse);
      await rateAll(tester);
      expect(submitEnabled(tester), isTrue);
      await tester.enterText(byKey('reviewComment'), '  Clear advice.  ');
      await tester.ensureVisible(byKey('submitReview'));
      await tapAndSettle(tester, byKey('submitReview'));

      final body = api.sent('/bookings/bk-1/review', method: 'POST').single.body as Map;
      expect(body, {
        'rating': 4,
        'professionalism': 4,
        'communication': 4,
        'timeliness': 4,
        'comment': 'Clear advice.',
      });
      expect(find.text('Thank you for your review.'), findsOneWidget);
    });

    testWidgets('no comment is sent when it is blank', (tester) async {
      final api = FakeApi();
      await openForm(tester, api, stateJson(canReview: true));
      api.reply('POST', '/bookings/bk-1/review', 201, ok(ownReviewJson(comment: null)));
      await rateAll(tester);
      await tester.ensureVisible(byKey('submitReview'));
      await tapAndSettle(tester, byKey('submitReview'));
      final body = api.sent('/bookings/bk-1/review', method: 'POST').single.body as Map;
      expect(body.containsKey('comment'), isFalse);
    });

    testWidgets('a review written elsewhere replaces the form with the review', (tester) async {
      final api = FakeApi();
      await openForm(tester, api, stateJson(canReview: true));
      api.reply(
        'POST',
        '/bookings/bk-1/review',
        409,
        apiError('REVIEW_EXISTS', 'You have already reviewed this consultation.'),
      );
      await rateAll(tester);
      api.reply(
        'GET',
        '/bookings/bk-1/review',
        200,
        ok(stateJson(review: ownReviewJson(canEdit: false))),
      );
      await tester.ensureVisible(byKey('submitReview'));
      await tapAndSettle(tester, byKey('submitReview'));
      expect(byKey('reviewReadOnly'), findsOneWidget);
      expect(find.text('Clear advice.'), findsOneWidget);
    });

    testWidgets('a field error is shown on the comment', (tester) async {
      final api = FakeApi();
      await openForm(tester, api, stateJson(canReview: true));
      api.reply(
        'POST',
        '/bookings/bk-1/review',
        422,
        apiError(
          'VALIDATION_FAILED',
          'Check the form.',
          fields: [
            {'field': 'comment', 'code': 'max', 'message': 'must be at most 2000 characters'},
          ],
        ),
      );
      await rateAll(tester);
      await tester.ensureVisible(byKey('submitReview'));
      await tapAndSettle(tester, byKey('submitReview'));
      expect(byKey('reviewError'), findsOneWidget);
      expect(find.textContaining('2000'), findsWidgets);
    });

    testWidgets('offline keeps what was entered', (tester) async {
      final api = FakeApi();
      await openForm(tester, api, stateJson(canReview: true));
      await rateAll(tester);
      await tester.enterText(byKey('reviewComment'), 'Keep me');
      api.offline = true;
      await tester.ensureVisible(byKey('submitReview'));
      await tapAndSettle(tester, byKey('submitReview'));
      expect(byKey('reviewError'), findsOneWidget);
      expect(find.text('Keep me'), findsOneWidget);
      expect(submitEnabled(tester), isTrue);
    });
  });

  group('states', () {
    testWidgets('not completed', (tester) async {
      await openForm(tester, FakeApi(), stateJson(blocked: 'NOT_COMPLETED'));
      expect(byKey('reviewNotYet'), findsOneWidget);
      expect(byKey('submitReview'), findsNothing);
    });

    testWidgets('window closed', (tester) async {
      await openForm(tester, FakeApi(), stateJson(blocked: 'WINDOW_CLOSED'));
      expect(byKey('reviewWindowClosed'), findsOneWidget);
    });

    testWidgets('hidden pending review is explained and cannot be edited', (tester) async {
      await openForm(
        tester,
        FakeApi(),
        stateJson(review: ownReviewJson(status: 'HIDDEN_PENDING_REVIEW', canEdit: false)),
      );
      expect(find.text('Being checked'), findsOneWidget);
      expect(byKey('submitReview'), findsNothing);
    });

    testWidgets('removed by moderators', (tester) async {
      await openForm(
        tester,
        FakeApi(),
        stateJson(review: ownReviewJson(status: 'HIDDEN', canEdit: false)),
      );
      expect(find.text('Removed by moderators'), findsOneWidget);
    });

    testWidgets('editing sends the changes to the review', (tester) async {
      final api = FakeApi();
      await openForm(tester, api, stateJson(review: ownReviewJson()));
      api.reply('PATCH', '/reviews/r-1', 200, ok(ownReviewJson(rating: 2)));
      expect(find.text('Clear advice.'), findsOneWidget);
      await tester.tap(byKey('star-overall-2'));
      await tester.pump();
      await tester.enterText(byKey('reviewComment'), '');
      await tester.ensureVisible(byKey('submitReview'));
      await tapAndSettle(tester, byKey('submitReview'));
      final body = api.sent('/reviews/r-1', method: 'PATCH').single.body as Map;
      expect(body['rating'], 2);
      expect(body['professionalism'], 5);
      expect(body['comment'], '');
      expect(find.text('Review updated.'), findsOneWidget);
    });

    testWidgets('a reported review shows the server reason for refusing an edit', (tester) async {
      final api = FakeApi();
      await openForm(tester, api, stateJson(review: ownReviewJson()));
      api.reply(
        'PATCH',
        '/reviews/r-1',
        409,
        apiError('REVIEW_NOT_EDITABLE', 'This review is being moderated and cannot be edited.'),
      );
      await tester.ensureVisible(byKey('submitReview'));
      await tapAndSettle(tester, byKey('submitReview'));
      expect(find.textContaining('being moderated'), findsOneWidget);
    });
  });

  group('booking details', () {
    Future<void> open(WidgetTester tester, FakeApi api, Map<String, Object?> state) async {
      stubClientHome(api);
      api
        ..reply('GET', '/bookings/bk-1', 200, ok(bookingJson(id: 'bk-1', status: 'COMPLETED')))
        ..reply('GET', '/bookings/bk-1/review', 200, ok(state));
      await pumpClient(tester, api);
      await router(tester).push(tester, '/client/bookings/bk-1');
    }

    testWidgets('offers a review of a completed booking', (tester) async {
      await open(tester, FakeApi(), stateJson(canReview: true));
      expect(find.text('Rate your consultation'), findsOneWidget);
    });

    testWidgets('shows the rating already given', (tester) async {
      await open(tester, FakeApi(), stateJson(review: ownReviewJson()));
      expect(find.text('You rated this 4 out of 5'), findsOneWidget);
    });

    testWidgets('offers nothing after the window', (tester) async {
      await open(tester, FakeApi(), stateJson(blocked: 'WINDOW_CLOSED'));
      expect(byKey('bookingReview'), findsNothing);
    });

    testWidgets('a failed check does not break the booking screen', (tester) async {
      final api = FakeApi();
      stubClientHome(api);
      api
        ..reply('GET', '/bookings/bk-1', 200, ok(bookingJson(id: 'bk-1', status: 'COMPLETED')))
        ..reply('GET', '/bookings/bk-1/review', 500, apiError('INTERNAL_ERROR', 'boom'));
      await pumpClient(tester, api);
      await router(tester).push(tester, '/client/bookings/bk-1');
      expect(byKey('bookingReview'), findsNothing);
      expect(find.text('Consultation completed'), findsOneWidget);
    });
  });

  group('public reviews', () {
    Future<void> open(WidgetTester tester, FakeApi api) async {
      stubClientHome(api);
      api.reply(
        'GET',
        '/lawyers/l-1/reviews',
        200,
        ok({
          ...page([
            {
              ...reviewJson('r-1'),
              'edited': true,
              'professionalism': 5,
              'communication': 4,
              'timeliness': 3,
            },
          ]),
          'summary': summaryJson(),
        }),
      );
      await pumpClient(tester, api);
      await router(tester).push(tester, '/client/lawyers/l-1/reviews');
    }

    testWidgets('show aspects and the edited mark, never the reviewer', (tester) async {
      await open(tester, FakeApi());
      expect(find.text('Professionalism'), findsOneWidget);
      expect(find.text('Timeliness'), findsOneWidget);
      expect(find.text('Professionalism 5 · Communication 4 · Timeliness 3'), findsOneWidget);
      expect(find.textContaining('Edited'), findsOneWidget);
      expect(find.text('Verified client'), findsOneWidget);
    });

    testWidgets('a client reports with a reason', (tester) async {
      final api = FakeApi();
      await open(tester, api);
      api.reply('POST', '/reviews/r-1/reports', 201, ok({'status': 'RECEIVED'}));
      await tapAndSettle(tester, byKey('reportReview-r-1'));
      expect(tester.widget<ButtonStyleButton>(byKey('submitReport')).enabled, isFalse);
      await tapAndSettle(tester, byKey('reportReason-ABUSIVE'));
      await tester.enterText(byKey('reportDetails'), ' Insulting ');
      await tester.pump();
      await tapAndSettle(tester, byKey('submitReport'));
      final body = api.sent('/reviews/r-1/reports', method: 'POST').single.body as Map;
      expect(body, {'reason_code': 'ABUSIVE', 'details': 'Insulting'});
      expect(find.textContaining('Our team will review'), findsOneWidget);
    });

    testWidgets('the server refusing a report is explained', (tester) async {
      final api = FakeApi();
      await open(tester, api);
      api.reply(
        'POST',
        '/reviews/r-1/reports',
        403,
        apiError('FORBIDDEN', 'You can report reviews after completing a consultation.'),
      );
      await tapAndSettle(tester, byKey('reportReview-r-1'));
      await tapAndSettle(tester, byKey('reportReason-SPAM'));
      await tapAndSettle(tester, byKey('submitReport'));
      expect(find.textContaining('after completing a consultation'), findsOneWidget);
    });
  });

  testWidgets('a lawyer can report reviews of themselves', (tester) async {
    final api = FakeApi();
    stubLawyerHome(api);
    api
      ..reply('GET', '/lawyer/profile', 200, ok(ownProfileJson()))
      ..reply(
        'GET',
        '/lawyers/lw-1/reviews',
        200,
        ok({
          ...page([reviewJson('r-9')]),
          'summary': summaryJson(),
        }),
      );
    await pumpLawyer(tester, api);
    await router(tester).push(tester, '/lawyer/reviews');
    expect(byKey('reportReview-r-9'), findsOneWidget);
  });
}

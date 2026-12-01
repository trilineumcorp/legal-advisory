import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legal_advisory/core/format/formatters.dart';
import 'package:legal_advisory/features/home/presentation/client_home_screen.dart';
import 'package:legal_advisory/features/home/presentation/lawyer_home_screen.dart';
import 'package:legal_advisory/features/lawyer/data/lawyer_account_models.dart';
import 'package:legal_advisory/features/lawyer/presentation/lawyer_bookings_screens.dart';
import 'package:legal_advisory/features/lawyer/presentation/verification_screens.dart';

import '../../helpers/client_fixtures.dart' show page;
import '../../helpers/fake_api.dart';
import '../../helpers/lawyer_fixtures.dart';
import '../../helpers/widget_helpers.dart';

void main() {
  group('routing', () {
    testWidgets('a lawyer lands on the dashboard and cannot open client pages', (tester) async {
      final api = FakeApi();
      stubLawyerHome(api);
      await pumpLawyer(tester, api);
      expect(find.byType(LawyerHomeScreen), findsOneWidget);

      await router(tester).go(tester, '/');
      expect(find.byType(ClientHomeScreen), findsNothing);
      expect(find.byType(LawyerHomeScreen), findsOneWidget);
    });
  });

  group('dashboard before approval', () {
    testWidgets('shows verification progress and the steps left, and no bookings', (tester) async {
      final api = FakeApi();
      stubLawyerHome(
        api,
        status: 'DRAFT',
        onboarding: onboardingJson(done: {'PERSONAL', 'PROFESSIONAL', 'BAR_ENROLMENT'}),
      );
      await pumpLawyer(tester, api);

      expect(tester.widget<Text>(byKey('verificationLabel')).data, 'Not submitted');
      final progress = tester.widget<LinearProgressIndicator>(byKey('onboardingProgress'));
      expect(progress.value, closeTo(0.25, 1e-9));
      expect(find.text('3 of 12 steps'), findsOneWidget);
      expect(
        find.descendant(of: byKey('onboardingTodo'), matching: find.text('Practice areas')),
        findsOneWidget,
      );
      expect(find.text('Continue: Practice areas'), findsOneWidget);
      expect(byKey('availableBalance'), findsNothing);

      // The bookings and earnings tabs stay closed until approval.
      await router(tester).go(tester, '/lawyer/bookings');
      expect(byKey('approvalGate'), findsOneWidget);
      await router(tester).go(tester, '/lawyer/earnings');
      expect(byKey('approvalGate'), findsOneWidget);
      expect(api.sent('/bookings', method: 'GET'), isEmpty);
      expect(api.sent('/lawyer/earnings', method: 'GET'), isEmpty);
    });

    testWidgets('a lawyer in review sees the status without a submit action', (tester) async {
      final api = FakeApi();
      stubLawyerHome(api, status: 'UNDER_REVIEW');
      await pumpLawyer(tester, api);
      expect(tester.widget<Text>(byKey('verificationLabel')).data, 'Under review');
      expect(byKey('continueOnboarding'), findsNothing);
      expect(find.text('View verification'), findsOneWidget);
      expect(byKey('onboardingTodo'), findsNothing);
    });

    testWidgets('the reviewer reason is shown when more information is needed', (tester) async {
      final api = FakeApi();
      stubLawyerHome(
        api,
        status: 'MORE_INFORMATION_REQUIRED',
        onboarding: onboardingJson(
          status: 'MORE_INFORMATION_REQUIRED',
          canSubmit: true,
          decision: {
            'attempt_no': 1,
            'status': 'MORE_INFORMATION_REQUIRED',
            'reason': 'Upload a clearer ID card',
            'decided_at': '2026-10-05T10:00:00Z',
          },
        ),
      );
      await pumpLawyer(tester, api);
      expect(find.textContaining('Upload a clearer ID card'), findsOneWidget);
      expect(find.text('Submit for verification'), findsOneWidget);
    });
  });

  group('dashboard when approved', () {
    testWidgets('shows balances, pending actions and opens a request', (tester) async {
      final api = FakeApi();
      stubLawyerHome(
        api,
        bookings: [lawyerBookingJson()],
        earnings: earningsJson(available: 127500, pending: 255000),
      );
      api.reply('GET', '/bookings/bk-1', 200, ok(lawyerBookingJson()));
      await pumpLawyer(tester, api);

      expect(
        find.descendant(of: byKey('availableBalance'), matching: find.text(Fmt.money(127500))),
        findsOneWidget,
      );
      expect(
        find.descendant(of: byKey('pendingBalance'), matching: find.text(Fmt.money(255000))),
        findsOneWidget,
      );
      expect(byKey('pendingActions'), findsOneWidget);
      expect(find.text('New booking from Ravi Kumar'), findsOneWidget);
      expect(byKey('approvalGate'), findsNothing);

      // Only paid statuses are asked for; unpaid holds never reach the lawyer.
      for (final r in api.sent('/bookings', method: 'GET')) {
        expect(r.query['status'], isNot(contains('PENDING')));
      }

      await tapIn(tester, byKey('action-bk-1'), within: find.byType(LawyerHomeScreen));
      expect(find.byType(LawyerBookingDetailsScreen), findsOneWidget);
      expect(find.text('Ravi Kumar'), findsWidgets);
    });

    testWidgets('nothing waiting shows an empty pending actions state', (tester) async {
      final api = FakeApi();
      stubLawyerHome(api);
      await pumpLawyer(tester, api);
      await scrollTo(tester, byKey('noPendingActions'), within: find.byType(LawyerHomeScreen));
      expect(byKey('noPendingActions'), findsOneWidget);
    });
  });

  group('booking details', () {
    Future<FakeApi> open(WidgetTester tester, Map<String, Object?> booking) async {
      final api = FakeApi();
      stubLawyerHome(api);
      api.reply('GET', '/bookings/bk-1', 200, ok(booking));
      await pumpLawyer(tester, api);
      await router(tester).push(tester, '/lawyer/bookings/bk-1');
      return api;
    }

    testWidgets('accepting a booking calls the server and shows the new state', (tester) async {
      final api = await open(tester, lawyerBookingJson());
      api.on('POST', '/bookings/bk-1/accept', (_) {
        final accepted = lawyerBookingJson(status: 'ACCEPTED', actions: ['cancel', 'reschedule']);
        api.reply('GET', '/bookings/bk-1', 200, ok(accepted));
        return FakeResponse(200, ok(accepted));
      });

      await tapAndSettle(tester, byKey('acceptBooking'));
      expect(api.sent('/bookings/bk-1/accept'), hasLength(1));
      expect(find.text('Booking accepted'), findsOneWidget);
      expect(byKey('acceptBooking'), findsNothing);
      expect(byKey('rejectBooking'), findsNothing);
    });

    testWidgets('declining needs a reason, which is sent to the server', (tester) async {
      final api = await open(tester, lawyerBookingJson());
      api.reply(
        'POST',
        '/bookings/bk-1/reject',
        200,
        ok(lawyerBookingJson(status: 'REJECTED', actions: [])),
      );

      await tapAndSettle(tester, byKey('rejectBooking'));
      await tester.enterText(byKey('reasonField'), 'no');
      await tester.pump();
      expect(tester.widget<FilledButton>(byKey('confirmReason')).onPressed, isNull);

      await tester.enterText(byKey('reasonField'), '  Conflict of interest  ');
      await tester.pump();
      await tapAndSettle(tester, byKey('confirmReason'));
      expect(api.sent('/bookings/bk-1/reject').single.body, {'reason': 'Conflict of interest'});
      expect(find.text('Booking declined'), findsOneWidget);
    });

    testWidgets('only the actions the server allows are offered', (tester) async {
      await open(tester, lawyerBookingJson(status: 'ACCEPTED', actions: ['start']));
      expect(byKey('startConsultation'), findsOneWidget);
      expect(byKey('acceptBooking'), findsNothing);
      expect(byKey('completeConsultation'), findsNothing);
      expect(byKey('lawyerCancel'), findsNothing);
    });

    testWidgets('a failed action shows the server message and keeps the booking', (tester) async {
      final api = await open(tester, lawyerBookingJson());
      api.reply(
        'POST',
        '/bookings/bk-1/accept',
        409,
        apiError('INVALID_STATE', 'This booking can no longer be accepted.'),
      );
      await tapAndSettle(tester, byKey('acceptBooking'));
      expect(find.text('This booking can no longer be accepted.'), findsOneWidget);
      expect(api.sent('/bookings/bk-1', method: 'GET').length, greaterThanOrEqualTo(2));
    });
  });

  group('profile and services', () {
    testWidgets('saving personal details sends the section to the server', (tester) async {
      final api = FakeApi();
      stubLawyerHome(
        api,
        status: 'DRAFT',
        onboarding: onboardingJson(done: {}),
      );
      api.on(
        'PUT',
        '/lawyer/profile/personal',
        (_) => FakeResponse(200, ok(ownProfileJson(status: 'DRAFT'))),
      );
      await pumpLawyer(tester, api);
      await router(tester).push(tester, '/lawyer/profile/personal');

      await tester.enterText(byKey('displayName'), '  Adv. Meera R. Iyer ');
      await tapAndSettle(tester, byKey('saveSection'));
      expect(api.sent('/lawyer/profile/personal', method: 'PUT').single.body, {
        'display_name': 'Adv. Meera R. Iyer',
        'gender': 'FEMALE',
      });
    });

    testWidgets('a section in review is locked', (tester) async {
      final api = FakeApi();
      stubLawyerHome(api, status: 'UNDER_REVIEW');
      await pumpLawyer(tester, api);
      await router(tester).push(tester, '/lawyer/profile/personal');
      expect(byKey('editLocked'), findsOneWidget);
    });

    testWidgets('server field errors appear on the form', (tester) async {
      final api = FakeApi();
      stubLawyerHome(
        api,
        status: 'DRAFT',
        onboarding: onboardingJson(done: {}),
      );
      api.reply(
        'PUT',
        '/lawyer/profile/personal',
        422,
        apiError(
          'VALIDATION_FAILED',
          'Check the highlighted fields.',
          fields: [
            {'field': 'display_name', 'code': 'invalid', 'message': 'Use your name as enrolled.'},
          ],
        ),
      );
      await pumpLawyer(tester, api);
      await router(tester).push(tester, '/lawyer/profile/personal');
      await tester.enterText(byKey('displayName'), 'Meera');
      await tapAndSettle(tester, byKey('saveSection'));
      expect(find.text('Use your name as enrolled.'), findsOneWidget);
    });

    testWidgets('adding a service previews the server price and sends the fee in paise', (
      tester,
    ) async {
      final api = FakeApi();
      stubLawyerHome(api);
      api
        ..reply('GET', '/lawyer/services', 200, ok({'items': <Object?>[]}))
        ..reply(
          'GET',
          '/services',
          200,
          ok({
            'items': [
              {
                'id': 'ls-1',
                'category_id': 'c1',
                'slug': 'family-law-consultation',
                'name': 'Family law consultation',
                'description': null,
                'allowed_modes': ['VIDEO', 'IN_PERSON'],
                'allowed_durations': [30, 60],
                'min_price': {'amount': 29900, 'currency': 'INR'},
                'max_price': {'amount': 2500000, 'currency': 'INR'},
              },
            ],
          }),
        )
        ..reply(
          'POST',
          '/lawyer/pricing/preview',
          200,
          ok({
            'consultation_fee': 120000,
            'platform_fee': 5000,
            'tax': 900,
            'total': 125900,
            'currency': 'INR',
            'commission_rate_bps': 1500,
            'commission': 18000,
            'lawyer_earnings': 102000,
          }),
        )
        ..on('POST', '/lawyer/services', (r) {
          api.reply(
            'GET',
            '/lawyer/services',
            200,
            ok({
              'items': [ownServiceJson()],
            }),
          );
          return FakeResponse(201, ok(ownServiceJson()));
        });
      await pumpLawyer(tester, api);
      await router(tester).push(tester, '/lawyer/services');

      await tapAndSettle(tester, byKey('addService'));
      await tapAndSettle(tester, byKey('template'));
      await tapAndSettle(tester, find.text('Family law consultation').last);
      // In-person is allowed by the service but not offered by this lawyer.
      expect(byKey('svc-mode-IN_PERSON'), findsNothing);
      await tapAndSettle(tester, byKey('svc-mode-VIDEO'));
      await tapAndSettle(tester, byKey('svc-duration-30'));
      await tester.enterText(byKey('serviceFee'), '1200');
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();

      expect(api.sent('/lawyer/pricing/preview').last.body, {
        'price_amount': 120000,
        'legal_service_id': 'ls-1',
      });
      expect(byKey('pricePreview'), findsOneWidget);
      expect(find.text(Fmt.money(102000)), findsOneWidget);

      await tapAndSettle(tester, byKey('saveSection'));
      final body = api.sent('/lawyer/services').single.body!;
      expect(body['legal_service_id'], 'ls-1');
      expect(body['mode'], 'VIDEO');
      expect(body['duration_minutes'], 30);
      expect(body['price_amount'], 120000);
      expect(byKey('own-service-osv-1'), findsOneWidget);
    });
  });

  group('availability', () {
    testWidgets('adding weekly hours posts the rule', (tester) async {
      final api = FakeApi();
      stubLawyerHome(api);
      api
        ..reply('GET', '/lawyer/availability', 200, ok(availabilityConfigJson()))
        ..reply('POST', '/lawyer/availability/rules', 201, ok({'id': 'r-2'}));
      await pumpLawyer(tester, api);
      await router(tester).push(tester, '/lawyer/availability');

      await tapAndSettle(tester, byKey('addHours-2'));
      await tapAndSettle(tester, byKey('rangeSave'));
      final body = api.sent('/lawyer/availability/rules').single.body!;
      expect(body['weekday'], 2);
      expect(body['start'], isA<String>());
      expect(body['end'], isA<String>());
      expect((body['start']! as String).compareTo(body['end']! as String), lessThan(0));
    });
  });

  group('verification', () {
    testWidgets('submitting requires the declaration', (tester) async {
      final api = FakeApi();
      stubLawyerHome(api, status: 'DRAFT', onboarding: onboardingJson(canSubmit: true));
      api
        ..reply('GET', '/lawyer/verification', 200, ok({'verification_status': 'DRAFT'}))
        ..reply('POST', '/lawyer/verification/submit', 202, ok({}));
      await pumpLawyer(tester, api);
      await router(tester).push(tester, '/lawyer/verification');

      await scrollTo(tester, byKey('submitVerification'), within: find.byType(VerificationScreen));
      expect(enabled(tester, 'submitVerification'), isFalse);
      await tapAndSettle(tester, byKey('declaration'));
      await tapAndSettle(tester, byKey('submitVerification'));
      expect(api.sent('/lawyer/verification/submit').single.body, {'declaration': true});
    });

    testWidgets('an incomplete profile cannot be submitted', (tester) async {
      final api = FakeApi();
      stubLawyerHome(
        api,
        status: 'DRAFT',
        onboarding: onboardingJson(done: {'PERSONAL'}),
      );
      api.reply('GET', '/lawyer/verification', 200, ok({'verification_status': 'DRAFT'}));
      await pumpLawyer(tester, api);
      await router(tester).push(tester, '/lawyer/verification');
      expect(byKey('cannotSubmit'), findsOneWidget);
      expect(byKey('submitVerification'), findsNothing);
    });

    testWidgets('a picked document is uploaded through a presigned URL', (tester) async {
      final api = FakeApi();
      stubLawyerHome(
        api,
        status: 'DRAFT',
        onboarding: onboardingJson(done: {}),
      );
      api
        ..reply('GET', '/lawyer/documents', 200, ok({'items': <Object?>[]}))
        ..reply(
          'POST',
          '/lawyer/documents/upload-url',
          201,
          ok({
            'upload_id': 'up-1',
            'upload': {
              'url': 'https://storage.test/private/up-1',
              'method': 'PUT',
              'headers': {'Content-Type': 'application/pdf'},
            },
          }),
        )
        ..reply('PUT', 'https://storage.test/private/up-1', 200, '')
        ..on('POST', '/lawyer/documents/complete', (_) {
          api.reply(
            'GET',
            '/lawyer/documents',
            200,
            ok({
              'items': [documentJson()],
            }),
          );
          return FakeResponse(201, ok(documentJson()));
        });
      final picked = <DocumentType>[];
      await pumpLawyer(
        tester,
        api,
        extra: [
          documentPickerProvider.overrideWithValue((type) async {
            picked.add(type);
            return PickedFile(
              bytes: Uint8List(2048),
              name: 'enrolment.pdf',
              contentType: 'application/pdf',
            );
          }),
        ],
      );
      await router(tester).push(tester, '/lawyer/documents');

      await tapAndSettle(
        tester,
        find.descendant(of: byKey('doc-BAR_ENROLMENT_CERT'), matching: find.text('Upload')),
      );
      expect(picked, [DocumentType.barEnrolmentCert]);
      expect(api.sent('/lawyer/documents/complete').single.body, {'upload_id': 'up-1'});
      expect(
        api.requests
            .where((r) => r.path == 'https://storage.test/private/up-1')
            .single
            .authorization,
        isNull,
      );
      expect(
        find.descendant(of: byKey('doc-BAR_ENROLMENT_CERT'), matching: find.text('enrolment.pdf')),
        findsOneWidget,
      );
    });
  });

  group('earnings and other pages', () {
    testWidgets('earnings shows balances, breakdown, payouts and lines from the server', (
      tester,
    ) async {
      tester.view
        ..physicalSize = const Size(800, 2400)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final api = FakeApi();
      stubLawyerHome(
        api,
        earnings: earningsJson(
          available: 100000,
          pending: 127500,
          inPayout: 50000,
          paidOut: 200000,
          bookingAmount: 300000,
          platformFees: -45000,
          refunds: -20000,
        ),
        transactions: [
          transactionJson(),
          transactionJson(id: 'j-1:PLATFORM_FEE', type: 'PLATFORM_FEE', amount: -22500),
          transactionJson(
            id: 'j-2:ADJUSTMENT',
            type: 'ADJUSTMENT',
            amount: 5000,
            bookingId: null,
            description: 'Goodwill credit',
          ),
        ],
        payouts: [
          payoutJson(),
          payoutJson(id: 'po-2', status: 'FAILED', utr: null, failureReason: 'IFSC not found'),
        ],
      );
      await pumpLawyer(tester, api);
      await router(tester).go(tester, '/lawyer/earnings');

      expect(tester.widget<Text>(byKey('availableAmount')).data, Fmt.money(100000));
      expect(tester.widget<Text>(byKey('pendingAmount')).data, Fmt.money(127500));
      expect(tester.widget<Text>(byKey('inPayoutAmount')).data, Fmt.money(50000));
      expect(tester.widget<Text>(byKey('paidOutAmount')).data, Fmt.money(200000));
      expect(tester.widget<Text>(byKey('periodNet')).data, '+${Fmt.money(235000)}');
      expect(find.text('Refunds to clients'), findsOneWidget);
      expect(find.text('Adjustments'), findsNothing);

      expect(byKey('payout-po-1'), findsOneWidget);
      expect(find.textContaining('UTR123456789'), findsOneWidget);
      expect(find.textContaining('IFSC not found'), findsOneWidget);
      expect(byKey('transaction-j-1:BOOKING_AMOUNT'), findsOneWidget);
      expect(find.text('+${Fmt.money(150000)}'), findsOneWidget);
      expect(find.text(Fmt.money(-22500)), findsOneWidget);
      expect(find.textContaining('Goodwill credit'), findsOneWidget);

      await tapAndSettle(tester, byKey('range-week'));
      final q = api.sent('/lawyer/earnings', method: 'GET').last.query;
      expect(q.keys, containsAll(['from', 'to']));
    });

    testWidgets('transactions filter by kind', (tester) async {
      final api = FakeApi();
      stubLawyerHome(api, transactions: [transactionJson()]);
      await pumpLawyer(tester, api);
      await router(tester).push(tester, '/lawyer/transactions');
      expect(byKey('transaction-j-1:BOOKING_AMOUNT'), findsOneWidget);
      await tapAndSettle(tester, byKey('type-PAYOUT'));
      expect(api.sent('/lawyer/transactions', method: 'GET').last.query['type'], 'PAYOUT');
    });

    testWidgets('payouts list their status', (tester) async {
      final api = FakeApi();
      stubLawyerHome(api, payouts: [payoutJson(status: 'PROCESSING', utr: null)]);
      await pumpLawyer(tester, api);
      await router(tester).push(tester, '/lawyer/payouts');
      expect(find.text('Processing'), findsOneWidget);
      expect(find.textContaining('Sent to your bank'), findsOneWidget);
    });

    testWidgets('reviews wait for verification', (tester) async {
      final api = FakeApi();
      stubLawyerHome(api, status: 'SUBMITTED');
      await pumpLawyer(tester, api);
      await router(tester).push(tester, '/lawyer/reviews');
      expect(byKey('reviewsNotYet'), findsOneWidget);
      expect(api.requests.where((r) => r.path.contains('/reviews')), isEmpty);
    });

    testWidgets('notifications open the inbox', (tester) async {
      final api = FakeApi();
      stubLawyerHome(api);
      api.reply('GET', '/notifications', 200, ok(page([])));
      await pumpLawyer(tester, api);
      await router(tester).push(tester, '/lawyer/notifications');
      expect(byKey('noNotifications'), findsOneWidget);
    });

    testWidgets('lawyer settings and support stay inside the lawyer app', (tester) async {
      final api = FakeApi();
      stubLawyerHome(api);
      await pumpLawyer(tester, api);
      await router(tester).go(tester, '/lawyer/account');
      await tapIn(tester, find.text('Settings'), within: find.byType(Scaffold).last);
      expect(find.byType(LawyerHomeScreen), findsNothing);
      expect(find.text('Settings'), findsWidgets);
    });
  });
}

/// Whether the button inside the widget keyed [key] can be pressed.
bool enabled(WidgetTester tester, String key) => tester
    .widget<ButtonStyleButton>(
      find.descendant(
        of: byKey(key),
        matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
      ),
    )
    .enabled;

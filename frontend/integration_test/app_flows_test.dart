// Integration tests: the whole app (router, screens, state, repositories,
// secure-storage and preferences plugins) running on a device or emulator.
// Only the network (an in-memory API) and Cashfree checkout are scripted, so
// every step is deterministic. The backend's own end-to-end tests
// (backend/tests/e2e_test.go) cover the same scenarios against the real API.
//
//   flutter test integration_test -d <device id>
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:legal_advisory/features/auth/application/auth_flow.dart';
import 'package:legal_advisory/features/auth/presentation/otp_screen.dart';
import 'package:legal_advisory/features/auth/presentation/register_details_screen.dart';
import 'package:legal_advisory/features/bookings/presentation/booking_details_screen.dart';
import 'package:legal_advisory/features/home/presentation/client_home_screen.dart';
import 'package:legal_advisory/features/home/presentation/lawyer_home_screen.dart';
import 'package:legal_advisory/features/lawyer/presentation/verification_screens.dart';
import 'package:legal_advisory/features/lawyers/presentation/search_screen.dart';
import 'package:legal_advisory/features/payments/application/checkout_gateway.dart';
import 'package:legal_advisory/features/payments/presentation/booking_summary_screen.dart';
import 'package:legal_advisory/features/payments/presentation/payment_result_screen.dart';

import '../test/features/client/booking_flow_test.dart' as flow;
import '../test/helpers/client_fixtures.dart';
import '../test/helpers/fake_api.dart';
import '../test/helpers/lawyer_fixtures.dart';
import '../test/helpers/test_app.dart';
import '../test/helpers/widget_helpers.dart';

const _paid = CheckoutSucceeded(orderId: 'la_order_123');

Finder _input(String key) => find.descendant(of: byKey(key), matching: find.byType(EditableText));

Future<void> _type(WidgetTester tester, Finder finder, String text) async {
  await tester.ensureVisible(finder);
  await tester.enterText(finder, text);
  await tester.pump();
}

/// The server confirms the payment when the app asks it to verify.
void _confirmOnVerify(FakeApi api, flow.FlowServer server) {
  api.on('POST', '/payments/verify', (_) {
    server.booking = server.paid();
    return FakeResponse(200, ok({...orderJson(bookingId: 'bk-new'), 'status': 'CAPTURED'}));
  });
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('Scenario 1: client', () {
    testWidgets('registers, searches, books a slot, pays and sees the confirmation', (
      tester,
    ) async {
      final api = FakeApi();
      final clock = flow.TestClock();
      final server = flow.stubFlow(api, clock);
      _confirmOnVerify(api, server);
      api
        ..reply('GET', '/lawyers', 200, ok(page([lawyerJson()])))
        ..reply('POST', '/auth/otp/send', 202, ok({'expires_in': 300}))
        ..reply('POST', '/auth/otp/verify', 200, ok(verificationJson('REGISTER', token: 'vt-reg')))
        ..reply('POST', '/auth/register/client', 201, ok(authResultJson()));
      final checkout = FakeCheckout(_paid);
      await pumpApp(
        tester,
        api,
        extra: [
          checkoutGatewayProvider.overrideWithValue(checkout),
          clockProvider.overrideWithValue(clock.call),
        ],
      );

      // Registration: phone, SMS code, details and terms.
      await tapAndSettle(tester, find.text('Create an account'));
      await tapAndSettle(tester, byKey('typeClient'));
      await _type(tester, _input('phoneField'), '98765 43210');
      await tapAndSettle(tester, byKey('registerContinue'));
      expect(find.byType(OtpScreen), findsOneWidget);
      await _type(tester, byKey('otpField'), '123456');
      await tester.pumpAndSettle();
      expect(find.byType(RegisterDetailsScreen), findsOneWidget);
      await _type(tester, byKey('nameField'), 'Asha Rao');
      await _type(tester, _input('newPasswordField'), 'a long passphrase');
      await _type(tester, _input('confirmPasswordField'), 'a long passphrase');
      await tapAndSettle(tester, find.byType(Checkbox));
      await tapAndSettle(tester, byKey('registerSubmit'));
      expect(find.byType(ClientHomeScreen), findsOneWidget);
      final registration = api.sent('/auth/register/client').single.body!;
      expect(registration.containsKey('role'), isFalse, reason: 'the server decides the role');

      // Search for a lawyer and open the profile.
      await tapAndSettle(tester, byKey('homeSearch'));
      expect(find.byType(SearchScreen), findsOneWidget);
      await tester.enterText(byKey('searchField'), 'family');
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      expect(api.requests.last.query['q'], 'family');
      await tapAndSettle(tester, find.byKey(const ValueKey('lawyer-lw-1')));

      // Service, then a slot; the summary shows the server's price.
      await tapAndSettle(tester, byKey('bookLawyer'));
      await tapAndSettle(tester, find.byKey(const ValueKey('service-sv-1')));
      await tapAndSettle(tester, find.byKey(ValueKey('slot-${slotStart(1, 4).toIso8601String()}')));
      await tapAndSettle(tester, byKey('continueToSummary'));
      expect(find.byType(BookingSummaryScreen), findsOneWidget);
      expect(tester.widget<Text>(byKey('summaryTotal')).data, '₹1,559');

      // Payment through checkout, confirmed only by the server.
      await flow.pay(tester);
      await tester.pumpAndSettle();
      expect(checkout.opened.single.amount, 155900);
      expect(find.byType(PaymentResultScreen), findsOneWidget);
      expect(byKey('outcome-confirmed'), findsOneWidget);

      // The booking.
      await tapAndSettle(tester, byKey('viewBooking'));
      expect(find.byType(BookingDetailsScreen), findsOneWidget);
    });
  });

  group('Scenario 2: lawyer', () {
    testWidgets('uploads a document and submits the profile for verification', (tester) async {
      final api = FakeApi();
      stubLawyerHome(api, status: 'DRAFT', onboarding: onboardingJson(canSubmit: true));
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
        })
        ..reply('GET', '/lawyer/verification', 200, ok({'verification_status': 'DRAFT'}))
        ..reply('POST', '/lawyer/verification/submit', 202, ok({}));
      await pumpLawyer(
        tester,
        api,
        extra: [
          documentPickerProvider.overrideWithValue(
            (type) async => PickedFile(
              bytes: Uint8List(2048),
              name: 'enrolment.pdf',
              contentType: 'application/pdf',
            ),
          ),
        ],
      );
      expect(find.byType(LawyerHomeScreen), findsOneWidget);

      // Document upload: presigned URL, straight to storage, no API token sent there.
      await router(tester).push(tester, '/lawyer/documents');
      await tapAndSettle(
        tester,
        find.descendant(of: byKey('doc-BAR_ENROLMENT_CERT'), matching: find.text('Upload')),
      );
      expect(api.sent('/lawyer/documents/complete').single.body, {'upload_id': 'up-1'});
      final put = api.requests.where((r) => r.path == 'https://storage.test/private/up-1').single;
      expect(put.authorization, isNull);

      // Submission needs the declaration.
      await router(tester).push(tester, '/lawyer/verification');
      await scrollTo(tester, byKey('submitVerification'), within: find.byType(VerificationScreen));
      await tapAndSettle(tester, byKey('declaration'));
      await tapAndSettle(tester, byKey('submitVerification'));
      expect(api.sent('/lawyer/verification/submit').single.body, {'declaration': true});
    });
  });

  group('Scenario 3: payment failure', () {
    testWidgets('a declined payment keeps the slot and can be paid again', (tester) async {
      final api = FakeApi();
      final clock = flow.TestClock();
      final server = flow.stubFlow(api, clock);
      // Cashfree reports the declined attempt when the server asks.
      api.on(
        'POST',
        '/payments/verify',
        (_) => FakeResponse(
          200,
          ok({...orderJson(bookingId: 'bk-new'), 'status': 'FAILED', 'failed_attempts': 1}),
        ),
      );
      final checkout = FakeCheckout(const CheckoutFailed('Your bank declined the payment.'));
      await flow.pumpFlow(tester, api, clock, checkout);
      await flow.holdSlot(tester);
      await flow.pay(tester);
      await tester.pumpAndSettle();

      expect(byKey('outcome-failed'), findsOneWidget);
      expect(byKey('stillHeld'), findsOneWidget);
      expect(server.booking['paid_at'], isNull, reason: 'a failure is never marked paid');

      _confirmOnVerify(api, server);
      checkout.result = _paid;
      await tapAndSettle(tester, byKey('tryAgain'));
      await flow.pay(tester);
      await tester.pumpAndSettle();
      expect(byKey('outcome-confirmed'), findsOneWidget);
    });
  });

  group('Scenarios 4 and 6: cancellation and refund', () {
    testWidgets('the client cancels and sees the refund the server decided', (tester) async {
      final api = FakeApi();
      // The "server": the booking as it is now, changed by the cancellation.
      var booking = bookingJson();
      stubClientHome(api, bookings: [booking]);
      api
        ..on('GET', '/bookings/bk-1', (_) => FakeResponse(200, ok(booking)))
        ..on('POST', '/bookings/bk-1/cancel', (r) {
          booking = {
            ...bookingJson(status: 'REFUND_PENDING', actions: [], refund: 150000),
            'cancellation': {
              'by': 'CLIENT',
              'reason': r.body?['reason'],
              'at': DateTime.now().toUtc().toIso8601String(),
            },
          };
          return FakeResponse(200, ok(booking));
        });
      await pumpClient(tester, api);
      await router(tester).push(tester, '/client/bookings/bk-1');
      expect(find.byType(BookingDetailsScreen), findsOneWidget);

      await tapAndSettle(tester, byKey('cancelBooking'));
      await tester.enterText(find.byType(TextField).last, 'The matter settled');
      await tapAndSettle(tester, byKey('confirmCancel'));
      expect(api.sent('/bookings/bk-1/cancel').single.body, {'reason': 'The matter settled'});
      expect(find.text('Booking cancelled'), findsOneWidget); // the confirmation message

      // The details now show the refund the server decided, and no more actions.
      final banner = byKey('bookingNext');
      expect(
        find.descendant(of: banner, matching: find.text('Refund in progress')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: banner, matching: find.textContaining('A refund of ₹1,500')),
        findsOneWidget,
      );
      expect(byKey('cancelBooking'), findsNothing);
    });
  });

  group('Scenario 5: lawyer cancellation', () {
    testWidgets('the client sees that the lawyer cancelled and refunded in full', (tester) async {
      final api = FakeApi();
      final cancelled = {
        ...bookingJson(status: 'REFUND_PENDING', actions: [], refund: 150000),
        'cancellation': {
          'by': 'LAWYER',
          'reason': 'Called to court unexpectedly.',
          'at': DateTime.now().toUtc().toIso8601String(),
        },
      };
      stubClientHome(api);
      api.reply('GET', '/bookings/bk-1', 200, ok(cancelled));
      await pumpClient(tester, api);
      await router(tester).push(tester, '/client/bookings/bk-1');
      expect(find.byType(BookingDetailsScreen), findsOneWidget);
      final banner = byKey('bookingNext');
      expect(
        find.descendant(
          of: banner,
          matching: find.textContaining(
            'The lawyer cancelled this booking. "Called to court unexpectedly."',
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: banner, matching: find.textContaining('A refund of ₹1,500')),
        findsOneWidget,
      );
      expect(byKey('cancelBooking'), findsNothing);
    });
  });

  group('Scenario 8: another user\'s booking', () {
    testWidgets('a booking the server does not show is "not found", with nothing leaked', (
      tester,
    ) async {
      final api = FakeApi();
      stubClientHome(api);
      api.reply('GET', '/bookings/bk-other', 404, apiError('NOT_FOUND', 'Not found.'));
      await pumpClient(tester, api);
      await router(tester).push(tester, '/client/bookings/bk-other');
      expect(find.text('Booking not found'), findsOneWidget);
      expect(byKey('cancelBooking'), findsNothing);
      // The app never asks for anything else about it.
      expect(api.requests.where((r) => r.path.startsWith('/bookings/bk-other/')), isEmpty);
    });
  });
}

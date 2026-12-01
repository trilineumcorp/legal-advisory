import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legal_advisory/features/auth/application/auth_flow.dart';
import 'package:legal_advisory/features/bookings/data/booking_models.dart';
import 'package:legal_advisory/features/bookings/presentation/book_flow_screens.dart';
import 'package:legal_advisory/features/bookings/presentation/booking_details_screen.dart';
import 'package:legal_advisory/features/payments/application/checkout_gateway.dart';
import 'package:legal_advisory/features/payments/application/payment_outcome.dart';
import 'package:legal_advisory/features/payments/presentation/booking_summary_screen.dart';
import 'package:legal_advisory/features/payments/presentation/payment_result_screen.dart';

import '../../helpers/client_fixtures.dart';
import '../../helpers/fake_api.dart';
import '../../helpers/widget_helpers.dart';

/// A clock the test moves forward (holds and timeouts depend on it).
class TestClock {
  DateTime now = DateTime.now().toUtc();

  DateTime call() => now;

  void advance(Duration d) => now = now.add(d);
}

/// The server side of one booking during the flow.
class FlowServer {
  FlowServer(this.clock);

  final TestClock clock;

  /// What `GET /bookings/bk-new` returns; tests change it as the "server"
  /// learns about the payment.
  late Map<String, Object?> booking = held();

  /// The price the server set for the hold: fee + convenience fee + GST.
  static final price = clientPrice(150000, platform: 5000, tax: 900);

  Map<String, Object?> held({Duration left = const Duration(minutes: 15)}) => {
    ...bookingJson(
      id: 'bk-new',
      status: 'PENDING',
      paid: false,
      holdExpiresAt: clock.now.add(left),
      actions: ['cancel'],
    ),
    'price': price,
  };

  Map<String, Object?> paid({String status = 'CONFIRMED'}) => {
    ...bookingJson(id: 'bk-new', status: status, actions: ['cancel']),
    'price': price,
    'accept_by': clock.now.add(const Duration(hours: 24)).toIso8601String(),
  };

  Map<String, Object?> expiredBySystem() => {
    ...bookingJson(id: 'bk-new', status: 'CANCELLED', paid: false, actions: []),
    'price': price,
    'cancellation': {'by': 'SYSTEM', 'reason': 'hold expired', 'at': clock.now.toIso8601String()},
  };

  Map<String, Object?> lateCaptureRefunded() => {
    ...bookingJson(id: 'bk-new', status: 'REFUND_PENDING', actions: [], refund: 155900),
    'price': price,
  };
}

void stubLawyer(FakeApi api) {
  api
    ..reply('GET', '/lawyers/lw-1', 200, ok(profileJson()))
    ..reply(
      'GET',
      '/lawyers/lw-1/services',
      200,
      ok({
        'items': [serviceJson()],
      }),
    )
    ..reply(
      'GET',
      '/lawyers/lw-1/reviews',
      200,
      ok({...page([]), 'summary': profileJson()['reviews']}),
    )
    ..reply(
      'GET',
      '/lawyers/lw-1/availability',
      200,
      ok(availabilityJson([slotStart(1, 4), slotStart(1, 5), slotStart(2, 6)])),
    );
}

/// Stubs the API for a booking flow and returns the "server".
FlowServer stubFlow(FakeApi api, TestClock clock) {
  final server = FlowServer(clock);
  stubClientHome(api);
  stubLawyer(api);
  api
    ..on('POST', '/bookings', (_) => FakeResponse(201, ok(server.booking)))
    ..on('GET', '/bookings/bk-new', (_) => FakeResponse(200, ok(server.booking)))
    ..reply('POST', '/payments/orders', 201, ok(orderJson(bookingId: 'bk-new', amount: 155900)))
    ..on('POST', '/bookings/bk-new/cancel', (_) {
      server.booking = {...server.booking, 'status': 'CANCELLED'};
      return FakeResponse(200, ok(server.booking));
    });
  return server;
}

const _success = CheckoutSucceeded(orderId: 'la_order_123');

Future<void> pumpFlow(WidgetTester tester, FakeApi api, TestClock clock, FakeCheckout checkout) =>
    pumpClient(
      tester,
      api,
      extra: [
        checkoutGatewayProvider.overrideWithValue(checkout),
        clockProvider.overrideWithValue(clock.call),
      ],
    );

/// From the date & time screen: picks the first slot and continues, which
/// holds it on the server and opens the summary.
Future<void> holdSlot(WidgetTester tester) async {
  await router(tester).push(tester, '/client/lawyers/lw-1/book/sv-1');
  await tapAndSettle(tester, find.byKey(ValueKey('slot-${slotStart(1, 4).toIso8601String()}')));
  await tapAndSettle(tester, byKey('continueToSummary'));
}

/// Pumps frames for [seconds] (screens with progress animations never settle).
Future<void> pumpFor(WidgetTester tester, int seconds) async {
  for (var i = 0; i < seconds * 4; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

/// Taps Pay on the summary and lets checkout and verification run.
Future<void> pay(WidgetTester tester) async {
  await tester.ensureVisible(byKey('payNow'));
  await tester.tap(byKey('payNow'));
  await pumpFor(tester, 2);
}

void main() {
  group('outcome rules', () {
    final now = DateTime.utc(2026, 10, 10, 10);
    Booking b(String status, {bool paid = false, Duration? holdLeft, String? cancelledBy}) =>
        Booking.fromJson({
          ...bookingJson(
            status: status,
            paid: paid,
            holdExpiresAt: holdLeft == null ? null : now.add(holdLeft),
          ),
          if (cancelledBy != null)
            'cancellation': {'by': cancelledBy, 'reason': null, 'at': now.toIso8601String()},
        });
    const held = Duration(minutes: 5);
    const gone = Duration(minutes: -1);

    test('a paid booking is a success whatever checkout said', () {
      for (final hint in [null, ...PaymentHint.values]) {
        expect(resolveOutcome(b('CONFIRMED', paid: true), hint, now), PaymentOutcome.confirmed);
        expect(resolveOutcome(b('ACCEPTED', paid: true), hint, now), PaymentOutcome.confirmed);
      }
    });

    test('a success callback is never taken as paid', () {
      expect(
        resolveOutcome(b('PAYMENT_PENDING', holdLeft: held), PaymentHint.succeeded, now),
        PaymentOutcome.confirming,
      );
      // Even if the hold has just run out: the capture may still arrive.
      expect(
        resolveOutcome(b('PENDING', holdLeft: gone), PaymentHint.succeeded, now),
        PaymentOutcome.confirming,
      );
      expect(
        resolveOutcome(b('CANCELLED', cancelledBy: 'SYSTEM'), PaymentHint.succeeded, now),
        PaymentOutcome.confirming,
      );
    });

    test('failures and cancellations keep the hold while it lasts', () {
      expect(
        resolveOutcome(b('PENDING', holdLeft: held), PaymentHint.failed, now),
        PaymentOutcome.failed,
      );
      expect(
        resolveOutcome(b('PENDING', holdLeft: held), PaymentHint.cancelled, now),
        PaymentOutcome.cancelled,
      );
      expect(resolveOutcome(b('PENDING', holdLeft: held), null, now), PaymentOutcome.cancelled);
    });

    test('an unpaid hold that ran out has expired', () {
      expect(
        resolveOutcome(b('PENDING', holdLeft: gone), PaymentHint.failed, now),
        PaymentOutcome.expired,
      );
      expect(
        resolveOutcome(b('CANCELLED', cancelledBy: 'SYSTEM'), null, now),
        PaymentOutcome.expired,
      );
    });

    test('a payment after the hold ended is refunded', () {
      expect(
        resolveOutcome(b('REFUND_PENDING', paid: true), PaymentHint.succeeded, now),
        PaymentOutcome.refunded,
      );
      expect(resolveOutcome(b('REFUNDED', paid: true), null, now), PaymentOutcome.refunded);
    });

    test('other unpaid states cannot be paid', () {
      expect(resolveOutcome(b('REJECTED'), null, now), PaymentOutcome.unavailable);
      expect(
        resolveOutcome(b('CANCELLED', cancelledBy: 'CLIENT'), null, now),
        PaymentOutcome.unavailable,
      );
    });
  });

  group('booking flow', () {
    testWidgets('profile → service → date → slot → summary → payment → confirmation', (
      tester,
    ) async {
      final api = FakeApi();
      final clock = TestClock();
      final server = stubFlow(api, clock);
      api.on('POST', '/payments/verify', (_) {
        server.booking = server.paid();
        return FakeResponse(200, ok({...orderJson(bookingId: 'bk-new'), 'status': 'CAPTURED'}));
      });
      final checkout = FakeCheckout(_success);
      await pumpFlow(tester, api, clock, checkout);

      await router(tester).push(tester, '/client/lawyers/lw-1');
      await tapAndSettle(tester, byKey('bookLawyer'));
      await tapAndSettle(tester, find.byKey(const ValueKey('service-sv-1')));
      expect(find.byType(SlotsScreen), findsOneWidget);
      expect(find.text('1. Select a date'), findsOneWidget);
      expect(find.textContaining('2. Select a time'), findsOneWidget);

      await tapAndSettle(tester, find.byKey(ValueKey('slot-${slotStart(1, 4).toIso8601String()}')));
      await tapAndSettle(tester, byKey('continueToSummary'));

      // Summary: everything from the held booking the server returned.
      expect(find.byType(BookingSummaryScreen), findsOneWidget);
      final details = find.byKey(const Key('summaryDetails'));
      for (final text in [
        'Lawyer',
        'Adv. Meera Iyer',
        'Service',
        'Family law consultation',
        'Duration',
        '30 min',
        'Date',
        'Time',
      ]) {
        expect(
          find.descendant(of: details, matching: find.text(text)),
          findsWidgets,
          reason: text,
        );
      }
      final price = find.byKey(const Key('summaryPrice'));
      Finder inPrice(String t) => find.descendant(of: price, matching: find.text(t));
      expect(inPrice('Consultation fee'), findsOneWidget);
      expect(inPrice('₹1,500'), findsOneWidget);
      expect(inPrice('Convenience fee'), findsOneWidget);
      expect(inPrice('₹50'), findsOneWidget);
      expect(inPrice('GST'), findsOneWidget);
      expect(inPrice('₹9'), findsOneWidget);
      expect(tester.widget<Text>(byKey('summaryTotal')).data, '₹1,559');
      expect(byKey('holdTimer'), findsOneWidget);
      expect(find.text('Pay ₹1,559'), findsOneWidget);

      await pay(tester);
      await tester.pumpAndSettle();

      expect(checkout.opened.single.amount, 155900, reason: 'the server order amount');
      // Only the order is named; the server asks Cashfree what happened.
      expect(api.sent('/payments/verify').single.body, {'order_id': 'la_order_123'});
      expect(find.byType(PaymentResultScreen), findsOneWidget);
      expect(byKey('outcome-confirmed'), findsOneWidget);
      expect(find.text('Payment successful'), findsOneWidget);
      expect(find.text('₹1,559'), findsWidgets);

      await tapAndSettle(tester, byKey('viewBooking'));
      expect(find.byType(BookingDetailsScreen), findsOneWidget);
    });

    testWidgets('a success callback waits for the server before confirming', (tester) async {
      final api = FakeApi();
      final clock = TestClock();
      final server = stubFlow(api, clock);
      // The payment is still pending at Cashfree (or Cashfree is unreachable).
      api.on(
        'POST',
        '/payments/verify',
        (_) => FakeResponse(202, ok({...orderJson(bookingId: 'bk-new'), 'checkout': null})),
      );
      await pumpFlow(tester, api, clock, FakeCheckout(_success));
      await holdSlot(tester);
      await pay(tester);

      expect(byKey('outcome-confirming'), findsOneWidget);
      expect(find.text('Confirming your payment'), findsOneWidget);
      expect(find.text('Payment successful'), findsNothing);

      // The webhook arrives; the next poll shows the server's answer.
      server.booking = server.paid();
      await pumpFor(tester, PaymentResultScreen.pollInterval.inSeconds + 1);
      await tester.pumpAndSettle();
      expect(byKey('outcome-confirmed'), findsOneWidget);
    });

    testWidgets('losing the network after paying never shows a failure', (tester) async {
      final api = FakeApi();
      final clock = TestClock();
      final server = stubFlow(api, clock);
      final checkout = FakeCheckout(_success, onOpen: () => api.offline = true);
      await pumpFlow(tester, api, clock, checkout);
      await holdSlot(tester);
      await pay(tester);

      expect(byKey('outcome-confirming'), findsOneWidget);
      expect(find.textContaining('You appear to be offline'), findsOneWidget);
      expect(find.text('Payment failed'), findsNothing);

      api.offline = false;
      server.booking = server.paid();
      await pumpFor(tester, PaymentResultScreen.pollInterval.inSeconds + 1);
      await tester.pumpAndSettle();
      expect(byKey('outcome-confirmed'), findsOneWidget);
    });

    testWidgets('a failed payment can be retried while the time is held', (tester) async {
      final api = FakeApi();
      final clock = TestClock();
      stubFlow(api, clock);
      api.on(
        'POST',
        '/payments/verify',
        (_) => FakeResponse(
          200,
          ok({...orderJson(bookingId: 'bk-new'), 'status': 'FAILED', 'failed_attempts': 1}),
        ),
      );
      final checkout = FakeCheckout(const CheckoutFailed('Your bank declined the payment.'));
      await pumpFlow(tester, api, clock, checkout);
      await holdSlot(tester);
      await pay(tester);
      await tester.pumpAndSettle();

      expect(byKey('outcome-failed'), findsOneWidget);
      expect(find.textContaining('Your bank declined the payment.'), findsOneWidget);
      expect(byKey('stillHeld'), findsOneWidget);
      // The server was asked, and Cashfree reported the failure.
      expect(api.sent('/payments/verify'), hasLength(1));

      checkout.result = _success;
      await tapAndSettle(tester, byKey('tryAgain'));
      expect(find.byType(BookingSummaryScreen), findsOneWidget);
      expect(byKey('payNow'), findsOneWidget);
    });

    testWidgets('a success callback that Cashfree contradicts is shown as failed', (tester) async {
      final api = FakeApi();
      final clock = TestClock();
      stubFlow(api, clock);
      // The SDK called back with success, but Cashfree has only a failed attempt.
      api.on(
        'POST',
        '/payments/verify',
        (_) => FakeResponse(
          200,
          ok({...orderJson(bookingId: 'bk-new'), 'status': 'CREATED', 'failed_attempts': 1}),
        ),
      );
      await pumpFlow(tester, api, clock, FakeCheckout(_success));
      await holdSlot(tester);
      await pay(tester);
      await tester.pumpAndSettle();
      expect(byKey('outcome-failed'), findsOneWidget);
      expect(find.text('Payment successful'), findsNothing);
      expect(byKey('stillHeld'), findsOneWidget);
    });

    testWidgets('the server decides even when checkout reports a failure', (tester) async {
      final api = FakeApi();
      final clock = TestClock();
      final server = stubFlow(api, clock);
      // The capture went through although the device saw an error.
      final checkout = FakeCheckout(
        const CheckoutFailed('The payment did not go through.'),
        onOpen: () => server.booking = server.paid(),
      );
      await pumpFlow(tester, api, clock, checkout);
      await holdSlot(tester);
      await pay(tester);
      await tester.pumpAndSettle();
      expect(byKey('outcome-confirmed'), findsOneWidget);
    });

    testWidgets('a cancelled checkout keeps the hold; choosing another time releases it', (
      tester,
    ) async {
      final api = FakeApi();
      final clock = TestClock();
      stubFlow(api, clock);
      await pumpFlow(tester, api, clock, FakeCheckout(const CheckoutCancelled()));
      await holdSlot(tester);
      await pay(tester);
      await tester.pumpAndSettle();

      expect(byKey('outcome-cancelled'), findsOneWidget);
      expect(find.text('You have not been charged.'), findsOneWidget);
      expect(byKey('stillHeld'), findsOneWidget);

      await tapAndSettle(tester, byKey('chooseAnotherTime'));
      expect(api.sent('/bookings/bk-new/cancel'), hasLength(1));
      expect(find.byType(SlotsScreen), findsOneWidget);
    });

    testWidgets('an expired hold shows the expiry and offers another time', (tester) async {
      final api = FakeApi();
      final clock = TestClock();
      final server = stubFlow(api, clock);
      server.booking = server.held(left: const Duration(minutes: -2));
      await pumpFlow(tester, api, clock, FakeCheckout(_success));
      await router(tester).push(tester, '/client/bookings/bk-new/pay');

      expect(byKey('outcome-expired'), findsOneWidget);
      expect(find.text('Time slot expired'), findsOneWidget);
      await tapAndSettle(tester, byKey('chooseAnotherTime'));
      expect(find.byType(SlotsScreen), findsOneWidget);
      expect(api.sent('/bookings/bk-new/cancel'), isEmpty, reason: 'nothing left to release');
    });

    testWidgets('the hold timing out on the summary shows the server outcome', (tester) async {
      final api = FakeApi();
      final clock = TestClock();
      final server = stubFlow(api, clock);
      server.booking = server.held(left: const Duration(seconds: 30));
      await pumpFlow(tester, api, clock, FakeCheckout(_success));
      await router(tester).push(tester, '/client/bookings/bk-new/pay');
      expect(byKey('holdTimer'), findsOneWidget);

      // Time passes; the server's sweep releases the hold.
      clock.advance(const Duration(seconds: 31));
      server.booking = server.expiredBySystem();
      await pumpFor(tester, 2);
      await tester.pumpAndSettle();
      expect(byKey('outcome-expired'), findsOneWidget);
    });

    testWidgets('a booking the server will no longer take payment for is explained', (
      tester,
    ) async {
      final api = FakeApi();
      final clock = TestClock();
      final server = stubFlow(api, clock);
      final checkout = FakeCheckout(_success);
      api.on('POST', '/payments/orders', (_) {
        server.booking = server.expiredBySystem();
        return FakeResponse(
          409,
          apiError('BOOKING_NOT_PAYABLE', 'This booking cannot be paid now.'),
        );
      });
      await pumpFlow(tester, api, clock, checkout);
      await holdSlot(tester);
      await pay(tester);
      await tester.pumpAndSettle();
      expect(checkout.opened, isEmpty);
      expect(byKey('outcome-expired'), findsOneWidget);
    });

    testWidgets('a dropped connection before checkout can be retried', (tester) async {
      final api = FakeApi();
      final clock = TestClock();
      final server = stubFlow(api, clock);
      api.on('POST', '/payments/verify', (_) {
        server.booking = server.paid();
        return FakeResponse(200, ok({...orderJson(bookingId: 'bk-new'), 'status': 'CAPTURED'}));
      });
      final checkout = FakeCheckout(_success);
      await pumpFlow(tester, api, clock, checkout);
      await holdSlot(tester);

      api.offline = true;
      await pay(tester);
      await tester.pumpAndSettle();
      expect(byKey('summaryError'), findsOneWidget);
      expect(find.text('Could not start the payment'), findsOneWidget);
      expect(checkout.opened, isEmpty);

      api.offline = false;
      await tester.ensureVisible(find.text('Try again'));
      await tester.pump();
      await tester.tap(find.text('Try again'));
      await pumpFor(tester, 2);
      await tester.pumpAndSettle();
      expect(byKey('outcome-confirmed'), findsOneWidget);
    });

    testWidgets('checkout never opens for an amount other than the total shown', (tester) async {
      final api = FakeApi();
      final clock = TestClock();
      stubFlow(api, clock);
      api.reply('POST', '/payments/orders', 201, ok(orderJson(bookingId: 'bk-new', amount: 99900)));
      final checkout = FakeCheckout(_success);
      await pumpFlow(tester, api, clock, checkout);
      await holdSlot(tester);
      await pay(tester);
      await tester.pumpAndSettle();
      expect(checkout.opened, isEmpty);
      expect(find.text('Please review the total'), findsOneWidget);
    });

    testWidgets('a payment that lands after the hold ended is refunded', (tester) async {
      final api = FakeApi();
      final clock = TestClock();
      final server = stubFlow(api, clock);
      api.on('POST', '/payments/verify', (_) {
        server.booking = server.lateCaptureRefunded();
        return FakeResponse(
          200,
          ok({...orderJson(bookingId: 'bk-new'), 'status': 'REFUND_PENDING'}),
        );
      });
      await pumpFlow(tester, api, clock, FakeCheckout(_success));
      await holdSlot(tester);
      await pay(tester);
      await tester.pumpAndSettle();
      expect(byKey('outcome-refunded'), findsOneWidget);
      expect(find.text('Payment refunded'), findsOneWidget);
    });

    testWidgets('a slot taken meanwhile is reported on the time screen', (tester) async {
      final api = FakeApi();
      final clock = TestClock();
      stubFlow(api, clock);
      api.reply(
        'POST',
        '/bookings',
        409,
        apiError('BOOKING_SLOT_UNAVAILABLE', 'That time was just booked. Please pick another.'),
      );
      await pumpFlow(tester, api, clock, FakeCheckout(_success));
      await holdSlot(tester);
      expect(find.byType(SlotsScreen), findsOneWidget);
      expect(byKey('holdError'), findsOneWidget);
      expect(find.text('That time was just booked. Please pick another.'), findsOneWidget);
      expect(find.text('Select a time'), findsOneWidget, reason: 'selection cleared');
    });

    testWidgets('retrying a hold after a network drop reuses the idempotency key', (tester) async {
      final api = FakeApi();
      final clock = TestClock();
      stubFlow(api, clock);
      await pumpFlow(tester, api, clock, FakeCheckout(_success));
      await router(tester).push(tester, '/client/lawyers/lw-1/book/sv-1');
      await tapAndSettle(tester, find.byKey(ValueKey('slot-${slotStart(1, 4).toIso8601String()}')));

      api.offline = true;
      await tapAndSettle(tester, byKey('continueToSummary'));
      expect(byKey('holdError'), findsOneWidget);
      api.offline = false;
      await tapAndSettle(tester, find.text('Try again'));

      expect(find.byType(BookingSummaryScreen), findsOneWidget);
      final keys = api.sent('/bookings').map((r) => r.body?['idempotency_key']).toSet();
      expect(api.sent('/bookings'), hasLength(2));
      expect(keys, hasLength(1), reason: 'one hold, never two');
    });

    testWidgets('leaving the summary releases the new hold after asking', (tester) async {
      final api = FakeApi();
      final clock = TestClock();
      stubFlow(api, clock);
      await pumpFlow(tester, api, clock, FakeCheckout(_success));
      await holdSlot(tester);

      await tapAndSettle(tester, find.byTooltip('Back'));
      expect(find.text('Leave without paying?'), findsOneWidget);
      await tapAndSettle(tester, find.text('Stay'));
      expect(find.byType(BookingSummaryScreen), findsOneWidget);
      expect(api.sent('/bookings/bk-new/cancel'), isEmpty);

      await tapAndSettle(tester, find.byTooltip('Back'));
      await tapAndSettle(tester, byKey('releaseHold'));
      expect(api.sent('/bookings/bk-new/cancel'), hasLength(1));
      expect(find.byType(SlotsScreen), findsOneWidget);
    });
  });
}

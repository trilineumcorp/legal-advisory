import 'package:flutter_cashfree_pg_sdk/api/cferrorresponse/cferrorresponse.dart';
import 'package:flutter_cashfree_pg_sdk/utils/cfenums.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legal_advisory/features/payments/application/checkout_gateway.dart';
import 'package:legal_advisory/features/payments/data/payments_repository.dart';

void main() {
  group('Cashfree checkout gateway', () {
    test('the SDK environment comes from the server and is never guessed', () {
      expect(CashfreeCheckoutGateway.environmentOf('SANDBOX'), CFEnvironment.SANDBOX);
      expect(CashfreeCheckoutGateway.environmentOf('PRODUCTION'), CFEnvironment.PRODUCTION);
      for (final bad in ['', 'sandbox', 'TEST', 'LIVE']) {
        expect(CashfreeCheckoutGateway.environmentOf(bad), isNull, reason: bad);
      }
    });

    test('leaving checkout is a cancellation; other errors are failures', () {
      expect(
        CashfreeCheckoutGateway.fromError(
          CFErrorResponse('FAILED', 'user dropped', 'action_cancelled', 'request_failed'),
        ),
        isA<CheckoutCancelled>(),
      );
      final failed = CashfreeCheckoutGateway.fromError(
        CFErrorResponse('FAILED', 'Payment failed', 'payment_failed', 'request_failed'),
      );
      expect(failed, isA<CheckoutFailed>());
      // The SDK's own message (which may echo payment details) is not shown.
      expect((failed as CheckoutFailed).message, isNot(contains('Payment failed')));
      expect(
        CashfreeCheckoutGateway.fromError(CFErrorResponse(null, null, null, null)),
        isA<CheckoutFailed>(),
      );
    });

    test('checkout does not open with an unexpected provider, environment or session', () async {
      final gateway = CashfreeCheckoutGateway();
      const base = CheckoutOptions(
        orderId: 'la_1',
        paymentSessionId: 'session_x',
        environment: 'SANDBOX',
        amount: 100,
        currency: 'INR',
      );
      for (final options in [
        base.copyWith(environment: 'LIVE'),
        base.copyWith(provider: 'RAZORPAY'),
        base.copyWith(paymentSessionId: ''),
      ]) {
        expect(await gateway.open(options), isA<CheckoutFailed>());
      }
    });
  });
}

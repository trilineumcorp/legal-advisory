import '../../bookings/data/booking_models.dart';

/// What Cashfree checkout reported on the device. Only a hint: the booking's
/// state on the server decides what the user is told.
enum PaymentHint {
  succeeded('success'),
  failed('failed'),
  cancelled('cancelled');

  const PaymentHint(this.wire);

  /// Value in the result screen's URL.
  final String wire;

  static PaymentHint? parse(String? value) {
    for (final h in values) {
      if (h.wire == value) return h;
    }
    return null;
  }
}

/// The result shown after a payment attempt.
enum PaymentOutcome {
  /// The server recorded the payment; the booking is paid.
  confirmed,

  /// Checkout reported success but the server has not seen the capture yet
  /// (webhook or verification still on the way, or the device is offline).
  confirming,

  /// The attempt failed; the slot is still held, so the user can retry.
  failed,

  /// The user closed checkout; the slot is still held.
  cancelled,

  /// The hold ran out before a payment arrived; the time is released.
  expired,

  /// A payment arrived after the hold ended; it is refunded in full.
  refunded,

  /// Not payable for another reason (for example declined by the lawyer).
  unavailable,
}

/// Decides the outcome from the booking as the server returned it.
///
/// The checkout callback can be lost, delayed or wrong (a failure callback
/// for a payment that was in fact captured, or a success callback before
/// the server knows), so [hint] only fills the gaps while the server's state
/// is still undecided:
/// * a paid booking is a success whatever the callback said;
/// * a success callback without a server-side payment means "confirming",
///   never "paid";
/// * an unpaid booking whose hold ended is "expired".
PaymentOutcome resolveOutcome(Booking booking, PaymentHint? hint, DateTime now) {
  final status = booking.status;
  if (booking.paidAt != null) {
    return switch (status) {
      BookingStatus.cancelled ||
      BookingStatus.rejected ||
      BookingStatus.refundPending ||
      BookingStatus.refunded => PaymentOutcome.refunded,
      _ => PaymentOutcome.confirmed,
    };
  }
  if (hint == PaymentHint.succeeded &&
      (status.awaitsPayment || status == BookingStatus.cancelled)) {
    // Includes a capture racing the hold expiry: the server will either
    // confirm or record it and refund it. Keep checking.
    return PaymentOutcome.confirming;
  }
  if (status.awaitsPayment) {
    final held = booking.holdExpiresAt != null && now.isBefore(booking.holdExpiresAt!);
    if (!held) return PaymentOutcome.expired;
    return hint == PaymentHint.failed ? PaymentOutcome.failed : PaymentOutcome.cancelled;
  }
  if (status == BookingStatus.cancelled && booking.cancellation?.by == 'SYSTEM') {
    return PaymentOutcome.expired;
  }
  return PaymentOutcome.unavailable;
}

/// Whether the result screen should keep asking the server.
bool shouldPoll(PaymentOutcome outcome) => outcome == PaymentOutcome.confirming;

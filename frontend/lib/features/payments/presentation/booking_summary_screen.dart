import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/errors/error_messages.dart';
import '../../../core/format/formatters.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/responsive.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/states.dart';
import '../../auth/application/auth_flow.dart';
import '../../bookings/application/booking_providers.dart';
import '../../bookings/data/booking_models.dart';
import '../../bookings/data/bookings_repository.dart';
import '../../bookings/presentation/book_flow_screens.dart';
import '../../client/client_routes.dart';
import '../../lawyers/presentation/widgets/lawyer_widgets.dart';
import '../application/checkout_gateway.dart';
import '../application/payment_outcome.dart';
import '../data/payments_repository.dart';

enum _Phase { idle, starting, inCheckout, verifying }

/// Booking summary and payment for a held booking.
///
/// Everything shown comes from the booking the server returned, including
/// the price, fees and total. Paying creates the Cashfree order for that
/// total on the server, opens checkout, and then hands over to the result
/// screen, which asks the server what happened.
class BookingSummaryScreen extends ConsumerStatefulWidget {
  const BookingSummaryScreen({super.key, required this.bookingId, this.newHold = false});

  final String bookingId;

  /// The hold was just made in the booking flow; leaving releases it.
  final bool newHold;

  @override
  ConsumerState<BookingSummaryScreen> createState() => _BookingSummaryScreenState();
}

class _BookingSummaryScreenState extends ConsumerState<BookingSummaryScreen> {
  _Phase _phase = _Phase.idle;
  ErrorDisplay? _error;
  Timer? _ticker;
  bool _leaving = false;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  DateTime _now() => ref.read(clockProvider)();

  /// Redraws the countdown. When the hold runs out, [build] sees the booking
  /// is no longer payable and hands over to the result screen, which asks the
  /// server what happened (it may also have been paid from another device).
  void _tick() {
    if (mounted) setState(() {});
  }

  void _showResult({PaymentHint? hint, String? reason}) {
    if (!mounted || _leaving) return;
    _leaving = true;
    _ticker?.cancel();
    ref.invalidate(bookingProvider(widget.bookingId));
    invalidateBookingsFromWidget(ref);
    context.pushReplacement(
      ClientRoutes.paymentResult(widget.bookingId, hint: hint?.wire, reason: reason),
    );
  }

  Future<void> _pay(Booking booking) async {
    final gateway = ref.read(checkoutGatewayProvider);
    setState(() {
      _phase = _Phase.starting;
      _error = null;
    });

    // 1. The server creates (or reuses) the order for the booking total.
    final Payment payment;
    try {
      payment = await ref.read(paymentsRepositoryProvider).createOrder(booking.id);
    } on Object catch (e) {
      if (!mounted) return;
      final error = AppException.from(e);
      if (error is ApiException && error.code == 'BOOKING_NOT_PAYABLE') {
        // Expired, cancelled or already paid: the result screen explains.
        _showResult();
        return;
      }
      setState(() {
        _phase = _Phase.idle;
        _error = error is NetworkException
            ? const ErrorDisplay(
                title: 'Could not start the payment',
                message: 'Check your internet connection and try again. You have not been charged.',
                retryable: true,
              )
            : describeError(error);
      });
      return;
    }
    final checkout = payment.checkout;
    if (checkout == null || checkout.amount != booking.price.total) {
      // The amount to charge must be the total shown; never pay a different one.
      ref.invalidate(bookingProvider(booking.id));
      setState(() {
        _phase = _Phase.idle;
        _error = const ErrorDisplay(
          title: 'Please review the total',
          message: 'The booking was updated. Check the amount and try again.',
          retryable: true,
        );
      });
      return;
    }

    // 2. Cashfree checkout with the order's payment_session_id. Its callback
    //    is only a hint.
    setState(() => _phase = _Phase.inCheckout);
    final CheckoutResult result;
    try {
      result = await gateway.open(checkout);
    } on Object {
      if (!mounted) return;
      setState(() {
        _phase = _Phase.idle;
        _error = const ErrorDisplay(
          title: 'Checkout could not open',
          message: 'Please try again. You have not been charged.',
          retryable: true,
        );
      });
      return;
    }
    if (!mounted) return;

    // 3. Whatever checkout said, ask the server, which fetches the order's
    //    payments from Cashfree itself. A success callback is not proof, and a
    //    failure or cancel callback can hide a payment that went through (a
    //    UPI app completing after the user left). Failures here (offline,
    //    server busy) are fine: the webhook and reconciliation still settle it.
    var hint = switch (result) {
      CheckoutSucceeded() => PaymentHint.succeeded,
      CheckoutFailed() => PaymentHint.failed,
      CheckoutCancelled() => PaymentHint.cancelled,
    };
    setState(() => _phase = _Phase.verifying);
    try {
      final verified = await ref.read(paymentsRepositoryProvider).verify(orderId: checkout.orderId);
      final status = verified.payment.status;
      if (status == PaymentStatus.captured) {
        hint = PaymentHint.succeeded;
      } else if (!verified.pending && status == PaymentStatus.failed) {
        hint = PaymentHint.failed;
      } else if (!verified.pending && hint == PaymentHint.succeeded) {
        // Checkout said success but Cashfree reports no successful payment.
        hint = verified.payment.failedAttempts > 0 ? PaymentHint.failed : PaymentHint.cancelled;
      }
    } on Object {
      // Left to the server; the result screen keeps checking.
    }
    if (!mounted) return;
    _showResult(
      hint: hint,
      reason: hint == PaymentHint.failed && result is CheckoutFailed ? result.message : null,
    );
  }

  /// Releases a hold made in this flow when the user leaves without paying.
  Future<bool> _confirmLeave(Booking? booking) async {
    if (!widget.newHold || booking == null || !booking.canPayAt(_now())) return true;
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Leave without paying?'),
        content: const Text('We will release this time so others can book it.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Stay')),
          FilledButton(
            key: const Key('releaseHold'),
            style: FilledButton.styleFrom(minimumSize: const Size(120, 44)),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Release time'),
          ),
        ],
      ),
    );
    if (leave != true) return false;
    try {
      await ref.read(bookingsRepositoryProvider).cancel(booking.id);
    } on Object {
      // The hold expires on its own within 15 minutes.
    }
    invalidateBookingsFromWidget(ref);
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final booking = ref.watch(bookingProvider(widget.bookingId));
    final b = booking.value;
    final busy = _phase != _Phase.idle;

    // Not payable (paid, expired, cancelled): the result screen explains.
    if (b != null && !busy && !_leaving && !b.canPayAt(_now())) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _showResult());
    }

    return PopScope(
      canPop: !busy && (!widget.newHold || b == null || !b.canPayAt(_now())),
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop || busy) return;
        final navigator = Navigator.of(context);
        if (await _confirmLeave(b) && mounted) {
          _leaving = true;
          navigator.pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(title: Text(busy ? 'Payment' : 'Booking summary')),
        body: switch (booking) {
          AsyncValue(:final value?) => _summary(context, value),
          AsyncError(:final error) => ErrorState(
            error: error,
            onRetry: () => ref.invalidate(bookingProvider(widget.bookingId)),
          ),
          _ => const SkeletonList(count: 2, avatar: false, lines: 5),
        },
        bottomNavigationBar: b == null || !b.canPayAt(_now())
            ? null
            : _PayBar(
                booking: b,
                phase: _phase,
                supported: ref.read(checkoutGatewayProvider).isSupported,
                onPay: () => _pay(b),
              ),
      ),
    );
  }

  Widget _summary(BuildContext context, Booking b) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final now = _now();
    final left = b.holdExpiresAt?.difference(now) ?? Duration.zero;
    final error = _error;
    final busy = _phase != _Phase.idle;
    final p = b.price;

    return ListView(
      padding: const EdgeInsets.all(Gaps.md),
      children: [
        ContentWidth(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              BookingStepper(busy ? BookingStep.payment : BookingStep.summary),
              const SizedBox(height: Gaps.lg),
              if (b.canPayAt(now)) _HoldTimer(left: left) else const SizedBox.shrink(),
              const SizedBox(height: Gaps.md),
              Card(
                key: const Key('summaryDetails'),
                child: Padding(
                  padding: const EdgeInsets.all(Gaps.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          LawyerAvatar(name: b.lawyerName, seed: b.lawyerId, size: 48),
                          const SizedBox(width: Gaps.sm + 4),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Lawyer',
                                  style: text.labelMedium?.copyWith(color: scheme.onSurfaceVariant),
                                ),
                                Text(b.lawyerName, style: text.titleMedium),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: Gaps.lg),
                      _Line(
                        icon: Icons.work_outline_rounded,
                        label: 'Service',
                        value: b.serviceTitle,
                      ),
                      _Line(icon: modeIcon(b.mode), label: 'Consultation', value: b.mode.label),
                      _Line(
                        icon: Icons.hourglass_bottom_rounded,
                        label: 'Duration',
                        value: Fmt.duration(b.durationMinutes),
                      ),
                      _Line(
                        icon: Icons.event_outlined,
                        label: 'Date',
                        value: Fmt.day(b.startAt, now: now),
                      ),
                      _Line(
                        icon: Icons.schedule_rounded,
                        label: 'Time',
                        value: Fmt.timeRange(b.startAt, b.endAt),
                      ),
                      _Line(icon: Icons.tag_rounded, label: 'Reference', value: b.reference),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: Gaps.md),
              Card(
                key: const Key('summaryPrice'),
                child: Padding(
                  padding: const EdgeInsets.all(Gaps.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('Price', style: text.titleSmall),
                      const SizedBox(height: Gaps.sm),
                      _Amount(
                        label: 'Consultation fee',
                        paise: p.consultationFee,
                        currency: p.currency,
                      ),
                      if (p.platformFee > 0)
                        _Amount(
                          label: 'Convenience fee',
                          paise: p.platformFee,
                          currency: p.currency,
                        ),
                      if (p.tax > 0) _Amount(label: 'GST', paise: p.tax, currency: p.currency),
                      const Divider(height: Gaps.lg),
                      _Amount(label: 'Total', paise: p.total, currency: p.currency, total: true),
                      const SizedBox(height: Gaps.xs),
                      Text(
                        'Final amount set by Legal Advisory for this booking.',
                        style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: Gaps.md),
              if (busy)
                MessageBanner(
                  key: const Key('paymentInProgress'),
                  tone: BannerTone.info,
                  title: switch (_phase) {
                    _Phase.starting => 'Preparing secure checkout',
                    _Phase.inCheckout => 'Complete the payment in Cashfree checkout',
                    _ => 'Confirming your payment',
                  },
                  message: 'Please keep this screen open. You will not be charged twice.',
                )
              else if (error != null)
                MessageBanner.error(error, key: const Key('summaryError'), onRetry: () => _pay(b))
              else
                const MessageBanner(
                  tone: BannerTone.info,
                  title: 'What happens next',
                  message:
                      'After payment the lawyer confirms your booking. If they decline or do not '
                      'confirm in time, you are refunded in full automatically.',
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _HoldTimer extends StatelessWidget {
  const _HoldTimer({required this.left});

  final Duration left;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final urgent = left.inMinutes < 3;
    return Container(
      key: const Key('holdTimer'),
      padding: const EdgeInsets.all(Gaps.md),
      decoration: BoxDecoration(
        color: urgent ? scheme.errorContainer : scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(AppTheme.radius),
      ),
      child: Row(
        children: [
          Icon(Icons.timer_outlined, color: urgent ? scheme.onErrorContainer : null),
          const SizedBox(width: Gaps.sm + 4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Time held for you', style: text.titleSmall),
                Text('Pay before the timer ends to keep it.', style: text.bodySmall),
              ],
            ),
          ),
          Semantics(
            label: '${left.inMinutes} minutes ${left.inSeconds % 60} seconds left',
            child: ExcludeSemantics(
              child: Text(
                Fmt.countdown(left),
                style: text.headlineSmall?.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: scheme.onSurfaceVariant),
          const SizedBox(width: Gaps.sm + 4),
          SizedBox(
            width: 104,
            child: Text(label, style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant)),
          ),
          Expanded(
            child: Text(value, textAlign: TextAlign.end, style: text.bodyMedium),
          ),
        ],
      ),
    );
  }
}

class _Amount extends StatelessWidget {
  const _Amount({
    required this.label,
    required this.paise,
    required this.currency,
    this.total = false,
  });

  final String label;
  final int paise;
  final String currency;
  final bool total;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final style = total ? text.titleLarge : text.bodyMedium;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          Text(
            Fmt.money(paise, currency),
            key: total ? const Key('summaryTotal') : null,
            style: style?.copyWith(
              color: total ? Theme.of(context).colorScheme.primary : null,
              fontWeight: total ? FontWeight.w700 : null,
            ),
          ),
        ],
      ),
    );
  }
}

class _PayBar extends StatelessWidget {
  const _PayBar({
    required this.booking,
    required this.phase,
    required this.supported,
    required this.onPay,
  });

  final Booking booking;
  final _Phase phase;
  final bool supported;
  final VoidCallback onPay;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return SafeArea(
      child: Container(
        padding: const EdgeInsets.fromLTRB(Gaps.md, Gaps.sm + 4, Gaps.md, Gaps.md),
        decoration: BoxDecoration(
          color: scheme.surface,
          border: Border(top: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.6))),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!supported)
              Padding(
                padding: const EdgeInsets.only(bottom: Gaps.sm),
                child: Text(
                  'Payments are available in the Android and iOS apps.',
                  textAlign: TextAlign.center,
                  style: text.bodySmall,
                ),
              ),
            LoadingButton(
              key: const Key('payNow'),
              icon: Icons.lock_outline_rounded,
              loading: phase != _Phase.idle,
              label: 'Pay ${Fmt.money(booking.price.total, booking.price.currency)}',
              onPressed: supported ? onPay : null,
            ),
            const SizedBox(height: Gaps.xs + 2),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.shield_outlined, size: 14, color: scheme.onSurfaceVariant),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    'Secured by Cashfree Payments. Card details never reach Legal Advisory.',
                    textAlign: TextAlign.center,
                    style: text.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

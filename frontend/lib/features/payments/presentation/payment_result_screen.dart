import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/format/formatters.dart';
import '../../../core/theme/app_theme.dart' show Gaps;
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/responsive.dart';
import '../../../core/widgets/states.dart';
import '../../auth/application/auth_flow.dart';
import '../../bookings/application/booking_providers.dart';
import '../../bookings/data/booking_models.dart';
import '../../bookings/data/bookings_repository.dart';
import '../../bookings/presentation/book_flow_screens.dart';
import '../../client/client_routes.dart';
import '../../lawyers/presentation/widgets/lawyer_widgets.dart';
import '../application/payment_outcome.dart';

/// The outcome of a payment attempt, read from the server.
///
/// The checkout callback ([hint]) is never taken as proof: a payment is
/// "successful" only once the server's booking shows it paid. While the
/// server has not decided yet, this screen keeps asking.
class PaymentResultScreen extends ConsumerStatefulWidget {
  const PaymentResultScreen({super.key, required this.bookingId, this.hint, this.reason});

  final String bookingId;
  final PaymentHint? hint;

  /// Failure text from checkout, shown with a failed payment.
  final String? reason;

  /// How often and how long to wait for the server to confirm.
  static const pollInterval = Duration(seconds: 3);
  static const pollAttempts = 40;

  @override
  ConsumerState<PaymentResultScreen> createState() => _PaymentResultScreenState();
}

class _PaymentResultScreenState extends ConsumerState<PaymentResultScreen> {
  Timer? _poll;
  int _attempts = 0;
  bool _working = false;

  @override
  void initState() {
    super.initState();
    // Always start from the server's latest state.
    Future.microtask(() {
      if (mounted) ref.invalidate(bookingProvider(widget.bookingId));
    });
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  bool get _gaveUp => _attempts >= PaymentResultScreen.pollAttempts;

  void _ensurePolling(bool wanted) {
    if (!wanted || _gaveUp) {
      _poll?.cancel();
      _poll = null;
      return;
    }
    _poll ??= Timer.periodic(PaymentResultScreen.pollInterval, (_) {
      if (!mounted) return;
      setState(() => _attempts++);
      if (_gaveUp) {
        _poll?.cancel();
        _poll = null;
      } else {
        ref.invalidate(bookingProvider(widget.bookingId));
      }
    });
  }

  void _checkAgain() {
    setState(() => _attempts = 0);
    ref.invalidate(bookingProvider(widget.bookingId));
  }

  /// Releases a still-held time, then lets the user pick another.
  Future<void> _chooseAnotherTime(Booking b) async {
    setState(() => _working = true);
    if (b.canPayAt(ref.read(clockProvider)())) {
      try {
        await ref.read(bookingsRepositoryProvider).cancel(b.id);
      } on Object {
        // The hold expires on its own.
      }
    }
    invalidateBookingsFromWidget(ref);
    if (mounted) context.pushReplacement(ClientRoutes.slots(b.lawyerId, b.lawyerServiceId));
  }

  @override
  Widget build(BuildContext context) {
    final booking = ref.watch(bookingProvider(widget.bookingId));
    final now = ref.watch(clockProvider)();
    final b = booking.value;
    final offline = booking.hasError && AppException.from(booking.error!) is NetworkException;

    final PaymentOutcome? outcome = b == null
        ? (widget.hint == PaymentHint.succeeded && booking.hasError
              ? PaymentOutcome.confirming
              : null)
        : resolveOutcome(b, widget.hint, now);
    _ensurePolling(outcome != null && shouldPoll(outcome));

    final leavesFlow =
        outcome == null ||
        outcome == PaymentOutcome.confirmed ||
        outcome == PaymentOutcome.confirming ||
        outcome == PaymentOutcome.refunded ||
        outcome == PaymentOutcome.unavailable;

    return PopScope(
      // After a payment, "back" leads home rather than into the booking flow.
      canPop: !leavesFlow,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) context.go(ClientRoutes.home);
      },
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leading: IconButton(
            tooltip: 'Close',
            icon: const Icon(Icons.close_rounded),
            onPressed: () => leavesFlow ? context.go(ClientRoutes.home) : context.pop(),
          ),
        ),
        body: switch ((outcome, b)) {
          (null, _) when booking.hasError => ErrorState(
            error: booking.error!,
            onRetry: () => ref.invalidate(bookingProvider(widget.bookingId)),
          ),
          (null, _) => const Center(child: CircularProgressIndicator()),
          (final o?, _) => ListView(
            padding: const EdgeInsets.all(Gaps.lg),
            children: [
              ContentWidth(
                maxWidth: 520,
                child: _OutcomeView(
                  outcome: o,
                  booking: b,
                  now: now,
                  reason: widget.reason,
                  offline: offline,
                  gaveUp: _gaveUp,
                  working: _working,
                  onCheckAgain: _checkAgain,
                  onTryAgain: b == null
                      ? null
                      : () => context.pushReplacement(ClientRoutes.pay(b.id)),
                  onChooseAnotherTime: b == null ? null : () => _chooseAnotherTime(b),
                ),
              ),
            ],
          ),
        },
      ),
    );
  }
}

class _OutcomeView extends StatelessWidget {
  const _OutcomeView({
    required this.outcome,
    required this.booking,
    required this.now,
    required this.reason,
    required this.offline,
    required this.gaveUp,
    required this.working,
    required this.onCheckAgain,
    required this.onTryAgain,
    required this.onChooseAnotherTime,
  });

  final PaymentOutcome outcome;
  final Booking? booking;
  final DateTime now;
  final String? reason;
  final bool offline;
  final bool gaveUp;
  final bool working;
  final VoidCallback onCheckAgain;
  final VoidCallback? onTryAgain;
  final VoidCallback? onChooseAnotherTime;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final b = booking;
    final heldUntil = b?.holdExpiresAt;

    final (icon, color, title, message) = switch (outcome) {
      PaymentOutcome.confirmed => (
        Icons.check_circle_rounded,
        const Color(0xFF2E7D32),
        b?.status == BookingStatus.accepted ? 'You are all set' : 'Payment successful',
        b?.status == BookingStatus.accepted
            ? 'Your consultation with ${b!.lawyerName} is confirmed.'
            : 'We have sent your booking to ${b?.lawyerName ?? 'the lawyer'}. '
                  '${b?.acceptBy == null ? 'They will confirm shortly.' : 'They will confirm by ${Fmt.dayTime(b!.acceptBy!, now: now)}.'} '
                  'If they do not, you are refunded in full automatically.',
      ),
      PaymentOutcome.confirming => (
        Icons.hourglass_top_rounded,
        scheme.primary,
        gaveUp ? 'Still confirming your payment' : 'Confirming your payment',
        offline
            ? 'You appear to be offline. Your payment is safe; we will confirm it as soon as you '
                  'are back online. You will not be charged twice.'
            : gaveUp
            ? 'The bank is taking longer than usual. Your booking updates automatically once '
                  'the payment is confirmed, and you will not be charged twice.'
            : 'This usually takes a few seconds. Please keep this screen open.',
      ),
      PaymentOutcome.failed => (
        Icons.error_rounded,
        scheme.error,
        'Payment failed',
        '${reason ?? 'The payment did not go through.'} If money left your account, your bank '
            'will return it automatically.',
      ),
      PaymentOutcome.cancelled => (
        Icons.cancel_rounded,
        scheme.onSurfaceVariant,
        'Payment cancelled',
        'You have not been charged.',
      ),
      PaymentOutcome.expired => (
        Icons.timer_off_rounded,
        scheme.error,
        'Time slot expired',
        'We held this time for 15 minutes, but the payment was not completed in time. '
            'You have not been charged. Please choose another time.',
      ),
      PaymentOutcome.refunded => (
        Icons.currency_exchange_rounded,
        scheme.tertiary,
        'Payment refunded',
        'Your payment arrived after the time was released, so it is being refunded to your '
            'original payment method in full. Banks usually take 5–7 working days.',
      ),
      PaymentOutcome.unavailable => (
        Icons.info_rounded,
        scheme.onSurfaceVariant,
        b?.status.label ?? 'Booking unavailable',
        'This booking can no longer be paid.',
      ),
    };

    final held = b != null && b.canPayAt(now);
    return Column(
      key: Key('outcome-${outcome.name}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (outcome == PaymentOutcome.confirmed) ...[
          const BookingStepper(BookingStep.done),
          const SizedBox(height: Gaps.xl),
        ],
        Center(
          child: _Badge(
            icon: icon,
            color: color,
            spinning: outcome == PaymentOutcome.confirming && !gaveUp,
          ),
        ),
        const SizedBox(height: Gaps.lg),
        Semantics(
          header: true,
          liveRegion: true,
          child: Text(title, textAlign: TextAlign.center, style: text.headlineSmall),
        ),
        const SizedBox(height: Gaps.sm),
        Text(
          message,
          textAlign: TextAlign.center,
          style: text.bodyLarge?.copyWith(color: scheme.onSurfaceVariant),
        ),
        if ((outcome == PaymentOutcome.failed || outcome == PaymentOutcome.cancelled) &&
            held &&
            heldUntil != null) ...[
          const SizedBox(height: Gaps.md),
          MessageBanner(
            key: const Key('stillHeld'),
            tone: BannerTone.info,
            title: 'Your time is still held',
            message:
                'You can try again until ${Fmt.time(heldUntil)} '
                '(${Fmt.countdown(heldUntil.difference(now))} left).',
          ),
        ],
        if (b != null) ...[
          const SizedBox(height: Gaps.lg),
          _BookingCard(booking: b, now: now, paid: outcome == PaymentOutcome.confirmed),
        ],
        const SizedBox(height: Gaps.lg),
        ..._actions(context, held),
      ],
    );
  }

  List<Widget> _actions(BuildContext context, bool held) {
    final b = booking;
    Widget primary(String key, String label, VoidCallback? onPressed) =>
        FilledButton(key: Key(key), onPressed: working ? null : onPressed, child: Text(label));
    Widget secondary(String key, String label, VoidCallback? onPressed) =>
        OutlinedButton(key: Key(key), onPressed: working ? null : onPressed, child: Text(label));
    Widget gap() => const SizedBox(height: Gaps.sm + 2);
    final help = TextButton.icon(
      onPressed: () => context.push(ClientRoutes.support),
      icon: const Icon(Icons.support_agent_outlined),
      label: const Text('Need help?'),
    );

    return switch (outcome) {
      PaymentOutcome.confirmed => [
        primary(
          'viewBooking',
          'View booking',
          b == null ? null : () => context.pushReplacement(ClientRoutes.booking(b.id)),
        ),
        gap(),
        secondary('backHome', 'Back to home', () => context.go(ClientRoutes.home)),
      ],
      PaymentOutcome.confirming => [
        primary('checkAgain', 'Check again', onCheckAgain),
        gap(),
        secondary('myBookings', 'My bookings', () => context.go(ClientRoutes.bookings)),
        help,
      ],
      PaymentOutcome.failed || PaymentOutcome.cancelled when held => [
        primary('tryAgain', 'Try again', onTryAgain),
        gap(),
        secondary('chooseAnotherTime', 'Choose another time', onChooseAnotherTime),
        help,
      ],
      PaymentOutcome.failed || PaymentOutcome.cancelled || PaymentOutcome.expired => [
        primary('chooseAnotherTime', 'Choose another time', onChooseAnotherTime),
        help,
      ],
      PaymentOutcome.refunded => [
        primary('chooseAnotherTime', 'Book another time', onChooseAnotherTime),
        gap(),
        secondary(
          'viewBooking',
          'View booking',
          b == null ? null : () => context.pushReplacement(ClientRoutes.booking(b.id)),
        ),
        help,
      ],
      PaymentOutcome.unavailable => [
        primary(
          'viewBooking',
          'View booking',
          b == null ? null : () => context.pushReplacement(ClientRoutes.booking(b.id)),
        ),
        help,
      ],
    };
  }
}

/// Round status badge; it pops in, and turns while waiting.
class _Badge extends StatefulWidget {
  const _Badge({required this.icon, required this.color, required this.spinning});

  final IconData icon;
  final Color color;
  final bool spinning;

  @override
  State<_Badge> createState() => _BadgeState();
}

class _BadgeState extends State<_Badge> with SingleTickerProviderStateMixin {
  // Created eagerly: a lazy controller would first be built in dispose(),
  // after the element has left the tree.
  late final AnimationController _spin;

  @override
  void initState() {
    super.initState();
    _spin = AnimationController(vsync: this, duration: const Duration(seconds: 2));
    if (widget.spinning) _spin.repeat();
  }

  @override
  void didUpdateWidget(_Badge old) {
    super.didUpdateWidget(old);
    if (widget.spinning && !_spin.isAnimating) _spin.repeat();
    if (!widget.spinning && _spin.isAnimating) _spin.stop();
  }

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final badge = Container(
      width: 104,
      height: 104,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: widget.color.withValues(alpha: 0.12),
      ),
      child: Icon(widget.icon, size: 64, color: widget.color),
    );
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.6, end: 1),
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutBack,
      builder: (context, scale, child) => Transform.scale(scale: scale, child: child),
      child: widget.spinning ? RotationTransition(turns: _spin, child: badge) : badge,
    );
  }
}

class _BookingCard extends StatelessWidget {
  const _BookingCard({required this.booking, required this.now, required this.paid});

  final Booking booking;
  final DateTime now;
  final bool paid;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final b = booking;
    Widget row(String label, String value, {bool strong = false}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant)),
          ),
          Text(value, style: strong ? text.titleMedium : text.bodyMedium),
        ],
      ),
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(Gaps.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                LawyerAvatar(name: b.lawyerName, seed: b.lawyerId, size: 44),
                const SizedBox(width: Gaps.sm + 4),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(b.lawyerName, style: text.titleMedium),
                      Text(
                        '${b.serviceTitle} · ${b.mode.label}',
                        style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const Divider(height: Gaps.lg),
            row('Date', Fmt.day(b.startAt, now: now)),
            row('Time', Fmt.timeRange(b.startAt, b.endAt)),
            row('Reference', b.reference),
            row(
              paid ? 'Amount paid' : 'Amount',
              Fmt.money(b.price.total, b.price.currency),
              strong: true,
            ),
            if (b.refundAmount > 0)
              row('Refund', Fmt.money(b.refundAmount, b.price.currency), strong: true),
          ],
        ),
      ),
    );
  }
}

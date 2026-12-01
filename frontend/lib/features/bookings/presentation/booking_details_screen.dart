import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
import '../../client/client_routes.dart';
import '../../lawyers/presentation/widgets/lawyer_widgets.dart';
import '../../reviews/presentation/review_form_screen.dart';
import '../../support/presentation/dispute_screens.dart';
import '../application/booking_providers.dart';
import '../data/booking_models.dart';
import '../data/bookings_repository.dart';
import 'widgets/booking_widgets.dart';

/// One booking: status, time, price and refund, what happens next, and the
/// actions the server allows right now.
class BookingDetailsScreen extends ConsumerWidget {
  const BookingDetailsScreen({super.key, required this.bookingId});

  final String bookingId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final booking = ref.watch(bookingProvider(bookingId));
    return Scaffold(
      appBar: AppBar(title: const Text('Booking')),
      body: switch (booking) {
        AsyncValue(:final value?) => RefreshIndicator(
          onRefresh: () => ref.refresh(bookingProvider(bookingId).future),
          child: _Details(booking: value),
        ),
        AsyncError(:final error) =>
          error is ApiException && error.status == 404
              ? const EmptyState(
                  icon: Icons.search_off_rounded,
                  title: 'Booking not found',
                  message: 'This booking does not exist or belongs to another account.',
                )
              : ErrorState(error: error, onRetry: () => ref.invalidate(bookingProvider(bookingId))),
        _ => const SkeletonList(count: 3, avatar: false, lines: 4),
      },
    );
  }
}

class _Details extends ConsumerWidget {
  const _Details({required this.booking});

  final Booking booking;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final now = ref.watch(clockProvider)();
    final b = booking;
    final next = _whatNext(b, now);
    final finished = BookingStatus.past.contains(b.status);

    return ListView(
      padding: const EdgeInsets.all(Gaps.md),
      children: [
        ContentWidth(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  BookingStatusChip(status: b.status),
                  const Spacer(),
                  InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () async {
                      await Clipboard.setData(ClipboardData(text: b.reference));
                      if (context.mounted) {
                        ScaffoldMessenger.of(
                          context,
                        ).showSnackBar(const SnackBar(content: Text('Booking reference copied')));
                      }
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Row(
                        children: [
                          Text(b.reference, style: text.labelLarge),
                          const SizedBox(width: 4),
                          const Icon(Icons.copy_rounded, size: 16),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: Gaps.md),
              Card(
                child: InkWell(
                  borderRadius: BorderRadius.circular(AppTheme.radius + 2),
                  onTap: () => context.push(ClientRoutes.lawyer(b.lawyerId)),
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
                                  Text(b.lawyerName, style: text.titleMedium),
                                  Text(
                                    b.serviceTitle,
                                    style: text.bodyMedium?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(Icons.chevron_right_rounded),
                          ],
                        ),
                        const Divider(height: Gaps.lg),
                        DetailRow(
                          icon: Icons.event_outlined,
                          label: Fmt.day(b.startAt, now: now),
                          value: Fmt.timeRange(b.startAt, b.endAt),
                        ),
                        DetailRow(
                          icon: modeIcon(b.mode),
                          label: b.mode.label,
                          value: Fmt.duration(b.durationMinutes),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (next != null) ...[const SizedBox(height: Gaps.md), next],
              if (b.reschedule != null) ...[
                const SizedBox(height: Gaps.md),
                _RescheduleCard(booking: b),
              ],
              const SizedBox(height: Gaps.md),
              _Actions(booking: b, now: now),
              if (b.status == BookingStatus.completed) ...[
                const SizedBox(height: Gaps.md),
                BookingReviewCard(bookingId: b.id, route: ClientRoutes.review(b.id)),
              ],
              if (finished) ...[
                const SizedBox(height: Gaps.md),
                BookingDisputeCard(bookingId: b.id, route: ClientRoutes.dispute(b.id)),
              ],
              if (!finished || b.status == BookingStatus.completed) ...[
                const SizedBox(height: Gaps.lg),
                const SectionHeader(title: 'Consultation'),
                Card(
                  child: Column(
                    children: [
                      ListTile(
                        leading: Icon(modeIcon(b.mode)),
                        title: const Text('Consultation room'),
                        subtitle: Text('Join your ${b.mode.label.toLowerCase()} consultation'),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => context.push(ClientRoutes.consultation(b.id)),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.chat_bubble_outline_rounded),
                        title: const Text('Messages'),
                        subtitle: const Text('Chat with your lawyer'),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => context.push(ClientRoutes.chat(b.id)),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.folder_outlined),
                        title: const Text('Documents'),
                        subtitle: const Text('Files shared for this consultation'),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => context.push(ClientRoutes.documents(b.id)),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: Gaps.lg),
              const SectionHeader(title: 'Payment'),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(Gaps.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      PriceBreakdown(
                        consultationFee: b.price.consultationFee,
                        platformFee: b.price.platformFee,
                        tax: b.price.tax,
                        total: b.price.total,
                        refund: b.refundAmount,
                      ),
                      if (b.paidAt != null)
                        Text(
                          'Paid on ${Fmt.dayTime(b.paidAt!, now: now)}',
                          style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                      if (b.refundedAt != null)
                        Text(
                          'Refunded on ${Fmt.dayTime(b.refundedAt!, now: now)}',
                          style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: Gaps.lg),
              OutlinedButton.icon(
                onPressed: () => context.push(ClientRoutes.newSupportRequest(bookingId: b.id)),
                icon: const Icon(Icons.support_agent_outlined),
                label: const Text('Get help with this booking'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Why a paid booking ended, with the reason given, for the refund banners
  /// (the status alone only says a refund is due).
  String? _whyEnded(Booking b) {
    final c = b.cancellation;
    final reason = c?.reason ?? b.rejectionReason;
    final who = switch (c?.by) {
      'LAWYER' => 'The lawyer cancelled this booking.',
      'SYSTEM' => 'The booking was cancelled automatically.',
      'CLIENT' => 'You cancelled this booking.',
      _ when b.rejectionReason != null => 'The lawyer declined this booking.',
      _ => null,
    };
    if (who == null) return null;
    return reason == null ? who : '$who "$reason"';
  }

  /// Plain-language explanation of the current status.
  Widget? _whatNext(Booking b, DateTime now) {
    final (title, message, tone) = switch (b.status) {
      BookingStatus.pending || BookingStatus.paymentPending when b.canPayAt(now) => (
        'Complete your payment',
        'This time is held for you until ${Fmt.time(b.holdExpiresAt!)}. Pay to send the '
            'booking to the lawyer.',
        BannerTone.info,
      ),
      BookingStatus.pending || BookingStatus.paymentPending => (
        'Hold expired',
        'This time is no longer reserved.',
        BannerTone.error,
      ),
      BookingStatus.confirmed => (
        'Waiting for the lawyer',
        b.acceptBy == null
            ? 'Your payment is received. The lawyer will confirm shortly.'
            : 'Your payment is received. The lawyer has until ${Fmt.dayTime(b.acceptBy!, now: now)} '
                  'to confirm; otherwise you are refunded in full.',
        BannerTone.info,
      ),
      BookingStatus.accepted => (
        'You are all set',
        'The lawyer confirmed your consultation. Starts ${Fmt.until(b.startAt, now: now)}.',
        BannerTone.success,
      ),
      BookingStatus.rejected => (
        'The lawyer declined',
        [
          if (b.rejectionReason != null) '"${b.rejectionReason}"',
          if (b.paidAt != null) 'You are refunded in full.',
        ].join(' '),
        BannerTone.error,
      ),
      BookingStatus.cancelled => (
        'Booking cancelled',
        [
          if (b.cancellation?.by == 'SYSTEM')
            'The booking was cancelled automatically.'
          else if (b.cancellation?.by == 'LAWYER')
            'The lawyer cancelled this booking.',
          if (b.cancellation?.reason != null) '"${b.cancellation!.reason}"',
          if (b.refundAmount > 0) 'A refund of ${Fmt.money(b.refundAmount)} is due.',
        ].join(' '),
        BannerTone.error,
      ),
      // A paid booking that ends goes straight to a refund: keep saying why.
      BookingStatus.refundPending => (
        'Refund in progress',
        [
          ?_whyEnded(b),
          'A refund of ${Fmt.money(b.refundAmount)} is on its way to your original payment '
              'method. Banks usually take 5–7 working days.',
        ].join(' '),
        BannerTone.info,
      ),
      BookingStatus.refunded => (
        'Refunded',
        [
          ?_whyEnded(b),
          '${Fmt.money(b.refundAmount)} was refunded to your original payment method.',
        ].join(' '),
        BannerTone.success,
      ),
      BookingStatus.inProgress => (
        'Consultation in progress',
        'Your consultation has started.',
        BannerTone.success,
      ),
      BookingStatus.completed => (
        'Consultation completed',
        'We hope it helped.',
        BannerTone.success,
      ),
      _ => (null, null, null),
    };
    if (title == null || message == null || tone == null) return null;
    return MessageBanner(key: const Key('bookingNext'), title: title, message: message, tone: tone);
  }
}

class _RescheduleCard extends ConsumerStatefulWidget {
  const _RescheduleCard({required this.booking});

  final Booking booking;

  @override
  ConsumerState<_RescheduleCard> createState() => _RescheduleCardState();
}

class _RescheduleCardState extends ConsumerState<_RescheduleCard> {
  bool _busy = false;

  Future<void> _respond(String response) async {
    setState(() => _busy = true);
    await runBookingAction(
      context,
      ref,
      widget.booking.id,
      () => ref.read(bookingsRepositoryProvider).respondReschedule(widget.booking.id, response),
      success: switch (response) {
        'accept' => 'New time accepted',
        'decline' => 'Request declined; the original time stands',
        _ => 'Request withdrawn',
      },
    );
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.booking.reschedule!;
    final mine = r.requestedBy == 'CLIENT';
    final canRespond = widget.booking.can(BookingActions.respondReschedule);
    final text = Theme.of(context).textTheme;
    return Card(
      key: const Key('rescheduleCard'),
      child: Padding(
        padding: const EdgeInsets.all(Gaps.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              mine ? 'You asked to move this booking' : 'The lawyer asked to move this booking',
              style: text.titleSmall,
            ),
            const SizedBox(height: Gaps.sm),
            DetailRow(
              icon: Icons.update_rounded,
              label: 'Proposed time',
              value: '${Fmt.day(r.startAt)}, ${Fmt.timeRange(r.startAt, r.endAt)}',
            ),
            if (r.reason != null) Text('"${r.reason}"', style: text.bodyMedium),
            if (canRespond) ...[
              const SizedBox(height: Gaps.sm),
              if (mine)
                OutlinedButton(
                  onPressed: _busy ? null : () => _respond('withdraw'),
                  child: const Text('Withdraw request'),
                )
              else
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _busy ? null : () => _respond('decline'),
                        child: const Text('Decline'),
                      ),
                    ),
                    const SizedBox(width: Gaps.sm),
                    Expanded(
                      child: FilledButton(
                        key: const Key('acceptReschedule'),
                        onPressed: _busy ? null : () => _respond('accept'),
                        child: const Text('Accept'),
                      ),
                    ),
                  ],
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Actions extends ConsumerWidget {
  const _Actions({required this.booking, required this.now});

  final Booking booking;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final b = booking;
    final buttons = <Widget>[
      if (b.canPayAt(now))
        FilledButton.icon(
          key: const Key('payBooking'),
          onPressed: () => context.push(ClientRoutes.pay(b.id)),
          icon: const Icon(Icons.lock_outline_rounded),
          label: Text('Pay ${Fmt.money(b.price.total)}'),
        ),
      if (b.can(BookingActions.reschedule) && b.reschedule == null)
        OutlinedButton.icon(
          key: const Key('rescheduleBooking'),
          onPressed: () => context.push(ClientRoutes.reschedule(b.id)),
          icon: const Icon(Icons.update_rounded),
          label: const Text('Reschedule'),
        ),
      if (b.can(BookingActions.cancel))
        TextButton.icon(
          key: const Key('cancelBooking'),
          style: TextButton.styleFrom(
            foregroundColor: Theme.of(context).colorScheme.error,
            minimumSize: const Size.fromHeight(48),
          ),
          onPressed: () => _confirmCancel(context, ref, b),
          icon: const Icon(Icons.event_busy_outlined),
          label: const Text('Cancel booking'),
        ),
    ];
    if (buttons.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, button) in buttons.indexed) ...[
          if (i > 0) const SizedBox(height: Gaps.sm),
          button,
        ],
      ],
    );
  }

  Future<void> _confirmCancel(BuildContext context, WidgetRef ref, Booking b) async {
    // The dialog returns the reason ('' when none), or null to keep the booking.
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => _CancelDialog(paid: b.paidAt != null),
    );
    if (reason == null || !context.mounted) return;
    await runBookingAction(
      context,
      ref,
      b.id,
      () => ref.read(bookingsRepositoryProvider).cancel(b.id, reason: reason),
      success: 'Booking cancelled',
    );
  }
}

/// Confirms a cancellation and collects an optional reason. Owns its text
/// controller so it lives as long as the dialog, including its exit animation.
class _CancelDialog extends StatefulWidget {
  const _CancelDialog({required this.paid});

  final bool paid;

  @override
  State<_CancelDialog> createState() => _CancelDialogState();
}

class _CancelDialogState extends State<_CancelDialog> {
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      icon: const Icon(Icons.event_busy_outlined),
      title: const Text('Cancel this booking?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.paid
                ? 'Any refund follows the cancellation policy agreed when you booked, based '
                      'on how much notice you give. You will see the amount once cancelled.'
                : 'The held time will be released.',
          ),
          const SizedBox(height: Gaps.md),
          TextField(
            controller: _reason,
            maxLength: 1000,
            maxLines: 3,
            minLines: 1,
            decoration: const InputDecoration(labelText: 'Reason (optional)'),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Keep booking')),
        FilledButton(
          key: const Key('confirmCancel'),
          style: FilledButton.styleFrom(
            backgroundColor: Theme.of(context).colorScheme.error,
            minimumSize: const Size(120, 44),
          ),
          onPressed: () => Navigator.of(context).pop(_reason.text),
          child: const Text('Cancel booking'),
        ),
      ],
    );
  }
}

/// Runs a booking action, shows the outcome, and refreshes every view of the
/// booking with the server's answer.
Future<void> runBookingAction(
  BuildContext context,
  WidgetRef ref,
  String bookingId,
  Future<Booking> Function() action, {
  required String success,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    await action();
    messenger.showSnackBar(SnackBar(content: Text(success)));
  } on Object catch (e) {
    final d = describeError(e);
    messenger.showSnackBar(SnackBar(content: Text(d.message)));
  }
  ref.invalidate(bookingProvider(bookingId));
  invalidateBookingsFromWidget(ref);
}

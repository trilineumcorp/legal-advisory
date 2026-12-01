import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/errors/error_messages.dart';
import '../../../core/format/formatters.dart';
import '../../../core/theme/app_theme.dart' show Gaps;
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/paged_list.dart';
import '../../../core/widgets/responsive.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/states.dart';
import '../../auth/application/auth_flow.dart';
import '../../bookings/application/booking_providers.dart';
import '../../bookings/data/booking_models.dart';
import '../../bookings/data/bookings_repository.dart';
import '../../bookings/presentation/widgets/booking_widgets.dart';
import '../../lawyers/presentation/widgets/lawyer_widgets.dart';
import '../../support/presentation/dispute_screens.dart';
import '../application/lawyer_providers.dart';
import '../lawyer_routes.dart';
import 'widgets/lawyer_ui.dart';

/// The lawyer's bookings: requests to answer, upcoming and past.
class LawyerBookingsScreen extends StatelessWidget {
  const LawyerBookingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: LawyerBookingsTab.values.length,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Bookings'),
          bottom: TabBar(tabs: [for (final t in LawyerBookingsTab.values) Tab(text: t.label)]),
        ),
        body: ApprovalGate(
          what: 'bookings',
          child: TabBarView(children: [for (final t in LawyerBookingsTab.values) _List(tab: t)]),
        ),
      ),
    );
  }
}

class _List extends ConsumerWidget {
  const _List({required this.tab});

  final LawyerBookingsTab tab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = lawyerBookingsProvider(tab);
    final value = ref.watch(provider);
    final notifier = ref.read(provider.notifier);
    final now = ref.watch(clockProvider)();
    return PagedListView<Booking>(
      key: PageStorageKey(tab),
      value: value,
      onRefresh: () => ref.refresh(provider.future),
      onLoadMore: notifier.loadMore,
      onRetryLoadMore: notifier.retryLoadMore,
      itemBuilder: (context, b) => BookingCard(
        booking: b,
        now: now,
        title: b.clientName ?? 'Client',
        showPrice: false,
        onTap: () => context.push(LawyerRoutes.booking(b.id)),
      ),
      empty: EmptyState(
        icon: switch (tab) {
          LawyerBookingsTab.requests => Icons.mark_email_read_outlined,
          LawyerBookingsTab.upcoming => Icons.event_available_outlined,
          LawyerBookingsTab.past => Icons.history_rounded,
        },
        title: switch (tab) {
          LawyerBookingsTab.requests => 'No requests',
          LawyerBookingsTab.upcoming => 'No upcoming consultations',
          LawyerBookingsTab.past => 'No past consultations',
        },
        message: switch (tab) {
          LawyerBookingsTab.requests =>
            'Paid bookings waiting for you to accept, and reschedule requests, appear here.',
          LawyerBookingsTab.upcoming => 'Consultations you have accepted appear here.',
          LawyerBookingsTab.past => 'Completed, cancelled and declined bookings appear here.',
        },
      ),
    );
  }
}

/// One booking as the lawyer sees it, with the actions the server allows.
class LawyerBookingDetailsScreen extends ConsumerStatefulWidget {
  const LawyerBookingDetailsScreen({super.key, required this.bookingId});

  final String bookingId;

  @override
  ConsumerState<LawyerBookingDetailsScreen> createState() => _LawyerBookingDetailsScreenState();
}

class _LawyerBookingDetailsScreenState extends ConsumerState<LawyerBookingDetailsScreen> {
  bool _busy = false;

  Future<void> _act(Future<Booking> Function() action, String done) async {
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await action();
      messenger.showSnackBar(SnackBar(content: Text(done)));
    } on Object catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(describeError(e).message)));
    } finally {
      ref.invalidate(bookingProvider(widget.bookingId));
      invalidateLawyerBookings(ref);
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _withReason({
    required String title,
    required String message,
    required String confirm,
    required Future<Booking> Function(String reason) action,
    required String done,
  }) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => _ReasonDialog(title: title, message: message, confirm: confirm),
    );
    if (reason == null) return;
    await _act(() => action(reason), done);
  }

  @override
  Widget build(BuildContext context) {
    final booking = ref.watch(bookingProvider(widget.bookingId));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Booking'),
        bottom: _busy
            ? const PreferredSize(
                preferredSize: Size.fromHeight(2),
                child: LinearProgressIndicator(),
              )
            : null,
      ),
      body: switch (booking) {
        AsyncValue(:final value?) => RefreshIndicator(
          onRefresh: () => ref.refresh(bookingProvider(widget.bookingId).future),
          child: _details(context, value),
        ),
        AsyncError(:final error) =>
          error is ApiException && error.status == 404
              ? const EmptyState(
                  icon: Icons.search_off_rounded,
                  title: 'Booking not found',
                  message: 'This booking does not exist or is with another lawyer.',
                )
              : ErrorState(
                  error: error,
                  onRetry: () => ref.invalidate(bookingProvider(widget.bookingId)),
                ),
        _ => const SkeletonList(count: 3, avatar: false, lines: 4),
      },
    );
  }

  Widget _details(BuildContext context, Booking b) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final now = ref.watch(clockProvider)();
    final repo = ref.read(bookingsRepositoryProvider);
    final client = b.clientName ?? 'Client';
    final r = b.reschedule;

    final actions = <Widget>[
      if (b.can(BookingActions.accept))
        FilledButton.icon(
          key: const Key('acceptBooking'),
          onPressed: _busy ? null : () => _act(() => repo.accept(b.id), 'Booking accepted'),
          icon: const Icon(Icons.check_rounded),
          label: const Text('Accept booking'),
        ),
      if (b.can(BookingActions.start))
        FilledButton.icon(
          key: const Key('startConsultation'),
          onPressed: _busy ? null : () => _act(() => repo.start(b.id), 'Consultation started'),
          icon: const Icon(Icons.play_arrow_rounded),
          label: const Text('Start consultation'),
        ),
      if (b.can(BookingActions.complete))
        FilledButton.icon(
          key: const Key('completeConsultation'),
          onPressed: _busy ? null : () => _act(() => repo.complete(b.id), 'Marked as completed'),
          icon: const Icon(Icons.task_alt_rounded),
          label: const Text('Mark as completed'),
        ),
      if (b.can(BookingActions.reschedule) && r == null)
        OutlinedButton.icon(
          onPressed: _busy ? null : () => context.push('${LawyerRoutes.booking(b.id)}/reschedule'),
          icon: const Icon(Icons.update_rounded),
          label: const Text('Propose another time'),
        ),
      if (b.can(BookingActions.reject))
        OutlinedButton.icon(
          key: const Key('rejectBooking'),
          onPressed: _busy
              ? null
              : () => _withReason(
                  title: 'Decline this booking?',
                  message: '$client will see your reason and be refunded in full.',
                  confirm: 'Decline',
                  action: (reason) => repo.reject(b.id, reason),
                  done: 'Booking declined',
                ),
          icon: const Icon(Icons.close_rounded),
          label: const Text('Decline'),
        ),
      if (b.can(BookingActions.cancel))
        TextButton.icon(
          key: const Key('lawyerCancel'),
          style: TextButton.styleFrom(
            foregroundColor: scheme.error,
            minimumSize: const Size.fromHeight(48),
          ),
          onPressed: _busy
              ? null
              : () => _withReason(
                  title: 'Cancel this booking?',
                  message: '$client will be refunded in full and see your reason.',
                  confirm: 'Cancel booking',
                  action: (reason) => repo.cancel(b.id, reason: reason),
                  done: 'Booking cancelled',
                ),
          icon: const Icon(Icons.event_busy_outlined),
          label: const Text('Cancel booking'),
        ),
    ];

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
                  Text(b.reference, style: text.labelLarge),
                ],
              ),
              const SizedBox(height: Gaps.md),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(Gaps.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            backgroundColor: scheme.primaryContainer,
                            child: Text(client.isEmpty ? '?' : client[0].toUpperCase()),
                          ),
                          const SizedBox(width: Gaps.sm + 4),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(client, key: const Key('clientName'), style: text.titleMedium),
                                Text(b.serviceTitle, style: text.bodyMedium),
                              ],
                            ),
                          ),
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
                      DetailRow(
                        icon: Icons.currency_rupee_rounded,
                        label: 'Consultation fee',
                        value: Fmt.money(b.price.consultationFee),
                      ),
                    ],
                  ),
                ),
              ),
              if (b.status == BookingStatus.confirmed && b.acceptBy != null) ...[
                const SizedBox(height: Gaps.md),
                MessageBanner(
                  key: const Key('acceptByBanner'),
                  tone: BannerTone.info,
                  title: 'Paid · waiting for you',
                  message:
                      'Accept by ${Fmt.dayTime(b.acceptBy!, now: now)}. If you do not, the booking is '
                      'declined automatically and $client is refunded.',
                ),
              ],
              if (r != null) ...[
                const SizedBox(height: Gaps.md),
                Card(
                  key: const Key('lawyerRescheduleCard'),
                  child: Padding(
                    padding: const EdgeInsets.all(Gaps.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          r.requestedBy == 'LAWYER'
                              ? 'You proposed a new time'
                              : '$client asked to move this booking',
                          style: text.titleSmall,
                        ),
                        DetailRow(
                          icon: Icons.update_rounded,
                          label: 'Proposed',
                          value: '${Fmt.day(r.startAt)}, ${Fmt.timeRange(r.startAt, r.endAt)}',
                        ),
                        if (r.reason != null) Text('"${r.reason}"'),
                        if (b.can(BookingActions.respondReschedule)) ...[
                          const SizedBox(height: Gaps.sm),
                          if (r.requestedBy == 'LAWYER')
                            OutlinedButton(
                              onPressed: _busy
                                  ? null
                                  : () => _act(
                                      () => repo.respondReschedule(b.id, 'withdraw'),
                                      'Proposal withdrawn',
                                    ),
                              child: const Text('Withdraw proposal'),
                            )
                          else
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: _busy
                                        ? null
                                        : () => _act(
                                            () => repo.respondReschedule(b.id, 'decline'),
                                            'Request declined',
                                          ),
                                    child: const Text('Decline'),
                                  ),
                                ),
                                const SizedBox(width: Gaps.sm),
                                Expanded(
                                  child: FilledButton(
                                    key: const Key('lawyerAcceptReschedule'),
                                    onPressed: _busy
                                        ? null
                                        : () => _act(
                                            () => repo.respondReschedule(b.id, 'accept'),
                                            'New time accepted',
                                          ),
                                    child: const Text('Accept'),
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
              if (b.rejectionReason != null || b.cancellation != null) ...[
                const SizedBox(height: Gaps.md),
                MessageBanner(
                  tone: BannerTone.error,
                  title: b.status.label,
                  message: b.rejectionReason ?? b.cancellation?.reason ?? 'No reason given.',
                ),
              ],
              const SizedBox(height: Gaps.md),
              BookingDisputeCard(
                bookingId: b.id,
                route: LawyerRoutes.bookingDispute(b.id),
                lawyer: true,
              ),
              if (actions.isNotEmpty) ...[
                const SizedBox(height: Gaps.lg),
                for (final (i, a) in actions.indexed) ...[
                  if (i > 0) const SizedBox(height: Gaps.sm),
                  a,
                ],
              ],
              const SizedBox(height: Gaps.lg),
              const SectionHeader(title: 'Consultation'),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: Icon(modeIcon(b.mode)),
                      title: const Text('Consultation room'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => context.push(LawyerRoutes.consultation(b.id)),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.chat_bubble_outline_rounded),
                      title: const Text('Messages'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => context.push(LawyerRoutes.chat(b.id)),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.folder_outlined),
                      title: const Text('Documents'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => context.push(LawyerRoutes.bookingDocuments(b.id)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: Gaps.md),
              Text(
                'Your earnings for completed consultations are under Earnings.',
                textAlign: TextAlign.center,
                style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Asks for a reason (at least 5 characters), returned on confirm.
class _ReasonDialog extends StatefulWidget {
  const _ReasonDialog({required this.title, required this.message, required this.confirm});

  final String title;
  final String message;
  final String confirm;

  @override
  State<_ReasonDialog> createState() => _ReasonDialogState();
}

class _ReasonDialogState extends State<_ReasonDialog> {
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final valid = _reason.text.trim().length >= 5;
    return AlertDialog(
      scrollable: true,
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.message),
          const SizedBox(height: Gaps.md),
          TextField(
            key: const Key('reasonField'),
            controller: _reason,
            maxLength: 1000,
            minLines: 2,
            maxLines: 4,
            decoration: const InputDecoration(labelText: 'Reason (required)'),
            onChanged: (_) => setState(() {}),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Back')),
        FilledButton(
          key: const Key('confirmReason'),
          style: FilledButton.styleFrom(
            backgroundColor: Theme.of(context).colorScheme.error,
            minimumSize: const Size(110, 44),
          ),
          onPressed: valid ? () => Navigator.pop(context, _reason.text.trim()) : null,
          child: Text(widget.confirm),
        ),
      ],
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/error_messages.dart';
import '../../../core/format/formatters.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/responsive.dart';
import '../../../core/widgets/states.dart';
import '../data/support_models.dart';
import '../data/support_repository.dart';

/// The booking page's entry to a dispute: raise one (client), follow it, or
/// answer it (lawyer). Hidden when there is nothing to show.
class BookingDisputeCard extends ConsumerWidget {
  const BookingDisputeCard({
    super.key,
    required this.bookingId,
    required this.route,
    this.lawyer = false,
  });

  final String bookingId;
  final String route;
  final bool lawyer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(bookingDisputeProvider(bookingId)).value;
    if (value == null) return const SizedBox.shrink();
    final d = value.dispute;
    if (d == null && !value.canDispute) return const SizedBox.shrink();
    final (title, subtitle) = d == null
        ? (
            'Report a problem with this booking',
            'Disputes can be raised for 7 days after a booking ends',
          )
        : lawyer
        ? (
            d.status.isOpen ? 'The client has disputed this booking' : 'Dispute: ${d.status.label}',
            d.status.isOpen
                ? (d.lawyerResponded
                      ? 'You have responded. Our team is reviewing it.'
                      : 'Tell our team your side')
                : (d.outcome?.label ?? d.status.label),
          )
        : ('Dispute: ${d.status.label}', d.outcome?.label ?? d.reason.label);
    return Card(
      child: ListTile(
        key: const Key('bookingDispute'),
        leading: Icon(d == null ? Icons.report_problem_outlined : Icons.gavel_rounded),
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () => context.push(route),
      ),
    );
  }
}

/// What the parties see once a dispute exists.
class _DisputeSummary extends StatelessWidget {
  const _DisputeSummary({required this.dispute, required this.lawyer});

  final Dispute dispute;
  final bool lawyer;

  @override
  Widget build(BuildContext context) {
    final d = dispute;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (d.status == DisputeStatus.resolved)
          MessageBanner(
            key: const Key('disputeDecision'),
            tone: d.outcome == DisputeOutcome.noRefund ? BannerTone.info : BannerTone.success,
            title:
                'Decision: ${d.outcome?.label ?? 'Decided'}${d.refundAmount > 0 ? ' of ${Fmt.money(d.refundAmount)}' : ''}',
            message: d.resolution ?? '',
          )
        else if (d.status == DisputeStatus.withdrawn)
          const MessageBanner(
            tone: BannerTone.info,
            title: 'Withdrawn',
            message: 'This dispute was withdrawn.',
          )
        else
          MessageBanner(
            tone: BannerTone.info,
            title: d.status.label,
            message: lawyer
                ? 'Our team will review both sides and decide. Your earnings for this booking are held until then.'
                : 'Our team will review it and reply in your support request.',
          ),
        const SizedBox(height: Gaps.lg),
        Text(lawyer ? "The client's claim" : 'Your claim', style: text.titleMedium),
        const SizedBox(height: Gaps.sm),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(Gaps.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(d.reason.label, style: text.titleSmall),
                Text(
                  'Asked for: ${d.requestedOutcome.label.toLowerCase()} · ${Fmt.day(d.createdAt)}',
                  style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                ),
                const SizedBox(height: Gaps.sm),
                Text(d.description),
              ],
            ),
          ),
        ),
        if (lawyer && d.lawyerResponse != null) ...[
          const SizedBox(height: Gaps.lg),
          Text('Your response', style: text.titleMedium),
          const SizedBox(height: Gaps.sm),
          Card(
            child: Padding(padding: const EdgeInsets.all(Gaps.md), child: Text(d.lawyerResponse!)),
          ),
        ],
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Client
// ---------------------------------------------------------------------------

/// The client raises a dispute on a booking, or follows the one they raised.
class ClientDisputeScreen extends ConsumerStatefulWidget {
  const ClientDisputeScreen({super.key, required this.bookingId, required this.ticketRoute});

  final String bookingId;
  final String Function(String ticketId) ticketRoute;

  @override
  ConsumerState<ClientDisputeScreen> createState() => _ClientDisputeScreenState();
}

class _ClientDisputeScreenState extends ConsumerState<ClientDisputeScreen> {
  DisputeReason? _reason;
  RequestedOutcome? _outcome;
  final _description = TextEditingController();
  bool _busy = false;
  ErrorDisplay? _error;

  @override
  void initState() {
    super.initState();
    _description.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  bool get _valid => _reason != null && _outcome != null && _description.text.trim().length >= 20;

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(supportRepositoryProvider)
          .openDispute(
            widget.bookingId,
            reason: _reason!,
            description: _description.text,
            outcome: _outcome!,
          );
      ref.invalidate(bookingDisputeProvider(widget.bookingId));
      ref.invalidate(supportTicketsProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Dispute sent. We will reply in your support request.')),
        );
      }
    } catch (e) {
      if (mounted) setState(() => _error = describeError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _withdraw() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Withdraw your dispute?'),
        content: const Text(
          'Our team will stop reviewing it. You cannot raise it again for this booking.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Keep it')),
          FilledButton(
            key: const Key('confirmWithdraw'),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Withdraw'),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(supportRepositoryProvider).withdraw(widget.bookingId);
      ref.invalidate(bookingDisputeProvider(widget.bookingId));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(describeError(e).message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(bookingDisputeProvider(widget.bookingId));
    return Scaffold(
      appBar: AppBar(title: const Text('Booking dispute')),
      body: state.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ErrorState(
          error: e,
          onRetry: () => ref.invalidate(bookingDisputeProvider(widget.bookingId)),
        ),
        data: (value) => ListView(
          padding: const EdgeInsets.all(Gaps.md),
          children: [
            ContentWidth(
              child: value.dispute != null
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _DisputeSummary(dispute: value.dispute!, lawyer: false),
                        const SizedBox(height: Gaps.lg),
                        if (value.dispute!.ticketId != null)
                          FilledButton.tonalIcon(
                            key: const Key('openDisputeTicket'),
                            onPressed: () =>
                                context.push(widget.ticketRoute(value.dispute!.ticketId!)),
                            icon: const Icon(Icons.forum_outlined),
                            label: const Text('Open the support request'),
                          ),
                        if (value.dispute!.status.isOpen) ...[
                          const SizedBox(height: Gaps.sm),
                          TextButton(
                            key: const Key('withdrawDispute'),
                            onPressed: _withdraw,
                            child: const Text('Withdraw dispute'),
                          ),
                        ],
                      ],
                    )
                  : value.canDispute
                  ? _form(context)
                  : EmptyState(
                      compact: true,
                      icon: Icons.info_outline_rounded,
                      title: 'This booking cannot be disputed',
                      message: value.reason.isEmpty
                          ? 'Contact support if you need help.'
                          : value.reason,
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _form(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('What went wrong?', style: text.titleMedium),
        const SizedBox(height: Gaps.xs),
        Text(
          'Our team reviews every dispute and asks the lawyer for their side. The lawyer will see what you write here.',
          style: text.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: Gaps.sm),
        RadioGroup<DisputeReason>(
          groupValue: _reason,
          onChanged: (v) => setState(() => _reason = v),
          child: Column(
            children: [
              for (final r in DisputeReason.choices)
                RadioListTile<DisputeReason>(
                  key: Key('reason-${r.code}'),
                  contentPadding: EdgeInsets.zero,
                  value: r,
                  title: Text(r.label),
                ),
            ],
          ),
        ),
        const SizedBox(height: Gaps.md),
        TextField(
          key: const Key('disputeDescription'),
          controller: _description,
          minLines: 4,
          maxLines: 8,
          maxLength: 5000,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: 'Tell us what happened',
            helperText: 'At least 20 characters',
            alignLabelWithHint: true,
            errorText: _error?.fieldErrors['description'],
          ),
        ),
        const SizedBox(height: Gaps.md),
        Text('What would you like?', style: text.titleMedium),
        const SizedBox(height: Gaps.sm),
        Wrap(
          spacing: Gaps.sm,
          children: [
            for (final o in RequestedOutcome.choices)
              ChoiceChip(
                key: Key('outcome-${o.code}'),
                label: Text(o.label),
                selected: _outcome == o,
                onSelected: (_) => setState(() => _outcome = o),
              ),
          ],
        ),
        if (_error != null) ...[
          const SizedBox(height: Gaps.md),
          MessageBanner(tone: BannerTone.error, title: _error!.title, message: _error!.message),
        ],
        const SizedBox(height: Gaps.lg),
        LoadingButton(
          key: const Key('submitDispute'),
          label: 'Send dispute',
          loading: _busy,
          onPressed: _valid ? _submit : null,
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Lawyer
// ---------------------------------------------------------------------------

/// The lawyer reads a dispute about their booking and answers it once.
class LawyerDisputeScreen extends ConsumerStatefulWidget {
  const LawyerDisputeScreen({super.key, required this.bookingId});

  final String bookingId;

  @override
  ConsumerState<LawyerDisputeScreen> createState() => _LawyerDisputeScreenState();
}

class _LawyerDisputeScreenState extends ConsumerState<LawyerDisputeScreen> {
  final _statement = TextEditingController();
  bool _busy = false;
  ErrorDisplay? _error;

  @override
  void initState() {
    super.initState();
    _statement.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _statement.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(supportRepositoryProvider).respond(widget.bookingId, _statement.text);
      ref.invalidate(bookingDisputeProvider(widget.bookingId));
    } catch (e) {
      if (mounted) setState(() => _error = describeError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(bookingDisputeProvider(widget.bookingId));
    return Scaffold(
      appBar: AppBar(title: const Text('Booking dispute')),
      body: state.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ErrorState(
          error: e,
          onRetry: () => ref.invalidate(bookingDisputeProvider(widget.bookingId)),
        ),
        data: (value) {
          final d = value.dispute;
          if (d == null) {
            return const EmptyState(
              icon: Icons.check_circle_outline_rounded,
              title: 'No dispute',
              message: 'The client has not disputed this booking.',
            );
          }
          final canRespond = d.status.isOpen && !d.lawyerResponded;
          return ListView(
            padding: const EdgeInsets.all(Gaps.md),
            children: [
              ContentWidth(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _DisputeSummary(dispute: d, lawyer: true),
                    if (canRespond) ...[
                      const SizedBox(height: Gaps.lg),
                      Text('Your side', style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: Gaps.sm),
                      TextField(
                        key: const Key('lawyerStatement'),
                        controller: _statement,
                        minLines: 4,
                        maxLines: 8,
                        maxLength: 5000,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: InputDecoration(
                          labelText: 'What happened, from your side',
                          helperText:
                              'Our team sees this; the client does not. You can send it once.',
                          alignLabelWithHint: true,
                          errorText: _error?.fieldErrors['statement'],
                        ),
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: Gaps.sm),
                        MessageBanner(
                          tone: BannerTone.error,
                          title: _error!.title,
                          message: _error!.message,
                        ),
                      ],
                      const SizedBox(height: Gaps.md),
                      LoadingButton(
                        key: const Key('sendStatement'),
                        label: 'Send response',
                        loading: _busy,
                        onPressed: _statement.text.trim().length >= 10 ? _send : null,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/format/formatters.dart';
import '../../../core/theme/app_theme.dart' show Gaps;
import '../../../core/widgets/paged_list.dart';
import '../../../core/widgets/responsive.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/states.dart';
import '../../auth/application/auth_flow.dart';
import '../application/lawyer_providers.dart';
import '../data/earnings_models.dart';
import '../lawyer_routes.dart';
import 'widgets/lawyer_ui.dart';

/// Reporting periods offered in the app.
enum EarningsRange {
  week('Last 7 days'),
  month('Last 30 days'),
  thisMonth('This month'),
  custom('Custom');

  const EarningsRange(this.label);

  final String label;

  EarningsPeriod period(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    return switch (this) {
      week => (from: today.subtract(const Duration(days: 6)), to: today),
      month => (from: today.subtract(const Duration(days: 29)), to: today),
      thisMonth => (from: DateTime(now.year, now.month), to: today),
      custom => (from: null, to: null),
    };
  }
}

String _signed(int paise, String currency) =>
    paise > 0 ? '+${Fmt.money(paise, currency)}' : Fmt.money(paise, currency);

/// Earnings: balances, what has been paid out, a period's breakdown, recent
/// payouts and transactions. Every figure comes from the server's ledger.
/// Nothing is loaded until the lawyer is verified.
class LawyerEarningsScreen extends StatelessWidget {
  const LawyerEarningsScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Earnings')),
    body: const ApprovalGate(what: 'earnings', child: _EarningsView()),
  );
}

class _EarningsView extends ConsumerStatefulWidget {
  const _EarningsView();

  @override
  ConsumerState<_EarningsView> createState() => _EarningsViewState();
}

class _EarningsViewState extends ConsumerState<_EarningsView> {
  EarningsRange _range = EarningsRange.month;
  EarningsPeriod? _custom;

  EarningsPeriod get _period => _range == EarningsRange.custom && _custom != null
      ? _custom!
      : _range.period(ref.read(clockProvider)().toLocal());

  Future<void> _pickCustom() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 2),
      lastDate: now,
    );
    if (picked != null) {
      setState(() {
        _range = EarningsRange.custom;
        _custom = (from: picked.start, to: picked.end);
      });
    }
  }

  Future<EarningsDashboard> _refresh() {
    ref
      ..invalidate(payoutsProvider)
      ..invalidate(transactionsProvider(null));
    return ref.refresh(earningsProvider(_period).future);
  }

  @override
  Widget build(BuildContext context) {
    final provider = earningsProvider(_period);
    final value = ref.watch(provider);
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        padding: const EdgeInsets.all(Gaps.md),
        children: [
          ContentWidth(
            child: switch (value) {
              AsyncValue(:final value?) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Balances(dashboard: value),
                  const SizedBox(height: Gaps.lg),
                  Wrap(
                    spacing: Gaps.sm,
                    runSpacing: Gaps.sm,
                    children: [
                      for (final r in EarningsRange.values)
                        ChoiceChip(
                          key: ValueKey('range-${r.name}'),
                          label: Text(
                            r == EarningsRange.custom && _custom != null
                                ? '${Fmt.day(_custom!.from!)} – ${Fmt.day(_custom!.to!)}'
                                : r.label,
                          ),
                          selected: _range == r,
                          onSelected: (_) => r == EarningsRange.custom
                              ? _pickCustom()
                              : setState(() => _range = r),
                        ),
                    ],
                  ),
                  const SizedBox(height: Gaps.sm + 4),
                  _Breakdown(totals: value.period, currency: value.currency),
                  const SizedBox(height: Gaps.lg),
                  const _RecentPayouts(),
                  const SizedBox(height: Gaps.lg),
                  const _RecentTransactions(),
                  const SizedBox(height: Gaps.lg),
                  Text(
                    'Earnings from a consultation become available ${value.releaseAfterDays} days '
                    'after it is completed, or after any refund is paid, and are then paid out to your '
                    'bank. The platform fee is the commission agreed when each booking was made. A '
                    'refund to a client reduces your earnings by the refunded part of your fee.',
                    style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
              AsyncError(:final error) => ErrorState(
                error: error,
                onRetry: () => ref.invalidate(provider),
              ),
              _ => const Skeleton(child: SkeletonCard(avatar: false, lines: 4)),
            },
          ),
        ],
      ),
    );
  }
}

class _Balances extends StatelessWidget {
  const _Balances({required this.dashboard});

  final EarningsDashboard dashboard;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final b = dashboard.balances;
    final c = dashboard.currency;
    final onPrimary = scheme.onPrimary;
    Widget row(String label, int amount, String key) => Padding(
      padding: const EdgeInsets.only(top: Gaps.xs),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: text.bodyMedium?.copyWith(color: onPrimary.withValues(alpha: 0.85)),
            ),
          ),
          Text(
            Fmt.money(amount, c),
            key: Key(key),
            style: text.titleSmall?.copyWith(color: onPrimary),
          ),
        ],
      ),
    );
    return Card(
      key: const Key('balancesCard'),
      color: scheme.primary,
      child: Padding(
        padding: const EdgeInsets.all(Gaps.md + 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Available for payout', style: text.labelLarge?.copyWith(color: onPrimary)),
            const SizedBox(height: Gaps.xs),
            Text(
              Fmt.money(b.available, c),
              key: const Key('availableAmount'),
              style: text.displaySmall?.copyWith(color: onPrimary, fontWeight: FontWeight.w700),
            ),
            if (b.available < 0)
              Text(
                'Refunds after a payout are recovered from your next earnings.',
                style: text.bodySmall?.copyWith(color: onPrimary),
              ),
            const SizedBox(height: Gaps.sm),
            row('Pending', b.pending, 'pendingAmount'),
            row('In payout', b.inPayout, 'inPayoutAmount'),
            row('Paid out so far', dashboard.paidOut, 'paidOutAmount'),
          ],
        ),
      ),
    );
  }
}

class _Breakdown extends StatelessWidget {
  const _Breakdown({required this.totals, required this.currency});

  final LedgerTotals totals;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    Widget row(String label, int amount, {bool strong = false, Key? key}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(child: Text(label, style: strong ? text.titleSmall : text.bodyMedium)),
          Text(
            _signed(amount, currency),
            key: key,
            style: strong ? text.titleSmall : text.bodyMedium,
          ),
        ],
      ),
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(Gaps.md),
        child: Column(
          children: [
            row('Consultation fees', totals.bookingAmount),
            row('Platform fees', totals.platformFees),
            if (totals.refunds != 0) row('Refunds to clients', totals.refunds),
            if (totals.adjustments != 0) row('Adjustments', totals.adjustments),
            const Divider(),
            row('Net earnings', totals.net, strong: true, key: const Key('periodNet')),
          ],
        ),
      ),
    );
  }
}

class _RecentPayouts extends ConsumerWidget {
  const _RecentPayouts();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(payoutsProvider);
    final items = value.value?.items ?? const <LawyerPayout>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title: 'Payouts',
          action: items.isEmpty ? null : 'See all',
          onAction: () => context.push(LawyerRoutes.payouts),
        ),
        switch (value) {
          AsyncError(:final error) => ErrorState(
            compact: true,
            error: error,
            onRetry: () => ref.invalidate(payoutsProvider),
          ),
          AsyncValue(:final value?) when value.items.isEmpty => const EmptyState(
            compact: true,
            icon: Icons.account_balance_outlined,
            title: 'No payouts yet',
            message: 'Payouts of your available balance to your bank appear here.',
          ),
          AsyncValue(hasValue: true) => Column(
            children: [for (final p in items.take(3)) PayoutTile(payout: p)],
          ),
          _ => const Skeleton(child: SkeletonCard(avatar: false, lines: 2)),
        },
      ],
    );
  }
}

class _RecentTransactions extends ConsumerWidget {
  const _RecentTransactions();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(transactionsProvider(null));
    final items = value.value?.items ?? const <LedgerTransaction>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title: 'Transactions',
          action: items.isEmpty ? null : 'See all',
          onAction: () => context.push(LawyerRoutes.transactions),
        ),
        switch (value) {
          AsyncError(:final error) => ErrorState(
            compact: true,
            error: error,
            onRetry: () => ref.invalidate(transactionsProvider(null)),
          ),
          AsyncValue(:final value?) when value.items.isEmpty => const EmptyState(
            compact: true,
            icon: Icons.receipt_long_outlined,
            title: 'No transactions yet',
            message: 'Fees from paid consultations and payouts appear here.',
          ),
          AsyncValue(hasValue: true) => Column(
            children: [for (final t in items.take(5)) TransactionTile(transaction: t)],
          ),
          _ => const Skeleton(child: SkeletonCard(avatar: false, lines: 3)),
        },
      ],
    );
  }
}

/// One line of the statement.
class TransactionTile extends StatelessWidget {
  const TransactionTile({super.key, required this.transaction});

  final LedgerTransaction transaction;

  IconData get _icon => switch (transaction.type) {
    TransactionType.bookingAmount => Icons.gavel_rounded,
    TransactionType.platformFee => Icons.percent_rounded,
    TransactionType.refund => Icons.undo_rounded,
    TransactionType.adjustment => Icons.tune_rounded,
    TransactionType.payout => Icons.account_balance_outlined,
    TransactionType.payoutReversed => Icons.replay_rounded,
    TransactionType.unknown => Icons.receipt_long_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final t = transaction;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final bookingId = t.bookingId;
    final detail = t.type == TransactionType.adjustment ? t.description : t.bookingReference;
    return Card(
      key: ValueKey('transaction-${t.id}'),
      margin: const EdgeInsets.only(bottom: Gaps.sm),
      child: ListTile(
        onTap: bookingId == null ? null : () => context.push(LawyerRoutes.booking(bookingId)),
        leading: CircleAvatar(
          backgroundColor: scheme.secondaryContainer,
          foregroundColor: scheme.onSecondaryContainer,
          child: Icon(_icon),
        ),
        title: Text(t.type.label),
        subtitle: Text(
          [Fmt.dayTime(t.createdAt), ?detail].join(' · '),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: Text(
          _signed(t.amount, 'INR'),
          style: text.titleSmall?.copyWith(color: t.amount < 0 ? scheme.error : null),
        ),
      ),
    );
  }
}

/// A payout and where it stands.
class PayoutTile extends StatelessWidget {
  const PayoutTile({super.key, required this.payout});

  final LawyerPayout payout;

  @override
  Widget build(BuildContext context) {
    final p = payout;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final (bg, fg) = switch (p.status) {
      PayoutStatus.completed => (scheme.tertiaryContainer, scheme.onTertiaryContainer),
      PayoutStatus.failed ||
      PayoutStatus.reversed => (scheme.errorContainer, scheme.onErrorContainer),
      _ => (scheme.secondaryContainer, scheme.onSecondaryContainer),
    };
    final when = p.reversedAt ?? p.failedAt ?? p.paidAt ?? p.processingAt ?? p.createdAt;
    final detail = switch (p.status) {
      PayoutStatus.completed when p.utr != null => 'Bank reference ${p.utr}',
      PayoutStatus.failed || PayoutStatus.reversed => p.failureReason,
      PayoutStatus.pending => 'Being prepared',
      PayoutStatus.processing => 'Sent to your bank',
      _ => null,
    };
    return Card(
      key: ValueKey('payout-${p.id}'),
      margin: const EdgeInsets.only(bottom: Gaps.sm),
      child: ListTile(
        title: Text(Fmt.money(p.amount, p.currency), style: text.titleSmall),
        subtitle: Text(
          [Fmt.dayTime(when), ?detail].join(' · '),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: Gaps.sm, vertical: 2),
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
          child: Text(p.status.label, style: text.labelMedium?.copyWith(color: fg)),
        ),
      ),
    );
  }
}

/// The whole statement, newest first, with a filter by kind.
class LawyerTransactionsScreen extends StatelessWidget {
  const LawyerTransactionsScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Transactions')),
    body: const ApprovalGate(what: 'earnings', child: _TransactionsView()),
  );
}

class _TransactionsView extends ConsumerStatefulWidget {
  const _TransactionsView();

  @override
  ConsumerState<_TransactionsView> createState() => _TransactionsViewState();
}

class _TransactionsViewState extends ConsumerState<_TransactionsView> {
  TransactionType? _type;

  @override
  Widget build(BuildContext context) {
    final provider = transactionsProvider(_type);
    final value = ref.watch(provider);
    final notifier = ref.read(provider.notifier);
    return PagedListView<LedgerTransaction>(
      value: value,
      gridOnWide: false,
      header: Padding(
        padding: const EdgeInsets.fromLTRB(Gaps.md, Gaps.md, Gaps.md, 0),
        child: Wrap(
          spacing: Gaps.sm,
          runSpacing: Gaps.sm,
          children: [
            ChoiceChip(
              key: const Key('type-all'),
              label: const Text('All'),
              selected: _type == null,
              onSelected: (_) => setState(() => _type = null),
            ),
            for (final t in TransactionType.values)
              if (t != TransactionType.unknown)
                ChoiceChip(
                  key: Key('type-${t.code}'),
                  label: Text(t.label),
                  selected: _type == t,
                  onSelected: (_) => setState(() => _type = t),
                ),
          ],
        ),
      ),
      onRefresh: () => ref.refresh(provider.future),
      onLoadMore: notifier.loadMore,
      onRetryLoadMore: notifier.retryLoadMore,
      itemBuilder: (context, t) => TransactionTile(transaction: t),
      empty: const EmptyState(
        icon: Icons.receipt_long_outlined,
        title: 'No transactions',
        message: 'Fees from paid consultations, refunds and payouts appear here.',
      ),
    );
  }
}

/// Every payout, newest first.
class LawyerPayoutsScreen extends StatelessWidget {
  const LawyerPayoutsScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Payouts')),
    body: const ApprovalGate(what: 'earnings', child: _PayoutsView()),
  );
}

class _PayoutsView extends ConsumerWidget {
  const _PayoutsView();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(payoutsProvider);
    final notifier = ref.read(payoutsProvider.notifier);
    return PagedListView<LawyerPayout>(
      value: value,
      gridOnWide: false,
      onRefresh: () => ref.refresh(payoutsProvider.future),
      onLoadMore: notifier.loadMore,
      onRetryLoadMore: notifier.retryLoadMore,
      itemBuilder: (context, p) => PayoutTile(payout: p),
      empty: const EmptyState(
        icon: Icons.account_balance_outlined,
        title: 'No payouts yet',
        message: 'Payouts of your available balance to your bank appear here.',
      ),
    );
  }
}

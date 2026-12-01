import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/auth/auth_state.dart';
import '../../../core/format/formatters.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/responsive.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/states.dart';
import '../../auth/application/auth_controller.dart';
import '../../auth/application/auth_flow.dart';
import '../../bookings/data/booking_models.dart';
import '../../bookings/presentation/widgets/booking_widgets.dart';
import '../../lawyer/application/lawyer_providers.dart';
import '../../lawyer/data/lawyer_account_models.dart';
import '../../lawyer/lawyer_routes.dart';
import '../../lawyer/presentation/widgets/lawyer_ui.dart';
import '../../notifications/presentation/notifications_screen.dart';
import 'widgets/account_menu.dart';

/// Lawyer dashboard. Verified lawyers see today's bookings and earnings,
/// what needs their attention and what is coming up. Until verified, the
/// dashboard shows verification progress and the steps left; bookings are
/// not offered (the server does not list unverified lawyers).
class LawyerHomeScreen extends ConsumerWidget {
  const LawyerHomeScreen({super.key});

  Future<void> _refresh(WidgetRef ref) async {
    ref
      ..invalidate(onboardingProvider)
      ..invalidate(todayBookingsProvider)
      ..invalidate(upcomingLawyerBookingsProvider)
      ..invalidate(bookingRequestsProvider)
      ..invalidate(earningsProvider);
    await ref.read(onboardingProvider.future);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider);
    if (auth is! AuthAuthenticated) return const Scaffold();
    final user = auth.user;
    final onboarding = ref.watch(onboardingProvider);
    final now = ref.watch(clockProvider)();
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Dashboard'),
        actions: [
          const NotificationBell(route: LawyerRoutes.notifications),
          AccountMenu(user: user),
        ],
      ),
      body: RefreshIndicator(
        // Failures show in each section with their own retry.
        onRefresh: () => _refresh(ref).catchError((Object _) {}),
        child: ListView(
          padding: const EdgeInsets.all(Gaps.md),
          children: [
            ContentWidth(
              maxWidth: 960,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '${greeting(now)}, ${user.firstName}',
                    key: const Key('homeGreeting'),
                    style: text.headlineSmall,
                  ),
                  const SizedBox(height: Gaps.xs),
                  Text(
                    Fmt.dateLong(now),
                    style: text.bodyLarge?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: Gaps.lg),
                  switch (onboarding) {
                    AsyncValue(:final value?) =>
                      value.verificationStatus.isApproved
                          ? _ApprovedDashboard(onboarding: value, now: now)
                          : _UnverifiedDashboard(onboarding: value),
                    AsyncError(:final error) => ErrorState(
                      error: error,
                      onRetry: () => ref.invalidate(onboardingProvider),
                    ),
                    _ => const Skeleton(
                      child: Column(
                        children: [
                          SkeletonCard(lines: 4, avatar: false),
                          SizedBox(height: Gaps.md),
                          SkeletonCard(lines: 3),
                        ],
                      ),
                    ),
                  },
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _UnverifiedDashboard extends StatelessWidget {
  const _UnverifiedDashboard({required this.onboarding});

  final Onboarding onboarding;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final todo = [
      for (final s in onboarding.requiredSteps)
        if (!s.complete) s,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        VerificationStatusCard(onboarding: onboarding),
        const SizedBox(height: Gaps.lg),
        if (todo.isNotEmpty && onboarding.verificationStatus.canSubmit) ...[
          const SectionHeader(title: 'Pending actions'),
          Card(
            key: const Key('onboardingTodo'),
            child: Column(
              children: [
                for (final (i, s) in todo.indexed) ...[
                  if (i > 0) const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.radio_button_unchecked_rounded),
                    title: Text(s.step.label),
                    subtitle: s.missing.isEmpty ? null : Text('Missing: ${s.missing.join(', ')}'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => context.push(LawyerRoutes.forStep(s.step)),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: Gaps.lg),
        ],
        const SectionHeader(title: 'While you wait'),
        Text(
          'You can set up your services, prices and weekly hours now. Clients will be able to book '
          'them as soon as you are verified.',
          style: text.bodyMedium,
        ),
        const SizedBox(height: Gaps.md),
        const _QuickLinks(),
      ],
    );
  }
}

class _ApprovedDashboard extends ConsumerWidget {
  const _ApprovedDashboard({required this.onboarding, required this.now});

  final Onboarding onboarding;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayBookingsProvider);
    final upcoming = ref.watch(upcomingLawyerBookingsProvider);
    final requests = ref.watch(bookingRequestsProvider);
    final earnings = ref.watch(earningsProvider((from: null, to: null)));
    final todayActive = [
      for (final b in today.value ?? const <Booking>[])
        if (b.status != BookingStatus.completed) b,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, c) {
            final tiles = [
              StatTile(
                key: const Key('availableBalance'),
                icon: Icons.account_balance_wallet_outlined,
                label: 'Available',
                value: earnings.value == null ? '—' : Fmt.money(earnings.value!.balances.available),
                caption: 'ready to be paid out',
                onTap: () => context.go(LawyerRoutes.earnings),
              ),
              StatTile(
                key: const Key('todayBookings'),
                icon: Icons.event_available_rounded,
                label: "Today's bookings",
                value: today.value == null ? '—' : '${todayActive.length}',
                caption: 'still to come or under way',
                onTap: () => context.go(LawyerRoutes.bookings),
              ),
              StatTile(
                key: const Key('pendingBalance'),
                icon: Icons.schedule_rounded,
                label: 'Pending earnings',
                value: earnings.value == null ? '—' : Fmt.money(earnings.value!.balances.pending),
                caption: earnings.value == null
                    ? null
                    : 'released ${earnings.value!.releaseAfterDays} days after each consultation',
                onTap: () => context.go(LawyerRoutes.earnings),
              ),
            ];
            final columns = c.maxWidth >= 600 ? 3 : 2;
            return Wrap(
              spacing: Gaps.sm + 4,
              runSpacing: Gaps.sm + 4,
              children: [
                for (final t in tiles)
                  SizedBox(width: (c.maxWidth - (columns - 1) * (Gaps.sm + 4)) / columns, child: t),
              ],
            );
          },
        ),
        const SizedBox(height: Gaps.lg),
        SectionHeader(
          title: 'Pending actions',
          action: (requests.value?.isNotEmpty ?? false) ? 'All requests' : null,
          onAction: () => context.go(LawyerRoutes.bookings),
        ),
        switch (requests) {
          AsyncData(:final value) when value.isEmpty => const EmptyState(
            key: Key('noPendingActions'),
            compact: true,
            icon: Icons.task_alt_rounded,
            title: 'Nothing waiting for you',
            message: 'New bookings to accept and reschedule requests appear here.',
          ),
          AsyncData(:final value) => Column(
            key: const Key('pendingActions'),
            children: [
              for (final b in value.take(5))
                Padding(
                  padding: const EdgeInsets.only(bottom: Gaps.sm),
                  child: _ActionTile(booking: b, now: now),
                ),
            ],
          ),
          AsyncError(:final error) => ErrorState(
            compact: true,
            error: error,
            onRetry: () => ref.invalidate(bookingRequestsProvider),
          ),
          _ => const Skeleton(child: SkeletonCard(lines: 2)),
        },
        const SizedBox(height: Gaps.lg),
        const SectionHeader(title: "Today's bookings"),
        _BookingList(
          value: today,
          now: now,
          emptyTitle: 'No consultations today',
          emptyMessage: 'Your consultations for today appear here.',
          onRetry: () => ref.invalidate(todayBookingsProvider),
        ),
        const SizedBox(height: Gaps.lg),
        SectionHeader(
          title: 'Upcoming bookings',
          action: 'See all',
          onAction: () => context.go(LawyerRoutes.bookings),
        ),
        _BookingList(
          value: upcoming,
          now: now,
          emptyTitle: 'Nothing scheduled yet',
          emptyMessage: 'Confirmed consultations after today appear here.',
          onRetry: () => ref.invalidate(upcomingLawyerBookingsProvider),
        ),
        const SizedBox(height: Gaps.lg),
        VerificationStatusCard(onboarding: onboarding),
        const SizedBox(height: Gaps.lg),
        const _QuickLinks(),
      ],
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({required this.booking, required this.now});

  final Booking booking;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final reschedule = booking.can(BookingActions.respondReschedule);
    final acceptBy = booking.acceptBy;
    return Card(
      key: ValueKey('action-${booking.id}'),
      color: scheme.secondaryContainer.withValues(alpha: 0.5),
      child: ListTile(
        leading: Icon(reschedule ? Icons.update_rounded : Icons.mark_email_unread_outlined),
        title: Text(
          reschedule
              ? '${booking.clientName ?? 'A client'} asked to reschedule'
              : 'New booking from ${booking.clientName ?? 'a client'}',
        ),
        subtitle: Text(
          [
            '${Fmt.relativeDay(booking.startAt, now: now)}, ${Fmt.time(booking.startAt)}',
            if (!reschedule && acceptBy != null) 'accept by ${Fmt.dayTime(acceptBy, now: now)}',
          ].join(' · '),
        ),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () => context.push(LawyerRoutes.booking(booking.id)),
      ),
    );
  }
}

class _BookingList extends StatelessWidget {
  const _BookingList({
    required this.value,
    required this.now,
    required this.emptyTitle,
    required this.emptyMessage,
    required this.onRetry,
  });

  final AsyncValue<List<Booking>> value;
  final DateTime now;
  final String emptyTitle;
  final String emptyMessage;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => switch (value) {
    AsyncData(:final value) when value.isEmpty => EmptyState(
      compact: true,
      icon: Icons.event_outlined,
      title: emptyTitle,
      message: emptyMessage,
    ),
    AsyncData(:final value) => Column(
      children: [
        for (final b in value)
          Padding(
            padding: const EdgeInsets.only(bottom: Gaps.sm),
            child: BookingCard(
              booking: b,
              now: now,
              title: b.clientName ?? 'Client',
              showPrice: false,
              onTap: () => context.push(LawyerRoutes.booking(b.id)),
            ),
          ),
      ],
    ),
    AsyncError(:final error) => ErrorState(compact: true, error: error, onRetry: onRetry),
    _ => const Skeleton(child: SkeletonCard(lines: 3)),
  };
}

class _QuickLinks extends StatelessWidget {
  const _QuickLinks();

  @override
  Widget build(BuildContext context) {
    final links = [
      (Icons.event_repeat_rounded, 'Availability', LawyerRoutes.availability),
      (Icons.work_outline_rounded, 'Services', LawyerRoutes.services),
      (Icons.person_outline_rounded, 'Profile', LawyerRoutes.profile),
      (Icons.star_outline_rounded, 'Reviews', LawyerRoutes.reviews),
    ];
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        for (final (icon, label, route) in links)
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(AppTheme.radius),
              onTap: () => context.push(route),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: Gaps.sm),
                child: Column(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: scheme.primaryContainer.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(AppTheme.radius + 2),
                      ),
                      child: Icon(icon, color: scheme.onPrimaryContainer),
                    ),
                    const SizedBox(height: Gaps.xs + 2),
                    Text(label, style: Theme.of(context).textTheme.labelMedium),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

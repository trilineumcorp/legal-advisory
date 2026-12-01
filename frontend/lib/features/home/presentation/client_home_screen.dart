import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/auth/auth_state.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/format/formatters.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/responsive.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/states.dart';
import '../../auth/application/auth_controller.dart';
import '../../auth/application/auth_flow.dart';
import '../../bookings/application/booking_providers.dart';
import '../../bookings/data/booking_models.dart';
import '../../bookings/presentation/widgets/booking_widgets.dart';
import '../../catalog/application/catalog_providers.dart';
import '../../catalog/presentation/category_visuals.dart';
import '../../client/client_routes.dart';
import '../../lawyers/application/lawyer_providers.dart';
import '../../lawyers/data/lawyer_filters.dart';
import '../../lawyers/presentation/widgets/lawyer_widgets.dart';
import '../../notifications/presentation/notifications_screen.dart';
import 'widgets/account_menu.dart';

/// Client home: greeting, search, categories, the next booking, recommended
/// lawyers and quick actions. Each section loads on its own, so one failing
/// request never blanks the screen.
class ClientHomeScreen extends ConsumerWidget {
  const ClientHomeScreen({super.key});

  Future<void> _refresh(WidgetRef ref) async {
    ref
      ..invalidate(categoriesProvider)
      ..invalidate(upcomingBookingProvider)
      ..invalidate(recommendedLawyersProvider);
    await Future.wait([
      ref.read(categoriesProvider.future).catchError((Object _) => const <Never>[]),
      ref.read(upcomingBookingProvider.future).catchError((Object _) => null),
      ref.read(recommendedLawyersProvider.future).catchError((Object _) => const <Never>[]),
    ]);
  }

  void _search(BuildContext context, WidgetRef ref, LawyerFilters filters, {bool focus = false}) {
    ref.read(searchFiltersProvider.notifier).set(filters);
    if (focus) ref.read(searchFocusRequestProvider.notifier).bump();
    context.go(ClientRoutes.search);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider);
    if (auth is! AuthAuthenticated) return const Scaffold();
    final user = auth.user;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final now = ref.watch(clockProvider)();

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppConstants.appName),
        actions: [
          const NotificationBell(route: ClientRoutes.notifications),
          AccountMenu(user: user),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => _refresh(ref),
        child: ListView(
          padding: const EdgeInsets.only(bottom: Gaps.xl),
          children: [
            ContentWidth(
              maxWidth: 960,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(Gaps.md, Gaps.sm, Gaps.md, 0),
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
                      'Find the right lawyer for your matter.',
                      style: text.bodyLarge?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: Gaps.md),
                    _SearchBar(
                      onTap: () => _search(context, ref, const LawyerFilters(), focus: true),
                    ),
                    const SizedBox(height: Gaps.lg),
                    _QuickActions(
                      onFind: () => _search(context, ref, const LawyerFilters()),
                      onBookings: () => context.go(ClientRoutes.bookings),
                      onCategories: () => context.push(ClientRoutes.categories),
                      onSupport: () => context.push(ClientRoutes.support),
                    ),
                    const SizedBox(height: Gaps.lg),
                    const _UpcomingSection(),
                    SectionHeader(
                      title: 'Legal categories',
                      action: 'See all',
                      onAction: () => context.push(ClientRoutes.categories),
                    ),
                    _CategoryStrip(
                      onSelect: (slug, name) => _search(
                        context,
                        ref,
                        LawyerFilters(categorySlug: slug, categoryName: name),
                      ),
                    ),
                    const SizedBox(height: Gaps.lg),
                    SectionHeader(
                      title: 'Recommended lawyers',
                      action: 'See all',
                      onAction: () => _search(context, ref, const LawyerFilters()),
                    ),
                  ],
                ),
              ),
            ),
            const _RecommendedStrip(),
          ],
        ),
      ),
    );
  }
}

class _SearchBar extends StatelessWidget {
  const _SearchBar({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: 'Search lawyers',
      child: Material(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(AppTheme.radius + 14),
        child: InkWell(
          key: const Key('homeSearch'),
          borderRadius: BorderRadius.circular(AppTheme.radius + 14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: Gaps.md, vertical: 15),
            child: Row(
              children: [
                Icon(Icons.search_rounded, color: scheme.onSurfaceVariant),
                const SizedBox(width: Gaps.sm + 4),
                Expanded(
                  child: Text(
                    'Search by name, legal issue or city',
                    style: TextStyle(color: scheme.onSurfaceVariant),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Icon(Icons.tune_rounded, color: scheme.onSurfaceVariant),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _QuickActions extends StatelessWidget {
  const _QuickActions({
    required this.onFind,
    required this.onBookings,
    required this.onCategories,
    required this.onSupport,
  });

  final VoidCallback onFind;
  final VoidCallback onBookings;
  final VoidCallback onCategories;
  final VoidCallback onSupport;

  @override
  Widget build(BuildContext context) {
    final items = [
      (Icons.person_search_outlined, 'Find a lawyer', onFind),
      (Icons.event_note_outlined, 'My bookings', onBookings),
      (Icons.category_outlined, 'Categories', onCategories),
      (Icons.support_agent_outlined, 'Support', onSupport),
    ];
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        for (final (icon, label, onTap) in items)
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(AppTheme.radius),
              onTap: onTap,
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
                    Text(
                      label,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      style: Theme.of(context).textTheme.labelMedium,
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// The next booking, or nothing when there is none.
class _UpcomingSection extends ConsumerWidget {
  const _UpcomingSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final upcoming = ref.watch(upcomingBookingProvider);
    return switch (upcoming) {
      AsyncData(value: null) => const SizedBox.shrink(),
      AsyncData(:final value?) => Padding(
        padding: const EdgeInsets.only(bottom: Gaps.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionHeader(
              title: 'Upcoming booking',
              action: 'All bookings',
              onAction: () => context.go(ClientRoutes.bookings),
            ),
            UpcomingBookingCard(booking: value),
          ],
        ),
      ),
      AsyncError() => const SizedBox.shrink(), // the Bookings tab shows the error
      _ => const Padding(
        padding: EdgeInsets.only(bottom: Gaps.lg),
        child: Skeleton(child: SkeletonCard(lines: 3)),
      ),
    };
  }
}

/// Highlighted card for the next booking.
class UpcomingBookingCard extends ConsumerWidget {
  const UpcomingBookingCard({super.key, required this.booking});

  final Booking booking;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final now = ref.watch(clockProvider)();
    final payable = booking.canPayAt(now);
    return Card(
      key: const Key('upcomingBooking'),
      color: scheme.primary,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(ClientRoutes.booking(booking.id)),
        child: Padding(
          padding: const EdgeInsets.all(Gaps.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(modeIcon(booking.mode), color: scheme.onPrimary, size: 20),
                  const SizedBox(width: Gaps.sm),
                  Expanded(
                    child: Text(
                      '${Fmt.relativeDay(booking.startAt, now: now)} · '
                      '${Fmt.timeRange(booking.startAt, booking.endAt)}',
                      style: text.titleSmall?.copyWith(color: scheme.onPrimary),
                    ),
                  ),
                  BookingStatusChip(status: booking.status, onDark: true),
                ],
              ),
              const SizedBox(height: Gaps.sm + 4),
              Text(booking.lawyerName, style: text.titleLarge?.copyWith(color: scheme.onPrimary)),
              Text(
                booking.serviceTitle,
                style: text.bodyMedium?.copyWith(color: scheme.onPrimary.withValues(alpha: 0.85)),
              ),
              if (payable) ...[
                const SizedBox(height: Gaps.md - 4),
                FilledButton.tonal(
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(44)),
                  onPressed: () => context.push(ClientRoutes.pay(booking.id)),
                  child: Text('Complete payment · ${Fmt.money(booking.price.total)}'),
                ),
              ] else if (booking.startAt.isAfter(now))
                Padding(
                  padding: const EdgeInsets.only(top: Gaps.xs),
                  child: Text(
                    'Starts ${Fmt.until(booking.startAt, now: now)}',
                    style: text.labelLarge?.copyWith(color: AppColors.gold),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CategoryStrip extends ConsumerWidget {
  const _CategoryStrip({required this.onSelect});

  final void Function(String slug, String name) onSelect;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories = ref.watch(categoriesProvider);
    final scheme = Theme.of(context).colorScheme;
    return switch (categories) {
      AsyncData(:final value) when value.isEmpty => const EmptyState(
        compact: true,
        icon: Icons.category_outlined,
        title: 'No categories yet',
        message: 'Legal categories will appear here once they are set up.',
      ),
      AsyncData(:final value) => Wrap(
        spacing: Gaps.sm,
        runSpacing: Gaps.sm,
        children: [
          for (final c in value.take(8))
            ActionChip(
              key: ValueKey('category-${c.slug}'),
              avatar: Icon(categoryIcon(c.slug), size: 18, color: scheme.primary),
              label: Text(c.name),
              onPressed: () => onSelect(c.slug, c.name),
            ),
        ],
      ),
      AsyncError(:final error) => ErrorState(
        compact: true,
        error: error,
        onRetry: () => ref.invalidate(categoriesProvider),
      ),
      _ => Skeleton(
        child: Wrap(
          spacing: Gaps.sm,
          runSpacing: Gaps.sm,
          children: [
            for (final w in [110.0, 90.0, 130.0, 100.0, 120.0])
              SkeletonBox(width: w, height: 36, radius: 18),
          ],
        ),
      ),
    };
  }
}

class _RecommendedStrip extends ConsumerWidget {
  const _RecommendedStrip();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lawyers = ref.watch(recommendedLawyersProvider);
    const height = 196.0;
    const padding = EdgeInsets.symmetric(horizontal: Gaps.md);
    return switch (lawyers) {
      AsyncData(:final value) when value.isEmpty => const EmptyState(
        compact: true,
        icon: Icons.person_search_outlined,
        title: 'No lawyers available yet',
        message: 'Verified lawyers will appear here as they join.',
      ),
      AsyncData(:final value) => SizedBox(
        height: height,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: padding,
          itemCount: value.length,
          separatorBuilder: (_, _) => const SizedBox(width: Gaps.md - 4),
          itemBuilder: (context, i) => LawyerTile(
            lawyer: value[i],
            onTap: () => context.push(ClientRoutes.lawyer(value[i].id)),
          ),
        ),
      ),
      AsyncError(:final error) => ErrorState(
        compact: true,
        error: error,
        onRetry: () => ref.invalidate(recommendedLawyersProvider),
      ),
      _ => SizedBox(
        height: height,
        child: Skeleton(
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const NeverScrollableScrollPhysics(),
            padding: padding,
            itemCount: 3,
            separatorBuilder: (_, _) => const SizedBox(width: Gaps.md - 4),
            itemBuilder: (_, _) =>
                const SizedBox(width: 200, child: Card(child: SizedBox.expand())),
          ),
        ),
      ),
    };
  }
}

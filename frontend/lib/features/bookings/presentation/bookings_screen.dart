import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/paged_list.dart';
import '../../../core/widgets/states.dart';
import '../../auth/application/auth_flow.dart';
import '../../client/client_routes.dart';
import '../application/booking_providers.dart';
import '../data/booking_models.dart';
import 'widgets/booking_widgets.dart';

/// The client's bookings: upcoming (soonest first) and past.
class BookingsScreen extends StatelessWidget {
  const BookingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: BookingsTab.values.length,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Bookings'),
          bottom: TabBar(tabs: [for (final t in BookingsTab.values) Tab(text: t.label)]),
        ),
        body: TabBarView(children: [for (final t in BookingsTab.values) _BookingsList(tab: t)]),
      ),
    );
  }
}

class _BookingsList extends ConsumerWidget {
  const _BookingsList({required this.tab});

  final BookingsTab tab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = bookingsProvider(tab);
    final value = ref.watch(provider);
    final notifier = ref.read(provider.notifier);
    final now = ref.watch(clockProvider)();
    return PagedListView<Booking>(
      key: PageStorageKey(tab),
      value: value,
      onRefresh: () => ref.refresh(provider.future),
      onLoadMore: notifier.loadMore,
      onRetryLoadMore: notifier.retryLoadMore,
      itemBuilder: (context, b) =>
          BookingCard(booking: b, now: now, onTap: () => context.push(ClientRoutes.booking(b.id))),
      empty: tab == BookingsTab.upcoming
          ? EmptyState(
              icon: Icons.event_available_outlined,
              title: 'No upcoming bookings',
              message: 'When you book a consultation it will appear here.',
              action: FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size(200, 52)),
                onPressed: () => context.go(ClientRoutes.search),
                child: const Text('Find a lawyer'),
              ),
            )
          : const EmptyState(
              icon: Icons.history_rounded,
              title: 'No past bookings',
              message: 'Completed and cancelled bookings will appear here.',
            ),
    );
  }
}

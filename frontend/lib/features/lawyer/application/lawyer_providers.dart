import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/pagination/paged.dart';
import '../../auth/application/auth_flow.dart';
import '../../bookings/data/booking_models.dart';
import '../../bookings/data/bookings_repository.dart';
import '../data/earnings_models.dart';
import '../data/lawyer_account_models.dart';
import '../data/lawyer_repository.dart';

// ---- Account ------------------------------------------------------------------

/// Onboarding checklist and verification status.
final onboardingProvider = FutureProvider.autoDispose<Onboarding>(
  (ref) => ref.watch(lawyerRepositoryProvider).onboarding(),
);

/// The lawyer's own profile, every section.
final ownProfileProvider = FutureProvider.autoDispose<OwnLawyerProfile>(
  (ref) => ref.watch(lawyerRepositoryProvider).profile(),
);

final ownServicesProvider = FutureProvider.autoDispose<List<OwnService>>(
  (ref) => ref.watch(lawyerRepositoryProvider).services(),
);

final availabilityConfigProvider = FutureProvider.autoDispose<AvailabilityConfig>(
  (ref) => ref.watch(lawyerRepositoryProvider).availability(),
);

final verificationProvider = FutureProvider.autoDispose<VerificationInfo>(
  (ref) => ref.watch(lawyerRepositoryProvider).verification(),
);

final documentsProvider = FutureProvider.autoDispose<List<LawyerDocument>>(
  (ref) => ref.watch(lawyerRepositoryProvider).documents(),
);

/// Refreshes everything that depends on the profile after a change (the
/// checklist, the profile itself and, through them, the dashboard).
void invalidateLawyerAccount(WidgetRef ref) {
  ref
    ..invalidate(onboardingProvider)
    ..invalidate(ownProfileProvider)
    ..invalidate(verificationProvider);
}

// ---- Bookings -------------------------------------------------------------------

/// The lawyer's booking lists. Unpaid client holds are not shown.
enum LawyerBookingsTab {
  requests('Requests', [BookingStatus.confirmed, BookingStatus.rescheduleRequested], 'asc'),
  upcoming('Upcoming', [BookingStatus.accepted, BookingStatus.inProgress], 'asc'),
  past('Past', BookingStatus.past, 'desc');

  const LawyerBookingsTab(this.label, this.statuses, this.order);

  final String label;
  final List<BookingStatus> statuses;
  final String order;
}

class LawyerBookingsNotifier extends PagedNotifier<Booking> {
  LawyerBookingsNotifier(this.tab);

  final LawyerBookingsTab tab;

  @override
  Future<Paged<Booking>> fetch(String? cursor) => ref
      .read(bookingsRepositoryProvider)
      .list(statuses: tab.statuses, order: tab.order, cursor: cursor);
}

final lawyerBookingsProvider = AsyncNotifierProvider.autoDispose
    .family<LawyerBookingsNotifier, PagedState<Booking>, LawyerBookingsTab>(
      LawyerBookingsNotifier.new,
    );

/// Paid bookings that are on today's calendar (local day), in time order.
final todayBookingsProvider = FutureProvider.autoDispose<List<Booking>>((ref) async {
  final now = ref.watch(clockProvider)().toLocal();
  final start = DateTime(now.year, now.month, now.day);
  final page = await ref
      .watch(bookingsRepositoryProvider)
      .list(
        statuses: const [
          BookingStatus.confirmed,
          BookingStatus.accepted,
          BookingStatus.rescheduleRequested,
          BookingStatus.inProgress,
          BookingStatus.completed,
        ],
        order: 'asc',
        from: start,
        to: start.add(const Duration(days: 1)),
        limit: 50,
      );
  return page.items;
});

/// The next confirmed consultations after today.
final upcomingLawyerBookingsProvider = FutureProvider.autoDispose<List<Booking>>((ref) async {
  final now = ref.watch(clockProvider)().toLocal();
  final tomorrow = DateTime(now.year, now.month, now.day + 1);
  final page = await ref
      .watch(bookingsRepositoryProvider)
      .list(
        statuses: const [BookingStatus.accepted, BookingStatus.confirmed],
        order: 'asc',
        from: tomorrow,
        limit: 5,
      );
  return page.items;
});

/// Bookings waiting for the lawyer: paid ones to accept and reschedule
/// requests from clients.
final bookingRequestsProvider = FutureProvider.autoDispose<List<Booking>>((ref) async {
  final page = await ref
      .watch(bookingsRepositoryProvider)
      .list(
        statuses: const [BookingStatus.confirmed, BookingStatus.rescheduleRequested],
        order: 'asc',
        limit: 50,
      );
  return [
    for (final b in page.items)
      if (b.can(BookingActions.accept) || b.can(BookingActions.respondReschedule)) b,
  ];
});

/// Refreshes every lawyer booking view after an action.
void invalidateLawyerBookings(WidgetRef ref) {
  ref
    ..invalidate(lawyerBookingsProvider)
    ..invalidate(todayBookingsProvider)
    ..invalidate(upcomingLawyerBookingsProvider)
    ..invalidate(bookingRequestsProvider)
    ..invalidate(earningsProvider)
    ..invalidate(transactionsProvider);
}

// ---- Earnings ---------------------------------------------------------------------

/// A reporting period (dates in the lawyer's time zone, inclusive).
typedef EarningsPeriod = ({DateTime? from, DateTime? to});

/// Balances and the totals of a period. The default period (both null) is
/// what the dashboard shows.
final earningsProvider = FutureProvider.autoDispose.family<EarningsDashboard, EarningsPeriod>(
  (ref, period) => ref.watch(lawyerRepositoryProvider).earnings(from: period.from, to: period.to),
);

/// The statement, optionally one kind of transaction (null for all).
class TransactionsNotifier extends PagedNotifier<LedgerTransaction> {
  TransactionsNotifier(this.type);

  final TransactionType? type;

  @override
  Future<Paged<LedgerTransaction>> fetch(String? cursor) =>
      ref.read(lawyerRepositoryProvider).transactions(type: type, cursor: cursor);
}

final transactionsProvider = AsyncNotifierProvider.autoDispose
    .family<TransactionsNotifier, PagedState<LedgerTransaction>, TransactionType?>(
      TransactionsNotifier.new,
    );

class PayoutsNotifier extends PagedNotifier<LawyerPayout> {
  @override
  Future<Paged<LawyerPayout>> fetch(String? cursor) =>
      ref.read(lawyerRepositoryProvider).payouts(cursor: cursor);
}

final payoutsProvider =
    AsyncNotifierProvider.autoDispose<PayoutsNotifier, PagedState<LawyerPayout>>(
      PayoutsNotifier.new,
    );

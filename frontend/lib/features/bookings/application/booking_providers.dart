import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/pagination/paged.dart';
import '../../auth/application/auth_flow.dart';
import '../data/booking_models.dart';
import '../data/bookings_repository.dart';

/// The client's bookings for one tab, one page at a time.
class BookingsNotifier extends PagedNotifier<Booking> {
  BookingsNotifier(this.tab);

  final BookingsTab tab;

  @override
  Future<Paged<Booking>> fetch(String? cursor) => ref
      .read(bookingsRepositoryProvider)
      .list(statuses: tab.statuses, order: tab.order, cursor: cursor);
}

final bookingsProvider = AsyncNotifierProvider.autoDispose
    .family<BookingsNotifier, PagedState<Booking>, BookingsTab>(BookingsNotifier.new);

/// One booking. Screens replace it with the server's answer after an action.
final bookingProvider = FutureProvider.autoDispose.family<Booking, String>(
  (ref, id) => ref.watch(bookingsRepositoryProvider).get(id),
);

/// The next booking that still lies ahead (for the home screen), or null.
final upcomingBookingProvider = FutureProvider.autoDispose<Booking?>((ref) async {
  final now = ref.watch(clockProvider)();
  final page = await ref
      .watch(bookingsRepositoryProvider)
      .list(
        statuses: BookingStatus.active,
        order: 'asc',
        // Include sessions under way that started in the last few hours.
        from: now.subtract(const Duration(hours: 3)),
        limit: 5,
      );
  for (final b in page.items) {
    if (b.endAt.isAfter(now)) return b;
  }
  return null;
});

/// Refreshes every list that shows bookings after one changed.
void invalidateBookings(Ref ref) {
  ref
    ..invalidate(bookingsProvider)
    ..invalidate(upcomingBookingProvider);
}

/// Same as [invalidateBookings] from widgets.
void invalidateBookingsFromWidget(WidgetRef ref) {
  ref
    ..invalidate(bookingsProvider)
    ..invalidate(upcomingBookingProvider);
}

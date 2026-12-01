import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../lawyers/data/lawyer_filters.dart';
import '../support/support_paths.dart';

/// Paths of the client experience. Every screen loads its data from the IDs
/// in its path, so each one can be opened directly (links, notifications,
/// restored state).
abstract final class ClientRoutes {
  static const home = '/client';
  static const search = '/client/search';
  static const bookings = '/client/bookings';
  static const account = '/client/account';

  static const categories = '/client/categories';
  static const profile = '/client/account/profile';
  static const settings = '/client/account/settings';
  static const devices = '/client/account/settings/devices';
  static const support = '/client/account/support';
  static const messages = '/client/messages';

  static String lawyer(String id) => '/client/lawyers/${Uri.encodeComponent(id)}';
  static String lawyerReviews(String id) => '${lawyer(id)}/reviews';

  /// Choose a service of a lawyer.
  static String lawyerServices(String id) => '${lawyer(id)}/book';

  /// Pick a date and a slot for a service.
  static String slots(String lawyerId, String serviceId) =>
      '${lawyerServices(lawyerId)}/${Uri.encodeComponent(serviceId)}';

  static String booking(String id) => '/client/bookings/${Uri.encodeComponent(id)}';

  /// Booking summary and payment for a held booking. [newHold] marks a hold
  /// just made in the booking flow: leaving the page releases it.
  static String pay(String id, {bool newHold = false}) =>
      '${booking(id)}/pay${newHold ? '?new=1' : ''}';

  /// Outcome of a payment attempt, decided from the server's booking state.
  /// [hint] is what checkout reported (`success`, `failed`, `cancelled`).
  static String paymentResult(String id, {String? hint, String? reason}) {
    final query = {'hint': ?hint, if (reason != null && reason.isNotEmpty) 'reason': reason};
    return Uri(
      path: '${booking(id)}/payment-result',
      queryParameters: query.isEmpty ? null : query,
    ).toString();
  }

  static String reschedule(String id) => '${booking(id)}/reschedule';
  static String consultation(String id) => '${booking(id)}/consultation';
  static String chat(String id) => '${booking(id)}/chat';
  static String documents(String id) => '${booking(id)}/documents';
  static const notifications = '/client/notifications';
  static String review(String id) => '${booking(id)}/review';
  static String dispute(String id) => '${booking(id)}/dispute';

  // Support requests.
  static const supportRequests = '/client/account/support/requests';
  static String supportRequest(String id) => '$supportRequests/${Uri.encodeComponent(id)}';
  static String newSupportRequest({String? bookingId}) => Uri(
    path: '/client/account/support/new',
    queryParameters: bookingId == null ? null : {'booking': bookingId},
  ).toString();

  static const supportPaths = SupportPaths(
    tickets: supportRequests,
    ticket: supportRequest,
    newTicket: newSupportRequest,
    booking: booking,
  );
}

/// Filters of the Search tab. Home and Categories set them before switching
/// to the tab, so a search started anywhere lands in one place.
class SearchFiltersController extends Notifier<LawyerFilters> {
  @override
  LawyerFilters build() => const LawyerFilters();

  void set(LawyerFilters filters) => state = filters;

  void update(LawyerFilters Function(LawyerFilters) change) => state = change(state);
}

final searchFiltersProvider = NotifierProvider<SearchFiltersController, LawyerFilters>(
  SearchFiltersController.new,
);

/// Asks the Search tab to focus its search field when opened.
final searchFocusRequestProvider = NotifierProvider<_Counter, int>(_Counter.new);

class _Counter extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state++;
}

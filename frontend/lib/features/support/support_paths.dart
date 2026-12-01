/// Where the support screens live in each experience (client or lawyer).
class SupportPaths {
  const SupportPaths({
    required this.tickets,
    required this.ticket,
    required this.newTicket,
    required this.booking,
  });

  /// The list of the user's requests.
  final String tickets;
  final String Function(String id) ticket;

  /// A new request, optionally about a booking.
  final String Function({String? bookingId}) newTicket;
  final String Function(String id) booking;
}

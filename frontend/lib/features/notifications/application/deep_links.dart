import '../../../core/auth/user_role.dart';
import '../../client/client_routes.dart';
import '../../lawyer/lawyer_routes.dart';

final _safeId = RegExp(r'^[0-9A-Za-z-]{1,64}$');

/// The screen a notification opens, or the inbox if it names nothing usable.
///
/// Routes are built here from the type and the booking or ticket ID. A push payload can never
/// choose a path, and the opened screen still loads through the API, which
/// answers 404 for anything that is not the caller's.
String routeForNotification(String type, Map<String, Object?> data, AppExperience experience) {
  final raw = data['booking_id'];
  final bookingId = raw is String && _safeId.hasMatch(raw) ? raw : null;
  final rawTicket = data['ticket_id'];
  final ticketId = rawTicket is String && _safeId.hasMatch(rawTicket) ? rawTicket : null;
  if (experience == AppExperience.lawyer) {
    return switch (type) {
      'SUPPORT_UPDATE' when ticketId != null => LawyerRoutes.supportRequest(ticketId),
      'DISPUTE_UPDATE' when bookingId != null => LawyerRoutes.bookingDispute(bookingId),
      'VERIFICATION_UPDATE' => LawyerRoutes.verification,
      'NEW_REVIEW' => LawyerRoutes.reviews,
      'PAYOUT_UPDATE' => LawyerRoutes.payouts,
      'CONSULTATION_STARTED' when bookingId != null => LawyerRoutes.consultation(bookingId),
      _ when bookingId != null => LawyerRoutes.booking(bookingId),
      _ => LawyerRoutes.notifications,
    };
  }
  if (type == 'SUPPORT_UPDATE' && ticketId != null) return ClientRoutes.supportRequest(ticketId);
  if (bookingId == null) return ClientRoutes.notifications;
  return switch (type) {
    'DISPUTE_UPDATE' => ClientRoutes.dispute(bookingId),
    'CONSULTATION_STARTED' => ClientRoutes.consultation(bookingId),
    'REVIEW_REMINDER' => ClientRoutes.review(bookingId),
    _ => ClientRoutes.booking(bookingId),
  };
}

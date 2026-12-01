import '../support/support_paths.dart';
import 'data/lawyer_account_models.dart';

/// Paths of the lawyer experience. Every screen loads its own data, so each
/// can be opened directly.
abstract final class LawyerRoutes {
  // Tabs.
  static const home = '/lawyer';
  static const bookings = '/lawyer/bookings';
  static const earnings = '/lawyer/earnings';
  static const account = '/lawyer/account';

  // Onboarding and verification.
  static const onboarding = '/lawyer/onboarding';
  static const verification = '/lawyer/verification';
  static const documents = '/lawyer/documents';

  // Profile.
  static const profile = '/lawyer/profile';
  static const practiceAreas = '/lawyer/practice-areas';
  static const languages = '/lawyer/languages';
  static const services = '/lawyer/services';
  static const pricing = '/lawyer/pricing';
  static const availability = '/lawyer/availability';

  /// A profile section editor: personal, professional, bar-enrolment,
  /// jurisdiction, office or consultation-types.
  static String section(String name) => '/lawyer/profile/$name';

  // Bookings.
  static String booking(String id) => '/lawyer/bookings/${Uri.encodeComponent(id)}';
  static String consultation(String id) => '${booking(id)}/consultation';
  static String chat(String id) => '${booking(id)}/chat';
  static String bookingDocuments(String id) => '${booking(id)}/documents';
  static String bookingDispute(String id) => '${booking(id)}/dispute';

  // Other.
  static const reviews = '/lawyer/reviews';
  static const transactions = '/lawyer/transactions';
  static const payouts = '/lawyer/payouts';
  static const notifications = '/lawyer/notifications';
  static const settings = '/lawyer/settings';
  static const devices = '/lawyer/settings/devices';
  static const support = '/lawyer/support';
  static const supportRequests = '/lawyer/support/requests';
  static String supportRequest(String id) => '$supportRequests/${Uri.encodeComponent(id)}';
  static String newSupportRequest({String? bookingId}) => Uri(
    path: '/lawyer/support/new',
    queryParameters: bookingId == null ? null : {'booking': bookingId},
  ).toString();

  static const supportPaths = SupportPaths(
    tickets: supportRequests,
    ticket: supportRequest,
    newTicket: newSupportRequest,
    booking: booking,
  );
  static const messages = '/lawyer/messages';

  /// Where to complete an onboarding step.
  static String forStep(OnboardingStep step) => switch (step) {
    OnboardingStep.personal => section('personal'),
    OnboardingStep.professional => section('professional'),
    OnboardingStep.barEnrolment => section('bar-enrolment'),
    OnboardingStep.practiceAreas => practiceAreas,
    OnboardingStep.languages => languages,
    OnboardingStep.jurisdiction => section('jurisdiction'),
    OnboardingStep.office => section('office'),
    OnboardingStep.consultationTypes => section('consultation-types'),
    OnboardingStep.services => services,
    OnboardingStep.pricing => pricing,
    OnboardingStep.availability => availability,
    OnboardingStep.documents => documents,
    OnboardingStep.submission || OnboardingStep.complete || OnboardingStep.unknown => verification,
  };
}

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/application/auth_controller.dart';
import '../../features/auth/presentation/access_restricted_screen.dart';
import '../../features/auth/presentation/forgot_password_screen.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/otp_screen.dart';
import '../../features/auth/presentation/register_details_screen.dart';
import '../../features/auth/presentation/register_screen.dart';
import '../../features/auth/presentation/reset_password_screen.dart';
import '../../features/auth/presentation/splash_screen.dart';
import '../../features/bookings/presentation/book_flow_screens.dart';
import '../../features/bookings/presentation/booking_details_screen.dart';
import '../../features/bookings/presentation/bookings_screen.dart';
import '../../features/bookings/presentation/reschedule_screen.dart';
import '../../features/catalog/presentation/categories_screen.dart';
import '../../features/chat/presentation/chat_screen.dart';
import '../../features/chat/presentation/messages_screen.dart';
import '../../features/client/client_routes.dart';
import '../../features/client/client_shell.dart';
import '../../features/consultation/presentation/consultation_screen.dart';
import '../../features/documents/presentation/documents_screen.dart';
import '../../features/home/presentation/client_home_screen.dart';
import '../../features/home/presentation/lawyer_home_screen.dart';
import '../../features/lawyer/lawyer_routes.dart';
import '../../features/lawyer/presentation/availability_screen.dart';
import '../../features/lawyer/presentation/earnings_screens.dart';
import '../../features/lawyer/presentation/lawyer_bookings_screens.dart';
import '../../features/lawyer/presentation/lawyer_misc_screens.dart';
import '../../features/lawyer/presentation/profile_screens.dart';
import '../../features/lawyer/presentation/services_screens.dart';
import '../../features/lawyer/presentation/verification_screens.dart';
import '../../features/lawyers/presentation/lawyer_profile_screen.dart';
import '../../features/lawyers/presentation/reviews_screen.dart';
import '../../features/lawyers/presentation/search_screen.dart';
import '../../features/notifications/presentation/notifications_screen.dart';
import '../../features/onboarding/application/onboarding_controller.dart';
import '../../features/onboarding/presentation/onboarding_screen.dart';
import '../../features/payments/application/payment_outcome.dart';
import '../../features/payments/presentation/booking_summary_screen.dart';
import '../../features/payments/presentation/payment_result_screen.dart';
import '../../features/profile/presentation/account_screen.dart';
import '../../features/profile/presentation/profile_screen.dart';
import '../../features/profile/presentation/settings_screen.dart';
import '../../features/profile/presentation/support_screen.dart';
import '../../features/reviews/presentation/review_form_screen.dart';
import '../../features/support/presentation/dispute_screens.dart';
import '../../features/support/presentation/support_screens.dart';
import '../../features/support/support_paths.dart';
import '../constants/app_constants.dart';
import 'redirect.dart';

/// The application router.
///
/// Route trees per experience:
/// * `/splash` — session restore at launch
/// * `/welcome` — introduction, shown at every launch while signed out
/// * `/auth/*` — sign-in, registration and password reset (signed out)
/// * `/client/*` — client experience (feature routes added per phase)
/// * `/lawyer/*` — lawyer experience (onboarding, verification, dashboard)
///
/// Every navigation passes [resolveRedirect]; it re-runs whenever the auth
/// state or the onboarding flag changes.
final appRouterProvider = Provider<GoRouter>((ref) {
  final refresh = _RouterRefresh();
  ref
    ..listen(authControllerProvider, (_, _) => refresh.changed())
    ..listen(onboardingSeenProvider, (_, _) => refresh.changed());

  final router = GoRouter(
    initialLocation: AppRoutes.splash,
    refreshListenable: refresh,
    debugLogDiagnostics: kDebugMode,
    redirect: (context, state) => resolveRedirect(
      ref.read(authControllerProvider),
      state.matchedLocation,
      onboardingSeen: ref.read(onboardingSeenProvider),
    ),
    routes: [
      GoRoute(path: AppRoutes.splash, builder: (_, _) => const SplashScreen()),
      GoRoute(path: AppRoutes.onboarding, builder: (_, _) => const OnboardingScreen()),
      GoRoute(path: AppRoutes.login, builder: (_, _) => const LoginScreen()),
      GoRoute(path: AppRoutes.register, builder: (_, _) => const RegisterScreen()),
      GoRoute(path: AppRoutes.registerDetails, builder: (_, _) => const RegisterDetailsScreen()),
      GoRoute(path: AppRoutes.otp, builder: (_, _) => const OtpScreen()),
      GoRoute(path: AppRoutes.forgotPassword, builder: (_, _) => const ForgotPasswordScreen()),
      GoRoute(path: AppRoutes.resetPassword, builder: (_, _) => const ResetPasswordScreen()),
      GoRoute(path: AppRoutes.accessRestricted, builder: (_, _) => const AccessRestrictedScreen()),
      ..._clientRoutes,
      ..._lawyerRoutes,
    ],
  );

  ref.onDispose(() {
    router.dispose();
    refresh.dispose();
  });
  return router;
});

String _param(GoRouterState s, String name) => s.pathParameters[name]!;

final _safeId = RegExp(r'^[0-9A-Za-z-]{1,64}$');

/// An ID from the query string, or null if absent or malformed.
String? _queryId(GoRouterState s, String name) {
  final v = s.uri.queryParameters[name];
  return v != null && _safeId.hasMatch(v) ? v : null;
}

/// Support request routes of one experience.
List<RouteBase> _supportRoutes(
  String base,
  SupportPaths paths, {
  String Function(String)? disputeRoute,
}) => [
  GoRoute(
    path: '$base/requests',
    builder: (_, _) => SupportTicketsScreen(paths: paths),
  ),
  GoRoute(
    path: '$base/requests/:ticketId',
    builder: (_, s) =>
        TicketScreen(ticketId: _param(s, 'ticketId'), paths: paths, disputeRoute: disputeRoute),
  ),
  GoRoute(
    path: '$base/new',
    builder: (_, s) => NewTicketScreen(paths: paths, bookingId: _queryId(s, 'booking')),
  ),
];

/// The client experience: four tabs in a shell (each with its own stack),
/// and detail pages that open full screen above it.
final _clientRoutes = <RouteBase>[
  StatefulShellRoute.indexedStack(
    builder: (_, _, shell) => ClientShell(shell: shell),
    branches: [
      StatefulShellBranch(
        routes: [GoRoute(path: ClientRoutes.home, builder: (_, _) => const ClientHomeScreen())],
      ),
      StatefulShellBranch(
        routes: [GoRoute(path: ClientRoutes.search, builder: (_, _) => const SearchScreen())],
      ),
      StatefulShellBranch(
        routes: [GoRoute(path: ClientRoutes.bookings, builder: (_, _) => const BookingsScreen())],
      ),
      StatefulShellBranch(
        routes: [GoRoute(path: ClientRoutes.account, builder: (_, _) => const AccountScreen())],
      ),
    ],
  ),
  GoRoute(path: ClientRoutes.categories, builder: (_, _) => const CategoriesScreen()),
  GoRoute(
    path: '/client/lawyers/:lawyerId',
    builder: (_, s) => LawyerProfileScreen(lawyerId: _param(s, 'lawyerId')),
    routes: [
      GoRoute(
        path: 'reviews',
        builder: (_, s) => ReviewsScreen(lawyerId: _param(s, 'lawyerId')),
      ),
      GoRoute(
        path: 'book',
        builder: (_, s) => ServicesScreen(lawyerId: _param(s, 'lawyerId')),
        routes: [
          GoRoute(
            path: ':serviceId',
            builder: (_, s) =>
                SlotsScreen(lawyerId: _param(s, 'lawyerId'), serviceId: _param(s, 'serviceId')),
          ),
        ],
      ),
    ],
  ),
  // Summary/payment and its result are standalone pages (not stacked on the
  // booking details), so "back" returns to where the user came from.
  GoRoute(
    path: '/client/bookings/:bookingId/pay',
    builder: (_, s) => BookingSummaryScreen(
      bookingId: _param(s, 'bookingId'),
      newHold: s.uri.queryParameters['new'] == '1',
    ),
  ),
  GoRoute(
    path: '/client/bookings/:bookingId/payment-result',
    builder: (_, s) => PaymentResultScreen(
      bookingId: _param(s, 'bookingId'),
      hint: PaymentHint.parse(s.uri.queryParameters['hint']),
      reason: s.uri.queryParameters['reason'],
    ),
  ),
  GoRoute(
    path: '/client/bookings/:bookingId',
    builder: (_, s) => BookingDetailsScreen(bookingId: _param(s, 'bookingId')),
    routes: [
      GoRoute(
        path: 'reschedule',
        builder: (_, s) => RescheduleScreen(bookingId: _param(s, 'bookingId')),
      ),
      GoRoute(
        path: 'review',
        builder: (_, s) => ReviewFormScreen(bookingId: _param(s, 'bookingId')),
      ),
      GoRoute(
        path: 'dispute',
        builder: (_, s) => ClientDisputeScreen(
          bookingId: _param(s, 'bookingId'),
          ticketRoute: ClientRoutes.supportRequest,
        ),
      ),
      GoRoute(
        path: 'consultation',
        builder: (_, s) => ConsultationScreen(
          bookingId: _param(s, 'bookingId'),
          chatRoute: ClientRoutes.chat(_param(s, 'bookingId')),
        ),
      ),
      GoRoute(
        path: 'chat',
        builder: (_, s) => ChatScreen(bookingId: _param(s, 'bookingId')),
      ),
      GoRoute(
        path: 'documents',
        builder: (_, s) => DocumentsScreen(bookingId: _param(s, 'bookingId')),
      ),
    ],
  ),
  GoRoute(path: ClientRoutes.notifications, builder: (_, _) => const NotificationsScreen()),
  GoRoute(path: ClientRoutes.profile, builder: (_, _) => const ProfileScreen()),
  GoRoute(path: ClientRoutes.settings, builder: (_, _) => const SettingsScreen()),
  GoRoute(path: ClientRoutes.devices, builder: (_, _) => const DevicesScreen()),
  GoRoute(path: ClientRoutes.support, builder: (_, _) => const SupportScreen()),
  ..._supportRoutes(
    '/client/account/support',
    ClientRoutes.supportPaths,
    disputeRoute: ClientRoutes.dispute,
  ),
  GoRoute(
    path: ClientRoutes.messages,
    builder: (_, _) => const MessagesScreen(chatRoute: ClientRoutes.chat),
  ),
];

/// The lawyer experience: dashboard, bookings, earnings and account tabs,
/// and the onboarding, profile and booking pages above them.
final _lawyerRoutes = <RouteBase>[
  StatefulShellRoute.indexedStack(
    builder: (_, _, shell) => TabShell(shell: shell, destinations: _lawyerTabs),
    branches: [
      StatefulShellBranch(
        routes: [GoRoute(path: LawyerRoutes.home, builder: (_, _) => const LawyerHomeScreen())],
      ),
      StatefulShellBranch(
        routes: [
          GoRoute(path: LawyerRoutes.bookings, builder: (_, _) => const LawyerBookingsScreen()),
        ],
      ),
      StatefulShellBranch(
        routes: [
          GoRoute(path: LawyerRoutes.earnings, builder: (_, _) => const LawyerEarningsScreen()),
        ],
      ),
      StatefulShellBranch(
        routes: [
          GoRoute(path: LawyerRoutes.account, builder: (_, _) => const LawyerAccountScreen()),
        ],
      ),
    ],
  ),
  GoRoute(path: LawyerRoutes.onboarding, builder: (_, _) => const LawyerOnboardingScreen()),
  GoRoute(path: LawyerRoutes.verification, builder: (_, _) => const VerificationScreen()),
  GoRoute(path: LawyerRoutes.documents, builder: (_, _) => const VerificationDocumentsScreen()),
  GoRoute(
    path: LawyerRoutes.profile,
    builder: (_, _) => const LawyerProfileHubScreen(),
    routes: [
      GoRoute(path: 'personal', builder: (_, _) => const PersonalSectionScreen()),
      GoRoute(path: 'professional', builder: (_, _) => const ProfessionalSectionScreen()),
      GoRoute(path: 'bar-enrolment', builder: (_, _) => const BarEnrolmentSectionScreen()),
      GoRoute(path: 'jurisdiction', builder: (_, _) => const JurisdictionSectionScreen()),
      GoRoute(path: 'office', builder: (_, _) => const OfficeSectionScreen()),
      GoRoute(
        path: 'consultation-types',
        builder: (_, _) => const ConsultationTypesSectionScreen(),
      ),
    ],
  ),
  GoRoute(path: LawyerRoutes.practiceAreas, builder: (_, _) => const PracticeAreasScreen()),
  GoRoute(path: LawyerRoutes.languages, builder: (_, _) => const LanguagesScreen()),
  GoRoute(path: LawyerRoutes.services, builder: (_, _) => const LawyerServicesScreen()),
  GoRoute(path: LawyerRoutes.pricing, builder: (_, _) => const LawyerPricingScreen()),
  GoRoute(path: LawyerRoutes.availability, builder: (_, _) => const LawyerAvailabilityScreen()),
  GoRoute(
    path: '/lawyer/bookings/:bookingId',
    builder: (_, s) => LawyerBookingDetailsScreen(bookingId: _param(s, 'bookingId')),
    routes: [
      GoRoute(
        path: 'reschedule',
        builder: (_, s) => RescheduleScreen(bookingId: _param(s, 'bookingId')),
      ),
      GoRoute(
        path: 'consultation',
        builder: (_, s) => ConsultationScreen(
          bookingId: _param(s, 'bookingId'),
          chatRoute: LawyerRoutes.chat(_param(s, 'bookingId')),
        ),
      ),
      GoRoute(
        path: 'chat',
        builder: (_, s) => ChatScreen(bookingId: _param(s, 'bookingId')),
      ),
      GoRoute(
        path: 'documents',
        builder: (_, s) => DocumentsScreen(bookingId: _param(s, 'bookingId')),
      ),
      GoRoute(
        path: 'dispute',
        builder: (_, s) => LawyerDisputeScreen(bookingId: _param(s, 'bookingId')),
      ),
    ],
  ),
  GoRoute(path: LawyerRoutes.reviews, builder: (_, _) => const LawyerReviewsScreen()),
  GoRoute(path: LawyerRoutes.transactions, builder: (_, _) => const LawyerTransactionsScreen()),
  GoRoute(path: LawyerRoutes.payouts, builder: (_, _) => const LawyerPayoutsScreen()),
  GoRoute(path: LawyerRoutes.notifications, builder: (_, _) => const NotificationsScreen()),
  GoRoute(
    path: LawyerRoutes.settings,
    builder: (_, _) => const SettingsScreen(devicesRoute: LawyerRoutes.devices),
  ),
  GoRoute(path: LawyerRoutes.devices, builder: (_, _) => const DevicesScreen()),
  GoRoute(
    path: LawyerRoutes.messages,
    builder: (_, _) => const MessagesScreen(chatRoute: LawyerRoutes.chat),
  ),
  GoRoute(
    path: LawyerRoutes.support,
    builder: (_, _) => const SupportScreen(
      bookingsRoute: LawyerRoutes.bookings,
      bookingRoute: LawyerRoutes.booking,
      paths: LawyerRoutes.supportPaths,
    ),
  ),
  ..._supportRoutes('/lawyer/support', LawyerRoutes.supportPaths),
];

const _lawyerTabs = <TabDestination>[
  (Icons.space_dashboard_outlined, Icons.space_dashboard_rounded, 'Dashboard'),
  (Icons.event_note_outlined, Icons.event_note_rounded, 'Bookings'),
  (Icons.account_balance_wallet_outlined, Icons.account_balance_wallet_rounded, 'Earnings'),
  (Icons.person_outline_rounded, Icons.person_rounded, 'Account'),
];

/// Tells GoRouter to re-run its redirect.
class _RouterRefresh extends ChangeNotifier {
  void changed() => notifyListeners();
}

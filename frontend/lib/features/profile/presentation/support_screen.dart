import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/config/app_config.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/responsive.dart';
import '../../../core/widgets/states.dart';
import '../../bookings/application/booking_providers.dart';
import '../../bookings/data/booking_models.dart';
import '../../client/client_routes.dart';
import '../../support/support_paths.dart';

/// Help and support: in-app support requests, contact channels from the
/// build configuration (`SUPPORT_EMAIL`, `SUPPORT_PHONE`) and common questions.
class SupportScreen extends ConsumerWidget {
  const SupportScreen({
    super.key,
    this.bookingsRoute = ClientRoutes.bookings,
    this.bookingRoute = ClientRoutes.booking,
    this.paths = ClientRoutes.supportPaths,
  });

  /// Support request screens of this experience.
  final SupportPaths paths;

  /// Bookings list and booking details of this experience (client or lawyer).
  final String bookingsRoute;
  final String Function(String id) bookingRoute;

  Future<void> _open(BuildContext context, Uri uri) async {
    final ok = await launchUrl(uri);
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('No app is available to open this.')));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(appConfigProvider);
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final email = config.supportEmail;
    final phone = config.supportPhone;
    final recent =
        ref.watch(bookingsProvider(BookingsTab.upcoming)).value?.items ?? const <Booking>[];

    return Scaffold(
      appBar: AppBar(title: const Text('Help & support')),
      body: ListView(
        padding: const EdgeInsets.all(Gaps.md),
        children: [
          ContentWidth(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('How can we help?', style: text.headlineSmall),
                const SizedBox(height: Gaps.xs),
                Text(
                  'Include your booking reference so we can help faster.',
                  style: text.bodyLarge?.copyWith(color: scheme.onSurfaceVariant),
                ),
                const SizedBox(height: Gaps.lg),
                Card(
                  child: Column(
                    children: [
                      ListTile(
                        key: const Key('contactSupport'),
                        leading: const Icon(Icons.add_comment_outlined),
                        title: const Text('Send us a request'),
                        subtitle: const Text('Our team replies in the app'),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => context.push(paths.newTicket()),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        key: const Key('yourRequests'),
                        leading: const Icon(Icons.forum_outlined),
                        title: const Text('Your requests'),
                        subtitle: const Text('Replies, status and history'),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => context.push(paths.tickets),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: Gaps.lg),
                if (email == null && phone == null)
                  const MessageBanner(
                    key: Key('supportUnconfigured'),
                    tone: BannerTone.info,
                    title: 'Support contact not set up',
                    message: 'Contact details for support are not configured in this build.',
                  )
                else
                  Card(
                    child: Column(
                      children: [
                        if (email != null)
                          ListTile(
                            key: const Key('supportEmail'),
                            leading: const Icon(Icons.email_outlined),
                            title: const Text('Email support'),
                            subtitle: Text(email),
                            trailing: const Icon(Icons.open_in_new_rounded),
                            onTap: () => _open(
                              context,
                              Uri(
                                scheme: 'mailto',
                                path: email,
                                queryParameters: {'subject': 'Help with Legal Advisory'},
                              ),
                            ),
                          ),
                        if (email != null && phone != null) const Divider(height: 1),
                        if (phone != null)
                          ListTile(
                            leading: const Icon(Icons.call_outlined),
                            title: const Text('Call support'),
                            subtitle: Text(phone),
                            trailing: const Icon(Icons.open_in_new_rounded),
                            onTap: () => _open(context, Uri(scheme: 'tel', path: phone)),
                          ),
                      ],
                    ),
                  ),
                const SizedBox(height: Gaps.lg),
                const SectionHeader(title: 'Help with a booking'),
                if (recent.isEmpty)
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.event_note_outlined),
                      title: const Text('Open your bookings'),
                      subtitle: const Text('Find the booking reference on the booking page'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => context.go(bookingsRoute),
                    ),
                  )
                else
                  Card(
                    child: Column(
                      children: [
                        for (final (i, b) in recent.take(3).indexed) ...[
                          if (i > 0) const Divider(height: 1),
                          ListTile(
                            title: Text(b.lawyerName),
                            subtitle: Text('${b.reference} · ${b.status.label}'),
                            trailing: const Icon(Icons.chevron_right_rounded),
                            onTap: () => context.push(bookingRoute(b.id)),
                          ),
                        ],
                      ],
                    ),
                  ),
                const SizedBox(height: Gaps.lg),
                const SectionHeader(title: 'Common questions'),
                const _Faq(
                  question: 'When am I charged?',
                  answer:
                      'You pay when you book. The amount shown before payment is final and includes '
                      'any fees and taxes.',
                ),
                const _Faq(
                  question: 'What if the lawyer does not confirm?',
                  answer:
                      'If the lawyer declines or does not confirm in time, the booking is cancelled '
                      'and you are refunded in full automatically.',
                ),
                const _Faq(
                  question: 'Can I cancel or reschedule?',
                  answer:
                      'Yes, from the booking page before the consultation starts. Refunds follow the '
                      'cancellation policy shown when you booked; a new time needs the lawyer to '
                      'accept it.',
                ),
                const _Faq(
                  question: 'Are lawyers verified?',
                  answer:
                      'Only lawyers whose enrolment and documents our team has verified can be '
                      'found and booked in the app.',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Faq extends StatelessWidget {
  const _Faq({required this.question, required this.answer});

  final String question;
  final String answer;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: Gaps.sm),
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        shape: const Border(),
        title: Text(question, style: Theme.of(context).textTheme.titleSmall),
        childrenPadding: const EdgeInsets.fromLTRB(Gaps.md, 0, Gaps.md, Gaps.md),
        children: [Text(answer)],
      ),
    );
  }
}

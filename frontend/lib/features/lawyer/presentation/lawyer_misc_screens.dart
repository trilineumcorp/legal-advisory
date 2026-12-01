import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/auth/auth_state.dart';
import '../../../core/theme/app_theme.dart' show Gaps;
import '../../../core/widgets/paged_list.dart';
import '../../../core/widgets/responsive.dart';
import '../../../core/widgets/states.dart';
import '../../auth/application/auth_controller.dart';
import '../../chat/presentation/messages_screen.dart';
import '../../home/presentation/widgets/account_menu.dart';
import '../../lawyers/application/lawyer_providers.dart';
import '../../lawyers/presentation/widgets/lawyer_widgets.dart';
import '../../lawyers/presentation/widgets/review_widgets.dart';
import '../../reviews/presentation/report_review.dart';
import '../application/lawyer_providers.dart';
import '../lawyer_routes.dart';
import 'widgets/lawyer_ui.dart';

/// Account hub of the lawyer app: every area in one place.
class LawyerAccountScreen extends ConsumerWidget {
  const LawyerAccountScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider);
    if (auth is! AuthAuthenticated) return const Scaffold();
    final user = auth.user;
    final onboarding = ref.watch(onboardingProvider).value;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    Widget tile(IconData icon, String title, String route, {String? subtitle, Key? key}) =>
        ListTile(
          key: key,
          leading: Icon(icon),
          title: Text(title),
          subtitle: subtitle == null ? null : Text(subtitle),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => context.push(route),
        );

    return Scaffold(
      appBar: AppBar(title: const Text('Account')),
      body: ListView(
        padding: const EdgeInsets.all(Gaps.md),
        children: [
          ContentWidth(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    LawyerAvatar(name: user.fullName, seed: user.id, size: 60),
                    const SizedBox(width: Gaps.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(user.fullName, style: text.titleLarge),
                          if (onboarding != null)
                            Text(
                              onboarding.verificationStatus.label,
                              style: text.labelLarge?.copyWith(color: scheme.primary),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: Gaps.lg),
                const SectionHeader(title: 'Verification'),
                Card(
                  child: Column(
                    children: [
                      tile(
                        Icons.checklist_rounded,
                        'Onboarding',
                        LawyerRoutes.onboarding,
                        key: const Key('linkOnboarding'),
                      ),
                      const Divider(height: 1),
                      tile(Icons.verified_user_outlined, 'Verification', LawyerRoutes.verification),
                      const Divider(height: 1),
                      tile(Icons.folder_open_rounded, 'Documents', LawyerRoutes.documents),
                    ],
                  ),
                ),
                const SizedBox(height: Gaps.md),
                const SectionHeader(title: 'Your practice'),
                Card(
                  child: Column(
                    children: [
                      tile(Icons.person_outline_rounded, 'Profile', LawyerRoutes.profile),
                      const Divider(height: 1),
                      tile(Icons.category_outlined, 'Practice areas', LawyerRoutes.practiceAreas),
                      const Divider(height: 1),
                      tile(Icons.translate_rounded, 'Languages', LawyerRoutes.languages),
                      const Divider(height: 1),
                      tile(Icons.work_outline_rounded, 'Services', LawyerRoutes.services),
                      const Divider(height: 1),
                      tile(Icons.currency_rupee_rounded, 'Pricing', LawyerRoutes.pricing),
                      const Divider(height: 1),
                      tile(Icons.event_repeat_rounded, 'Availability', LawyerRoutes.availability),
                      const Divider(height: 1),
                      tile(Icons.star_outline_rounded, 'Reviews', LawyerRoutes.reviews),
                      const Divider(height: 1),
                      tile(Icons.receipt_long_outlined, 'Transactions', LawyerRoutes.transactions),
                    ],
                  ),
                ),
                const SizedBox(height: Gaps.md),
                const SectionHeader(title: 'App'),
                Card(
                  child: Column(
                    children: [
                      const MessagesTile(route: LawyerRoutes.messages),
                      const Divider(height: 1),
                      tile(
                        Icons.notifications_none_rounded,
                        'Notifications',
                        LawyerRoutes.notifications,
                      ),
                      const Divider(height: 1),
                      tile(Icons.settings_outlined, 'Settings', LawyerRoutes.settings),
                      const Divider(height: 1),
                      tile(Icons.support_agent_outlined, 'Help & support', LawyerRoutes.support),
                    ],
                  ),
                ),
                const SizedBox(height: Gaps.lg),
                OutlinedButton.icon(
                  onPressed: () => confirmSignOut(context, ref),
                  icon: const Icon(Icons.logout_rounded),
                  label: const Text('Sign out'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The lawyer's public reviews (shown to clients once verified).
class LawyerReviewsScreen extends ConsumerWidget {
  const LawyerReviewsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(ownProfileProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Reviews')),
      body: AsyncView(
        value: profile,
        onRetry: () => ref.invalidate(ownProfileProvider),
        data: (p) {
          if (!p.verificationStatus.isApproved) {
            return const EmptyState(
              key: Key('reviewsNotYet'),
              icon: Icons.rate_review_outlined,
              title: 'No reviews yet',
              message:
                  'Clients can review you after consultations, once you are verified and '
                  'taking bookings.',
            );
          }
          final provider = lawyerReviewsProvider(p.id);
          final reviews = ref.watch(provider);
          final notifier = ref.read(provider.notifier);
          return PagedListView(
            value: reviews,
            gridOnWide: false,
            header: (reviews.value?.items.isNotEmpty ?? false)
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(Gaps.md, Gaps.md, Gaps.md, 0),
                    child: RatingSummaryCard(summary: notifier.summary),
                  )
                : null,
            onRefresh: () => ref.refresh(provider.future),
            onLoadMore: notifier.loadMore,
            onRetryLoadMore: notifier.retryLoadMore,
            itemBuilder: (context, r) =>
                ReviewCard(review: r, onReport: () => reportReview(context, ref, r.id)),
            empty: const EmptyState(
              icon: Icons.rate_review_outlined,
              title: 'No reviews yet',
              message: 'Reviews from your clients will appear here.',
            ),
          );
        },
      ),
    );
  }
}

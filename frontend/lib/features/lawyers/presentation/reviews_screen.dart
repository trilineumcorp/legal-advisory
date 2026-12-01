import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/auth_state.dart';
import '../../../core/auth/user_role.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/paged_list.dart';
import '../../../core/widgets/states.dart';
import '../../auth/application/auth_controller.dart';
import '../../reviews/presentation/report_review.dart';
import '../application/lawyer_providers.dart';
import 'widgets/review_widgets.dart';

/// All visible reviews of a lawyer, newest first.
class ReviewsScreen extends ConsumerWidget {
  const ReviewsScreen({super.key, required this.lawyerId});

  final String lawyerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = lawyerReviewsProvider(lawyerId);
    final reviews = ref.watch(provider);
    final notifier = ref.read(provider.notifier);
    final hasItems = reviews.value?.items.isNotEmpty ?? false;
    final canReport = switch (ref.watch(authControllerProvider)) {
      AuthAuthenticated(:final user) => user.experience == AppExperience.client,
      _ => false,
    };
    return Scaffold(
      appBar: AppBar(title: const Text('Reviews')),
      body: PagedListView(
        value: reviews,
        gridOnWide: false,
        header: hasItems
            ? Padding(
                padding: const EdgeInsets.fromLTRB(Gaps.md, Gaps.md, Gaps.md, 0),
                child: RatingSummaryCard(summary: notifier.summary),
              )
            : null,
        onRefresh: () => ref.refresh(provider.future),
        onLoadMore: notifier.loadMore,
        onRetryLoadMore: notifier.retryLoadMore,
        itemBuilder: (context, review) => ReviewCard(
          review: review,
          onReport: canReport ? () => reportReview(context, ref, review.id) : null,
        ),
        empty: const EmptyState(
          icon: Icons.rate_review_outlined,
          title: 'No reviews yet',
          message: 'Reviews from verified clients will appear here.',
        ),
      ),
    );
  }
}

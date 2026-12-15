import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/format/formatters.dart';
import '../../../core/reference/india.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/responsive.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/states.dart';
import '../../client/client_routes.dart';
import '../application/lawyer_providers.dart';
import '../data/lawyer_models.dart';
import 'widgets/lawyer_widgets.dart';
import 'widgets/review_widgets.dart';
import 'widgets/service_tile.dart';

/// A lawyer's public profile.
class LawyerProfileScreen extends ConsumerWidget {
  const LawyerProfileScreen({super.key, required this.lawyerId});

  final String lawyerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(lawyerProfileProvider(lawyerId));
    return switch (profile) {
      AsyncData(:final value) => _Loaded(profile: value),
      AsyncError(:final error) => Scaffold(
        appBar: AppBar(),
        body: error is ApiException && error.status == 404
            ? const EmptyState(
                icon: Icons.person_off_outlined,
                title: 'Lawyer not available',
                message: 'This lawyer is not taking consultations right now.',
              )
            : ErrorState(
                error: error,
                onRetry: () => ref.invalidate(lawyerProfileProvider(lawyerId)),
              ),
      ),
      _ => Scaffold(appBar: AppBar(), body: const _ProfileSkeleton()),
    };
  }
}

class _Loaded extends ConsumerWidget {
  const _Loaded({required this.profile});

  final LawyerProfile profile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final place = lawyerPlace(profile.city, profile.state);
    final price = profile.priceFrom;

    return Scaffold(
      appBar: AppBar(title: Text(profile.displayName)),
      body: RefreshIndicator(
        onRefresh: () async {
          ref
            ..invalidate(reviewPreviewProvider(profile.id))
            ..invalidate(lawyerProfileProvider(profile.id));
          await ref.read(lawyerProfileProvider(profile.id).future);
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(Gaps.md, Gaps.sm, Gaps.md, Gaps.xxl * 2),
          children: [
            ContentWidth(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Header
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      LawyerAvatar(name: profile.displayName, seed: profile.id, size: 84),
                      const SizedBox(width: Gaps.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(profile.displayName, style: text.titleLarge),
                            if (profile.headline != null && profile.headline!.isNotEmpty)
                              Text(
                                profile.headline!,
                                style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
                              ),
                            const SizedBox(height: Gaps.sm),
                            Wrap(
                              spacing: Gaps.sm,
                              runSpacing: Gaps.xs,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                if (profile.verified) const VerifiedBadge(),
                                RatingLabel(rating: profile.rating),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: Gaps.lg),
                  _Stats(profile: profile, place: place),
                  if (profile.bio != null && profile.bio!.trim().isNotEmpty) ...[
                    const SizedBox(height: Gaps.lg),
                    const SectionHeader(title: 'About'),
                    _ExpandableText(profile.bio!.trim()),
                  ],
                  if (profile.practiceAreas.isNotEmpty) ...[
                    const SizedBox(height: Gaps.lg),
                    const SectionHeader(title: 'Practice areas'),
                    Wrap(
                      spacing: Gaps.sm,
                      runSpacing: Gaps.sm,
                      children: [
                        for (final a in profile.summary.sortedPracticeAreas)
                          TagChip(
                            a.yearsExperience == null
                                ? a.category.name
                                : '${a.category.name} · ${Fmt.years(a.yearsExperience!)}',
                            highlighted: a.isPrimary,
                          ),
                      ],
                    ),
                  ],
                  if (profile.languages.isNotEmpty) ...[
                    const SizedBox(height: Gaps.lg),
                    const SectionHeader(title: 'Languages'),
                    Wrap(
                      spacing: Gaps.sm,
                      runSpacing: Gaps.sm,
                      children: [for (final l in profile.languages) TagChip(languageName(l.code))],
                    ),
                  ],
                  if (profile.courts.isNotEmpty || profile.barCouncilState != null) ...[
                    const SizedBox(height: Gaps.lg),
                    const SectionHeader(title: 'Practice'),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(Gaps.md),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (profile.barCouncilState != null)
                              _InfoLine(
                                icon: Icons.account_balance_outlined,
                                text:
                                    'Enrolled with the Bar Council of '
                                    '${stateName(profile.barCouncilState)}',
                              ),
                            if (profile.courts.isNotEmpty)
                              _InfoLine(icon: Icons.gavel_rounded, text: profile.courts.join(', ')),
                            if (profile.verifiedSince != null)
                              _InfoLine(
                                icon: Icons.verified_outlined,
                                text: 'Verified since ${Fmt.dateLong(profile.verifiedSince!)}',
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: Gaps.lg),
                  const SectionHeader(title: 'Services'),
                  if (profile.services.isEmpty)
                    const EmptyState(
                      compact: true,
                      icon: Icons.event_busy_outlined,
                      title: 'No services right now',
                      message: 'This lawyer is not offering consultations at the moment.',
                    )
                  else
                    for (final s in profile.services)
                      Padding(
                        padding: const EdgeInsets.only(bottom: Gaps.sm),
                        child: ServiceTile(
                          service: s,
                          onTap: () => context.push(ClientRoutes.slots(profile.id, s.id)),
                        ),
                      ),
                  const SizedBox(height: Gaps.lg),
                  SectionHeader(
                    title: 'Reviews',
                    action: profile.reviews.count > 0 ? 'See all' : null,
                    onAction: () => context.push(ClientRoutes.lawyerReviews(profile.id)),
                  ),
                  if (profile.reviews.count == 0)
                    const EmptyState(
                      compact: true,
                      icon: Icons.rate_review_outlined,
                      title: 'No reviews yet',
                      message: 'Reviews from verified clients will appear here.',
                    )
                  else ...[
                    RatingSummaryCard(summary: profile.reviews),
                    const SizedBox(height: Gaps.sm + 4),
                    _ReviewPreview(lawyerId: profile.id),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: profile.services.isEmpty
          ? null
          : SafeArea(
              child: Container(
                padding: const EdgeInsets.fromLTRB(Gaps.md, Gaps.sm + 4, Gaps.md, Gaps.sm + 4),
                decoration: BoxDecoration(
                  color: scheme.surface,
                  border: Border(
                    top: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.6)),
                  ),
                ),
                child: Row(
                  children: [
                    if (price != null)
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Consultation from',
                              style: text.labelMedium?.copyWith(color: scheme.onSurfaceVariant),
                            ),
                            Text(
                              Fmt.money(price.total, price.currency),
                              style: text.titleLarge?.copyWith(color: AppColors.linkBlue),
                            ),
                          ],
                        ),
                      ),
                    SizedBox(
                      width: 180,
                      child: FilledButton(
                        key: const Key('bookLawyer'),
                        onPressed: () => context.push(ClientRoutes.lawyerServices(profile.id)),
                        child: const Text('Book consultation'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

class _Stats extends StatelessWidget {
  const _Stats({required this.profile, required this.place});

  final LawyerProfile profile;
  final String place;

  @override
  Widget build(BuildContext context) {
    final items = [
      (Icons.work_history_outlined, Fmt.years(profile.experienceYears), 'Experience'),
      (
        Icons.star_outline_rounded,
        profile.rating == null ? 'New' : Fmt.rating(profile.rating!.average),
        profile.rating == null ? 'Rating' : '${profile.rating!.count} reviews',
      ),
      if (place.isNotEmpty)
        (Icons.place_outlined, profile.city ?? stateName(profile.state), 'Location'),
    ];
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: Gaps.md, horizontal: Gaps.sm),
        child: Column(
          children: [
            Row(
              children: [
                for (final (icon, value, label) in items)
                  Expanded(
                    child: Column(
                      children: [
                        Icon(icon, color: scheme.primary),
                        const SizedBox(height: Gaps.xs),
                        Text(
                          value,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.titleSmall,
                        ),
                        Text(
                          label,
                          style: text.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            if (profile.consultationModes.isNotEmpty) ...[
              const Divider(height: Gaps.lg),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'Consults by  ',
                    style: text.labelMedium?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                  ModeIcons(modes: profile.consultationModes),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: Theme.of(context).colorScheme.onSurfaceVariant),
          const SizedBox(width: Gaps.sm + 4),
          Expanded(child: Text(text, style: Theme.of(context).textTheme.bodyMedium)),
        ],
      ),
    );
  }
}

class _ExpandableText extends StatefulWidget {
  const _ExpandableText(this.text);

  final String text;

  @override
  State<_ExpandableText> createState() => _ExpandableTextState();
}

class _ExpandableTextState extends State<_ExpandableText> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final long = widget.text.length > 280;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.text,
          maxLines: _open || !long ? null : 5,
          overflow: _open || !long ? null : TextOverflow.fade,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        if (long)
          TextButton(
            style: TextButton.styleFrom(padding: EdgeInsets.zero),
            onPressed: () => setState(() => _open = !_open),
            child: Text(_open ? 'Show less' : 'Read more'),
          ),
      ],
    );
  }
}

class _ReviewPreview extends ConsumerWidget {
  const _ReviewPreview({required this.lawyerId});

  final String lawyerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final page = ref.watch(reviewPreviewProvider(lawyerId));
    return switch (page) {
      AsyncData(:final value) => Column(
        children: [
          for (final r in value.items)
            Padding(
              padding: const EdgeInsets.only(bottom: Gaps.sm),
              child: ReviewCard(review: r),
            ),
        ],
      ),
      AsyncError(:final error) => ErrorState(
        compact: true,
        error: error,
        onRetry: () => ref.invalidate(reviewPreviewProvider(lawyerId)),
      ),
      _ => const Skeleton(child: SkeletonCard(avatar: false)),
    };
  }
}

class _ProfileSkeleton extends StatelessWidget {
  const _ProfileSkeleton();

  @override
  Widget build(BuildContext context) {
    return Skeleton(
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(Gaps.md),
        children: const [
          Row(
            children: [
              SkeletonBox(height: 84, circle: true),
              SizedBox(width: Gaps.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SkeletonBox(width: 180, height: 20),
                    SizedBox(height: Gaps.sm),
                    SkeletonBox(width: 140),
                    SizedBox(height: Gaps.sm),
                    SkeletonBox(width: 100),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: Gaps.lg),
          SkeletonBox(height: 96, radius: 16),
          SizedBox(height: Gaps.lg),
          SkeletonBox(width: 120, height: 18),
          SizedBox(height: Gaps.sm),
          SkeletonBox(),
          SizedBox(height: Gaps.sm),
          SkeletonBox(),
          SizedBox(height: Gaps.lg),
          SkeletonBox(height: 72, radius: 16),
          SizedBox(height: Gaps.sm),
          SkeletonBox(height: 72, radius: 16),
        ],
      ),
    );
  }
}

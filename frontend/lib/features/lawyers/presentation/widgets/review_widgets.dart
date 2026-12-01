import 'package:flutter/material.dart';

import '../../../../core/format/formatters.dart';
import '../../../../core/theme/app_theme.dart';
import '../../data/lawyer_models.dart';

/// Five stars filled to [rating].
class Stars extends StatelessWidget {
  const Stars({super.key, required this.rating, this.size = 16});

  final num rating;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '${Fmt.rating(rating)} out of 5 stars',
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 1; i <= 5; i++)
              Icon(
                rating >= i
                    ? Icons.star_rounded
                    : rating >= i - 0.5
                    ? Icons.star_half_rounded
                    : Icons.star_outline_rounded,
                size: size,
                color: AppColors.gold,
              ),
          ],
        ),
      ),
    );
  }
}

/// A named rating with its stars.
class AspectRow extends StatelessWidget {
  const AspectRow({super.key, required this.label, required this.value});

  final String label;
  final num value;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(child: Text(label, style: text.labelMedium)),
          Stars(rating: value, size: 14),
          SizedBox(
            width: 32,
            child: Text(Fmt.rating(value), textAlign: TextAlign.end, style: text.labelSmall),
          ),
        ],
      ),
    );
  }
}

/// Chooses 1 to 5 stars.
class StarPicker extends StatelessWidget {
  const StarPicker({
    super.key,
    required this.field,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  /// Identifies the picker's buttons.
  final String field;
  final String label;
  final int? value;
  final ValueChanged<int>? onChanged;

  @override
  Widget build(BuildContext context) {
    final current = value ?? 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: Gaps.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.titleSmall),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 1; i <= 5; i++)
                IconButton(
                  key: Key('star-$field-$i'),
                  tooltip: '$label: $i out of 5',
                  isSelected: current == i,
                  onPressed: onChanged == null ? null : () => onChanged!(i),
                  icon: Icon(
                    current >= i ? Icons.star_rounded : Icons.star_outline_rounded,
                    color: AppColors.gold,
                    size: 32,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Average, total, the count per star and the average of each aspect.
class RatingSummaryCard extends StatelessWidget {
  const RatingSummaryCard({super.key, required this.summary});

  final ReviewSummary summary;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final total = summary.count == 0 ? 1 : summary.count;
    final aspects = summary.aspects;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(Gaps.md),
        child: Column(
          children: [
            Row(
              children: [
                Column(
                  children: [
                    Text(
                      summary.average == null ? '–' : Fmt.rating(summary.average!),
                      style: text.displaySmall?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    if (summary.average != null) Stars(rating: summary.average!),
                    const SizedBox(height: 2),
                    Text(
                      '${summary.count} review${summary.count == 1 ? '' : 's'}',
                      style: text.labelMedium?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
                const SizedBox(width: Gaps.lg),
                Expanded(
                  child: Column(
                    children: [
                      for (var star = 5; star >= 1; star--)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Row(
                            children: [
                              SizedBox(width: 14, child: Text('$star', style: text.labelMedium)),
                              const SizedBox(width: 4),
                              Expanded(
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(4),
                                  child: LinearProgressIndicator(
                                    value: summary.countFor(star) / total,
                                    minHeight: 7,
                                    color: AppColors.gold,
                                    backgroundColor: scheme.surfaceContainerHighest,
                                  ),
                                ),
                              ),
                              SizedBox(
                                width: 32,
                                child: Text(
                                  '${summary.countFor(star)}',
                                  textAlign: TextAlign.end,
                                  style: text.labelSmall,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            if (aspects.professionalism != null) ...[
              const SizedBox(height: Gaps.sm),
              AspectRow(label: 'Professionalism', value: aspects.professionalism!),
              AspectRow(label: 'Communication', value: aspects.communication!),
              AspectRow(label: 'Timeliness', value: aspects.timeliness!),
            ],
          ],
        ),
      ),
    );
  }
}

/// One review, with the lawyer's response if any.
class ReviewCard extends StatelessWidget {
  const ReviewCard({super.key, required this.review, this.onReport});

  final PublicReview review;

  /// Shows a report action when set.
  final VoidCallback? onReport;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(Gaps.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Stars(rating: review.rating),
                const SizedBox(width: Gaps.sm),
                Expanded(
                  child: Text(
                    review.author,
                    style: text.labelLarge,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Text(
                  '${Fmt.day(review.createdAt)}${review.edited ? ' · Edited' : ''}',
                  style: text.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
                ),
                if (onReport != null)
                  IconButton(
                    key: Key('reportReview-${review.id}'),
                    tooltip: 'Report this review',
                    visualDensity: VisualDensity.compact,
                    onPressed: onReport,
                    icon: const Icon(Icons.flag_outlined, size: 18),
                  ),
              ],
            ),
            if (review.professionalism != null &&
                review.communication != null &&
                review.timeliness != null) ...[
              const SizedBox(height: 4),
              Text(
                'Professionalism ${review.professionalism} · '
                'Communication ${review.communication} · '
                'Timeliness ${review.timeliness}',
                style: text.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
            if (review.comment != null && review.comment!.trim().isNotEmpty) ...[
              const SizedBox(height: Gaps.sm),
              Text(review.comment!.trim(), style: text.bodyMedium),
            ],
            if (review.lawyerResponse != null && review.lawyerResponse!.trim().isNotEmpty) ...[
              const SizedBox(height: Gaps.sm + 4),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(Gaps.sm + 4),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(AppTheme.radius - 4),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Response from the lawyer', style: text.labelMedium),
                    const SizedBox(height: 2),
                    Text(review.lawyerResponse!.trim(), style: text.bodySmall),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/errors/error_messages.dart';
import '../../../core/format/formatters.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/responsive.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/states.dart';
import '../../lawyers/presentation/widgets/review_widgets.dart';
import '../data/review_models.dart';
import '../data/reviews_repository.dart';

/// Rate a completed consultation, or edit or read that rating.
class ReviewFormScreen extends ConsumerWidget {
  const ReviewFormScreen({super.key, required this.bookingId});

  final String bookingId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = bookingReviewProvider(bookingId);
    return Scaffold(
      appBar: AppBar(title: const Text('Your review')),
      body: switch (ref.watch(provider)) {
        AsyncData(:final value) => _Body(bookingId: bookingId, state: value),
        AsyncError(:final error) => ErrorState(
          error: error,
          onRetry: () => ref.invalidate(provider),
        ),
        _ => const SkeletonList(),
      },
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.bookingId, required this.state});

  final String bookingId;
  final BookingReview state;

  @override
  Widget build(BuildContext context) {
    final review = state.review;
    if (review != null && review.canEdit) {
      return _Form(bookingId: bookingId, existing: review);
    }
    if (review != null) return _ReadOnly(review: review);
    if (state.canReview) return _Form(bookingId: bookingId, until: state.reviewUntil);
    return switch (state.blockedReason) {
      ReviewBlocked.windowClosed => const EmptyState(
        key: Key('reviewWindowClosed'),
        icon: Icons.schedule_rounded,
        title: 'Reviews have closed',
        message: 'Reviews can be written for 30 days after a consultation.',
      ),
      _ => const EmptyState(
        key: Key('reviewNotYet'),
        icon: Icons.rate_review_outlined,
        title: 'Not ready for review',
        message: 'You can review this consultation once it has been completed.',
      ),
    };
  }
}

class _ReadOnly extends StatelessWidget {
  const _ReadOnly({required this.review});

  final OwnReview review;

  @override
  Widget build(BuildContext context) {
    final (title, message, tone) = switch (review.status) {
      ReviewStatus.hiddenPendingReview => (
        'Being checked',
        'This review was reported and is hidden until our team has looked at it.',
        BannerTone.info,
      ),
      ReviewStatus.hidden => (
        'Removed by moderators',
        'This review does not meet our review policy and is not shown publicly.',
        BannerTone.error,
      ),
      _ => (
        'Published',
        'Reviews can be edited for 7 days after they are written.',
        BannerTone.info,
      ),
    };
    final comment = review.comment;
    return ContentWidth(
      child: ListView(
        padding: const EdgeInsets.all(Gaps.md),
        children: [
          MessageBanner(
            key: const Key('reviewReadOnly'),
            title: title,
            message: message,
            tone: tone,
          ),
          const SizedBox(height: Gaps.md),
          AspectRow(label: 'Overall', value: review.rating),
          AspectRow(label: 'Professionalism', value: review.professionalism),
          AspectRow(label: 'Communication', value: review.communication),
          AspectRow(label: 'Timeliness', value: review.timeliness),
          if (comment != null) ...[const SizedBox(height: Gaps.md), Text(comment)],
        ],
      ),
    );
  }
}

class _Form extends ConsumerStatefulWidget {
  const _Form({required this.bookingId, this.existing, this.until});

  final String bookingId;
  final OwnReview? existing;
  final DateTime? until;

  @override
  ConsumerState<_Form> createState() => _FormState();
}

class _FormState extends ConsumerState<_Form> {
  late final _comment = TextEditingController(text: widget.existing?.comment ?? '');
  late int? _overall = widget.existing?.rating;
  late int? _professionalism = widget.existing?.professionalism;
  late int? _communication = widget.existing?.communication;
  late int? _timeliness = widget.existing?.timeliness;
  bool _busy = false;
  ErrorDisplay? _error;

  bool get _complete =>
      _overall != null && _professionalism != null && _communication != null && _timeliness != null;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final existing = widget.existing;
    final ratings = ReviewRatings(
      overall: _overall!,
      professionalism: _professionalism!,
      communication: _communication!,
      timeliness: _timeliness!,
    );
    setState(() {
      _busy = true;
      _error = null;
    });
    final repo = ref.read(reviewsRepositoryProvider);
    try {
      if (existing == null) {
        await repo.create(widget.bookingId, ratings, _comment.text);
      } else {
        await repo.edit(existing.id, ratings, _comment.text);
      }
      if (!mounted) return;
      ref.invalidate(bookingReviewProvider(widget.bookingId));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(existing == null ? 'Thank you for your review.' : 'Review updated.'),
        ),
      );
      context.pop();
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = describeError(e);
      });
      // Written on another device: show the review that exists.
      final failure = AppException.from(e);
      if (failure is ApiException && failure.code == 'REVIEW_EXISTS') {
        ref.invalidate(bookingReviewProvider(widget.bookingId));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;
    final deadline = existing?.editableUntil ?? widget.until;
    final error = _error;
    return ContentWidth(
      child: ListView(
        padding: const EdgeInsets.all(Gaps.md),
        children: [
          if (error != null) ...[
            MessageBanner.error(error, key: const Key('reviewError')),
            const SizedBox(height: Gaps.md),
          ],
          Text(
            'Your name is not shown with your review. It appears as from a verified client.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: Gaps.md),
          StarPicker(
            field: 'overall',
            label: 'Overall',
            value: _overall,
            onChanged: _busy ? null : (v) => setState(() => _overall = v),
          ),
          StarPicker(
            field: 'professionalism',
            label: 'Professionalism',
            value: _professionalism,
            onChanged: _busy ? null : (v) => setState(() => _professionalism = v),
          ),
          StarPicker(
            field: 'communication',
            label: 'Communication',
            value: _communication,
            onChanged: _busy ? null : (v) => setState(() => _communication = v),
          ),
          StarPicker(
            field: 'timeliness',
            label: 'Timeliness',
            value: _timeliness,
            onChanged: _busy ? null : (v) => setState(() => _timeliness = v),
          ),
          const SizedBox(height: Gaps.md),
          TextField(
            key: const Key('reviewComment'),
            controller: _comment,
            enabled: !_busy,
            maxLength: 2000,
            minLines: 3,
            maxLines: 8,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: 'Comment (optional)',
              helperText: 'Please do not include private details of your legal matter.',
              helperMaxLines: 2,
              errorText: error?.fieldErrors['comment'],
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: Gaps.md),
          FilledButton(
            key: const Key('submitReview'),
            onPressed: _complete && !_busy ? _submit : null,
            child: Text(
              _busy
                  ? 'Saving…'
                  : existing == null
                  ? 'Submit review'
                  : 'Save changes',
            ),
          ),
          if (deadline != null) ...[
            const SizedBox(height: Gaps.sm),
            Text(
              '${existing == null ? 'You can write this review' : 'You can edit this review'} '
              'until ${Fmt.day(deadline)}.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.labelMedium,
            ),
          ],
        ],
      ),
    );
  }
}

/// The entry on a completed booking: write, edit or read the review.
class BookingReviewCard extends ConsumerWidget {
  const BookingReviewCard({super.key, required this.bookingId, required this.route});

  final String bookingId;
  final String route;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(bookingReviewProvider(bookingId)).value;
    if (value == null) return const SizedBox.shrink();
    final review = value.review;
    if (review == null && !value.canReview) return const SizedBox.shrink();
    return Card(
      child: ListTile(
        key: const Key('bookingReview'),
        leading: const Icon(Icons.star_outline_rounded),
        title: Text(review == null ? 'Rate your consultation' : 'Your review'),
        subtitle: review == null
            ? const Text('Help other clients choose a lawyer')
            : Text(
                review.status == ReviewStatus.visible
                    ? 'You rated this ${review.rating} out of 5'
                    : 'Not shown publicly',
              ),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () => context.push(route),
      ),
    );
  }
}

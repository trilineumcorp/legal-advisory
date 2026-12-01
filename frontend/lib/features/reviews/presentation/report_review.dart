import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/error_messages.dart';
import '../../../core/theme/app_theme.dart';
import '../data/review_models.dart';
import '../data/reviews_repository.dart';

/// Asks why a review should be reported, then reports it. The server decides
/// whether the caller may, and its answer is shown as it is.
Future<void> reportReview(BuildContext context, WidgetRef ref, String reviewId) async {
  final repo = ref.read(reviewsRepositoryProvider);
  final messenger = ScaffoldMessenger.of(context);
  final choice = await showDialog<(ReviewReportReason, String)>(
    context: context,
    builder: (_) => const _ReportDialog(),
  );
  if (choice == null) return;
  try {
    await repo.report(reviewId, choice.$1, choice.$2);
    messenger.showSnackBar(
      const SnackBar(content: Text('Thank you. Our team will review your report.')),
    );
  } on Object catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(describeError(e).message)));
  }
}

class _ReportDialog extends StatefulWidget {
  const _ReportDialog();

  @override
  State<_ReportDialog> createState() => _ReportDialogState();
}

class _ReportDialogState extends State<_ReportDialog> {
  final _details = TextEditingController();
  ReviewReportReason? _reason;

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reason = _reason;
    return AlertDialog(
      title: const Text('Report this review'),
      content: SingleChildScrollView(
        child: RadioGroup<ReviewReportReason>(
          groupValue: reason,
          onChanged: (v) => setState(() => _reason = v),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final r in ReviewReportReason.values)
                RadioListTile<ReviewReportReason>(
                  key: Key('reportReason-${r.code}'),
                  contentPadding: EdgeInsets.zero,
                  value: r,
                  title: Text(r.label),
                ),
              const SizedBox(height: Gaps.sm),
              TextField(
                key: const Key('reportDetails'),
                controller: _details,
                maxLength: 1000,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Details (optional)'),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
          key: const Key('submitReport'),
          onPressed: reason == null ? null : () => Navigator.pop(context, (reason, _details.text)),
          child: const Text('Report'),
        ),
      ],
    );
  }
}

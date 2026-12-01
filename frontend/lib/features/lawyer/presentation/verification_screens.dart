import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/errors/error_messages.dart';
import '../../../core/files/picked_file.dart';
import '../../../core/format/formatters.dart';
import '../../../core/theme/app_theme.dart' show Gaps;
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/responsive.dart';
import '../../../core/widgets/states.dart';
import '../application/lawyer_providers.dart';
import '../data/lawyer_account_models.dart';
import '../data/lawyer_repository.dart';
import '../lawyer_routes.dart';
import 'widgets/lawyer_ui.dart';

export '../../../core/files/picked_file.dart';

/// Lets the user choose a verification document (replaceable in tests).
typedef DocumentPicker = Future<PickedFile?> Function(DocumentType type);

final documentPickerProvider = Provider<DocumentPicker>((ref) => _pickDocument);

Future<PickedFile?> _pickDocument(DocumentType type) async {
  final file = await FilePicker.pickFile(
    type: FileType.custom,
    allowedExtensions: type == DocumentType.photo
        ? const ['jpg', 'jpeg', 'png']
        : const ['pdf', 'jpg', 'jpeg', 'png'],
  );
  if (file == null) return null;
  final ext = (file.extension ?? '').toLowerCase().replaceFirst('.', '');
  return PickedFile(
    bytes: await file.readAsBytes(),
    name: file.name,
    contentType: switch (ext) {
      'pdf' => 'application/pdf',
      'png' => 'image/png',
      _ => 'image/jpeg',
    },
  );
}

/// The onboarding checklist: every step with its state and what is missing.
class LawyerOnboardingScreen extends ConsumerWidget {
  const LawyerOnboardingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final onboarding = ref.watch(onboardingProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Onboarding')),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(onboardingProvider.future),
        child: AsyncView(
          value: onboarding,
          onRetry: () => ref.invalidate(onboardingProvider),
          data: (o) => ListView(
            padding: const EdgeInsets.all(Gaps.md),
            children: [
              ContentWidth(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    VerificationStatusCard(onboarding: o),
                    const SizedBox(height: Gaps.lg),
                    const SectionHeader(title: 'Steps'),
                    Card(
                      child: Column(
                        children: [
                          for (final (i, s) in o.steps.indexed)
                            if (s.step != OnboardingStep.complete) ...[
                              if (i > 0) const Divider(height: 1),
                              _StepTile(state: s, index: i + 1, current: s.step == o.currentStep),
                            ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StepTile extends StatelessWidget {
  const _StepTile({required this.state, required this.index, required this.current});

  final OnboardingStepState state;
  final int index;
  final bool current;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      key: ValueKey('step-${state.step.name}'),
      leading: CircleAvatar(
        radius: 16,
        backgroundColor: state.complete
            ? scheme.tertiaryContainer
            : current
            ? scheme.primary
            : scheme.surfaceContainerHighest,
        foregroundColor: state.complete
            ? scheme.onTertiaryContainer
            : current
            ? scheme.onPrimary
            : scheme.onSurfaceVariant,
        child: state.complete
            ? const Icon(Icons.check_rounded, size: 18)
            : Text('$index', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
      ),
      title: Text(state.step.label),
      subtitle: state.complete
          ? Text(state.editable ? 'Done' : 'Done · locked')
          : state.missing.isEmpty
          ? null
          : Text('Missing: ${state.missing.join(', ')}'),
      trailing: Icon(state.editable ? Icons.chevron_right_rounded : Icons.lock_outline_rounded),
      onTap: () => context.push(LawyerRoutes.forStep(state.step)),
    );
  }
}

/// Verification status, attempt history and submission.
class VerificationScreen extends ConsumerStatefulWidget {
  const VerificationScreen({super.key});

  @override
  ConsumerState<VerificationScreen> createState() => _VerificationScreenState();
}

class _VerificationScreenState extends ConsumerState<VerificationScreen> {
  bool _declared = false;
  bool _submitting = false;
  ErrorDisplay? _error;

  Future<void> _submit() async {
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await ref.read(lawyerRepositoryProvider).submitVerification();
      invalidateLawyerAccount(ref);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Submitted. We will let you know when the review is done.')),
        );
      }
    } on Object catch (e) {
      final ex = AppException.from(e);
      if (mounted) {
        setState(() {
          _error = ex is ApiException && ex.code == 'ONBOARDING_INCOMPLETE'
              ? ErrorDisplay(title: 'Some steps are not complete', message: ex.message)
              : describeError(ex);
        });
      }
      invalidateLawyerAccount(ref);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final onboarding = ref.watch(onboardingProvider);
    final verification = ref.watch(verificationProvider);
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Verification')),
      body: RefreshIndicator(
        onRefresh: () async {
          invalidateLawyerAccount(ref);
          await ref.read(onboardingProvider.future);
        },
        child: AsyncView(
          value: onboarding,
          onRetry: () => ref.invalidate(onboardingProvider),
          data: (o) => ListView(
            padding: const EdgeInsets.all(Gaps.md),
            children: [
              ContentWidth(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    VerificationStatusCard(onboarding: o),
                    const SizedBox(height: Gaps.md),
                    Card(
                      child: ListTile(
                        leading: const Icon(Icons.folder_open_rounded),
                        title: const Text('Verification documents'),
                        subtitle: const Text('Bar enrolment proof, ID and photograph'),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => context.push(LawyerRoutes.documents),
                      ),
                    ),
                    if (o.verificationStatus.canSubmit) ...[
                      const SizedBox(height: Gaps.lg),
                      const SectionHeader(title: 'Submit for verification'),
                      if (!o.canSubmit)
                        MessageBanner(
                          key: const Key('cannotSubmit'),
                          tone: BannerTone.info,
                          title: 'Finish your profile first',
                          message:
                              'Complete every step before submitting. Next: ${o.currentStep.label}.',
                          action: TextButton(
                            onPressed: () => context.push(LawyerRoutes.onboarding),
                            child: const Text('View steps'),
                          ),
                        )
                      else ...[
                        CheckboxListTile(
                          key: const Key('declaration'),
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                          value: _declared,
                          onChanged: _submitting
                              ? null
                              : (v) => setState(() => _declared = v ?? false),
                          title: const Text(
                            'I confirm that the information and documents I have provided are '
                            'accurate and my own.',
                          ),
                        ),
                        Text('Your profile is locked while it is reviewed.', style: text.bodySmall),
                        const SizedBox(height: Gaps.md),
                        LoadingButton(
                          key: const Key('submitVerification'),
                          label: 'Submit for verification',
                          loading: _submitting,
                          onPressed: _declared ? _submit : null,
                        ),
                      ],
                      if (_error != null) ...[
                        const SizedBox(height: Gaps.md),
                        MessageBanner.error(_error!),
                      ],
                    ],
                    const SizedBox(height: Gaps.lg),
                    const SectionHeader(title: 'History'),
                    switch (verification) {
                      AsyncData(:final value) when value.attempts.isEmpty => const EmptyState(
                        compact: true,
                        icon: Icons.history_rounded,
                        title: 'Not submitted yet',
                        message: 'Your submissions and their outcomes will appear here.',
                      ),
                      AsyncData(:final value) => Column(
                        children: [
                          for (final a in value.attempts)
                            Card(
                              margin: const EdgeInsets.only(bottom: Gaps.sm),
                              child: ListTile(
                                title: Text(
                                  'Submission ${a.attemptNo} · '
                                  '${VerificationStatus.parse(a.status).label}',
                                ),
                                subtitle: Text(
                                  [
                                    'Submitted ${Fmt.dayTime(a.submittedAt)}',
                                    if (a.decidedAt != null) 'Decided ${Fmt.dayTime(a.decidedAt!)}',
                                    if (a.reason != null) '"${a.reason}"',
                                  ].join('\n'),
                                ),
                                isThreeLine: a.decidedAt != null || a.reason != null,
                              ),
                            ),
                        ],
                      ),
                      AsyncError(:final error) => ErrorState(
                        compact: true,
                        error: error,
                        onRetry: () => ref.invalidate(verificationProvider),
                      ),
                      _ => const SizedBox(height: 48),
                    },
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Verification documents: what is required, what is uploaded, and upload.
class VerificationDocumentsScreen extends ConsumerStatefulWidget {
  const VerificationDocumentsScreen({super.key});

  @override
  ConsumerState<VerificationDocumentsScreen> createState() => _VerificationDocumentsScreenState();
}

class _VerificationDocumentsScreenState extends ConsumerState<VerificationDocumentsScreen> {
  DocumentType? _uploading;

  static const _required = [DocumentType.barEnrolmentCert, DocumentType.govtId, DocumentType.photo];

  Future<void> _upload(DocumentType type) async {
    final file = await ref.read(documentPickerProvider)(type);
    if (file == null || !mounted) return;
    setState(() => _uploading = type);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref
          .read(lawyerRepositoryProvider)
          .uploadDocument(
            type: type,
            bytes: file.bytes,
            contentType: file.contentType,
            filename: file.name,
          );
      messenger.showSnackBar(SnackBar(content: Text('${type.label} uploaded')));
    } on Object catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(describeError(e).message)));
    } finally {
      ref
        ..invalidate(documentsProvider)
        ..invalidate(onboardingProvider);
      if (mounted) setState(() => _uploading = null);
    }
  }

  Future<void> _view(LawyerDocument d) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final url = await ref.read(lawyerRepositoryProvider).documentUrl(d.id);
      if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
        messenger.showSnackBar(const SnackBar(content: Text('No app can open this file.')));
      }
    } on Object catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(describeError(e).message)));
    }
  }

  Future<void> _delete(LawyerDocument d) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(lawyerRepositoryProvider).deleteDocument(d.id);
    } on Object catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(describeError(e).message)));
    }
    ref
      ..invalidate(documentsProvider)
      ..invalidate(onboardingProvider);
  }

  @override
  Widget build(BuildContext context) {
    final docs = ref.watch(documentsProvider);
    final onboarding = ref.watch(onboardingProvider).value;
    final step = onboarding?.stateOf(OnboardingStep.documents);
    final editable = step?.editable ?? true;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Verification documents')),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(documentsProvider.future),
        child: AsyncView(
          value: docs,
          onRetry: () => ref.invalidate(documentsProvider),
          data: (list) {
            LawyerDocument? current(DocumentType t) =>
                list.where((d) => d.docType == t).firstOrNull;
            final barProof =
                current(DocumentType.barEnrolmentCert) ?? current(DocumentType.barIdCard);
            return ListView(
              padding: const EdgeInsets.all(Gaps.md),
              children: [
                ContentWidth(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (onboarding != null)
                        EditLockBanner(state: step, status: onboarding.verificationStatus),
                      Text(
                        'Required: your Bar enrolment certificate or Bar Council ID card, a '
                        'government ID and a recent photograph. PDF, JPEG or PNG up to 10 MB. Files '
                        'are stored privately and seen only by the verification team.',
                        style: text.bodyMedium,
                      ),
                      const SizedBox(height: Gaps.md),
                      for (final type in DocumentType.values)
                        _DocumentSlot(
                          type: type,
                          required:
                              _required.contains(type) ||
                              (type == DocumentType.barIdCard && barProof == null),
                          documents: [
                            for (final d in list)
                              if (d.docType == type) d,
                          ],
                          uploading: _uploading == type,
                          enabled: editable && _uploading == null,
                          onUpload: () => _upload(type),
                          onView: _view,
                          onDelete: editable ? _delete : null,
                        ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _DocumentSlot extends StatelessWidget {
  const _DocumentSlot({
    required this.type,
    required this.required,
    required this.documents,
    required this.uploading,
    required this.enabled,
    required this.onUpload,
    required this.onView,
    required this.onDelete,
  });

  final DocumentType type;
  final bool required;
  final List<LawyerDocument> documents;
  final bool uploading;
  final bool enabled;
  final VoidCallback onUpload;
  final ValueChanged<LawyerDocument> onView;
  final ValueChanged<LawyerDocument>? onDelete;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final has = documents.isNotEmpty;
    return Card(
      key: ValueKey('doc-${type.wire}'),
      margin: const EdgeInsets.only(bottom: Gaps.sm),
      child: Padding(
        padding: const EdgeInsets.all(Gaps.md - 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  has ? Icons.check_circle_rounded : Icons.upload_file_rounded,
                  color: has ? scheme.tertiary : scheme.onSurfaceVariant,
                ),
                const SizedBox(width: Gaps.sm + 4),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(type.label, style: text.titleSmall),
                      Text(
                        has ? 'Uploaded' : (required ? 'Required' : 'Optional'),
                        style: text.labelSmall?.copyWith(
                          color: !has && required ? scheme.error : scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                if (uploading)
                  const SizedBox.square(
                    dimension: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.4),
                  )
                else
                  TextButton(
                    onPressed: enabled ? onUpload : null,
                    child: Text(has && type != DocumentType.other ? 'Replace' : 'Upload'),
                  ),
              ],
            ),
            for (final d in documents)
              ListTile(
                dense: true,
                contentPadding: const EdgeInsets.only(left: 36),
                title: Text(
                  d.originalFilename ?? type.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  '${(d.sizeBytes / 1024).ceil()} KB · ${Fmt.day(d.createdAt)} · ${d.status.toLowerCase()}',
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'View',
                      icon: const Icon(Icons.visibility_outlined),
                      onPressed: () => onView(d),
                    ),
                    if (onDelete != null)
                      IconButton(
                        tooltip: 'Remove',
                        icon: const Icon(Icons.delete_outline_rounded),
                        onPressed: () => onDelete!(d),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

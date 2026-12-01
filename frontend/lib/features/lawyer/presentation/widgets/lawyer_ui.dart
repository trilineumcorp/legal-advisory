import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/errors/error_messages.dart';
import '../../../../core/theme/app_theme.dart' show Gaps;
import '../../../../core/widgets/feedback.dart';
import '../../../../core/widgets/responsive.dart';
import '../../../../core/widgets/skeleton.dart';
import '../../../../core/widgets/states.dart';
import '../../application/lawyer_providers.dart';
import '../../data/lawyer_account_models.dart';
import '../../lawyer_routes.dart';

/// Renders a [FutureProvider] value: skeleton, error with retry, or data.
/// [inline] is for a part of a page that already scrolls (a form): the
/// placeholders then do not scroll themselves.
class AsyncView<T> extends StatelessWidget {
  const AsyncView({
    super.key,
    required this.value,
    required this.data,
    required this.onRetry,
    this.inline = false,
  });

  final AsyncValue<T> value;
  final Widget Function(T value) data;
  final VoidCallback onRetry;
  final bool inline;

  @override
  Widget build(BuildContext context) => switch (value) {
    AsyncValue(:final value?) => data(value),
    AsyncError(:final error) => ErrorState(compact: inline, error: error, onRetry: onRetry),
    _ when inline => const Skeleton(child: SkeletonCard(avatar: false, lines: 3)),
    _ => const SkeletonList(count: 3, avatar: false),
  };
}

/// Colour and icon of a verification status.
(Color, Color, IconData) statusStyle(BuildContext context, VerificationStatus s) {
  final scheme = Theme.of(context).colorScheme;
  return switch (s) {
    VerificationStatus.approved => (
      scheme.tertiaryContainer,
      scheme.onTertiaryContainer,
      Icons.verified_rounded,
    ),
    VerificationStatus.submitted || VerificationStatus.underReview => (
      scheme.primaryContainer,
      scheme.onPrimaryContainer,
      Icons.hourglass_top_rounded,
    ),
    VerificationStatus.moreInformationRequired => (
      scheme.secondaryContainer,
      scheme.onSecondaryContainer,
      Icons.edit_note_rounded,
    ),
    VerificationStatus.rejected || VerificationStatus.suspended => (
      scheme.errorContainer,
      scheme.onErrorContainer,
      Icons.block_rounded,
    ),
    _ => (scheme.surfaceContainerHighest, scheme.onSurfaceVariant, Icons.assignment_ind_outlined),
  };
}

/// What the status means for the lawyer, in plain words.
String statusExplanation(VerificationStatus s, {String? reason}) => switch (s) {
  VerificationStatus.draft =>
    'Complete your profile and submit it for verification. Clients can find and book you once '
        'you are verified.',
  VerificationStatus.submitted || VerificationStatus.underReview =>
    'Our team is reviewing your profile and documents. Your profile is locked until a decision '
        'is made.',
  VerificationStatus.moreInformationRequired =>
    'The reviewer needs more information${reason == null ? '.' : ': "$reason"'} Update your '
        'profile and submit again.',
  VerificationStatus.rejected =>
    'Your verification was not approved${reason == null ? '.' : ': "$reason"'} You can update '
        'your profile and submit again.',
  VerificationStatus.suspended =>
    'Your profile is suspended and hidden from clients. Please contact support.',
  VerificationStatus.approved => 'You are verified. Clients can find and book you.',
  VerificationStatus.unknown => 'Your verification status is being updated.',
};

/// Verification status with onboarding progress and the next step.
class VerificationStatusCard extends StatelessWidget {
  const VerificationStatusCard({super.key, required this.onboarding});

  final Onboarding onboarding;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final s = onboarding.verificationStatus;
    final (bg, fg, icon) = statusStyle(context, s);
    final reason = onboarding.latestDecision?.reason;
    final approved = s.isApproved;
    return Card(
      key: const Key('verificationCard'),
      child: Padding(
        padding: const EdgeInsets.all(Gaps.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                CircleAvatar(backgroundColor: bg, foregroundColor: fg, child: Icon(icon)),
                const SizedBox(width: Gaps.sm + 4),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Verification',
                        style: text.labelMedium?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                      Text(s.label, key: const Key('verificationLabel'), style: text.titleLarge),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: Gaps.sm + 4),
            Text(statusExplanation(s, reason: reason), style: text.bodyMedium),
            if (!approved && onboarding.requiredSteps.isNotEmpty) ...[
              const SizedBox(height: Gaps.md),
              Row(
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        key: const Key('onboardingProgress'),
                        value: onboarding.progress,
                        minHeight: 8,
                      ),
                    ),
                  ),
                  const SizedBox(width: Gaps.sm + 4),
                  Text(
                    '${onboarding.completedCount} of ${onboarding.requiredSteps.length} steps',
                    style: text.labelMedium,
                  ),
                ],
              ),
              const SizedBox(height: Gaps.md),
              if (s.canSubmit)
                FilledButton(
                  key: const Key('continueOnboarding'),
                  onPressed: () => context.push(
                    onboarding.canSubmit ? LawyerRoutes.verification : LawyerRoutes.onboarding,
                  ),
                  child: Text(
                    onboarding.canSubmit
                        ? 'Submit for verification'
                        : 'Continue: ${onboarding.currentStep.label}',
                  ),
                )
              else
                OutlinedButton(
                  onPressed: () => context.push(LawyerRoutes.verification),
                  child: const Text('View verification'),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Shown instead of booking and earnings content until the lawyer is
/// approved. The server also refuses bookings for unapproved lawyers.
class ApprovalGate extends ConsumerWidget {
  const ApprovalGate({super.key, required this.child, required this.what});

  final Widget child;

  /// What becomes available ("bookings", "earnings").
  final String what;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final onboarding = ref.watch(onboardingProvider);
    return switch (onboarding) {
      AsyncValue(:final value?) when value.verificationStatus.isApproved => child,
      AsyncValue(:final value?) => ListView(
        padding: const EdgeInsets.all(Gaps.md),
        children: [
          ContentWidth(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                EmptyState(
                  key: const Key('approvalGate'),
                  icon: Icons.lock_clock_outlined,
                  title: 'Available once you are verified',
                  message:
                      'You can receive $what after our team verifies your profile. Clients cannot '
                      'find or book you until then.',
                ),
                VerificationStatusCard(onboarding: value),
              ],
            ),
          ),
        ],
      ),
      AsyncError(:final error) => ErrorState(
        error: error,
        onRetry: () => ref.invalidate(onboardingProvider),
      ),
      _ => const SkeletonList(count: 2, avatar: false),
    };
  }
}

/// Explains why a section cannot be edited right now (from the checklist).
class EditLockBanner extends StatelessWidget {
  const EditLockBanner({super.key, required this.state, required this.status});

  final OnboardingStepState? state;
  final VerificationStatus status;

  @override
  Widget build(BuildContext context) {
    if (state == null || state!.editable) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: Gaps.md),
      child: MessageBanner(
        key: const Key('editLocked'),
        tone: BannerTone.info,
        title: status.isInReview ? 'Locked during review' : 'Verified details',
        message: status.isInReview
            ? 'You can change this after the verification team makes a decision.'
            : status.isApproved
            ? 'This was verified. Contact support to change it; it will need to be verified again.'
            : 'This section cannot be changed right now.',
      ),
    );
  }
}

/// Form page used by every profile editor: content, an error banner and a
/// save button, disabled while saving or locked.
class LawyerFormScaffold extends StatelessWidget {
  const LawyerFormScaffold({
    super.key,
    required this.title,
    required this.children,
    required this.onSave,
    this.saving = false,
    this.failure,
    this.locked = false,
    this.saveLabel = 'Save',
    this.formKey,
  });

  final String title;
  final List<Widget> children;
  final VoidCallback onSave;
  final bool saving;
  final ErrorDisplay? failure;
  final bool locked;
  final String saveLabel;
  final GlobalKey<FormState>? formKey;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Form(
        key: formKey,
        child: ListView(
          padding: const EdgeInsets.all(Gaps.md),
          children: [
            ContentWidth(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ...children,
                  if (failure != null) ...[
                    const SizedBox(height: Gaps.md),
                    MessageBanner.error(failure!, key: const Key('formError')),
                  ],
                  const SizedBox(height: Gaps.xl),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Gaps.md, Gaps.sm, Gaps.md, Gaps.md),
          child: LoadingButton(
            key: const Key('saveSection'),
            label: saveLabel,
            loading: saving,
            onPressed: locked ? null : onSave,
          ),
        ),
      ),
    );
  }
}

/// A rounded statistic tile for the dashboard and earnings.
class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.label,
    required this.value,
    this.caption,
    this.icon,
    this.onTap,
  });

  final String label;
  final String value;
  final String? caption;
  final IconData? icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(Gaps.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 18, color: scheme.primary),
                    const SizedBox(width: 6),
                  ],
                  Expanded(
                    child: Text(
                      label,
                      style: text.labelMedium?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: Gaps.xs + 2),
              Text(value, style: text.headlineSmall),
              if (caption != null)
                Text(caption!, style: text.labelSmall?.copyWith(color: scheme.onSurfaceVariant)),
            ],
          ),
        ),
      ),
    );
  }
}

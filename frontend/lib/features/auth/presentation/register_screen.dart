import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/feedback.dart';
import '../application/auth_flow.dart';
import '../data/auth_models.dart';
import '../domain/validators.dart';
import 'widgets/auth_fields.dart';
import 'widgets/auth_scaffold.dart';
import 'widgets/submit_mixin.dart';

/// Registration, step 1: account type and mobile number. The number is
/// verified by SMS before any details are collected.
class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> with SubmitMixin {
  final _formKey = GlobalKey<FormState>();
  final _phone = TextEditingController();
  AccountType _type = AccountType.client;

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  Future<void> _continue() async {
    if (!_formKey.currentState!.validate()) return;
    final ok = await submit(
      () => ref
          .read(authFlowProvider.notifier)
          .start(
            purpose: OtpPurpose.register,
            phone: AuthValidators.normalizePhone(_phone.text)!,
            accountType: _type,
          ),
    );
    if (ok && mounted) await context.push(AppRoutes.otp);
  }

  @override
  Widget build(BuildContext context) {
    final failure = this.failure;
    return AuthScaffold(
      title: 'Create your account',
      subtitle: 'Tell us how you will use ${AppConstants.appName}.',
      footer: AuthFooterLink(
        question: 'Already have an account?',
        action: 'Sign in',
        onPressed: submitting ? null : () => context.go(AppRoutes.login),
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _AccountTypeCard(
              key: const Key('typeClient'),
              icon: Icons.person_search_outlined,
              title: 'I need legal advice',
              subtitle: 'Find verified lawyers and book consultations.',
              selected: _type == AccountType.client,
              onTap: submitting ? null : () => setState(() => _type = AccountType.client),
            ),
            const SizedBox(height: Gaps.sm + 4),
            _AccountTypeCard(
              key: const Key('typeLawyer'),
              icon: Icons.gavel_rounded,
              title: 'I am a lawyer',
              subtitle: 'Offer consultations after a quick verification of your enrolment.',
              selected: _type == AccountType.lawyer,
              onTap: submitting ? null : () => setState(() => _type = AccountType.lawyer),
            ),
            const SizedBox(height: Gaps.lg),
            PhoneField(controller: _phone, enabled: !submitting, onSubmitted: (_) => _continue()),
            if (failure != null) ...[
              const SizedBox(height: Gaps.md),
              MessageBanner.error(failure, onRetry: _continue),
            ],
            const SizedBox(height: Gaps.lg),
            LoadingButton(
              key: const Key('registerContinue'),
              label: 'Send verification code',
              loading: submitting,
              onPressed: _continue,
            ),
          ],
        ),
      ),
    );
  }
}

class _AccountTypeCard extends StatelessWidget {
  const _AccountTypeCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? scheme.primaryContainer.withValues(alpha: 0.55) : scheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTheme.radius + 2),
          side: BorderSide(
            color: selected ? scheme.primary : scheme.outlineVariant,
            width: selected ? 1.8 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(Gaps.md),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 24,
                  backgroundColor: selected ? scheme.primary : scheme.surfaceContainerHighest,
                  foregroundColor: selected ? scheme.onPrimary : scheme.onSurfaceVariant,
                  child: Icon(icon),
                ),
                const SizedBox(width: Gaps.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: text.titleMedium),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: Gaps.sm),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 150),
                  child: Icon(
                    selected ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                    key: ValueKey(selected),
                    color: selected ? scheme.primary : scheme.outline,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

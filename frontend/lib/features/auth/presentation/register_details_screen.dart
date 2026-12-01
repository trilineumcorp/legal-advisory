import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/errors/api_error.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/feedback.dart';
import '../application/auth_controller.dart';
import '../application/auth_flow.dart';
import '../data/auth_models.dart';
import '../domain/validators.dart';
import 'widgets/auth_fields.dart';
import 'widgets/auth_scaffold.dart';
import 'widgets/flow_expired_view.dart';
import 'widgets/submit_mixin.dart';

/// Registration, step 2: name, email and password, after the phone number
/// was verified.
class RegisterDetailsScreen extends ConsumerStatefulWidget {
  const RegisterDetailsScreen({super.key});

  @override
  ConsumerState<RegisterDetailsScreen> createState() => _RegisterDetailsScreenState();
}

class _RegisterDetailsScreenState extends ConsumerState<RegisterDetailsScreen> with SubmitMixin {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _acceptedTerms = false;
  bool _termsError = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _create(AuthFlow flow) async {
    final valid = _formKey.currentState!.validate();
    setState(() => _termsError = !_acceptedTerms);
    if (!valid || !_acceptedTerms) return;
    final token = ref.read(authFlowProvider.notifier).token;
    if (token == null) {
      setState(() {}); // shows the expired view
      return;
    }
    final email = _email.text.trim();
    final ok = await submit(
      () => ref
          .read(authControllerProvider.notifier)
          .register(
            type: flow.accountType,
            verificationToken: token,
            details: RegistrationDetails(
              fullName: _name.text.trim(),
              email: email.isEmpty ? null : email.toLowerCase(),
              password: _password.text,
              termsVersion: AppConstants.termsVersion,
            ),
          ),
      handle: (e) {
        // The phone was verified too long ago or the token was used.
        if (e is ApiException && e.code == ApiErrorCodes.invalidVerificationToken) {
          ref.read(authFlowProvider.notifier).clear();
          return true;
        }
        return false;
      },
    );
    if (ok) ref.read(authFlowProvider.notifier).clear();
  }

  String? _emailServerError() {
    if (failureException case ApiException(code: ApiErrorCodes.emailAlreadyRegistered)) {
      return failure?.message;
    }
    return fieldError('email');
  }

  @override
  Widget build(BuildContext context) {
    final flow = ref.watch(authFlowProvider);
    if (flow == null || ref.read(authFlowProvider.notifier).token == null) {
      return const FlowExpiredView(restartRoute: AppRoutes.register);
    }
    final lawyer = flow.accountType == AccountType.lawyer;
    final failure = this.failure;
    final exists = switch (failureException) {
      ApiException(code: ApiErrorCodes.accountExists) => true,
      _ => false,
    };
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return AutofillGroup(
      child: AuthScaffold(
        title: lawyer ? 'Your professional account' : 'Almost there',
        subtitle: lawyer
            ? 'Use your name as it appears on your Bar Council enrolment. You will complete '
                  'your profile and verification next.'
            : 'Number verified. Add your details to finish creating your account.',
        showBrand: false,
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                key: const Key('nameField'),
                controller: _name,
                enabled: !submitting,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.name],
                decoration: InputDecoration(
                  labelText: 'Full name',
                  prefixIcon: const Icon(Icons.badge_outlined),
                  errorText: fieldError('full_name'),
                ),
                validator: AuthValidators.fullName,
              ),
              const SizedBox(height: Gaps.md),
              TextFormField(
                key: const Key('emailField'),
                controller: _email,
                enabled: !submitting,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autocorrect: false,
                autofillHints: const [AutofillHints.email],
                decoration: InputDecoration(
                  labelText: lawyer ? 'Email' : 'Email (optional)',
                  prefixIcon: const Icon(Icons.alternate_email_rounded),
                  helperText: lawyer ? 'We send verification updates here.' : null,
                  errorText: _emailServerError(),
                ),
                validator: (v) => AuthValidators.email(v, required: lawyer),
              ),
              const SizedBox(height: Gaps.md),
              PasswordField(
                key: const Key('newPasswordField'),
                controller: _password,
                enabled: !submitting,
                isNew: true,
                textInputAction: TextInputAction.next,
                helperText:
                    'At least ${AppConstants.passwordMinLength} characters. Avoid common '
                    'passwords and your name or number.',
                errorText: fieldError('password'),
                validator: AuthValidators.newPassword,
              ),
              const SizedBox(height: Gaps.md),
              PasswordField(
                key: const Key('confirmPasswordField'),
                controller: _confirm,
                enabled: !submitting,
                isNew: true,
                label: 'Confirm password',
                validator: (v) => AuthValidators.confirmPassword(v, _password.text),
                onSubmitted: (_) => _create(flow),
              ),
              const SizedBox(height: Gaps.md),
              _TermsCheckbox(
                value: _acceptedTerms,
                showError: _termsError,
                enabled: !submitting,
                onChanged: (v) => setState(() {
                  _acceptedTerms = v;
                  if (v) _termsError = false;
                }),
              ),
              if (failure != null && _emailServerError() == null) ...[
                const SizedBox(height: Gaps.md),
                MessageBanner.error(
                  failure,
                  onRetry: () => _create(flow),
                  action: exists
                      ? TextButton(
                          onPressed: () {
                            ref.read(authFlowProvider.notifier).clear();
                            context.go(AppRoutes.login);
                          },
                          child: const Text('Sign in instead'),
                        )
                      : null,
                ),
              ],
              const SizedBox(height: Gaps.lg),
              LoadingButton(
                key: const Key('registerSubmit'),
                label: 'Create account',
                loading: submitting,
                onPressed: () => _create(flow),
              ),
              const SizedBox(height: Gaps.sm),
              Text(
                'Your number ${AuthValidators.maskPhone(flow.phone)} is verified.',
                textAlign: TextAlign.center,
                style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TermsCheckbox extends StatelessWidget {
  const _TermsCheckbox({
    required this.value,
    required this.showError,
    required this.enabled,
    required this.onChanged,
  });

  final bool value;
  final bool showError;
  final bool enabled;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final link = TextStyle(color: scheme.primary, fontWeight: FontWeight.w600);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          key: const Key('termsCheckbox'),
          borderRadius: BorderRadius.circular(AppTheme.radius),
          onTap: enabled ? () => onChanged(!value) : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: Gaps.xs),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Checkbox(
                  value: value,
                  isError: showError,
                  onChanged: enabled ? (v) => onChanged(v ?? false) : null,
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text.rich(
                      TextSpan(
                        style: text.bodyMedium,
                        children: [
                          const TextSpan(text: 'I agree to the '),
                          TextSpan(
                            text: 'Terms of Service',
                            style: link,
                            recognizer: TapGestureRecognizer()..onTap = () => _comingSoon(context),
                          ),
                          const TextSpan(text: ' and '),
                          TextSpan(
                            text: 'Privacy Policy',
                            style: link,
                            recognizer: TapGestureRecognizer()..onTap = () => _comingSoon(context),
                          ),
                          const TextSpan(text: '.'),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (showError)
          Padding(
            padding: const EdgeInsets.only(left: Gaps.md),
            child: Text(
              'Please accept the terms to continue.',
              style: text.bodySmall?.copyWith(color: scheme.error),
            ),
          ),
      ],
    );
  }

  void _comingSoon(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('The full documents will be linked here before launch.')),
    );
  }
}

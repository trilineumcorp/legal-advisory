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
import '../data/auth_repository.dart';
import '../domain/validators.dart';
import 'widgets/auth_fields.dart';
import 'widgets/auth_scaffold.dart';
import 'widgets/flow_expired_view.dart';
import 'widgets/submit_mixin.dart';

/// Password reset, step 2: the new password, after the code was verified.
class ResetPasswordScreen extends ConsumerStatefulWidget {
  const ResetPasswordScreen({super.key});

  @override
  ConsumerState<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends ConsumerState<ResetPasswordScreen> with SubmitMixin {
  final _formKey = GlobalKey<FormState>();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  /// Set once the password is changed, while the router leaves this screen.
  bool _done = false;

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final flows = ref.read(authFlowProvider.notifier);
    final token = flows.token;
    if (token == null) {
      setState(() {}); // shows the expired view
      return;
    }
    final ok = await submit(
      () => ref
          .read(authRepositoryProvider)
          .resetPassword(verificationToken: token, newPassword: _password.text),
      handle: (e) {
        if (e is ApiException && e.code == ApiErrorCodes.invalidVerificationToken) {
          flows.clear();
          return true;
        }
        return false;
      },
    );
    if (!ok || !mounted) return;
    setState(() => _done = true);
    flows.clear();
    ref.read(authControllerProvider.notifier).passwordResetCompleted();
    context.go(AppRoutes.login);
  }

  @override
  Widget build(BuildContext context) {
    if (_done) return const Scaffold();
    final flows = ref.watch(authFlowProvider);
    if (flows == null || ref.read(authFlowProvider.notifier).token == null) {
      return const FlowExpiredView(restartRoute: AppRoutes.forgotPassword);
    }
    final failure = this.failure;
    return AutofillGroup(
      child: AuthScaffold(
        title: 'Choose a new password',
        subtitle: 'You will be signed out on all devices and can sign in with the new password.',
        showBrand: false,
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PasswordField(
                key: const Key('newPasswordField'),
                controller: _password,
                enabled: !submitting,
                isNew: true,
                label: 'New password',
                textInputAction: TextInputAction.next,
                helperText:
                    'At least ${AppConstants.passwordMinLength} characters. Avoid common '
                    'passwords and your name or number.',
                errorText: fieldError('new_password') ?? fieldError('password'),
                validator: AuthValidators.newPassword,
              ),
              const SizedBox(height: Gaps.md),
              PasswordField(
                key: const Key('confirmPasswordField'),
                controller: _confirm,
                enabled: !submitting,
                isNew: true,
                label: 'Confirm new password',
                validator: (v) => AuthValidators.confirmPassword(v, _password.text),
                onSubmitted: (_) => _save(),
              ),
              if (failure != null && failure.fieldErrors.isEmpty) ...[
                const SizedBox(height: Gaps.md),
                MessageBanner.error(failure, onRetry: _save),
              ],
              const SizedBox(height: Gaps.lg),
              LoadingButton(
                key: const Key('resetSubmit'),
                label: 'Update password',
                loading: submitting,
                onPressed: _save,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

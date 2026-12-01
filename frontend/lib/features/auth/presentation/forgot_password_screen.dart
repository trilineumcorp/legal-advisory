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

/// Password reset, step 1: the mobile number to send a reset code to.
///
/// The server answers the same way whether or not an account exists, so
/// this screen cannot be used to find out who is registered.
class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> with SubmitMixin {
  final _formKey = GlobalKey<FormState>();
  final _phone = TextEditingController();

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (!_formKey.currentState!.validate()) return;
    final ok = await submit(
      () => ref
          .read(authFlowProvider.notifier)
          .start(
            purpose: OtpPurpose.passwordReset,
            phone: AuthValidators.normalizePhone(_phone.text)!,
          ),
    );
    if (ok && mounted) await context.push(AppRoutes.otp);
  }

  @override
  Widget build(BuildContext context) {
    final failure = this.failure;
    return AuthScaffold(
      title: 'Reset your password',
      subtitle:
          'Enter the mobile number on your account. If it is registered, we will text you a '
          'code to set a new password.',
      showBrand: false,
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PhoneField(
              controller: _phone,
              enabled: !submitting,
              autofocus: true,
              onSubmitted: (_) => _send(),
            ),
            if (failure != null) ...[
              const SizedBox(height: Gaps.md),
              MessageBanner.error(failure, onRetry: _send),
            ],
            const SizedBox(height: Gaps.lg),
            LoadingButton(
              key: const Key('forgotSubmit'),
              label: 'Send reset code',
              loading: submitting,
              onPressed: _send,
            ),
          ],
        ),
      ),
    );
  }
}

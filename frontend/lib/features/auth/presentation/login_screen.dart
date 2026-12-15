import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/auth/auth_state.dart';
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
import 'widgets/submit_mixin.dart';

enum _Method { code, password }

/// Sign in with a one-time SMS code (the default, as in the design) or with
/// a password (phone or email).
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> with SubmitMixin {
  final _formKey = GlobalKey<FormState>();
  final _identifier = TextEditingController();
  final _password = TextEditingController();
  final _phone = TextEditingController();
  _Method _method = _Method.code;
  bool _acceptedTerms = false;

  /// "Send OTP" stays disabled until a number is typed and the terms are
  /// accepted; the number itself is validated on send.
  bool get _canSendCode => _acceptedTerms && _phone.text.trim().isNotEmpty;

  @override
  void dispose() {
    _identifier.dispose();
    _password.dispose();
    _phone.dispose();
    super.dispose();
  }

  /// Staff accounts are refused by the server; explain where to go instead.
  bool _handle(AppException e) {
    if (e is ApiException && e.code == ApiErrorCodes.mfaRequired) {
      ref.read(authControllerProvider.notifier).staffSignInRefused();
      return true;
    }
    return false;
  }

  Future<void> _signInWithPassword() async {
    if (!_formKey.currentState!.validate()) return;
    ref.read(authControllerProvider.notifier).clearReason();
    await submit(
      () => ref
          .read(authControllerProvider.notifier)
          .signInWithPassword(
            identifier: AuthValidators.normalizeIdentifier(_identifier.text)!,
            password: _password.text,
          ),
      handle: _handle,
    );
  }

  Future<void> _sendCode() async {
    if (!_canSendCode || !_formKey.currentState!.validate()) return;
    ref.read(authControllerProvider.notifier).clearReason();
    final ok = await submit(
      () => ref
          .read(authFlowProvider.notifier)
          .start(purpose: OtpPurpose.login, phone: AuthValidators.normalizePhone(_phone.text)!),
    );
    if (ok && mounted) await context.push(AppRoutes.otp);
  }

  @override
  Widget build(BuildContext context) {
    final reason = switch (ref.watch(authControllerProvider)) {
      AuthUnauthenticated(:final reason) => reason,
      _ => null,
    };
    final failure = this.failure;
    final password = _method == _Method.password;
    return AutofillGroup(
      child: AuthScaffold(
        title: 'Login/Signup',
        subtitle: 'Please login to your account',
        showBrand: false,
        centered: true,
        footer: Column(
          children: [
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                TextButton(
                  key: const Key('loginMethodToggle'),
                  onPressed: submitting
                      ? null
                      : () => setState(() {
                          _method = password ? _Method.code : _Method.password;
                          this.failure = null;
                        }),
                  child: Text(password ? 'Use a one-time code instead' : 'Sign in with password'),
                ),
                // With a password the link sits under the password field.
                if (!password) _forgotPassword(),
              ],
            ),
            AuthFooterLink(
              question: 'New to ${AppConstants.appName}?',
              action: 'Create an account',
              onPressed: submitting ? null : () => context.push(AppRoutes.register),
            ),
          ],
        ),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_reasonBanner(reason) case final banner?) ...[
                banner,
                const SizedBox(height: Gaps.lg),
              ],
              if (password) ..._passwordFields() else ..._codeFields(),
              if (failure != null) ...[
                const SizedBox(height: Gaps.md),
                MessageBanner.error(failure, onRetry: password ? _signInWithPassword : _sendCode),
              ],
              const SizedBox(height: Gaps.xl + Gaps.xs),
              LoadingButton(
                key: const Key('loginSubmit'),
                label: password ? 'Sign in' : 'Send OTP',
                loading: submitting,
                onPressed: password
                    ? _signInWithPassword
                    : _canSendCode
                    ? _sendCode
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _passwordFields() => [
    const FieldLabel('Enter your Mobile Number or Email'),
    TextFormField(
      key: const Key('identifierField'),
      controller: _identifier,
      enabled: !submitting,
      keyboardType: TextInputType.emailAddress,
      textInputAction: TextInputAction.next,
      autocorrect: false,
      autofillHints: const [AutofillHints.username, AutofillHints.telephoneNumber],
      decoration: const InputDecoration(
        hintText: 'Mobile number or email',
        prefixIcon: Padding(
          padding: EdgeInsetsDirectional.only(start: 8),
          child: Icon(Icons.person_outline_rounded),
        ),
      ),
      validator: AuthValidators.identifier,
    ),
    const SizedBox(height: Gaps.md + 4),
    const FieldLabel('Enter your Password'),
    PasswordField(
      key: const Key('passwordField'),
      controller: _password,
      enabled: !submitting,
      label: null,
      hintText: 'Password',
      validator: AuthValidators.loginPassword,
      onSubmitted: (_) => _signInWithPassword(),
    ),
    Align(alignment: AlignmentDirectional.centerEnd, child: _forgotPassword()),
  ];

  Widget _forgotPassword() => TextButton(
    onPressed: submitting ? null : () => context.push(AppRoutes.forgotPassword),
    child: const Text('Forgot password?'),
  );

  List<Widget> _codeFields() => [
    const FieldLabel('Enter your Mobile Number'),
    PhoneField(
      controller: _phone,
      enabled: !submitting,
      labelText: null,
      hintText: 'Enter Mobile Number',
      helperText: null,
      onChanged: (_) => setState(() {}),
      onSubmitted: (_) => _sendCode(),
    ),
    const SizedBox(height: Gaps.md + 4),
    TermsCheckbox(
      value: _acceptedTerms,
      enabled: !submitting,
      lead: 'By registering you agree to our ',
      onChanged: (v) => setState(() => _acceptedTerms = v),
    ),
  ];

  Widget? _reasonBanner(SessionEndReason? reason) {
    final (title, message, tone) = switch (reason) {
      SessionEndReason.expired => (
        'Session expired',
        'For your security you were signed out. Please sign in again.',
        BannerTone.info,
      ),
      SessionEndReason.revoked => (
        'Signed out',
        'This session was ended, for example from another device or after a password change. '
            'Please sign in again.',
        BannerTone.info,
      ),
      SessionEndReason.suspended => (
        'Account suspended',
        'This account is suspended. Please contact support for help.',
        BannerTone.error,
      ),
      SessionEndReason.passwordReset => (
        'Password updated',
        'Your password was changed and all devices were signed out. Sign in with your new '
            'password.',
        BannerTone.success,
      ),
      _ => (null, null, null),
    };
    if (title == null || message == null || tone == null) return null;
    return MessageBanner(
      key: const Key('reasonBanner'),
      title: title,
      message: message,
      tone: tone,
      onDismiss: ref.read(authControllerProvider.notifier).clearReason,
    );
  }
}

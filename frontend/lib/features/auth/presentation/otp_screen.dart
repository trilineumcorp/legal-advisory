import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/errors/api_error.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/errors/error_messages.dart';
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

/// Enter the SMS code. Used by registration, code sign-in and password reset.
class OtpScreen extends ConsumerStatefulWidget {
  const OtpScreen({super.key});

  @override
  ConsumerState<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends ConsumerState<OtpScreen> with SubmitMixin {
  final _code = TextEditingController();
  Timer? _ticker;
  Duration _resendIn = Duration.zero;
  bool _resending = false;
  String? _notice;

  @override
  void initState() {
    super.initState();
    // "Verify OTP" turns on once every digit is in.
    _code.addListener(_codeChanged);
    _startTicker();
  }

  void _codeChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _code
      ..removeListener(_codeChanged)
      ..dispose();
    super.dispose();
  }

  DateTime _now() => ref.read(clockProvider)();

  void _startTicker() {
    _ticker?.cancel();
    _updateCountdown();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _updateCountdown());
  }

  void _updateCountdown() {
    final flow = ref.read(authFlowProvider);
    if (flow == null) return;
    final left = flow.resendAvailableAt.difference(_now());
    final next = left.isNegative ? Duration.zero : left;
    if (next == Duration.zero) _ticker?.cancel();
    if (mounted && next.inSeconds != _resendIn.inSeconds) setState(() => _resendIn = next);
  }

  bool _handle(AppException e) {
    if (e is ApiException && e.code == ApiErrorCodes.mfaRequired) {
      ref.read(authFlowProvider.notifier).clear();
      ref.read(authControllerProvider.notifier).staffSignInRefused();
      return true;
    }
    if (e is ApiException && e.code == ApiErrorCodes.invalidOtp) _code.clear();
    return false;
  }

  Future<void> _verify() async {
    final flow = ref.read(authFlowProvider);
    if (flow == null || submitting) return;
    if (!AuthValidators.isCompleteCode(_code.text)) {
      setState(() {
        failure = const ErrorDisplay(
          title: 'Enter the code',
          message: 'Type the 6-digit code from the SMS.',
        );
      });
      return;
    }
    final flows = ref.read(authFlowProvider.notifier);
    var nextRoute = '';
    await submit(() async {
      // A verified token survives a failed follow-up request (for example a
      // network drop during sign-in), so retrying never re-sends a used code.
      final token = flows.token ?? (await flows.verify(_code.text)).verificationToken;
      switch (flow.purpose) {
        case OtpPurpose.login:
          await ref.read(authControllerProvider.notifier).signInWithOtp(token);
          flows.clear();
        case OtpPurpose.register:
          nextRoute = AppRoutes.registerDetails;
        case OtpPurpose.passwordReset:
          nextRoute = AppRoutes.resetPassword;
      }
    }, handle: _handle);
    // Signing in changes the auth state; the router then leaves this screen.
    if (nextRoute.isNotEmpty && mounted) context.pushReplacement(nextRoute);
  }

  Future<void> _resend() async {
    if (_resending || _resendIn > Duration.zero) return;
    setState(() {
      _resending = true;
      _notice = null;
      failure = null;
    });
    try {
      await ref.read(authFlowProvider.notifier).resend();
      _code.clear();
      if (mounted) setState(() => _notice = 'A new code is on its way.');
      _startTicker();
    } on Object catch (e) {
      if (mounted) setState(() => failure = describeError(e));
    } finally {
      if (mounted) setState(() => _resending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final flow = ref.watch(authFlowProvider);
    if (flow == null) return const FlowExpiredView();
    final failure = this.failure;
    final scheme = Theme.of(context).colorScheme;
    final notFound = switch (failureException) {
      ApiException(code: ApiErrorCodes.accountNotFound) => true,
      _ => false,
    };

    final text = Theme.of(context).textTheme;
    final coolingDown = _resendIn > Duration.zero;
    final complete = AuthValidators.isCompleteCode(_code.text);

    return AuthScaffold(
      title: 'OTP Verification',
      subtitle: 'Please enter ${AppConstants.otpLength}-digit code sent to you at',
      subtitleDetail: AuthValidators.maskPhone(flow.phone),
      showBrand: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OtpCodeField(
            controller: _code,
            enabled: !submitting,
            hasError: failure != null,
            onCompleted: (_) => _verify(),
          ),
          const SizedBox(height: Gaps.sm),
          // "Resend OTP" on the left, the time until it is allowed on the right.
          Row(
            children: [
              TextButton(
                key: const Key('otpResend'),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: Gaps.xs),
                  disabledForegroundColor: scheme.onSurfaceVariant,
                  textStyle: text.titleMedium?.copyWith(fontSize: 17),
                ),
                onPressed: (coolingDown || _resending || submitting) ? null : _resend,
                child: Text(_resending ? 'Sending…' : 'Resend OTP'),
              ),
              const Spacer(),
              if (coolingDown)
                Semantics(
                  label: 'You can resend the code in ${_resendIn.inSeconds} seconds',
                  excludeSemantics: true,
                  child: Text(
                    _clock(_resendIn),
                    style: text.titleMedium?.copyWith(
                      fontSize: 17,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
            ],
          ),
          if (_notice != null && failure == null) ...[
            const SizedBox(height: Gaps.sm),
            MessageBanner(
              title: 'Code sent',
              message: _notice!,
              tone: BannerTone.success,
              onDismiss: () => setState(() => _notice = null),
            ),
          ],
          if (failure != null) ...[
            const SizedBox(height: Gaps.sm),
            MessageBanner.error(
              failure,
              onRetry: _verify,
              action: notFound
                  ? TextButton(
                      onPressed: () {
                        ref.read(authFlowProvider.notifier).clear();
                        context.go(AppRoutes.register);
                      },
                      child: const Text('Create an account'),
                    )
                  : null,
            ),
          ],
          const SizedBox(height: Gaps.xxl + Gaps.sm),
          LoadingButton(
            key: const Key('otpSubmit'),
            label: 'Verify OTP',
            loading: submitting,
            // Enabled once all digits are in, as in the design.
            onPressed: complete ? _verify : null,
          ),
          const SizedBox(height: Gaps.sm),
          TextButton(
            onPressed: submitting ? null : () => context.pop(),
            child: const Text('Use a different number'),
          ),
        ],
      ),
    );
  }

  /// `mm:ss`, as in the design.
  static String _clock(Duration d) {
    final s = d.inSeconds;
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(s ~/ 60)}:${two(s % 60)}';
  }
}

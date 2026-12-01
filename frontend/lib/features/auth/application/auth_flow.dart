import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

import '../data/auth_models.dart';
import '../data/auth_repository.dart';

part 'auth_flow.freezed.dart';

/// The current time; overridden in tests.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// A multi-step phone verification in progress: registration, OTP sign-in
/// or password reset.
///
/// Held in memory only. The verification token proves control of the phone
/// number and is single-use; it is never persisted.
@freezed
abstract class AuthFlow with _$AuthFlow {
  const factory AuthFlow({
    required OtpPurpose purpose,

    /// E.164 phone number the code was sent to.
    required String phone,
    required DateTime codeSentAt,

    /// The account type chosen for registration.
    @Default(AccountType.client) AccountType accountType,
    PhoneVerification? verification,
    DateTime? verifiedAt,
  }) = _AuthFlow;

  const AuthFlow._();

  /// When a new code may be requested.
  DateTime get resendAvailableAt => codeSentAt.add(resendCooldown);

  /// The server allows one code per number every 30 seconds.
  static const resendCooldown = Duration(seconds: 30);

  /// The verification token while it is still usable, with a safety margin
  /// for the request that uses it.
  String? tokenAt(DateTime now) {
    final v = verification;
    final at = verifiedAt;
    if (v == null || at == null) return null;
    final expires = at.add(Duration(seconds: v.expiresIn)).subtract(const Duration(seconds: 15));
    return now.isBefore(expires) ? v.verificationToken : null;
  }
}

/// Drives the code-based flows. Screens call these methods and show their
/// own loading and error states; failures are [AppException]s.
class AuthFlowController extends Notifier<AuthFlow?> {
  @override
  AuthFlow? build() => null;

  AuthRepository get _repository => ref.read(authRepositoryProvider);
  DateTime _now() => ref.read(clockProvider)();

  /// Sends a code and starts a flow.
  Future<void> start({
    required OtpPurpose purpose,
    required String phone,
    AccountType accountType = AccountType.client,
  }) async {
    await _send(purpose, phone);
    state = AuthFlow(purpose: purpose, phone: phone, accountType: accountType, codeSentAt: _now());
  }

  /// Sends a new code for the current flow.
  Future<void> resend() async {
    final flow = state;
    if (flow == null) return;
    await _send(flow.purpose, flow.phone);
    state = flow.copyWith(codeSentAt: _now(), verification: null, verifiedAt: null);
  }

  /// Checks the code; on success the flow holds a verification token.
  Future<PhoneVerification> verify(String code) async {
    final flow = state;
    if (flow == null) throw StateError('no verification in progress');
    final verification = await _repository.verifyOtp(
      phone: flow.phone,
      purpose: flow.purpose,
      code: code,
    );
    state = flow.copyWith(verification: verification, verifiedAt: _now());
    return verification;
  }

  /// The usable verification token, or null if it expired or was never issued.
  String? get token => state?.tokenAt(_now());

  /// Forgets the flow (finished or abandoned).
  void clear() => state = null;

  Future<void> _send(OtpPurpose purpose, String phone) => switch (purpose) {
    OtpPurpose.passwordReset => _repository.forgotPassword(phone: phone),
    _ => _repository.sendOtp(phone: phone, purpose: purpose),
  };
}

final authFlowProvider = NotifierProvider<AuthFlowController, AuthFlow?>(AuthFlowController.new);

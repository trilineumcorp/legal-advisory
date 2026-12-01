import '../../../core/constants/app_constants.dart';

/// Input rules for the auth forms. They mirror the API so users get instant
/// feedback; the server re-validates everything (including the password
/// policy, which also rejects common passwords and personal details).
abstract final class AuthValidators {
  static final _e164 = RegExp(r'^\+[1-9][0-9]{7,14}$');
  static final _email = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
  static final _code = RegExp(r'^[0-9]{6}$');

  /// Converts what a user typed into E.164, or null if it is not a valid
  /// number. Ten-digit numbers get the default country code (+91); a leading
  /// 0 trunk prefix or 00 international prefix is accepted.
  static String? normalizePhone(String input) {
    var s = input.replaceAll(RegExp(r'[\s\-().]'), '');
    if (s.isEmpty) return null;
    if (s.startsWith('00')) s = '+${s.substring(2)}';
    if (!s.startsWith('+')) {
      if (s.length == 11 && s.startsWith('0')) s = s.substring(1);
      if (s.length == 10) s = '${AppConstants.defaultCountryCode}$s';
    }
    return _e164.hasMatch(s) ? s : null;
  }

  /// Phone number (E.164) or email address for password sign-in.
  static String? normalizeIdentifier(String input) {
    final s = input.trim();
    if (s.contains('@')) return _email.hasMatch(s) && s.length <= 254 ? s.toLowerCase() : null;
    return normalizePhone(s);
  }

  static String? phone(String? value) {
    if (value == null || value.trim().isEmpty) return 'Enter your mobile number.';
    return normalizePhone(value) == null ? 'Enter a valid mobile number.' : null;
  }

  static String? identifier(String? value) {
    if (value == null || value.trim().isEmpty) return 'Enter your mobile number or email.';
    return normalizeIdentifier(value) == null ? 'Enter a valid mobile number or email.' : null;
  }

  static String? fullName(String? value) {
    final s = value?.trim() ?? '';
    if (s.isEmpty) return 'Enter your full name.';
    if (s.length < 2) return 'Enter at least 2 characters.';
    if (s.length > 200) return 'Use at most 200 characters.';
    return null;
  }

  /// Email address; [required] for lawyers.
  static String? email(String? value, {required bool required}) {
    final s = value?.trim() ?? '';
    if (s.isEmpty) return required ? 'Enter your email address.' : null;
    if (s.length > 254 || !_email.hasMatch(s)) return 'Enter a valid email address.';
    return null;
  }

  /// Password for sign-in: only presence is checked.
  static String? loginPassword(String? value) =>
      (value == null || value.isEmpty) ? 'Enter your password.' : null;

  /// New password (registration and reset).
  static String? newPassword(String? value) {
    final s = value ?? '';
    if (s.isEmpty) return 'Choose a password.';
    if (s.length < AppConstants.passwordMinLength) {
      return 'Use at least ${AppConstants.passwordMinLength} characters.';
    }
    if (s.length > AppConstants.passwordMaxLength) {
      return 'Use at most ${AppConstants.passwordMaxLength} characters.';
    }
    if (s.trim().isEmpty) return 'The password cannot be only spaces.';
    return null;
  }

  static String? confirmPassword(String? value, String password) {
    if (value == null || value.isEmpty) return 'Re-enter your password.';
    return value == password ? null : 'The passwords do not match.';
  }

  static bool isCompleteCode(String value) => _code.hasMatch(value);

  /// Masks a phone number for display: `+91 98•••••210`.
  static String maskPhone(String e164) {
    const cc = AppConstants.defaultCountryCode;
    final national = e164.startsWith(cc) ? e164.substring(cc.length) : e164;
    final prefix = e164.startsWith(cc) ? '$cc ' : '';
    if (national.length <= 5) return '$prefix$national';
    final start = national.startsWith('+') ? 3 : 2;
    final hidden = national.length - start - 3;
    return '$prefix${national.substring(0, start)}${'•' * hidden}'
        '${national.substring(national.length - 3)}';
  }
}

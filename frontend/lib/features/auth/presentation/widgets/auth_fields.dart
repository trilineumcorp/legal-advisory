import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/theme/app_theme.dart';
import '../../domain/validators.dart';

/// Label shown above a sign-in field, as in the design.
class FieldLabel extends StatelessWidget {
  const FieldLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: Gaps.sm + 6),
      child: Text(
        text,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
      ),
    );
  }
}

/// Mobile number input. Ten-digit numbers are treated as Indian (+91); a
/// full international number can be typed starting with `+`.
class PhoneField extends StatelessWidget {
  const PhoneField({
    super.key,
    required this.controller,
    this.labelText = 'Mobile number',
    this.hintText = '98765 43210',
    this.helperText = _helper,
    this.errorText,
    this.enabled = true,
    this.autofocus = false,
    this.onChanged,
    this.onSubmitted,
    this.textInputAction = TextInputAction.done,
  });

  static const _helper =
      'Indian numbers need no prefix (${AppConstants.defaultCountryCode}). '
      'For other countries start with +.';

  final TextEditingController controller;

  /// Floating label; null when the screen shows a [FieldLabel] above.
  final String? labelText;
  final String? hintText;
  final String? helperText;
  final String? errorText;
  final bool enabled;
  final bool autofocus;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final TextInputAction textInputAction;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      key: const Key('phoneField'),
      controller: controller,
      enabled: enabled,
      autofocus: autofocus,
      keyboardType: TextInputType.phone,
      textInputAction: textInputAction,
      autofillHints: const [AutofillHints.telephoneNumber],
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'[0-9+\s\-()]')),
        LengthLimitingTextInputFormatter(20),
      ],
      decoration: InputDecoration(
        labelText: labelText,
        hintText: hintText,
        prefixIcon: const Padding(
          padding: EdgeInsetsDirectional.only(start: 8),
          child: Icon(Icons.phone_outlined),
        ),
        helperText: helperText,
        errorText: errorText,
      ),
      validator: AuthValidators.phone,
      onChanged: onChanged,
      onFieldSubmitted: onSubmitted,
    );
  }
}

/// Password input with a show/hide toggle.
class PasswordField extends StatefulWidget {
  const PasswordField({
    super.key,
    required this.controller,
    this.label = 'Password',
    this.hintText,
    this.validator,
    this.errorText,
    this.helperText,
    this.enabled = true,
    this.isNew = false,
    this.textInputAction = TextInputAction.done,
    this.onChanged,
    this.onSubmitted,
  });

  final TextEditingController controller;

  /// Floating label; null when the screen shows a [FieldLabel] above.
  final String? label;
  final String? hintText;
  final FormFieldValidator<String>? validator;
  final String? errorText;
  final String? helperText;
  final bool enabled;

  /// Whether this is a new password (password managers offer to generate one).
  final bool isNew;
  final TextInputAction textInputAction;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _obscure = true;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: widget.controller,
      enabled: widget.enabled,
      obscureText: _obscure,
      enableSuggestions: false,
      autocorrect: false,
      textInputAction: widget.textInputAction,
      autofillHints: [widget.isNew ? AutofillHints.newPassword : AutofillHints.password],
      inputFormatters: [LengthLimitingTextInputFormatter(AppConstants.passwordMaxLength)],
      decoration: InputDecoration(
        labelText: widget.label,
        hintText: widget.hintText,
        prefixIcon: const Icon(Icons.lock_outline_rounded),
        helperText: widget.helperText,
        errorText: widget.errorText,
        suffixIcon: IconButton(
          tooltip: _obscure ? 'Show password' : 'Hide password',
          icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
          onPressed: () => setState(() => _obscure = !_obscure),
        ),
      ),
      validator: widget.validator,
      onChanged: widget.onChanged,
      onFieldSubmitted: widget.onSubmitted,
    );
  }
}

/// Six-box verification code input backed by one text field, so paste and
/// SMS autofill (`oneTimeCode`) work.
class OtpCodeField extends StatefulWidget {
  const OtpCodeField({
    super.key,
    required this.controller,
    this.onCompleted,
    this.enabled = true,
    this.hasError = false,
  });

  final TextEditingController controller;
  final ValueChanged<String>? onCompleted;
  final bool enabled;
  final bool hasError;

  @override
  State<OtpCodeField> createState() => _OtpCodeFieldState();
}

class _OtpCodeFieldState extends State<OtpCodeField> {
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_changed);
    _focus.addListener(_rebuild);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_changed);
    _focus.dispose();
    super.dispose();
  }

  void _rebuild() => setState(() {});

  void _changed() {
    setState(() {});
    final code = widget.controller.text;
    if (code.length == AppConstants.otpLength) widget.onCompleted?.call(code);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = widget.controller.text;
    return Semantics(
      label: 'Verification code, ${AppConstants.otpLength} digits',
      textField: true,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // The real input: invisible but focusable, receives typing and autofill.
          Opacity(
            opacity: 0,
            child: TextField(
              key: const Key('otpField'),
              controller: widget.controller,
              focusNode: _focus,
              enabled: widget.enabled,
              autofocus: true,
              keyboardType: TextInputType.number,
              autofillHints: const [AutofillHints.oneTimeCode],
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(AppConstants.otpLength),
              ],
              showCursor: false,
              enableInteractiveSelection: false,
            ),
          ),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.enabled ? _focus.requestFocus : null,
            // Square boxes that share the full width, as in the design.
            child: Row(
              children: [
                for (var i = 0; i < AppConstants.otpLength; i++) ...[
                  if (i > 0) const SizedBox(width: Gaps.sm),
                  Expanded(
                    child: AspectRatio(
                      aspectRatio: 0.96,
                      child: _box(
                        context,
                        scheme,
                        i < text.length ? text[i] : '',
                        _isActive(i, text),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  bool _isActive(int i, String text) =>
      _focus.hasFocus &&
      (i == text.length ||
          (i == AppConstants.otpLength - 1 && text.length == AppConstants.otpLength));

  Widget _box(BuildContext context, ColorScheme scheme, String digit, bool active) {
    final borderColor = widget.hasError
        ? scheme.error
        : active
        ? AppColors.actionBlue
        : Colors.transparent;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.surface3,
        borderRadius: BorderRadius.circular(AppTheme.radius - 6),
        border: Border.all(color: borderColor, width: 1.8),
      ),
      child: Text(
        digit,
        style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w500),
      ),
    );
  }
}

/// "You agree to our Privacy Policy & Terms and Conditions" with a checkbox.
/// Tapping the row toggles it; the underlined links open the documents.
class TermsCheckbox extends StatefulWidget {
  const TermsCheckbox({
    super.key,
    required this.value,
    required this.onChanged,
    this.lead = 'I agree to our ',
    this.showError = false,
    this.enabled = true,
  });

  final bool value;
  final ValueChanged<bool> onChanged;

  /// Text before the links.
  final String lead;
  final bool showError;
  final bool enabled;

  @override
  State<TermsCheckbox> createState() => _TermsCheckboxState();
}

class _TermsCheckboxState extends State<TermsCheckbox> {
  late final _privacy = TapGestureRecognizer()..onTap = _comingSoon;
  late final _terms = TapGestureRecognizer()..onTap = _comingSoon;

  @override
  void dispose() {
    _privacy.dispose();
    _terms.dispose();
    super.dispose();
  }

  void _comingSoon() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('The full documents will be linked here before launch.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    const link = TextStyle(
      color: Colors.white,
      decoration: TextDecoration.underline,
      decorationColor: Colors.white,
    );
    final enabled = widget.enabled;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          key: const Key('termsCheckbox'),
          borderRadius: BorderRadius.circular(AppTheme.radius),
          onTap: enabled ? () => widget.onChanged(!widget.value) : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: Gaps.xs),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Checkbox(
                  value: widget.value,
                  isError: widget.showError,
                  onChanged: enabled ? (v) => widget.onChanged(v ?? false) : null,
                ),
                const SizedBox(width: Gaps.xs),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text.rich(
                      TextSpan(
                        style: text.bodyLarge?.copyWith(
                          color: const Color(0xFFB3B3B3),
                          height: 1.4,
                        ),
                        children: [
                          TextSpan(text: widget.lead),
                          TextSpan(text: 'Privacy Policy', style: link, recognizer: _privacy),
                          const TextSpan(text: ' & '),
                          TextSpan(text: 'Terms and Conditions', style: link, recognizer: _terms),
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
        if (widget.showError)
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
}

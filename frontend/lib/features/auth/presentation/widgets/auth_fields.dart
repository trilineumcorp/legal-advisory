import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/theme/app_theme.dart';
import '../../domain/validators.dart';

/// Mobile number input. Ten-digit numbers are treated as Indian (+91); a
/// full international number can be typed starting with `+`.
class PhoneField extends StatelessWidget {
  const PhoneField({
    super.key,
    required this.controller,
    this.errorText,
    this.enabled = true,
    this.autofocus = false,
    this.onSubmitted,
    this.textInputAction = TextInputAction.done,
  });

  final TextEditingController controller;
  final String? errorText;
  final bool enabled;
  final bool autofocus;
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
        labelText: 'Mobile number',
        hintText: '98765 43210',
        prefixIcon: const Icon(Icons.phone_iphone_rounded),
        helperText:
            'Indian numbers need no prefix (${AppConstants.defaultCountryCode}). '
            'For other countries start with +.',
        errorText: errorText,
      ),
      validator: AuthValidators.phone,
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
    this.validator,
    this.errorText,
    this.helperText,
    this.enabled = true,
    this.isNew = false,
    this.textInputAction = TextInputAction.done,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String label;
  final FormFieldValidator<String>? validator;
  final String? errorText;
  final String? helperText;
  final bool enabled;

  /// Whether this is a new password (password managers offer to generate one).
  final bool isNew;
  final TextInputAction textInputAction;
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
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (var i = 0; i < AppConstants.otpLength; i++)
                  _box(context, scheme, i < text.length ? text[i] : '', _isActive(i, text)),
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
        ? scheme.primary
        : scheme.outlineVariant;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      width: 48,
      height: 58,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(AppTheme.radius - 2),
        border: Border.all(color: borderColor, width: active || widget.hasError ? 1.8 : 1),
      ),
      child: Text(
        digit,
        style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
      ),
    );
  }
}

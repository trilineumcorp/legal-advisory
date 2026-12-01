import 'package:flutter/widgets.dart';

import '../../../../core/errors/app_exception.dart';
import '../../../../core/errors/error_messages.dart';

/// Loading and error state for a form's submit action.
mixin SubmitMixin<T extends StatefulWidget> on State<T> {
  /// True while the action runs; the submit button shows progress and
  /// further taps are ignored, so a request is never sent twice.
  bool submitting = false;

  /// The last failure, ready to show; null when there is none.
  ErrorDisplay? failure;

  /// The last failure as an exception, for code-specific handling.
  AppException? failureException;

  /// Runs [action] and reports whether it succeeded. A failure is stored in
  /// [failure] unless [handle] returns true for it.
  Future<bool> submit(
    Future<void> Function() action, {
    bool Function(AppException error)? handle,
  }) async {
    if (submitting) return false;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      submitting = true;
      failure = null;
      failureException = null;
    });
    try {
      await action();
      return true;
    } on Object catch (e) {
      final error = AppException.from(e);
      if (!(handle?.call(error) ?? false) && mounted) {
        setState(() {
          failure = describeError(error);
          failureException = error;
        });
      }
      return false;
    } finally {
      if (mounted) setState(() => submitting = false);
    }
  }

  /// Clears the shown failure (for example when the user edits the form).
  void clearFailure() {
    if (failure != null) setState(() => failure = null);
  }

  /// Message for one form field from the last failure (API field name).
  String? fieldError(String field) => failure?.fieldErrors[field];
}

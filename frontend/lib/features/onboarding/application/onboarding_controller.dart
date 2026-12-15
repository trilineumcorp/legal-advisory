import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether the introduction has been seen since the app was launched.
///
/// Kept in memory only, so signed-out users see the introduction at every
/// launch. Signed-in users go straight to their home screen (see
/// `resolveRedirect`).
class OnboardingController extends Notifier<bool> {
  @override
  bool build() => false;

  /// Marks the introduction as seen until the app is next launched.
  void complete() => state = true;
}

final onboardingSeenProvider = NotifierProvider<OnboardingController, bool>(
  OnboardingController.new,
);

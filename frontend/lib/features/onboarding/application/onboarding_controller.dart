import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/storage/preferences.dart';

/// Whether the first-launch introduction has been completed on this device.
class OnboardingController extends Notifier<bool> {
  @override
  bool build() =>
      ref.watch(sharedPreferencesProvider).getBool(PreferenceKeys.onboardingSeen) ?? false;

  /// Marks the introduction as seen.
  Future<void> complete() async {
    state = true;
    await ref.read(sharedPreferencesProvider).setBool(PreferenceKeys.onboardingSeen, true);
  }
}

final onboardingSeenProvider = NotifierProvider<OnboardingController, bool>(
  OnboardingController.new,
);

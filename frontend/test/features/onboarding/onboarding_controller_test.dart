import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legal_advisory/features/onboarding/application/onboarding_controller.dart';

void main() {
  test('the introduction counts as seen for one launch only', () {
    final launch = ProviderContainer();
    addTearDown(launch.dispose);
    expect(launch.read(onboardingSeenProvider), isFalse);
    launch.read(onboardingSeenProvider.notifier).complete();
    expect(launch.read(onboardingSeenProvider), isTrue);

    // Every launch starts a new container, so the introduction shows again.
    final nextLaunch = ProviderContainer();
    addTearDown(nextLaunch.dispose);
    expect(nextLaunch.read(onboardingSeenProvider), isFalse);
  });
}

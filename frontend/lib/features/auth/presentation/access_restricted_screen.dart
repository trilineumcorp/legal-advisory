import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/auth_state.dart';
import '../../../core/theme/app_theme.dart';
import '../application/auth_controller.dart';

/// Shown to accounts the mobile app does not serve. Staff accounts (admin,
/// super admin, support) must use the web admin console with two-factor
/// sign-in. The app has already ended the session; nothing is accessible.
class AccessRestrictedScreen extends ConsumerWidget {
  const AccessRestrictedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reason = switch (ref.watch(authControllerProvider)) {
      AuthUnauthenticated(:final reason) => reason,
      _ => SessionEndReason.staffAccount,
    };
    final staff = reason != SessionEndReason.unsupportedAccount;
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(Gaps.lg),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 104,
                      height: 104,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: scheme.errorContainer.withValues(alpha: 0.7),
                      ),
                      child: Icon(
                        staff ? Icons.admin_panel_settings_outlined : Icons.block_rounded,
                        size: 52,
                        color: scheme.onErrorContainer,
                      ),
                    ),
                  ),
                  const SizedBox(height: Gaps.lg),
                  Text(
                    staff
                        ? 'Staff accounts use the admin console'
                        : 'This account can’t use the app',
                    textAlign: TextAlign.center,
                    style: text.headlineSmall,
                  ),
                  const SizedBox(height: Gaps.md - 4),
                  Text(
                    staff
                        ? 'Administrator and support accounts are not available in the mobile '
                              'app. Sign in to the web admin console with two-factor '
                              'authentication instead.'
                        : 'This account type is not supported by this version of the app. '
                              'Please update the app or contact support.',
                    textAlign: TextAlign.center,
                    style: text.bodyLarge?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: Gaps.lg),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(Gaps.md),
                      child: Row(
                        children: [
                          Icon(Icons.shield_outlined, color: scheme.primary),
                          const SizedBox(width: Gaps.md - 4),
                          Expanded(
                            child: Text(
                              'You have been signed out of this device. No account data was '
                              'opened.',
                              style: text.bodyMedium,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: Gaps.xl),
                  FilledButton(
                    key: const Key('restrictedBack'),
                    onPressed: () => ref.read(authControllerProvider.notifier).clearReason(),
                    child: const Text('Back to sign in'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/auth/auth_state.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/responsive.dart';
import '../../auth/application/auth_controller.dart';
import '../../chat/presentation/messages_screen.dart';
import '../../client/client_routes.dart';
import '../../home/presentation/widgets/account_menu.dart';
import '../application/profile_providers.dart';
import 'widgets/profile_avatar.dart';

/// Account hub: profile, settings, support and sign out.
class AccountScreen extends ConsumerWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider);
    if (auth is! AuthAuthenticated) return const Scaffold();
    final user = auth.user;
    final me = ref.watch(meProvider).value?.me;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final incomplete = me?.profile?.completed == false;

    return Scaffold(
      appBar: AppBar(title: const Text('Account')),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(meProvider.future),
        child: ListView(
          padding: const EdgeInsets.all(Gaps.md),
          children: [
            ContentWidth(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Card(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(AppTheme.radius + 2),
                      onTap: () => context.push(ClientRoutes.profile),
                      child: Padding(
                        padding: const EdgeInsets.all(Gaps.md),
                        child: Row(
                          children: [
                            ProfileAvatar(
                              name: me?.fullName ?? user.fullName,
                              url: me?.profile?.avatar?.url,
                              size: 64,
                            ),
                            const SizedBox(width: Gaps.md),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(me?.fullName ?? user.fullName, style: text.titleLarge),
                                  Text(
                                    user.phone ?? user.email ?? '',
                                    style: text.bodyMedium?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                  if (incomplete)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 4),
                                      child: Text(
                                        'Complete your profile',
                                        style: text.labelLarge?.copyWith(color: AppColors.linkBlue),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            const Icon(Icons.chevron_right_rounded),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: Gaps.md),
                  Card(
                    child: Column(
                      children: [
                        _Item(
                          icon: Icons.person_outline_rounded,
                          title: 'Profile',
                          subtitle: 'Name, address, languages',
                          onTap: () => context.push(ClientRoutes.profile),
                        ),
                        const Divider(height: 1),
                        _Item(
                          icon: Icons.event_note_outlined,
                          title: 'My bookings',
                          subtitle: 'Upcoming and past consultations',
                          onTap: () => context.go(ClientRoutes.bookings),
                        ),
                        const Divider(height: 1),
                        const MessagesTile(route: ClientRoutes.messages),
                        const Divider(height: 1),
                        _Item(
                          icon: Icons.settings_outlined,
                          title: 'Settings',
                          subtitle: 'Notifications, devices, privacy',
                          onTap: () => context.push(ClientRoutes.settings),
                        ),
                        const Divider(height: 1),
                        _Item(
                          icon: Icons.support_agent_outlined,
                          title: 'Help & support',
                          subtitle: 'Get help with a booking or your account',
                          onTap: () => context.push(ClientRoutes.support),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: Gaps.lg),
                  OutlinedButton.icon(
                    key: const Key('accountSignOut'),
                    onPressed: () => confirmSignOut(context, ref),
                    icon: const Icon(Icons.logout_rounded),
                    label: const Text('Sign out'),
                  ),
                  const SizedBox(height: Gaps.lg),
                  Text(
                    AppConstants.appName,
                    textAlign: TextAlign.center,
                    style: text.labelMedium?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Item extends StatelessWidget {
  const _Item({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: Icon(icon),
    title: Text(title),
    subtitle: Text(subtitle),
    trailing: const Icon(Icons.chevron_right_rounded),
    onTap: onTap,
  );
}

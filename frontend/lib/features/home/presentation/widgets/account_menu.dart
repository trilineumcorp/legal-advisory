import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/auth/auth_state.dart';
import '../../../auth/application/auth_controller.dart';

/// App bar avatar with the account menu (sign out).
class AccountMenu extends ConsumerWidget {
  const AccountMenu({super.key, required this.user});

  final SessionUser user;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final initials = user.fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .take(2)
        .map((p) => p[0].toUpperCase())
        .join();
    return PopupMenuButton<String>(
      key: const Key('accountMenu'),
      tooltip: 'Account',
      position: PopupMenuPosition.under,
      onSelected: (value) {
        if (value == 'signOut') confirmSignOut(context, ref);
      },
      itemBuilder: (context) => [
        PopupMenuItem<String>(
          enabled: false,
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(user.fullName, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text(user.email ?? user.phone ?? '', maxLines: 1),
          ),
        ),
        const PopupMenuDivider(),
        const PopupMenuItem<String>(
          key: Key('signOutItem'),
          value: 'signOut',
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.logout_rounded),
            title: Text('Sign out'),
          ),
        ),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: CircleAvatar(
          radius: 18,
          backgroundColor: scheme.primaryContainer,
          foregroundColor: scheme.onPrimaryContainer,
          child: Text(initials.isEmpty ? '?' : initials),
        ),
      ),
    );
  }
}

/// Asks for confirmation, then signs out. The dialog shows progress while
/// the server session is ended.
Future<void> confirmSignOut(BuildContext context, WidgetRef ref) {
  return showDialog<void>(context: context, builder: (context) => const _SignOutDialog());
}

class _SignOutDialog extends ConsumerStatefulWidget {
  const _SignOutDialog();

  @override
  ConsumerState<_SignOutDialog> createState() => _SignOutDialogState();
}

class _SignOutDialogState extends ConsumerState<_SignOutDialog> {
  bool _busy = false;

  Future<void> _signOut() async {
    setState(() => _busy = true);
    final navigator = Navigator.of(context);
    // Never fails: local tokens are removed even if the server is unreachable.
    await ref.read(authControllerProvider.notifier).signOut();
    if (navigator.mounted && navigator.canPop()) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      icon: const Icon(Icons.logout_rounded),
      title: const Text('Sign out?'),
      content: const Text('You will need to sign in again to use the app on this device.'),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('confirmSignOut'),
          style: FilledButton.styleFrom(minimumSize: const Size(110, 44)),
          onPressed: _busy ? null : _signOut,
          child: _busy
              ? const SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(strokeWidth: 2.2),
                )
              : const Text('Sign out'),
        ),
      ],
    );
  }
}

/// Time-of-day greeting.
String greeting(DateTime now) => switch (now.hour) {
  < 12 => 'Good morning',
  < 17 => 'Good afternoon',
  _ => 'Good evening',
};

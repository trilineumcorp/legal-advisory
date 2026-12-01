import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/error_messages.dart';
import '../../../core/format/formatters.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/responsive.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/states.dart';
import '../../auth/application/auth_controller.dart';
import '../../auth/presentation/widgets/auth_fields.dart';
import '../../client/client_routes.dart';
import '../../notifications/presentation/notifications_screen.dart';
import '../application/profile_providers.dart';
import '../data/profile_models.dart';
import '../data/profile_repository.dart';

/// Notifications, signed-in devices and account deletion.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key, this.devicesRoute = ClientRoutes.devices});

  /// Where the signed-in devices list lives for this experience.
  final String devicesRoute;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(meProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: switch (me) {
        AsyncValue(:final value?) => RefreshIndicator(
          onRefresh: () => ref.refresh(meProvider.future),
          child: ListView(
            padding: const EdgeInsets.all(Gaps.md),
            children: [
              ContentWidth(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _Notifications(initial: value.me.notificationPreferences),
                    const SizedBox(height: Gaps.lg),
                    const SectionHeader(title: 'Security'),
                    Card(
                      child: Column(
                        children: [
                          ListTile(
                            leading: const Icon(Icons.devices_outlined),
                            title: const Text('Signed-in devices'),
                            subtitle: const Text('See and sign out other devices'),
                            trailing: const Icon(Icons.chevron_right_rounded),
                            onTap: () => context.push(devicesRoute),
                          ),
                          const Divider(height: 1),
                          ListTile(
                            key: const Key('signOutEverywhere'),
                            leading: const Icon(Icons.logout_rounded),
                            title: const Text('Sign out of all devices'),
                            subtitle: const Text('Including this one'),
                            onTap: () => _signOutEverywhere(context, ref),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: Gaps.lg),
                    const SectionHeader(title: 'Privacy'),
                    _Deletion(deletion: value.me.deletion),
                  ],
                ),
              ),
            ],
          ),
        ),
        AsyncError(:final error) => ErrorState(
          error: error,
          onRetry: () => ref.invalidate(meProvider),
        ),
        _ => const SkeletonList(count: 3, avatar: false),
      },
    );
  }

  Future<void> _signOutEverywhere(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Sign out of all devices?'),
        content: const Text(
          'Every device signed in to this account, including this one, will be signed out.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(
            key: const Key('confirmSignOutEverywhere'),
            style: FilledButton.styleFrom(minimumSize: const Size(120, 44)),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Sign out all'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(profileRepositoryProvider).signOutEverywhere();
    } on Object catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(describeError(e).message)));
      return;
    }
    await ref.read(authControllerProvider.notifier).signOut();
  }
}

class _Notifications extends ConsumerStatefulWidget {
  const _Notifications({required this.initial});

  final NotificationPreferences initial;

  @override
  ConsumerState<_Notifications> createState() => _NotificationsState();
}

class _NotificationsState extends ConsumerState<_Notifications> {
  late NotificationPreferences _prefs = widget.initial;
  bool _saving = false;

  Future<void> _set(NotificationPreferences next) async {
    final previous = _prefs;
    setState(() {
      _prefs = next;
      _saving = true;
    });
    try {
      final saved = await ref.read(profileRepositoryProvider).updateNotifications(next);
      if (mounted) setState(() => _prefs = saved);
    } on Object catch (e) {
      if (!mounted) return;
      setState(() => _prefs = previous);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(describeError(e).message)));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = [
      ('push', 'Push notifications', 'Booking updates on this device', _prefs.push),
      ('email', 'Email', 'Receipts and booking updates', _prefs.email),
      ('sms', 'SMS', 'Reminders and urgent updates', _prefs.sms),
      ('marketing', 'Offers and news', 'Occasional updates about Legal Advisory', _prefs.marketing),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(title: 'Notifications'),
        Card(
          child: Column(
            children: [
              for (final (i, (key, title, subtitle, value)) in items.indexed) ...[
                if (i > 0) const Divider(height: 1),
                SwitchListTile(
                  key: Key('notify-$key'),
                  title: Text(title),
                  subtitle: Text(subtitle),
                  value: value,
                  onChanged: _saving
                      ? null
                      : (on) => _set(switch (key) {
                          'push' => _prefs.copyWith(push: on),
                          'email' => _prefs.copyWith(email: on),
                          'sms' => _prefs.copyWith(sms: on),
                          _ => _prefs.copyWith(marketing: on),
                        }),
                ),
              ],
            ],
          ),
        ),
        if (_prefs.push) const PushCategorySettings(),
      ],
    );
  }
}

class _Deletion extends ConsumerStatefulWidget {
  const _Deletion({required this.deletion});

  final DeletionInfo? deletion;

  @override
  ConsumerState<_Deletion> createState() => _DeletionState();
}

class _DeletionState extends ConsumerState<_Deletion> {
  bool _busy = false;

  Future<void> _cancel() async {
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(profileRepositoryProvider).cancelDeletion();
      ref.invalidate(meProvider);
      messenger.showSnackBar(const SnackBar(content: Text('Account deletion cancelled')));
    } on Object catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(describeError(e).message)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.deletion;
    if (d != null) {
      return MessageBanner(
        key: const Key('deletionScheduled'),
        title: 'Account deletion scheduled',
        message:
            'Your account will be deleted on ${Fmt.dateLong(d.scheduledFor)}. You can cancel '
            'until then.',
        action: TextButton(onPressed: _busy ? null : _cancel, child: const Text('Cancel deletion')),
      );
    }
    return Card(
      child: ListTile(
        key: const Key('deleteAccount'),
        leading: Icon(Icons.delete_outline_rounded, color: Theme.of(context).colorScheme.error),
        title: const Text('Delete account'),
        subtitle: const Text('Schedule your account and personal data for deletion'),
        onTap: () => showDialog<void>(context: context, builder: (_) => const _DeleteDialog()),
      ),
    );
  }
}

class _DeleteDialog extends ConsumerStatefulWidget {
  const _DeleteDialog();

  @override
  ConsumerState<_DeleteDialog> createState() => _DeleteDialogState();
}

class _DeleteDialogState extends ConsumerState<_DeleteDialog> {
  final _password = TextEditingController();
  final _reason = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    _reason.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_password.text.isEmpty) {
      setState(() => _error = 'Enter your password to confirm.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(profileRepositoryProvider)
          .requestDeletion(password: _password.text, reason: _reason.text);
      ref.invalidate(meProvider);
      if (mounted) Navigator.of(context).pop();
    } on Object catch (e) {
      if (mounted) setState(() => _error = describeError(e).message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      icon: Icon(Icons.delete_outline_rounded, color: Theme.of(context).colorScheme.error),
      title: const Text('Delete your account?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Your account will be scheduled for deletion. You can cancel during the waiting '
              'period. Accounts with upcoming bookings or unsettled payments cannot be deleted '
              'until those are resolved.',
            ),
            const SizedBox(height: Gaps.md),
            PasswordField(controller: _password, label: 'Current password', enabled: !_busy),
            const SizedBox(height: Gaps.sm + 4),
            TextField(
              controller: _reason,
              maxLength: 500,
              enabled: !_busy,
              decoration: const InputDecoration(labelText: 'Why are you leaving? (optional)'),
            ),
            if (_error != null)
              Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: const Text('Keep account'),
        ),
        FilledButton(
          key: const Key('confirmDelete'),
          style: FilledButton.styleFrom(
            backgroundColor: Theme.of(context).colorScheme.error,
            minimumSize: const Size(120, 44),
          ),
          onPressed: _busy ? null : _submit,
          child: _busy
              ? const SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(strokeWidth: 2.2),
                )
              : const Text('Delete'),
        ),
      ],
    );
  }
}

/// Devices signed in to the account.
class DevicesScreen extends ConsumerWidget {
  const DevicesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessions = ref.watch(sessionsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Signed-in devices')),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(sessionsProvider.future),
        child: switch (sessions) {
          AsyncData(:final value) => ListView(
            padding: const EdgeInsets.all(Gaps.md),
            children: [
              for (final s in value)
                Padding(
                  padding: const EdgeInsets.only(bottom: Gaps.sm),
                  child: ContentWidth(child: _SessionTile(session: s)),
                ),
            ],
          ),
          AsyncError(:final error) => ErrorState(
            error: error,
            onRetry: () => ref.invalidate(sessionsProvider),
          ),
          _ => const SkeletonList(count: 3, lines: 2),
        },
      ),
    );
  }
}

class _SessionTile extends ConsumerWidget {
  const _SessionTile({required this.session});

  final DeviceSession session;

  String _device(String? agent) {
    final a = agent?.toLowerCase() ?? '';
    if (a.contains('android')) return 'Android device';
    if (a.contains('iphone') || a.contains('ios')) return 'iPhone';
    if (a.contains('ipad')) return 'iPad';
    if (a.contains('dart') || a.contains('dio')) return 'Legal Advisory app';
    if (a.contains('mozilla')) return 'Web browser';
    return 'Unknown device';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: ListTile(
        leading: Icon(session.current ? Icons.smartphone_rounded : Icons.devices_other_outlined),
        title: Text(session.current ? 'This device' : _device(session.userAgent)),
        subtitle: Text(
          [
            'Active ${Fmt.dayTime(session.lastUsedAt)}',
            if (session.ip != null) session.ip!,
          ].join(' · '),
        ),
        trailing: session.current
            ? Chip(
                label: const Text('Current'),
                visualDensity: VisualDensity.compact,
                backgroundColor: scheme.primaryContainer,
              )
            : TextButton(
                onPressed: () async {
                  final messenger = ScaffoldMessenger.of(context);
                  try {
                    await ref.read(profileRepositoryProvider).revokeSession(session.id);
                    messenger.showSnackBar(const SnackBar(content: Text('Device signed out')));
                  } on Object catch (e) {
                    messenger.showSnackBar(SnackBar(content: Text(describeError(e).message)));
                  }
                  ref.invalidate(sessionsProvider);
                },
                child: const Text('Sign out'),
              ),
      ),
    );
  }
}

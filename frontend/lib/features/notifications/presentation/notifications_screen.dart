import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/auth/auth_state.dart';
import '../../../core/auth/user_role.dart';
import '../../../core/errors/error_messages.dart';
import '../../../core/format/formatters.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/paged_list.dart';
import '../../../core/widgets/states.dart';
import '../../auth/application/auth_controller.dart';
import '../application/deep_links.dart';
import '../application/notification_providers.dart';
import '../data/notification_models.dart';
import '../data/notifications_repository.dart';

AppExperience _experienceOf(WidgetRef ref) => switch (ref.read(authControllerProvider)) {
  AuthAuthenticated(:final user) => user.experience,
  _ => AppExperience.client,
};

/// Notification history, newest first. Tapping one opens what it refers to.
class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  Future<void> _markAll(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(notificationsRepositoryProvider).markAllRead();
      ref
        ..invalidate(inboxProvider)
        ..invalidate(unreadCountProvider);
    } on Object catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(describeError(e).message)));
    }
  }

  Future<void> _open(BuildContext context, WidgetRef ref, AppNotification n) async {
    final route = routeForNotification(n.type, n.data, _experienceOf(ref));
    if (!n.isRead) {
      try {
        await ref.read(notificationsRepositoryProvider).markRead([n.id]);
        ref
          ..invalidate(inboxProvider)
          ..invalidate(unreadCountProvider);
      } on Object {
        // Still open it; it stays unread.
      }
    }
    if (context.mounted) await context.push(route);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(inboxProvider);
    final notifier = ref.read(inboxProvider.notifier);
    final anyUnread = value.value?.items.any((n) => !n.isRead) ?? false;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          if (anyUnread)
            TextButton(
              key: const Key('markAllRead'),
              onPressed: () => _markAll(context, ref),
              child: const Text('Mark all read'),
            ),
        ],
      ),
      body: PagedListView(
        value: value,
        gridOnWide: false,
        onRefresh: () => ref.refresh(inboxProvider.future),
        onLoadMore: notifier.loadMore,
        onRetryLoadMore: notifier.retryLoadMore,
        itemBuilder: (context, n) => _Tile(notification: n, onTap: () => _open(context, ref, n)),
        empty: const EmptyState(
          key: Key('noNotifications'),
          icon: Icons.notifications_none_rounded,
          title: 'No notifications yet',
          message: 'Updates about your bookings will appear here.',
        ),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.notification, required this.onTap});

  final AppNotification notification;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final n = notification;
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: ListTile(
        key: Key('notification-${n.id}'),
        onTap: onTap,
        leading: Icon(
          n.isRead ? Icons.notifications_none_rounded : Icons.notifications_active_rounded,
          color: n.isRead ? scheme.onSurfaceVariant : scheme.primary,
        ),
        title: Text(n.title, style: n.isRead ? null : const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text('${n.body}\n${Fmt.dayTime(n.createdAt)}'),
        isThreeLine: true,
      ),
    );
  }
}

/// The app bar's way to the inbox, with the unread count.
class NotificationBell extends ConsumerWidget {
  const NotificationBell({super.key, required this.route});

  final String route;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(unreadCountProvider).value ?? 0;
    return IconButton(
      key: const Key('notificationBell'),
      tooltip: unread == 0 ? 'Notifications' : 'Notifications, $unread unread',
      icon: Badge(
        isLabelVisible: unread > 0,
        label: Text(unread > 99 ? '99+' : '$unread'),
        child: const Icon(Icons.notifications_none_rounded),
      ),
      onPressed: () async {
        await context.push(route);
        ref.invalidate(unreadCountProvider);
      },
    );
  }
}

const _categoryLabels = {
  'BOOKINGS': ('Bookings', 'New bookings, confirmations and changes'),
  'REMINDERS': ('Reminders', 'Upcoming consultations and reviews'),
  'PAYMENTS': ('Payments', 'Payments, refunds and payouts'),
  'CONSULTATIONS': ('Consultations', 'When a consultation starts and ends'),
  'REVIEWS': ('Reviews', 'New reviews of you'),
  'ACCOUNT': ('Verification', 'Updates on your verification'),
};

const _clientCategories = {'BOOKINGS', 'REMINDERS', 'PAYMENTS', 'CONSULTATIONS'};
const _lawyerCategories = {
  'BOOKINGS',
  'REMINDERS',
  'PAYMENTS',
  'CONSULTATIONS',
  'REVIEWS',
  'ACCOUNT',
};

/// Which kinds of notification may send push. The inbox keeps them all.
class PushCategorySettings extends ConsumerStatefulWidget {
  const PushCategorySettings({super.key});

  @override
  ConsumerState<PushCategorySettings> createState() => _PushCategorySettingsState();
}

class _PushCategorySettingsState extends ConsumerState<PushCategorySettings> {
  List<CategoryPreference>? _changed;
  bool _saving = false;

  Future<void> _set(String category, bool on) async {
    setState(() => _saving = true);
    try {
      final saved = await ref.read(notificationsRepositoryProvider).setCategory(category, push: on);
      if (mounted) setState(() => _changed = saved);
    } on Object catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(describeError(e).message)));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final loaded = ref.watch(notificationCategoriesProvider);
    if (loaded is AsyncError) {
      return ErrorState(
        compact: true,
        error: loaded.error!,
        onRetry: () => ref.invalidate(notificationCategoriesProvider),
      );
    }
    final items = _changed ?? loaded.value;
    if (items == null) return const SizedBox.shrink();
    final shown = _experienceOf(ref) == AppExperience.lawyer
        ? _lawyerCategories
        : _clientCategories;
    return Padding(
      padding: const EdgeInsets.only(top: Gaps.sm),
      child: Card(
        child: Column(
          children: [
            for (final c in items)
              if (shown.contains(c.category) && _categoryLabels.containsKey(c.category))
                SwitchListTile(
                  key: Key('pushCategory-${c.category}'),
                  title: Text(_categoryLabels[c.category]!.$1),
                  subtitle: Text(_categoryLabels[c.category]!.$2),
                  value: c.push,
                  onChanged: _saving ? null : (on) => _set(c.category, on),
                ),
          ],
        ),
      ),
    );
  }
}

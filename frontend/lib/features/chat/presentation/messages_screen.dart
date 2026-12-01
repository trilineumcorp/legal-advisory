import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/format/formatters.dart';
import '../../../core/widgets/paged_list.dart';
import '../../../core/widgets/states.dart';
import '../../auth/application/auth_flow.dart';
import '../application/chat_controller.dart';
import '../data/chat_models.dart';

/// All of the user's booking conversations, most recent first.
class MessagesScreen extends ConsumerWidget {
  const MessagesScreen({super.key, required this.chatRoute});

  /// Route of the chat for a booking (client or lawyer tree).
  final String Function(String bookingId) chatRoute;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final inbox = ref.watch(chatInboxProvider);
    final notifier = ref.read(chatInboxProvider.notifier);
    final now = ref.watch(clockProvider)();
    return Scaffold(
      appBar: AppBar(title: const Text('Messages')),
      body: PagedListView<Conversation>(
        value: inbox,
        gridOnWide: false,
        onRefresh: () => ref.refresh(chatInboxProvider.future),
        onLoadMore: notifier.loadMore,
        onRetryLoadMore: notifier.retryLoadMore,
        itemBuilder: (context, c) => _ConversationTile(
          conversation: c,
          now: now,
          onTap: () async {
            await context.push(chatRoute(c.booking.id));
            ref
              ..invalidate(chatInboxProvider)
              ..invalidate(unreadTotalsProvider);
          },
        ),
        empty: const EmptyState(
          key: Key('noConversations'),
          icon: Icons.forum_outlined,
          title: 'No messages yet',
          message: 'Each paid booking has a private chat. Conversations appear here.',
        ),
      ),
    );
  }
}

/// A short, single-line preview of the newest message.
String previewOf(ChatMessage? m) {
  if (m == null) return 'No messages yet';
  if (m.deleted) return 'Message removed';
  if (m.attachment != null) {
    final kind = m.attachment!.isImage ? 'Photo' : 'PDF';
    return m.body == null ? kind : '$kind · ${m.body}';
  }
  return m.body ?? '';
}

class _ConversationTile extends StatelessWidget {
  const _ConversationTile({required this.conversation, required this.now, required this.onTap});

  final Conversation conversation;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = conversation;
    final scheme = Theme.of(context).colorScheme;
    final unread = c.unreadCount;
    final mine = c.lastMessage != null && c.lastMessage!.senderRole == c.myRole;
    return Card(
      key: ValueKey('conversation-${c.id}'),
      child: ListTile(
        onTap: onTap,
        leading: CircleAvatar(child: Text((c.other?.name ?? '?').characters.first.toUpperCase())),
        title: Text(
          c.other?.name ?? 'Conversation',
          style: unread > 0 ? const TextStyle(fontWeight: FontWeight.w700) : null,
        ),
        subtitle: Text(
          '${mine ? 'You: ' : ''}${previewOf(c.lastMessage)}\n'
          '${c.booking.serviceTitle} · ${Fmt.day(c.booking.startAt, now: now)}',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        isThreeLine: true,
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (c.lastMessageAt != null)
              Text(
                Fmt.day(c.lastMessageAt!, now: now),
                style: Theme.of(context).textTheme.labelSmall,
              ),
            if (unread > 0)
              Badge(
                key: ValueKey('unread-${c.id}'),
                label: Text('$unread'),
                backgroundColor: scheme.primary,
              )
            else if (c.status == 'READ_ONLY')
              Icon(Icons.lock_outline_rounded, size: 16, color: scheme.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}

/// The "Messages" entry of an account hub, with the unread count.
class MessagesTile extends ConsumerWidget {
  const MessagesTile({super.key, required this.route});

  final String route;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(unreadTotalsProvider).value?.messages ?? 0;
    return ListTile(
      key: const Key('linkMessages'),
      leading: const Icon(Icons.forum_outlined),
      title: const Text('Messages'),
      subtitle: Text(unread > 0 ? '$unread unread' : 'Private chats for your bookings'),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (unread > 0) Badge(key: const Key('messagesBadge'), label: Text('$unread')),
          const Icon(Icons.chevron_right_rounded),
        ],
      ),
      onTap: () async {
        await context.push(route);
        ref.invalidate(unreadTotalsProvider);
      },
    );
  }
}

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/errors/error_messages.dart';
import '../../../core/files/attachment_picker.dart';
import '../../../core/format/formatters.dart';
import '../../../core/theme/app_theme.dart' show Gaps;
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/preview_image.dart';
import '../../../core/widgets/responsive.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/states.dart';
import '../application/chat_controller.dart';
import '../data/chat_models.dart';
import '../data/chat_repository.dart';
import '../realtime/chat_realtime.dart';

/// The conversation with the other party of a booking.
class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key, required this.bookingId});

  final String bookingId;

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _composer = TextEditingController();
  late final AppLifecycleListener _lifecycle;

  ChatThread get _thread => ref.read(chatThreadProvider(widget.bookingId).notifier);

  @override
  void initState() {
    super.initState();
    // Back in the foreground: reconnect now and fetch what was missed.
    _lifecycle = AppLifecycleListener(
      onResume: () {
        ref.read(chatRealtimeProvider.notifier).resume();
        unawaited(_thread.catchUp());
      },
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _composer.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _composer.text;
    if (text.trim().isEmpty) return;
    _composer.clear();
    await _thread.sendText(text);
  }

  Future<void> _attach() async {
    final file = await ref.read(attachmentPickerProvider)();
    if (file == null || !mounted) return;
    if (file.bytes.length > ChatRepository.maxAttachmentBytes) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Choose a file smaller than 10 MB.')));
      return;
    }
    final caption = _composer.text;
    _composer.clear();
    await _thread.sendFile(file, caption: caption);
  }

  Future<void> _loadOlder() async {
    try {
      await _thread.loadOlder();
    } on Object catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(describeError(e).message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = chatThreadProvider(widget.bookingId);
    final thread = ref.watch(provider);
    final realtime = ref.watch(chatRealtimeProvider);
    // Anything new from the other side is read while the chat is open.
    ref.listen(provider, (_, next) {
      if (next.hasValue) unawaited(_thread.markRead());
    });
    final conv = thread.value?.conversation;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(conv?.other?.name ?? 'Messages', key: const Key('chatTitle')),
            if (conv != null)
              Text(
                '${conv.booking.serviceTitle} · ${Fmt.dayTime(conv.booking.startAt)}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
          ],
        ),
      ),
      body: switch (thread) {
        AsyncValue(:final value?) => _Conversation(
          state: value,
          realtime: realtime,
          composer: _composer,
          onSend: _send,
          onAttach: _attach,
          onLoadOlder: _loadOlder,
          onRetry: _thread.retry,
          onDiscard: _thread.discard,
        ),
        AsyncError(:final error) => _ChatError(
          error: error,
          onRetry: () => ref.invalidate(provider),
        ),
        _ => const SkeletonList(count: 4, avatar: false),
      },
    );
  }
}

class _ChatError extends StatelessWidget {
  const _ChatError({required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final ex = AppException.from(error);
    if (ex is ApiException && ex.code == 'CHAT_NOT_AVAILABLE') {
      return const EmptyState(
        key: Key('chatNotAvailable'),
        icon: Icons.lock_clock_outlined,
        title: 'Chat opens after payment',
        message: 'You can message each other once the booking is paid.',
      );
    }
    if (ex is ApiException && ex.status == 404) {
      return const EmptyState(
        icon: Icons.search_off_rounded,
        title: 'Conversation not found',
        message: 'This booking does not exist or is not yours.',
      );
    }
    return ErrorState(error: error, onRetry: onRetry);
  }
}

class _Conversation extends StatelessWidget {
  const _Conversation({
    required this.state,
    required this.realtime,
    required this.composer,
    required this.onSend,
    required this.onAttach,
    required this.onLoadOlder,
    required this.onRetry,
    required this.onDiscard,
  });

  final ChatThreadState state;
  final RealtimeStatus realtime;
  final TextEditingController composer;
  final VoidCallback onSend;
  final VoidCallback onAttach;
  final VoidCallback onLoadOlder;
  final void Function(String clientId) onRetry;
  final void Function(String clientId) onDiscard;

  @override
  Widget build(BuildContext context) {
    final conv = state.conversation;
    final seen = state.seenMessageId;
    // Newest at the bottom: the list is reversed, so build newest first.
    final rows = <Widget>[
      for (final p in state.pending.reversed)
        _PendingBubble(pending: p, onRetry: onRetry, onDiscard: onDiscard),
    ];
    for (var i = state.messages.length - 1; i >= 0; i--) {
      final m = state.messages[i];
      rows.add(
        _MessageBubble(
          message: m,
          mine: m.senderRole == conv.myRole,
          seen: m.id == seen,
          conversationId: conv.id,
        ),
      );
      final previous = i > 0 ? state.messages[i - 1] : null;
      if (previous == null || !_sameDay(previous.createdAt, m.createdAt)) {
        rows.add(_DaySeparator(day: m.createdAt));
      }
    }
    if (state.hasOlder) {
      rows.add(
        Center(
          child: state.loadingOlder
              ? const Padding(
                  padding: EdgeInsets.all(Gaps.sm),
                  child: SizedBox.square(
                    dimension: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.4),
                  ),
                )
              : TextButton(
                  key: const Key('loadOlder'),
                  onPressed: onLoadOlder,
                  child: const Text('Load earlier messages'),
                ),
        ),
      );
    }

    return Column(
      children: [
        if (realtime == RealtimeStatus.reconnecting)
          const _ConnectionStrip(
            key: Key('reconnecting'),
            text: 'Reconnecting… messages still send and will appear when you are back online.',
          ),
        if (!conv.canSend)
          Padding(
            padding: const EdgeInsets.fromLTRB(Gaps.md, Gaps.sm, Gaps.md, 0),
            child: MessageBanner(
              key: const Key('chatReadOnly'),
              tone: BannerTone.info,
              title: 'This chat is read-only',
              message: conv.readOnlyReason ?? 'New messages cannot be sent for this booking.',
            ),
          ),
        Expanded(
          child: state.messages.isEmpty && state.pending.isEmpty
              ? const EmptyState(
                  key: Key('chatEmpty'),
                  icon: Icons.forum_outlined,
                  title: 'No messages yet',
                  message:
                      'Messages are private to you and the other party of this booking. Share '
                      'details and documents here.',
                )
              : ListView(
                  key: const Key('chatMessages'),
                  reverse: true,
                  padding: const EdgeInsets.symmetric(horizontal: Gaps.md, vertical: Gaps.sm),
                  children: [for (final r in rows) ContentWidth(child: r)],
                ),
        ),
        if (conv.canSend) _Composer(controller: composer, onSend: onSend, onAttach: onAttach),
      ],
    );
  }

  static bool _sameDay(DateTime a, DateTime b) {
    final x = a.toLocal(), y = b.toLocal();
    return x.year == y.year && x.month == y.month && x.day == y.day;
  }
}

class _ConnectionStrip extends StatelessWidget {
  const _ConnectionStrip({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      color: scheme.secondaryContainer,
      padding: const EdgeInsets.symmetric(horizontal: Gaps.md, vertical: Gaps.xs + 2),
      child: Text(
        text,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.onSecondaryContainer),
      ),
    );
  }
}

class _DaySeparator extends StatelessWidget {
  const _DaySeparator({required this.day});

  final DateTime day;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: Gaps.sm),
    child: Center(
      child: Text(
        Fmt.relativeDay(day, now: DateTime.now()),
        style: Theme.of(context).textTheme.labelSmall,
      ),
    ),
  );
}

class _Bubble extends StatelessWidget {
  const _Bubble({super.key, required this.mine, required this.child, this.footer});

  final bool mine;
  final Widget child;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.78),
        child: Column(
          crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            Container(
              margin: const EdgeInsets.only(top: Gaps.xs),
              padding: const EdgeInsets.symmetric(horizontal: Gaps.sm + 4, vertical: Gaps.sm),
              decoration: BoxDecoration(
                color: mine ? scheme.primaryContainer : scheme.surfaceContainerHighest,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(16),
                  topRight: const Radius.circular(16),
                  bottomLeft: Radius.circular(mine ? 16 : 4),
                  bottomRight: Radius.circular(mine ? 4 : 16),
                ),
              ),
              child: DefaultTextStyle.merge(
                style: TextStyle(color: mine ? scheme.onPrimaryContainer : scheme.onSurface),
                child: child,
              ),
            ),
            ?footer,
          ],
        ),
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({
    required this.message,
    required this.mine,
    required this.seen,
    required this.conversationId,
  });

  final ChatMessage message;
  final bool mine;
  final bool seen;
  final String conversationId;

  @override
  Widget build(BuildContext context) {
    final small = Theme.of(context).textTheme.labelSmall;
    final m = message;
    final body = m.deleted
        ? const Text('Message removed', style: TextStyle(fontStyle: FontStyle.italic))
        : m.bodyUnavailable
        ? const Text('This message cannot be shown.', style: TextStyle(fontStyle: FontStyle.italic))
        : null;
    return _Bubble(
      key: ValueKey('msg-${m.id}'),
      mine: mine,
      footer: Padding(
        padding: const EdgeInsets.only(top: 2, left: 4, right: 4),
        child: Text(
          [Fmt.time(m.createdAt), if (seen) 'Seen'].join(' · '),
          key: seen ? const Key('seen') : null,
          style: small,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (m.attachment != null && !m.deleted)
            _AttachmentTile(attachment: m.attachment!, conversationId: conversationId),
          ?body,
          if (body == null && m.body != null) ...[
            if (m.attachment != null) const SizedBox(height: Gaps.xs),
            SelectableText(m.body!),
          ],
        ],
      ),
    );
  }
}

class _PendingBubble extends StatelessWidget {
  const _PendingBubble({required this.pending, required this.onRetry, required this.onDiscard});

  final PendingMessage pending;
  final void Function(String) onRetry;
  final void Function(String) onDiscard;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final small = Theme.of(context).textTheme.labelSmall;
    final p = pending;
    return _Bubble(
      key: ValueKey('pending-${p.clientId}'),
      mine: true,
      footer: p.failed
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.error_outline_rounded, size: 16, color: scheme.error),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(p.error ?? 'Not sent', style: small?.copyWith(color: scheme.error)),
                ),
                TextButton(
                  key: ValueKey('retry-${p.clientId}'),
                  onPressed: () => onRetry(p.clientId),
                  child: const Text('Retry'),
                ),
                IconButton(
                  tooltip: 'Discard',
                  icon: const Icon(Icons.close_rounded, size: 18),
                  onPressed: () => onDiscard(p.clientId),
                ),
              ],
            )
          : Padding(
              padding: const EdgeInsets.only(top: 2, right: 4),
              child: Text('Sending…', key: ValueKey('sending-${p.clientId}'), style: small),
            ),
      child: Opacity(
        opacity: p.failed ? 0.6 : 0.85,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (p.file != null)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    p.file!.contentType == 'application/pdf'
                        ? Icons.picture_as_pdf_outlined
                        : Icons.image_outlined,
                  ),
                  const SizedBox(width: Gaps.xs),
                  Flexible(child: Text(p.file!.name, overflow: TextOverflow.ellipsis)),
                ],
              ),
            if (p.body != null) Text(p.body!),
          ],
        ),
      ),
    );
  }
}

class _AttachmentTile extends ConsumerWidget {
  const _AttachmentTile({required this.attachment, required this.conversationId});

  final ChatAttachment attachment;
  final String conversationId;

  Future<void> _open(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final url = await ref
          .read(chatRepositoryProvider)
          .attachmentUrl(conversationId, attachment.id);
      if (!context.mounted) return;
      if (attachment.isImage) {
        await showDialog<void>(
          context: context,
          builder: (_) => Dialog(
            key: const Key('imagePreview'),
            child: PreviewImage(url: url.toString()),
          ),
        );
      } else if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
        messenger.showSnackBar(const SnackBar(content: Text('No app can open this file.')));
      }
    } on Object catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(describeError(e).message)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = attachment;
    final kb = (a.sizeBytes / 1024).ceil();
    return InkWell(
      key: ValueKey('attachment-${a.id}'),
      onTap: () => _open(context, ref),
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: Gaps.xs),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(a.isImage ? Icons.image_outlined : Icons.picture_as_pdf_outlined, size: 28),
            const SizedBox(width: Gaps.sm),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(a.filename, overflow: TextOverflow.ellipsis),
                  Text(
                    kb >= 1024 ? '${(kb / 1024).toStringAsFixed(1)} MB' : '$kb KB',
                    style: Theme.of(context).textTheme.labelSmall,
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

class _Composer extends StatelessWidget {
  const _Composer({required this.controller, required this.onSend, required this.onAttach});

  final TextEditingController controller;
  final VoidCallback onSend;
  final VoidCallback onAttach;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Gaps.sm, Gaps.xs, Gaps.sm, Gaps.sm),
        child: ContentWidth(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              IconButton(
                key: const Key('attach'),
                tooltip: 'Attach a photo or PDF',
                icon: const Icon(Icons.attach_file_rounded),
                onPressed: onAttach,
              ),
              Expanded(
                child: TextField(
                  key: const Key('composer'),
                  controller: controller,
                  minLines: 1,
                  maxLines: 5,
                  maxLength: 4000,
                  buildCounter: (_, {required currentLength, required isFocused, maxLength}) =>
                      currentLength > 3500 ? Text('$currentLength / $maxLength') : null,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(hintText: 'Message', isDense: true),
                ),
              ),
              const SizedBox(width: Gaps.xs),
              IconButton.filled(
                key: const Key('send'),
                tooltip: 'Send',
                icon: const Icon(Icons.send_rounded),
                onPressed: onSend,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

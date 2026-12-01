import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/errors/error_messages.dart';
import '../../../core/files/attachment_picker.dart';
import '../../../core/files/picked_file.dart';
import '../../../core/format/formatters.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/responsive.dart';
import '../../../core/widgets/states.dart';
import '../data/support_models.dart';
import '../data/support_repository.dart';
import '../support_paths.dart';

/// A ticket's status as a coloured chip.
class TicketStatusChip extends StatelessWidget {
  const TicketStatusChip(this.status, {super.key});

  final TicketStatus status;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (bg, fg) = switch (status) {
      TicketStatus.waitingForUser => (scheme.tertiaryContainer, scheme.onTertiaryContainer),
      TicketStatus.resolved ||
      TicketStatus.closed => (scheme.surfaceContainerHighest, scheme.onSurfaceVariant),
      _ => (scheme.secondaryContainer, scheme.onSecondaryContainer),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Text(
        status.label,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(color: fg),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// The list
// ---------------------------------------------------------------------------

/// The user's support requests: open ones first, or all.
class SupportTicketsScreen extends ConsumerStatefulWidget {
  const SupportTicketsScreen({super.key, required this.paths});

  final SupportPaths paths;

  @override
  ConsumerState<SupportTicketsScreen> createState() => _SupportTicketsScreenState();
}

class _SupportTicketsScreenState extends ConsumerState<SupportTicketsScreen> {
  bool _openOnly = true;

  @override
  Widget build(BuildContext context) {
    final tickets = ref.watch(supportTicketsProvider(_openOnly));
    return Scaffold(
      appBar: AppBar(title: const Text('Your requests')),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('newTicket'),
        onPressed: () => context.push(widget.paths.newTicket()),
        icon: const Icon(Icons.add_comment_outlined),
        label: const Text('New request'),
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(supportTicketsProvider(_openOnly).future),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(Gaps.md, Gaps.md, Gaps.md, 96),
          children: [
            ContentWidth(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: true, label: Text('Open')),
                      ButtonSegment(value: false, label: Text('All')),
                    ],
                    selected: {_openOnly},
                    onSelectionChanged: (s) => setState(() => _openOnly = s.first),
                  ),
                  const SizedBox(height: Gaps.md),
                  tickets.when(
                    loading: () => const Padding(
                      padding: EdgeInsets.all(Gaps.xl),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                    error: (e, _) => ErrorState(
                      error: e,
                      compact: true,
                      onRetry: () => ref.invalidate(supportTicketsProvider(_openOnly)),
                    ),
                    data: (page) => page.items.isEmpty
                        ? EmptyState(
                            compact: true,
                            icon: Icons.support_agent_outlined,
                            title: _openOnly ? 'No open requests' : 'No requests yet',
                            message: 'Need help? Send us a request and our team will reply here.',
                          )
                        : Card(
                            child: Column(
                              children: [
                                for (final (i, t) in page.items.indexed) ...[
                                  if (i > 0) const Divider(height: 1),
                                  ListTile(
                                    key: Key('ticket-${t.id}'),
                                    title: Text(
                                      t.subject,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    subtitle: Text(
                                      '${t.reference} · ${t.category.label}'
                                      '${t.hasDispute ? ' · Dispute' : ''}\n'
                                      'Updated ${Fmt.dayTime(t.lastActivityAt)}',
                                    ),
                                    isThreeLine: true,
                                    trailing: TicketStatusChip(t.status),
                                    onTap: () => context.push(widget.paths.ticket(t.id)),
                                  ),
                                ],
                              ],
                            ),
                          ),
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

// ---------------------------------------------------------------------------
// A new request
// ---------------------------------------------------------------------------

/// Files chosen for a message, with a button to add more.
class _PickedFiles extends ConsumerWidget {
  const _PickedFiles({required this.files, required this.onChanged});

  final List<PickedFile> files;
  final ValueChanged<List<PickedFile>> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Wrap(
      spacing: Gaps.sm,
      runSpacing: Gaps.xs,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final f in files)
          InputChip(
            avatar: const Icon(Icons.attach_file_rounded, size: 18),
            label: Text(f.name, overflow: TextOverflow.ellipsis),
            onDeleted: () => onChanged([...files]..remove(f)),
          ),
        if (files.length < SupportRepository.maxFilesPerMessage)
          TextButton.icon(
            key: const Key('attachFile'),
            onPressed: () async {
              final f = await ref.read(attachmentPickerProvider)();
              if (f != null) onChanged([...files, f]);
            },
            icon: const Icon(Icons.attach_file_rounded),
            label: const Text('Attach a file'),
          ),
      ],
    );
  }
}

/// Send a new request to support, optionally about a booking.
class NewTicketScreen extends ConsumerStatefulWidget {
  const NewTicketScreen({super.key, required this.paths, this.bookingId});

  final SupportPaths paths;
  final String? bookingId;

  @override
  ConsumerState<NewTicketScreen> createState() => _NewTicketScreenState();
}

class _NewTicketScreenState extends ConsumerState<NewTicketScreen> {
  final _subject = TextEditingController();
  final _message = TextEditingController();
  late TicketCategory? _category = widget.bookingId == null ? null : TicketCategory.booking;
  List<PickedFile> _files = const [];
  bool _sending = false;
  ErrorDisplay? _error;

  @override
  void initState() {
    super.initState();
    _subject.addListener(() => setState(() {}));
    _message.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _subject.dispose();
    _message.dispose();
    super.dispose();
  }

  bool get _valid =>
      _category != null && _subject.text.trim().length >= 5 && _message.text.trim().length >= 10;

  Future<void> _send() async {
    setState(() {
      _sending = true;
      _error = null;
    });
    final repo = ref.read(supportRepositoryProvider);
    try {
      final created = await repo.create(
        category: _category!,
        subject: _subject.text,
        message: _message.text,
        bookingId: widget.bookingId,
      );
      if (_files.isNotEmpty) await repo.reply(created.ticket.id, '', files: _files);
      ref.invalidate(supportTicketsProvider);
      if (mounted) context.pushReplacement(widget.paths.ticket(created.ticket.id));
    } catch (e) {
      if (mounted) setState(() => _error = describeError(e));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('New request')),
      body: ListView(
        padding: const EdgeInsets.all(Gaps.md),
        children: [
          ContentWidth(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.bookingId != null) ...[
                  const MessageBanner(
                    tone: BannerTone.info,
                    title: 'About a booking',
                    message: 'Our team will see the booking with your request.',
                  ),
                  const SizedBox(height: Gaps.md),
                ],
                Text('What is it about?', style: text.titleMedium),
                const SizedBox(height: Gaps.sm),
                Wrap(
                  spacing: Gaps.sm,
                  runSpacing: Gaps.sm,
                  children: [
                    for (final c in TicketCategory.choices)
                      ChoiceChip(
                        key: Key('category-${c.code}'),
                        label: Text(c.label),
                        tooltip: c.hint,
                        selected: _category == c,
                        onSelected: (_) => setState(() => _category = c),
                      ),
                  ],
                ),
                const SizedBox(height: Gaps.lg),
                TextField(
                  key: const Key('ticketSubject'),
                  controller: _subject,
                  maxLength: 200,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Subject',
                    hintText: 'In a few words',
                  ),
                ),
                const SizedBox(height: Gaps.sm),
                TextField(
                  key: const Key('ticketMessage'),
                  controller: _message,
                  minLines: 5,
                  maxLines: 10,
                  maxLength: 5000,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    labelText: 'How can we help?',
                    alignLabelWithHint: true,
                    errorText: _error?.fieldErrors['message'],
                    helperText: 'Please do not include card numbers or passwords.',
                  ),
                ),
                const SizedBox(height: Gaps.sm),
                _PickedFiles(files: _files, onChanged: (f) => setState(() => _files = f)),
                if (_error != null) ...[
                  const SizedBox(height: Gaps.md),
                  MessageBanner(
                    tone: BannerTone.error,
                    title: _error!.title,
                    message: _error!.message,
                  ),
                ],
                const SizedBox(height: Gaps.lg),
                LoadingButton(
                  key: const Key('sendTicket'),
                  label: 'Send request',
                  loading: _sending,
                  onPressed: _valid ? _send : null,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// One request
// ---------------------------------------------------------------------------

Future<void> openAttachment(
  BuildContext context,
  WidgetRef ref,
  String ticketId,
  TicketAttachment a,
) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    final url = await ref.read(supportRepositoryProvider).attachmentUrl(ticketId, a.id);
    if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
      messenger.showSnackBar(
        const SnackBar(content: Text('No app is available to open this file.')),
      );
    }
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(describeError(e).message)));
  }
}

/// A request: the conversation with our team, its activity, and its dispute.
class TicketScreen extends ConsumerStatefulWidget {
  const TicketScreen({super.key, required this.ticketId, required this.paths, this.disputeRoute});

  final String ticketId;
  final SupportPaths paths;

  /// Where the client sees the dispute of a booking (client experience only).
  final String Function(String bookingId)? disputeRoute;

  @override
  ConsumerState<TicketScreen> createState() => _TicketScreenState();
}

class _TicketScreenState extends ConsumerState<TicketScreen> {
  final _reply = TextEditingController();
  List<PickedFile> _files = const [];
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _reply.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _reply.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() => _sending = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(supportRepositoryProvider).reply(widget.ticketId, _reply.text, files: _files);
      _reply.clear();
      setState(() => _files = const []);
      ref.invalidate(supportTicketProvider(widget.ticketId));
      ref.invalidate(supportTicketsProvider);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(describeError(e).message)));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _close() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Close this request?'),
        content: const Text(
          'You will not be able to reply to it again. You can always open a new one.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep open'),
          ),
          FilledButton(
            key: const Key('confirmClose'),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Close request'),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(supportRepositoryProvider).close(widget.ticketId);
      ref.invalidate(supportTicketProvider(widget.ticketId));
      ref.invalidate(supportTicketsProvider);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(describeError(e).message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final detail = ref.watch(supportTicketProvider(widget.ticketId));
    final t = detail.value?.ticket;
    return Scaffold(
      appBar: AppBar(
        title: Text(t?.reference ?? 'Support request'),
        actions: [
          if (t != null &&
              t.status != TicketStatus.closed &&
              detail.value?.dispute?.status.isOpen != true)
            PopupMenuButton<String>(
              key: const Key('ticketMenu'),
              onSelected: (_) => _close(),
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: 'close',
                  key: Key('closeTicket'),
                  child: Text('Close request'),
                ),
              ],
            ),
        ],
      ),
      body: detail.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ErrorState(
          error: e,
          onRetry: () => ref.invalidate(supportTicketProvider(widget.ticketId)),
        ),
        data: (d) => Column(
          children: [
            Expanded(
              child: RefreshIndicator(
                onRefresh: () => ref.refresh(supportTicketProvider(widget.ticketId).future),
                child: ListView(
                  padding: const EdgeInsets.all(Gaps.md),
                  children: [
                    ContentWidth(
                      child: _TicketBody(
                        detail: d,
                        paths: widget.paths,
                        disputeRoute: widget.disputeRoute,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (d.ticket.status != TicketStatus.closed)
              _composer(context)
            else
              _closedNote(context),
          ],
        ),
      ),
    );
  }

  Widget _closedNote(BuildContext context) => SafeArea(
    top: false,
    child: Padding(
      padding: const EdgeInsets.all(Gaps.md),
      child: Column(
        children: [
          Text(
            'This request is closed.',
            key: const Key('ticketClosed'),
            style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
          ),
          TextButton(
            onPressed: () => context.push(widget.paths.newTicket()),
            child: const Text('Open a new request'),
          ),
        ],
      ),
    ),
  );

  Widget _composer(BuildContext context) {
    final canSend = !_sending && (_reply.text.trim().isNotEmpty || _files.isNotEmpty);
    return Material(
      elevation: 3,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Gaps.md, Gaps.sm, Gaps.sm, Gaps.sm),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_files.isNotEmpty)
                _PickedFiles(files: _files, onChanged: (f) => setState(() => _files = f)),
              Row(
                children: [
                  IconButton(
                    key: const Key('composerAttach'),
                    tooltip: 'Attach a file',
                    onPressed: _files.length >= SupportRepository.maxFilesPerMessage
                        ? null
                        : () async {
                            final f = await ref.read(attachmentPickerProvider)();
                            if (f != null) setState(() => _files = [..._files, f]);
                          },
                    icon: const Icon(Icons.attach_file_rounded),
                  ),
                  Expanded(
                    child: TextField(
                      key: const Key('ticketReply'),
                      controller: _reply,
                      minLines: 1,
                      maxLines: 5,
                      maxLength: 5000,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(hintText: 'Write a reply', counterText: ''),
                    ),
                  ),
                  IconButton.filled(
                    key: const Key('sendReply'),
                    tooltip: 'Send',
                    onPressed: canSend ? _send : null,
                    icon: _sending
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.send_rounded),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TicketBody extends ConsumerWidget {
  const _TicketBody({required this.detail, required this.paths, this.disputeRoute});

  final TicketDetail detail;
  final SupportPaths paths;
  final String Function(String bookingId)? disputeRoute;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = detail.ticket;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final dispute = detail.dispute;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(t.subject, style: text.titleLarge),
        const SizedBox(height: Gaps.xs),
        Row(
          children: [
            TicketStatusChip(t.status),
            const SizedBox(width: Gaps.sm),
            Flexible(
              child: Text(
                '${t.category.label} · opened ${Fmt.day(t.createdAt)}',
                style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ),
          ],
        ),
        if (t.status == TicketStatus.waitingForUser) ...[
          const SizedBox(height: Gaps.md),
          const MessageBanner(
            key: Key('waitingForYou'),
            tone: BannerTone.info,
            title: 'We are waiting for your reply',
            message: 'Answer below so our team can continue.',
          ),
        ],
        if (dispute != null) ...[
          const SizedBox(height: Gaps.md),
          Card(
            key: const Key('ticketDispute'),
            child: ListTile(
              leading: const Icon(Icons.gavel_rounded),
              title: Text('Dispute: ${dispute.status.label}'),
              subtitle: Text(
                dispute.outcome == null
                    ? dispute.reason.label
                    : '${dispute.outcome!.label}${dispute.refundAmount > 0 ? ' · ${Fmt.money(dispute.refundAmount)}' : ''}',
              ),
              trailing: disputeRoute == null ? null : const Icon(Icons.chevron_right_rounded),
              onTap: disputeRoute == null
                  ? null
                  : () => context.push(disputeRoute!(dispute.bookingId)),
            ),
          ),
        ] else if (t.bookingId != null) ...[
          const SizedBox(height: Gaps.md),
          Card(
            child: ListTile(
              leading: const Icon(Icons.event_note_outlined),
              title: const Text('About a booking'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => context.push(paths.booking(t.bookingId!)),
            ),
          ),
        ],
        const SizedBox(height: Gaps.lg),
        for (final m in detail.messages) _MessageBubble(message: m, ticketId: t.id),
        if (detail.events.isNotEmpty)
          Card(
            margin: const EdgeInsets.only(top: Gaps.md),
            clipBehavior: Clip.antiAlias,
            child: ExpansionTile(
              key: const Key('ticketActivity'),
              shape: const Border(),
              title: Text('Activity', style: text.titleSmall),
              childrenPadding: const EdgeInsets.fromLTRB(Gaps.md, 0, Gaps.md, Gaps.md),
              children: [
                for (final e in detail.events)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.history_rounded, size: 18),
                    title: Text(describeTicketEvent(e)),
                    subtitle: Text(Fmt.dayTime(e.createdAt)),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _MessageBubble extends ConsumerWidget {
  const _MessageBubble({required this.message, required this.ticketId});

  final TicketMessage message;
  final String ticketId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mine = message.authorType == AuthorType.requester;
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Container(
          margin: const EdgeInsets.only(bottom: Gaps.sm),
          padding: const EdgeInsets.all(Gaps.md),
          decoration: BoxDecoration(
            color: mine ? scheme.primaryContainer : scheme.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${mine ? 'You' : message.authorName} · ${Fmt.dayTime(message.createdAt)}',
                style: text.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
              if (message.body.isNotEmpty) ...[
                const SizedBox(height: 4),
                SelectableText(message.body),
              ],
              for (final a in message.attachments)
                Padding(
                  padding: const EdgeInsets.only(top: Gaps.xs),
                  child: ActionChip(
                    key: Key('attachment-${a.id}'),
                    avatar: const Icon(Icons.description_outlined, size: 18),
                    label: Text(a.filename, overflow: TextOverflow.ellipsis),
                    onPressed: a.status == 'AVAILABLE'
                        ? () => openAttachment(context, ref, ticketId, a)
                        : null,
                    tooltip: a.status == 'AVAILABLE' ? 'Open' : 'Being checked',
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

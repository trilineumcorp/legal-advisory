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
import '../application/documents_controller.dart';
import '../data/document_models.dart';
import '../data/documents_repository.dart';

/// Documents the client and lawyer share on a booking. Files are private:
/// they are opened through links that expire after five minutes.
class DocumentsScreen extends ConsumerStatefulWidget {
  const DocumentsScreen({super.key, required this.bookingId});

  final String bookingId;

  @override
  ConsumerState<DocumentsScreen> createState() => _DocumentsScreenState();
}

class _DocumentsScreenState extends ConsumerState<DocumentsScreen> {
  BookingDocuments get _docs => ref.read(bookingDocumentsProvider(widget.bookingId).notifier);

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _upload(DocumentLimits limits) async {
    final file = await ref.read(attachmentPickerProvider)();
    if (file == null || !mounted) return;
    if (file.bytes.length > limits.maxBytes) {
      _toast('Choose a file smaller than ${limits.maxBytes ~/ (1024 * 1024)} MB.');
      return;
    }
    try {
      final doc = await _docs.upload(file);
      _toast(
        doc.status == DocumentStatus.scanning
            ? '${doc.filename} is being checked and will be available shortly.'
            : '${doc.filename} shared.',
      );
    } on Object catch (e) {
      final ex = AppException.from(e);
      _toast(
        ex is ApiException && ex.code == 'DOCUMENT_BLOCKED'
            ? '${file.name} was blocked by the virus scan and was not shared.'
            : describeError(e).message,
      );
      if (ex is ApiException && ex.code == 'DOCUMENT_BLOCKED') {
        ref.invalidate(bookingDocumentsProvider(widget.bookingId));
      }
    }
  }

  Future<void> _open(BookingDocument d) async {
    try {
      final url = await ref.read(documentsRepositoryProvider).downloadUrl(d.id);
      if (!mounted) return;
      if (d.isImage) {
        await showDialog<void>(
          context: context,
          builder: (_) => Dialog(
            key: const Key('documentPreview'),
            child: PreviewImage(url: url.toString()),
          ),
        );
      } else if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
        _toast('No app can open this file.');
      }
    } on Object catch (e) {
      _toast(describeError(e).message);
    }
  }

  Future<void> _delete(BookingDocument d) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove this document?'),
        content: Text('${d.filename} will be deleted for both of you. This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Keep')),
          FilledButton(
            key: const Key('confirmRemove'),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _docs.delete(d.id);
      _toast('Document removed.');
    } on Object catch (e) {
      _toast(describeError(e).message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = bookingDocumentsProvider(widget.bookingId);
    final value = ref.watch(provider);
    final state = value.value;
    return Scaffold(
      appBar: AppBar(title: const Text('Documents')),
      floatingActionButton: state != null && state.list.canUpload
          ? FloatingActionButton.extended(
              key: const Key('uploadDocument'),
              onPressed: state.uploading.isEmpty ? () => _upload(state.list.limits) : null,
              icon: const Icon(Icons.upload_file_rounded),
              label: const Text('Share a file'),
            )
          : null,
      body: switch (value) {
        AsyncValue(value: final s?) => RefreshIndicator(
          onRefresh: () => ref.refresh(provider.future),
          child: _DocumentList(state: s, onOpen: _open, onDelete: _delete),
        ),
        AsyncError(:final error) => _DocumentsError(
          error: error,
          onRetry: () => ref.invalidate(provider),
        ),
        _ => const SkeletonList(count: 3, avatar: false),
      },
    );
  }
}

class _DocumentsError extends StatelessWidget {
  const _DocumentsError({required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final ex = AppException.from(error);
    if (ex is ApiException && ex.code == 'DOCUMENTS_NOT_AVAILABLE') {
      return const EmptyState(
        key: Key('documentsNotAvailable'),
        icon: Icons.lock_clock_outlined,
        title: 'Documents open after payment',
        message: 'You can share files with each other once the booking is paid.',
      );
    }
    if (ex is ApiException && ex.status == 404) {
      return const EmptyState(
        icon: Icons.search_off_rounded,
        title: 'Booking not found',
        message: 'This booking does not exist or is not yours.',
      );
    }
    return ErrorState(error: error, onRetry: onRetry);
  }
}

class _DocumentList extends StatelessWidget {
  const _DocumentList({required this.state, required this.onOpen, required this.onDelete});

  final DocumentsState state;
  final void Function(BookingDocument) onOpen;
  final void Function(BookingDocument) onDelete;

  @override
  Widget build(BuildContext context) {
    final list = state.list;
    final text = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(Gaps.md, Gaps.md, Gaps.md, 96),
      children: [
        ContentWidth(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!list.canUpload)
                Padding(
                  padding: const EdgeInsets.only(bottom: Gaps.md),
                  child: MessageBanner(
                    key: const Key('documentsReadOnly'),
                    tone: BannerTone.info,
                    title: 'No new documents',
                    message:
                        list.readOnlyReason ?? 'New documents cannot be added to this booking.',
                  ),
                ),
              Text(
                'Files are private to you and the other party of this booking. PDF, JPEG or PNG, '
                'up to ${list.limits.maxBytes ~/ (1024 * 1024)} MB. Every file is checked for '
                'viruses.',
                style: text.bodySmall,
              ),
              const SizedBox(height: Gaps.md),
              for (final name in state.uploading)
                Card(
                  key: const Key('uploading'),
                  child: ListTile(
                    leading: const SizedBox.square(
                      dimension: 24,
                      child: CircularProgressIndicator(strokeWidth: 2.4),
                    ),
                    title: Text(name, overflow: TextOverflow.ellipsis),
                    subtitle: const Text('Uploading…'),
                  ),
                ),
              if (list.items.isEmpty && state.uploading.isEmpty)
                const EmptyState(
                  key: Key('noDocuments'),
                  compact: true,
                  icon: Icons.folder_open_rounded,
                  title: 'No documents yet',
                  message: 'Agreements, notices and photos you share appear here.',
                )
              else
                for (final d in list.items)
                  _DocumentTile(
                    doc: d,
                    onOpen: () => onOpen(d),
                    onDelete: d.canDelete ? () => onDelete(d) : null,
                  ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DocumentTile extends StatelessWidget {
  const _DocumentTile({required this.doc, required this.onOpen, required this.onDelete});

  final BookingDocument doc;
  final VoidCallback onOpen;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final d = doc;
    final kb = (d.sizeBytes / 1024).ceil();
    final size = kb >= 1024 ? '${(kb / 1024).toStringAsFixed(1)} MB' : '$kb KB';
    final who = d.uploadedBy.isMe ? 'You' : d.uploadedBy.name;
    final (Widget? badge, bool openable) = switch (d.status) {
      DocumentStatus.scanning => (
        const _StatusChip(
          key: Key('statusScanning'),
          label: 'Being checked',
          icon: Icons.hourglass_top_rounded,
        ),
        false,
      ),
      DocumentStatus.quarantined => (
        _StatusChip(
          key: const Key('statusBlocked'),
          label: 'Blocked by the virus scan',
          icon: Icons.gpp_bad_outlined,
          color: scheme.error,
        ),
        false,
      ),
      _ => (null, true),
    };
    return Card(
      key: ValueKey('doc-${d.id}'),
      child: ListTile(
        onTap: openable ? onOpen : null,
        leading: Icon(
          d.isImage ? Icons.image_outlined : Icons.picture_as_pdf_outlined,
          color: openable ? null : scheme.onSurfaceVariant,
        ),
        title: Text(d.filename, maxLines: 2, overflow: TextOverflow.ellipsis),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [Text('$who · ${Fmt.day(d.createdAt)} · $size'), ?badge],
        ),
        trailing: onDelete == null
            ? null
            : IconButton(
                key: ValueKey('remove-${d.id}'),
                tooltip: 'Remove',
                icon: const Icon(Icons.delete_outline_rounded),
                onPressed: onDelete,
              ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({super.key, required this.label, required this.icon, this.color});

  final String label;
  final IconData icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).colorScheme.secondary;
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: c),
          const SizedBox(width: 4),
          Text(label, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: c)),
        ],
      ),
    );
  }
}

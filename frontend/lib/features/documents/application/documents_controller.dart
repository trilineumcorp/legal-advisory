import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/files/picked_file.dart';
import '../../../core/pagination/paged.dart';
import '../data/document_models.dart';
import '../data/documents_repository.dart';

/// A booking's documents, with the files currently being uploaded.
@immutable
class DocumentsState {
  const DocumentsState({required this.list, this.uploading = const []});

  final DocumentList list;

  /// Names of files on their way (shown as placeholders).
  final List<String> uploading;

  DocumentsState copyWith({DocumentList? list, List<String>? uploading}) =>
      DocumentsState(list: list ?? this.list, uploading: uploading ?? this.uploading);
}

/// Documents shared on one booking.
class BookingDocuments extends AsyncNotifier<DocumentsState> {
  BookingDocuments(this.bookingId);

  final String bookingId;

  DocumentsRepository get _repo => ref.read(documentsRepositoryProvider);

  @override
  Future<DocumentsState> build() async => DocumentsState(list: await _repo.list(bookingId));

  /// Uploads a file. Errors are rethrown for the screen to show; the list
  /// is unchanged then.
  Future<BookingDocument> upload(PickedFile file) async {
    _update((s) => s.copyWith(uploading: [...s.uploading, file.name]));
    try {
      final doc = await _repo.upload(bookingId, file);
      _update(
        (s) => s.copyWith(
          list: s.list.copyWith(items: [doc, ...s.list.items.where((d) => d.id != doc.id)]),
        ),
      );
      return doc;
    } finally {
      _update((s) {
        final rest = [...s.uploading]..remove(file.name);
        return s.copyWith(uploading: rest);
      });
    }
  }

  /// Removes a document the user shared.
  Future<void> delete(String documentId) async {
    await _repo.delete(documentId);
    _update(
      (s) => s.copyWith(
        list: s.list.copyWith(items: [...s.list.items.where((d) => d.id != documentId)]),
      ),
    );
  }

  void _update(DocumentsState Function(DocumentsState) change) {
    final current = state.value;
    if (current == null || !ref.mounted) return;
    state = AsyncData(change(current));
  }
}

final bookingDocumentsProvider = AsyncNotifierProvider.autoDispose
    .family<BookingDocuments, DocumentsState, String>(BookingDocuments.new, retry: noRetry);

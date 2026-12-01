import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:legal_advisory/core/files/attachment_picker.dart';
import 'package:legal_advisory/core/files/picked_file.dart';
import 'package:legal_advisory/features/documents/data/document_models.dart';

import '../../helpers/client_fixtures.dart';
import '../../helpers/fake_api.dart';
import '../../helpers/widget_helpers.dart';

// Fixtures shaped like the API schemas in backend/api/openapi.yaml.

Map<String, Object?> sharedDocJson({
  String id = 'd-1',
  String filename = 'Lease agreement.pdf',
  String contentType = 'application/pdf',
  String status = 'AVAILABLE',
  String role = 'LAWYER',
  bool mine = false,
}) => {
  'id': id,
  'booking_id': 'bk-1',
  'filename': filename,
  'content_type': contentType,
  'size_bytes': 245760,
  'is_image': contentType.startsWith('image/'),
  'status': status,
  'uploaded_by': {'role': role, 'name': mine ? 'Asha Rao' : 'Adv. Meera Iyer', 'is_me': mine},
  'can_delete': mine,
  'created_at': '2026-10-30T10:00:00Z',
};

Map<String, Object?> docListJson(
  List<Object?> items, {
  bool canUpload = true,
  String? readOnlyReason,
}) => {
  'items': items,
  'can_upload': canUpload,
  'read_only_reason': readOnlyReason,
  'limits': {
    'max_bytes': 10485760,
    'max_documents': 50,
    'content_types': ['application/pdf', 'image/jpeg', 'image/png'],
  },
};

PickedFile pdfFile([String name = 'notice.pdf', int size = 64]) => PickedFile(
  bytes: Uint8List.fromList([0x25, 0x50, 0x44, 0x46, 0x2D, ...List.filled(size - 5, 0x20)]),
  name: name,
  contentType: 'application/pdf',
);

Future<void> openDocuments(
  WidgetTester tester,
  FakeApi api, {
  Map<String, Object?>? list,
  PickedFile? pick,
}) async {
  stubClientHome(api);
  if (list != null) api.reply('GET', '/bookings/bk-1/documents', 200, ok(list));
  await pumpClient(
    tester,
    api,
    extra: [if (pick != null) attachmentPickerProvider.overrideWithValue(() async => pick)],
  );
  await router(tester).push(tester, '/client/bookings/bk-1/documents');
}

/// Stubs a successful upload of [doc] through presigned storage.
void stubUpload(FakeApi api, Map<String, Object?> doc) {
  final id = doc['id']! as String;
  api
    ..reply(
      'POST',
      '/documents/upload-url',
      201,
      ok({
        'document_id': id,
        'upload': {
          'url': 'https://storage.test/private/$id',
          'method': 'PUT',
          'headers': {'Content-Type': doc['content_type']},
          'expires_at': '2026-10-31T10:15:00Z',
        },
      }),
    )
    ..reply('PUT', 'https://storage.test/private/$id', 200, '')
    ..reply('POST', '/documents/$id/complete', 200, ok(doc));
}

void main() {
  test('documents parse, including statuses the app does not know yet', () {
    final d = BookingDocument.fromJson(sharedDocJson(status: 'SOMETHING_NEW'));
    expect(d.status, DocumentStatus.unknown);
    final l = DocumentList.fromJson(docListJson([sharedDocJson()]));
    expect(l.limits.maxBytes, 10 * 1024 * 1024);
    expect(l.items.single.uploadedBy.name, 'Adv. Meera Iyer');
  });

  testWidgets('lists shared documents with who shared them and their checks', (tester) async {
    final api = FakeApi();
    await openDocuments(
      tester,
      api,
      list: docListJson([
        sharedDocJson(),
        sharedDocJson(
          id: 'd-2',
          filename: 'photo.jpg',
          contentType: 'image/jpeg',
          role: 'CLIENT',
          mine: true,
        ),
        sharedDocJson(
          id: 'd-3',
          filename: 'scan.pdf',
          status: 'SCANNING',
          role: 'CLIENT',
          mine: true,
        ),
        sharedDocJson(
          id: 'd-4',
          filename: 'bad.pdf',
          status: 'QUARANTINED',
          role: 'CLIENT',
          mine: true,
        ),
      ]),
    );
    expect(find.text('Lease agreement.pdf'), findsOneWidget);
    expect(find.textContaining('Adv. Meera Iyer ·'), findsOneWidget);
    expect(find.textContaining('You ·'), findsNWidgets(3));
    expect(byKey('statusScanning'), findsOneWidget);
    expect(byKey('statusBlocked'), findsOneWidget);
    // Only your own documents can be removed.
    expect(byKey('remove-d-1'), findsNothing);
    expect(byKey('remove-d-2'), findsOneWidget);
    expect(byKey('uploadDocument'), findsOneWidget);
  });

  testWidgets('uploading asks permission, sends the bytes to storage, then completes', (
    tester,
  ) async {
    final api = FakeApi();
    final doc = sharedDocJson(id: 'd-new', filename: 'notice.pdf', role: 'CLIENT', mine: true);
    stubUpload(api, doc);
    await openDocuments(tester, api, list: docListJson([]), pick: pdfFile());
    expect(byKey('noDocuments'), findsOneWidget);

    await tapAndSettle(tester, byKey('uploadDocument'));
    expect(api.sent('/documents/upload-url').single.body, {
      'booking_id': 'bk-1',
      'content_type': 'application/pdf',
      'size_bytes': 64,
      'filename': 'notice.pdf',
    });
    final put = api.requests.singleWhere((r) => r.path == 'https://storage.test/private/d-new');
    expect(put.method, 'PUT');
    expect(put.authorization, isNull, reason: 'the storage upload never carries the API token');
    expect(api.sent('/documents/d-new/complete'), hasLength(1));
    expect(byKey('doc-d-new'), findsOneWidget);
    expect(find.text('notice.pdf shared.'), findsOneWidget);
  });

  testWidgets('a file still being checked is shown as such', (tester) async {
    final api = FakeApi();
    stubUpload(api, sharedDocJson(id: 'd-new', status: 'SCANNING', role: 'CLIENT', mine: true));
    await openDocuments(tester, api, list: docListJson([]), pick: pdfFile());
    await tapAndSettle(tester, byKey('uploadDocument'));
    expect(byKey('statusScanning'), findsOneWidget);
    expect(find.textContaining('is being checked'), findsOneWidget);
  });

  testWidgets('a file blocked by the virus scan is reported and not shared', (tester) async {
    final api = FakeApi();
    stubUpload(api, sharedDocJson(id: 'd-bad'));
    api.reply(
      'POST',
      '/documents/d-bad/complete',
      422,
      apiError('DOCUMENT_BLOCKED', 'This file was blocked by the virus scan and cannot be used.'),
    );
    await openDocuments(tester, api, list: docListJson([]), pick: pdfFile('invoice.pdf'));
    await tapAndSettle(tester, byKey('uploadDocument'));
    expect(
      find.text('invoice.pdf was blocked by the virus scan and was not shared.'),
      findsOneWidget,
    );
    expect(byKey('doc-d-bad'), findsNothing);
  });

  testWidgets('files over 10 MB are refused before anything is sent', (tester) async {
    final api = FakeApi();
    await openDocuments(
      tester,
      api,
      list: docListJson([]),
      pick: pdfFile('huge.pdf', 10 * 1024 * 1024 + 1),
    );
    await tapAndSettle(tester, byKey('uploadDocument'));
    expect(find.text('Choose a file smaller than 10 MB.'), findsOneWidget);
    expect(api.sent('/documents/upload-url'), isEmpty);
  });

  testWidgets('removing a document asks first, then deletes it on the server', (tester) async {
    final api = FakeApi()..reply('DELETE', '/documents/d-2', 200, ok(null));
    await openDocuments(
      tester,
      api,
      list: docListJson([sharedDocJson(id: 'd-2', role: 'CLIENT', mine: true)]),
    );
    await tapAndSettle(tester, byKey('remove-d-2'));
    expect(find.text('Remove this document?'), findsOneWidget);
    await tapAndSettle(tester, find.text('Keep'));
    expect(api.sent('/documents/d-2', method: 'DELETE'), isEmpty);

    await tapAndSettle(tester, byKey('remove-d-2'));
    await tapAndSettle(tester, byKey('confirmRemove'));
    expect(api.sent('/documents/d-2', method: 'DELETE'), hasLength(1));
    expect(byKey('doc-d-2'), findsNothing);
  });

  testWidgets('opening a document asks for a short-lived link each time', (tester) async {
    final api = FakeApi()
      ..reply(
        'GET',
        '/documents/d-2/download-url',
        200,
        ok({
          'url': 'https://storage.test/private/d-2?sig=x',
          'method': 'GET',
          'expires_at': '2026-10-31T10:05:00Z',
        }),
      );
    await openDocuments(
      tester,
      api,
      list: docListJson([
        sharedDocJson(id: 'd-2', filename: 'photo.jpg', contentType: 'image/jpeg'),
      ]),
    );
    await tapAndSettle(tester, byKey('doc-d-2'));
    expect(byKey('documentPreview'), findsOneWidget);
    expect(api.sent('/documents/d-2/download-url', method: 'GET'), hasLength(1));
  });

  testWidgets('after the booking ends there is no upload, with the reason', (tester) async {
    final api = FakeApi();
    await openDocuments(
      tester,
      api,
      list: docListJson(
        [sharedDocJson()],
        canUpload: false,
        readOnlyReason: 'This booking has ended, so no new documents can be added.',
      ),
    );
    expect(byKey('documentsReadOnly'), findsOneWidget);
    expect(find.textContaining('This booking has ended'), findsOneWidget);
    expect(byKey('uploadDocument'), findsNothing);
    expect(byKey('doc-d-1'), findsOneWidget);
  });

  testWidgets('an unpaid booking explains that documents open after payment', (tester) async {
    final api = FakeApi()
      ..reply(
        'GET',
        '/bookings/bk-1/documents',
        409,
        apiError('DOCUMENTS_NOT_AVAILABLE', 'Documents can be shared once the booking is paid.'),
      );
    await openDocuments(tester, api);
    expect(byKey('documentsNotAvailable'), findsOneWidget);
  });
}

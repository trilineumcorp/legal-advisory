import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'picked_file.dart';

/// Lets the user choose a photo or a PDF (chat attachments, booking
/// documents). Replaceable in tests.
typedef AttachmentPicker = Future<PickedFile?> Function();

final attachmentPickerProvider = Provider<AttachmentPicker>((ref) => pickPhotoOrPdf);

/// The content type the server checks the file against, from its extension.
String contentTypeFor(String extension) => switch (extension.toLowerCase().replaceFirst('.', '')) {
  'pdf' => 'application/pdf',
  'png' => 'image/png',
  _ => 'image/jpeg',
};

Future<PickedFile?> pickPhotoOrPdf() async {
  final file = await FilePicker.pickFile(
    type: FileType.custom,
    allowedExtensions: const ['jpg', 'jpeg', 'png', 'pdf'],
  );
  if (file == null) return null;
  return PickedFile(
    bytes: await file.readAsBytes(),
    name: file.name,
    contentType: contentTypeFor(file.extension ?? ''),
  );
}

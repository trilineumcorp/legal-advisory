import 'dart:typed_data';

/// A file the user chose for upload.
class PickedFile {
  const PickedFile({required this.bytes, required this.name, required this.contentType});

  final Uint8List bytes;
  final String name;
  final String contentType;
}

import 'package:freezed_annotation/freezed_annotation.dart';

part 'document_models.freezed.dart';
part 'document_models.g.dart';

/// Where a shared document is in its checks.
@JsonEnum(fieldRename: FieldRename.screamingSnake)
enum DocumentStatus {
  available,

  /// Uploaded; the virus scan has not run yet. Shown to its uploader only.
  scanning,

  /// Blocked by the virus scan. Shown to its uploader only.
  quarantined,
  @JsonValue('UNKNOWN')
  unknown,
}

@freezed
abstract class DocumentUploader with _$DocumentUploader {
  const factory DocumentUploader({
    required String role,
    @Default('') String name,
    @Default(false) bool isMe,
  }) = _DocumentUploader;

  factory DocumentUploader.fromJson(Map<String, dynamic> json) => _$DocumentUploaderFromJson(json);
}

/// A document shared on a booking (metadata only; files stay private).
@freezed
abstract class BookingDocument with _$BookingDocument {
  const factory BookingDocument({
    required String id,
    required String bookingId,
    required String filename,
    required String contentType,
    required int sizeBytes,
    @Default(false) bool isImage,
    @JsonKey(unknownEnumValue: DocumentStatus.unknown) required DocumentStatus status,
    required DocumentUploader uploadedBy,
    @Default(false) bool canDelete,
    required DateTime createdAt,
  }) = _BookingDocument;

  factory BookingDocument.fromJson(Map<String, dynamic> json) => _$BookingDocumentFromJson(json);
}

@freezed
abstract class DocumentLimits with _$DocumentLimits {
  const factory DocumentLimits({
    @Default(10 * 1024 * 1024) int maxBytes,
    @Default(50) int maxDocuments,
    @Default(<String>[]) List<String> contentTypes,
  }) = _DocumentLimits;

  factory DocumentLimits.fromJson(Map<String, dynamic> json) => _$DocumentLimitsFromJson(json);
}

/// `GET /bookings/{id}/documents`.
@freezed
abstract class DocumentList with _$DocumentList {
  const factory DocumentList({
    @Default(<BookingDocument>[]) List<BookingDocument> items,
    @Default(false) bool canUpload,
    String? readOnlyReason,
    @Default(DocumentLimits()) DocumentLimits limits,
  }) = _DocumentList;

  factory DocumentList.fromJson(Map<String, dynamic> json) => _$DocumentListFromJson(json);
}

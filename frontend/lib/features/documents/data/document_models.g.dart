// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'document_models.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_DocumentUploader _$DocumentUploaderFromJson(Map<String, dynamic> json) =>
    $checkedCreate('_DocumentUploader', json, ($checkedConvert) {
      final val = _DocumentUploader(
        role: $checkedConvert('role', (v) => v as String),
        name: $checkedConvert('name', (v) => v as String? ?? ''),
        isMe: $checkedConvert('is_me', (v) => v as bool? ?? false),
      );
      return val;
    }, fieldKeyMap: const {'isMe': 'is_me'});

Map<String, dynamic> _$DocumentUploaderToJson(_DocumentUploader instance) =>
    <String, dynamic>{
      'role': instance.role,
      'name': instance.name,
      'is_me': instance.isMe,
    };

_BookingDocument _$BookingDocumentFromJson(Map<String, dynamic> json) =>
    $checkedCreate(
      '_BookingDocument',
      json,
      ($checkedConvert) {
        final val = _BookingDocument(
          id: $checkedConvert('id', (v) => v as String),
          bookingId: $checkedConvert('booking_id', (v) => v as String),
          filename: $checkedConvert('filename', (v) => v as String),
          contentType: $checkedConvert('content_type', (v) => v as String),
          sizeBytes: $checkedConvert('size_bytes', (v) => (v as num).toInt()),
          isImage: $checkedConvert('is_image', (v) => v as bool? ?? false),
          status: $checkedConvert(
            'status',
            (v) => $enumDecode(
              _$DocumentStatusEnumMap,
              v,
              unknownValue: DocumentStatus.unknown,
            ),
          ),
          uploadedBy: $checkedConvert(
            'uploaded_by',
            (v) => DocumentUploader.fromJson(v as Map<String, dynamic>),
          ),
          canDelete: $checkedConvert('can_delete', (v) => v as bool? ?? false),
          createdAt: $checkedConvert(
            'created_at',
            (v) => DateTime.parse(v as String),
          ),
        );
        return val;
      },
      fieldKeyMap: const {
        'bookingId': 'booking_id',
        'contentType': 'content_type',
        'sizeBytes': 'size_bytes',
        'isImage': 'is_image',
        'uploadedBy': 'uploaded_by',
        'canDelete': 'can_delete',
        'createdAt': 'created_at',
      },
    );

Map<String, dynamic> _$BookingDocumentToJson(_BookingDocument instance) =>
    <String, dynamic>{
      'id': instance.id,
      'booking_id': instance.bookingId,
      'filename': instance.filename,
      'content_type': instance.contentType,
      'size_bytes': instance.sizeBytes,
      'is_image': instance.isImage,
      'status': _$DocumentStatusEnumMap[instance.status]!,
      'uploaded_by': instance.uploadedBy.toJson(),
      'can_delete': instance.canDelete,
      'created_at': instance.createdAt.toIso8601String(),
    };

const _$DocumentStatusEnumMap = {
  DocumentStatus.available: 'AVAILABLE',
  DocumentStatus.scanning: 'SCANNING',
  DocumentStatus.quarantined: 'QUARANTINED',
  DocumentStatus.unknown: 'UNKNOWN',
};

_DocumentLimits _$DocumentLimitsFromJson(Map<String, dynamic> json) =>
    $checkedCreate(
      '_DocumentLimits',
      json,
      ($checkedConvert) {
        final val = _DocumentLimits(
          maxBytes: $checkedConvert(
            'max_bytes',
            (v) => (v as num?)?.toInt() ?? 10 * 1024 * 1024,
          ),
          maxDocuments: $checkedConvert(
            'max_documents',
            (v) => (v as num?)?.toInt() ?? 50,
          ),
          contentTypes: $checkedConvert(
            'content_types',
            (v) =>
                (v as List<dynamic>?)?.map((e) => e as String).toList() ??
                const <String>[],
          ),
        );
        return val;
      },
      fieldKeyMap: const {
        'maxBytes': 'max_bytes',
        'maxDocuments': 'max_documents',
        'contentTypes': 'content_types',
      },
    );

Map<String, dynamic> _$DocumentLimitsToJson(_DocumentLimits instance) =>
    <String, dynamic>{
      'max_bytes': instance.maxBytes,
      'max_documents': instance.maxDocuments,
      'content_types': instance.contentTypes,
    };

_DocumentList _$DocumentListFromJson(Map<String, dynamic> json) =>
    $checkedCreate(
      '_DocumentList',
      json,
      ($checkedConvert) {
        final val = _DocumentList(
          items: $checkedConvert(
            'items',
            (v) =>
                (v as List<dynamic>?)
                    ?.map(
                      (e) =>
                          BookingDocument.fromJson(e as Map<String, dynamic>),
                    )
                    .toList() ??
                const <BookingDocument>[],
          ),
          canUpload: $checkedConvert('can_upload', (v) => v as bool? ?? false),
          readOnlyReason: $checkedConvert(
            'read_only_reason',
            (v) => v as String?,
          ),
          limits: $checkedConvert(
            'limits',
            (v) => v == null
                ? const DocumentLimits()
                : DocumentLimits.fromJson(v as Map<String, dynamic>),
          ),
        );
        return val;
      },
      fieldKeyMap: const {
        'canUpload': 'can_upload',
        'readOnlyReason': 'read_only_reason',
      },
    );

Map<String, dynamic> _$DocumentListToJson(_DocumentList instance) =>
    <String, dynamic>{
      'items': instance.items.map((e) => e.toJson()).toList(),
      'can_upload': instance.canUpload,
      'read_only_reason': instance.readOnlyReason,
      'limits': instance.limits.toJson(),
    };

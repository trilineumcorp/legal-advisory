// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'chat_models.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_ChatBooking _$ChatBookingFromJson(Map<String, dynamic> json) => $checkedCreate(
  '_ChatBooking',
  json,
  ($checkedConvert) {
    final val = _ChatBooking(
      id: $checkedConvert('id', (v) => v as String),
      reference: $checkedConvert('reference', (v) => v as String),
      status: $checkedConvert('status', (v) => v as String),
      serviceTitle: $checkedConvert('service_title', (v) => v as String? ?? ''),
      mode: $checkedConvert('mode', (v) => modeFromJson(v)),
      startAt: $checkedConvert('start_at', (v) => DateTime.parse(v as String)),
      endAt: $checkedConvert('end_at', (v) => DateTime.parse(v as String)),
    );
    return val;
  },
  fieldKeyMap: const {
    'serviceTitle': 'service_title',
    'startAt': 'start_at',
    'endAt': 'end_at',
  },
);

Map<String, dynamic> _$ChatBookingToJson(_ChatBooking instance) =>
    <String, dynamic>{
      'id': instance.id,
      'reference': instance.reference,
      'status': instance.status,
      'service_title': instance.serviceTitle,
      'mode': modeToJson(instance.mode),
      'start_at': instance.startAt.toIso8601String(),
      'end_at': instance.endAt.toIso8601String(),
    };

_ChatParticipant _$ChatParticipantFromJson(Map<String, dynamic> json) =>
    $checkedCreate(
      '_ChatParticipant',
      json,
      ($checkedConvert) {
        final val = _ChatParticipant(
          userId: $checkedConvert('user_id', (v) => v as String),
          role: $checkedConvert(
            'role',
            (v) => $enumDecode(
              _$ChatRoleEnumMap,
              v,
              unknownValue: ChatRole.unknown,
            ),
          ),
          name: $checkedConvert('name', (v) => v as String? ?? ''),
          lastReadMessageId: $checkedConvert(
            'last_read_message_id',
            (v) => v as String?,
          ),
        );
        return val;
      },
      fieldKeyMap: const {
        'userId': 'user_id',
        'lastReadMessageId': 'last_read_message_id',
      },
    );

Map<String, dynamic> _$ChatParticipantToJson(_ChatParticipant instance) =>
    <String, dynamic>{
      'user_id': instance.userId,
      'role': _$ChatRoleEnumMap[instance.role]!,
      'name': instance.name,
      'last_read_message_id': instance.lastReadMessageId,
    };

const _$ChatRoleEnumMap = {
  ChatRole.client: 'CLIENT',
  ChatRole.lawyer: 'LAWYER',
  ChatRole.system: 'SYSTEM',
  ChatRole.unknown: 'UNKNOWN',
};

_ChatAttachment _$ChatAttachmentFromJson(Map<String, dynamic> json) =>
    $checkedCreate(
      '_ChatAttachment',
      json,
      ($checkedConvert) {
        final val = _ChatAttachment(
          id: $checkedConvert('id', (v) => v as String),
          filename: $checkedConvert('filename', (v) => v as String),
          contentType: $checkedConvert('content_type', (v) => v as String),
          sizeBytes: $checkedConvert('size_bytes', (v) => (v as num).toInt()),
          isImage: $checkedConvert('is_image', (v) => v as bool? ?? false),
        );
        return val;
      },
      fieldKeyMap: const {
        'contentType': 'content_type',
        'sizeBytes': 'size_bytes',
        'isImage': 'is_image',
      },
    );

Map<String, dynamic> _$ChatAttachmentToJson(_ChatAttachment instance) =>
    <String, dynamic>{
      'id': instance.id,
      'filename': instance.filename,
      'content_type': instance.contentType,
      'size_bytes': instance.sizeBytes,
      'is_image': instance.isImage,
    };

_ChatMessage _$ChatMessageFromJson(Map<String, dynamic> json) => $checkedCreate(
  '_ChatMessage',
  json,
  ($checkedConvert) {
    final val = _ChatMessage(
      id: $checkedConvert('id', (v) => v as String),
      conversationId: $checkedConvert('conversation_id', (v) => v as String),
      senderId: $checkedConvert('sender_id', (v) => v as String?),
      senderRole: $checkedConvert(
        'sender_role',
        (v) =>
            $enumDecode(_$ChatRoleEnumMap, v, unknownValue: ChatRole.unknown),
      ),
      kind: $checkedConvert('kind', (v) => v as String),
      body: $checkedConvert('body', (v) => v as String?),
      bodyUnavailable: $checkedConvert(
        'body_unavailable',
        (v) => v as bool? ?? false,
      ),
      deleted: $checkedConvert('deleted', (v) => v as bool? ?? false),
      attachment: $checkedConvert(
        'attachment',
        (v) => v == null
            ? null
            : ChatAttachment.fromJson(v as Map<String, dynamic>),
      ),
      clientMessageId: $checkedConvert(
        'client_message_id',
        (v) => v as String?,
      ),
      createdAt: $checkedConvert(
        'created_at',
        (v) => DateTime.parse(v as String),
      ),
    );
    return val;
  },
  fieldKeyMap: const {
    'conversationId': 'conversation_id',
    'senderId': 'sender_id',
    'senderRole': 'sender_role',
    'bodyUnavailable': 'body_unavailable',
    'clientMessageId': 'client_message_id',
    'createdAt': 'created_at',
  },
);

Map<String, dynamic> _$ChatMessageToJson(_ChatMessage instance) =>
    <String, dynamic>{
      'id': instance.id,
      'conversation_id': instance.conversationId,
      'sender_id': instance.senderId,
      'sender_role': _$ChatRoleEnumMap[instance.senderRole]!,
      'kind': instance.kind,
      'body': instance.body,
      'body_unavailable': instance.bodyUnavailable,
      'deleted': instance.deleted,
      'attachment': instance.attachment?.toJson(),
      'client_message_id': instance.clientMessageId,
      'created_at': instance.createdAt.toIso8601String(),
    };

_Conversation _$ConversationFromJson(
  Map<String, dynamic> json,
) => $checkedCreate(
  '_Conversation',
  json,
  ($checkedConvert) {
    final val = _Conversation(
      id: $checkedConvert('id', (v) => v as String),
      booking: $checkedConvert(
        'booking',
        (v) => ChatBooking.fromJson(v as Map<String, dynamic>),
      ),
      status: $checkedConvert('status', (v) => v as String),
      canSend: $checkedConvert('can_send', (v) => v as bool? ?? false),
      readOnlyReason: $checkedConvert('read_only_reason', (v) => v as String?),
      closesAt: $checkedConvert(
        'closes_at',
        (v) => v == null ? null : DateTime.parse(v as String),
      ),
      myRole: $checkedConvert(
        'my_role',
        (v) =>
            $enumDecode(_$ChatRoleEnumMap, v, unknownValue: ChatRole.unknown),
      ),
      participants: $checkedConvert(
        'participants',
        (v) =>
            (v as List<dynamic>?)
                ?.map(
                  (e) => ChatParticipant.fromJson(e as Map<String, dynamic>),
                )
                .toList() ??
            const <ChatParticipant>[],
      ),
      unreadCount: $checkedConvert(
        'unread_count',
        (v) => (v as num?)?.toInt() ?? 0,
      ),
      lastMessage: $checkedConvert(
        'last_message',
        (v) =>
            v == null ? null : ChatMessage.fromJson(v as Map<String, dynamic>),
      ),
      lastMessageAt: $checkedConvert(
        'last_message_at',
        (v) => v == null ? null : DateTime.parse(v as String),
      ),
      createdAt: $checkedConvert(
        'created_at',
        (v) => DateTime.parse(v as String),
      ),
    );
    return val;
  },
  fieldKeyMap: const {
    'canSend': 'can_send',
    'readOnlyReason': 'read_only_reason',
    'closesAt': 'closes_at',
    'myRole': 'my_role',
    'unreadCount': 'unread_count',
    'lastMessage': 'last_message',
    'lastMessageAt': 'last_message_at',
    'createdAt': 'created_at',
  },
);

Map<String, dynamic> _$ConversationToJson(_Conversation instance) =>
    <String, dynamic>{
      'id': instance.id,
      'booking': instance.booking.toJson(),
      'status': instance.status,
      'can_send': instance.canSend,
      'read_only_reason': instance.readOnlyReason,
      'closes_at': instance.closesAt?.toIso8601String(),
      'my_role': _$ChatRoleEnumMap[instance.myRole]!,
      'participants': instance.participants.map((e) => e.toJson()).toList(),
      'unread_count': instance.unreadCount,
      'last_message': instance.lastMessage?.toJson(),
      'last_message_at': instance.lastMessageAt?.toIso8601String(),
      'created_at': instance.createdAt.toIso8601String(),
    };

_MessagePage _$MessagePageFromJson(Map<String, dynamic> json) => $checkedCreate(
  '_MessagePage',
  json,
  ($checkedConvert) {
    final val = _MessagePage(
      items: $checkedConvert(
        'items',
        (v) =>
            (v as List<dynamic>?)
                ?.map((e) => ChatMessage.fromJson(e as Map<String, dynamic>))
                .toList() ??
            const <ChatMessage>[],
      ),
      hasMore: $checkedConvert('has_more', (v) => v as bool? ?? false),
      nextCursor: $checkedConvert('next_cursor', (v) => v as String?),
    );
    return val;
  },
  fieldKeyMap: const {'hasMore': 'has_more', 'nextCursor': 'next_cursor'},
);

Map<String, dynamic> _$MessagePageToJson(_MessagePage instance) =>
    <String, dynamic>{
      'items': instance.items.map((e) => e.toJson()).toList(),
      'has_more': instance.hasMore,
      'next_cursor': instance.nextCursor,
    };

_ReadState _$ReadStateFromJson(Map<String, dynamic> json) => $checkedCreate(
  '_ReadState',
  json,
  ($checkedConvert) {
    final val = _ReadState(
      conversationId: $checkedConvert('conversation_id', (v) => v as String),
      lastReadMessageId: $checkedConvert(
        'last_read_message_id',
        (v) => v as String?,
      ),
      unreadCount: $checkedConvert(
        'unread_count',
        (v) => (v as num?)?.toInt() ?? 0,
      ),
    );
    return val;
  },
  fieldKeyMap: const {
    'conversationId': 'conversation_id',
    'lastReadMessageId': 'last_read_message_id',
    'unreadCount': 'unread_count',
  },
);

Map<String, dynamic> _$ReadStateToJson(_ReadState instance) =>
    <String, dynamic>{
      'conversation_id': instance.conversationId,
      'last_read_message_id': instance.lastReadMessageId,
      'unread_count': instance.unreadCount,
    };

_UnreadTotals _$UnreadTotalsFromJson(Map<String, dynamic> json) =>
    $checkedCreate('_UnreadTotals', json, ($checkedConvert) {
      final val = _UnreadTotals(
        conversations: $checkedConvert(
          'conversations',
          (v) => (v as num?)?.toInt() ?? 0,
        ),
        messages: $checkedConvert('messages', (v) => (v as num?)?.toInt() ?? 0),
      );
      return val;
    });

Map<String, dynamic> _$UnreadTotalsToJson(_UnreadTotals instance) =>
    <String, dynamic>{
      'conversations': instance.conversations,
      'messages': instance.messages,
    };

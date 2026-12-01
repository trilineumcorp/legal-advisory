import 'package:freezed_annotation/freezed_annotation.dart';

import '../../catalog/data/catalog_models.dart';

part 'chat_models.freezed.dart';
part 'chat_models.g.dart';

/// Who a participant is in a booking conversation.
@JsonEnum(fieldRename: FieldRename.screamingSnake)
enum ChatRole {
  client,
  lawyer,
  system,
  @JsonValue('UNKNOWN')
  unknown,
}

/// The booking a conversation belongs to.
@freezed
abstract class ChatBooking with _$ChatBooking {
  const factory ChatBooking({
    required String id,
    required String reference,
    required String status,
    @Default('') String serviceTitle,
    @JsonKey(fromJson: modeFromJson, toJson: modeToJson) required ConsultationMode mode,
    required DateTime startAt,
    required DateTime endAt,
  }) = _ChatBooking;

  factory ChatBooking.fromJson(Map<String, dynamic> json) => _$ChatBookingFromJson(json);
}

@freezed
abstract class ChatParticipant with _$ChatParticipant {
  const factory ChatParticipant({
    required String userId,
    @JsonKey(unknownEnumValue: ChatRole.unknown) required ChatRole role,
    @Default('') String name,
    String? lastReadMessageId,
  }) = _ChatParticipant;

  factory ChatParticipant.fromJson(Map<String, dynamic> json) => _$ChatParticipantFromJson(json);
}

/// A file sent in a message (metadata only; files stay private).
@freezed
abstract class ChatAttachment with _$ChatAttachment {
  const factory ChatAttachment({
    required String id,
    required String filename,
    required String contentType,
    required int sizeBytes,
    @Default(false) bool isImage,
  }) = _ChatAttachment;

  factory ChatAttachment.fromJson(Map<String, dynamic> json) => _$ChatAttachmentFromJson(json);
}

/// A stored message.
@freezed
abstract class ChatMessage with _$ChatMessage {
  const factory ChatMessage({
    required String id,
    required String conversationId,
    String? senderId,
    @JsonKey(unknownEnumValue: ChatRole.unknown) required ChatRole senderRole,
    required String kind,
    String? body,
    @Default(false) bool bodyUnavailable,
    @Default(false) bool deleted,
    ChatAttachment? attachment,
    String? clientMessageId,
    required DateTime createdAt,
  }) = _ChatMessage;

  factory ChatMessage.fromJson(Map<String, dynamic> json) => _$ChatMessageFromJson(json);
}

/// A booking conversation as the signed-in participant sees it.
@freezed
abstract class Conversation with _$Conversation {
  const factory Conversation({
    required String id,
    required ChatBooking booking,
    required String status,
    @Default(false) bool canSend,
    String? readOnlyReason,
    DateTime? closesAt,
    @JsonKey(unknownEnumValue: ChatRole.unknown) required ChatRole myRole,
    @Default(<ChatParticipant>[]) List<ChatParticipant> participants,
    @Default(0) int unreadCount,
    ChatMessage? lastMessage,
    DateTime? lastMessageAt,
    required DateTime createdAt,
  }) = _Conversation;

  const Conversation._();

  factory Conversation.fromJson(Map<String, dynamic> json) => _$ConversationFromJson(json);

  ChatParticipant? get me => participants.where((p) => p.role == myRole).firstOrNull;

  /// The other side (the lawyer for a client, the client for a lawyer).
  ChatParticipant? get other => participants.where((p) => p.role != myRole).firstOrNull;
}

/// A page of history, oldest first.
@freezed
abstract class MessagePage with _$MessagePage {
  const factory MessagePage({
    @Default(<ChatMessage>[]) List<ChatMessage> items,
    @Default(false) bool hasMore,
    String? nextCursor,
  }) = _MessagePage;

  factory MessagePage.fromJson(Map<String, dynamic> json) => _$MessagePageFromJson(json);
}

/// The caller's read position after marking messages read.
@freezed
abstract class ReadState with _$ReadState {
  const factory ReadState({
    required String conversationId,
    String? lastReadMessageId,
    @Default(0) int unreadCount,
  }) = _ReadState;

  factory ReadState.fromJson(Map<String, dynamic> json) => _$ReadStateFromJson(json);
}

/// Unread totals for badges.
@freezed
abstract class UnreadTotals with _$UnreadTotals {
  const factory UnreadTotals({@Default(0) int conversations, @Default(0) int messages}) =
      _UnreadTotals;

  factory UnreadTotals.fromJson(Map<String, dynamic> json) => _$UnreadTotalsFromJson(json);
}

import 'package:freezed_annotation/freezed_annotation.dart';

import '../../catalog/data/catalog_models.dart';

part 'consultation_models.freezed.dart';
part 'consultation_models.g.dart';

@JsonEnum(fieldRename: FieldRename.screamingSnake)
enum ConsultationStatus {
  scheduled,
  started,
  completed,
  cancelled,
  noShow,
  @JsonValue('UNKNOWN')
  unknown,
}

/// Why joining is not possible right now.
@JsonEnum(fieldRename: FieldRename.screamingSnake)
enum JoinBlocked {
  notAccepted,
  tooEarly,
  timePassed,
  finished,
  @JsonValue('UNKNOWN')
  unknown,
}

@JsonEnum(fieldRename: FieldRename.screamingSnake)
enum ConsultationRole {
  client,
  lawyer,
  @JsonValue('UNKNOWN')
  unknown,
}

@freezed
abstract class ConsultationParticipant with _$ConsultationParticipant {
  const factory ConsultationParticipant({
    @JsonKey(unknownEnumValue: ConsultationRole.unknown) required ConsultationRole role,
    @Default('') String name,
    @Default(false) bool isMe,
    @Default(false) bool inRoom,
    DateTime? firstJoinedAt,
    DateTime? lastLeftAt,
    @Default(0) int totalSeconds,
    @Default(0) int lateBySeconds,
    @Default(0) int leftEarlyBySeconds,
  }) = _ConsultationParticipant;

  factory ConsultationParticipant.fromJson(Map<String, dynamic> json) =>
      _$ConsultationParticipantFromJson(json);
}

@freezed
abstract class ConsultationEvent with _$ConsultationEvent {
  const factory ConsultationEvent({
    required String type,
    @JsonKey(unknownEnumValue: ConsultationRole.unknown) ConsultationRole? role,
    required DateTime at,
  }) = _ConsultationEvent;

  factory ConsultationEvent.fromJson(Map<String, dynamic> json) =>
      _$ConsultationEventFromJson(json);
}

@freezed
abstract class OfficeLocationAddress with _$OfficeLocationAddress {
  const factory OfficeLocationAddress({
    @Default('') String line1,
    String? line2,
    @Default('') String city,
    @Default('') String state,
    @Default('') String postalCode,
  }) = _OfficeLocationAddress;

  const OfficeLocationAddress._();

  factory OfficeLocationAddress.fromJson(Map<String, dynamic> json) =>
      _$OfficeLocationAddressFromJson(json);

  String get oneLine =>
      [line1, ?line2, city, '$state $postalCode'.trim()].where((p) => p.isNotEmpty).join(', ');
}

@freezed
abstract class GeoCoordinates with _$GeoCoordinates {
  const factory GeoCoordinates({required double lat, required double lng}) = _GeoCoordinates;

  factory GeoCoordinates.fromJson(Map<String, dynamic> json) => _$GeoCoordinatesFromJson(json);
}

/// Where an in-person consultation happens.
@freezed
abstract class ConsultationLocation with _$ConsultationLocation {
  const factory ConsultationLocation({
    required OfficeLocationAddress address,
    GeoCoordinates? point,
  }) = _ConsultationLocation;

  factory ConsultationLocation.fromJson(Map<String, dynamic> json) =>
      _$ConsultationLocationFromJson(json);
}

/// `GET /bookings/{id}/consultation`. The server decides everything here,
/// including whether joining is possible right now.
@freezed
abstract class Consultation with _$Consultation {
  const factory Consultation({
    required String bookingId,
    @Default('') String reference,
    @JsonKey(fromJson: modeFromJson, toJson: modeToJson) required ConsultationMode mode,
    @JsonKey(unknownEnumValue: ConsultationStatus.unknown) required ConsultationStatus status,
    @Default('') String serviceTitle,
    required DateTime startAt,
    required DateTime endAt,
    required DateTime opensAt,
    required DateTime closesAt,
    @Default(false) bool canJoin,
    @JsonKey(unknownEnumValue: JoinBlocked.unknown) JoinBlocked? joinBlockedReason,
    @Default(false) bool canEnd,
    @JsonKey(unknownEnumValue: ConsultationRole.unknown) required ConsultationRole myRole,
    @Default(<ConsultationParticipant>[]) List<ConsultationParticipant> participants,
    @Default(<ConsultationEvent>[]) List<ConsultationEvent> timeline,
    ConsultationLocation? location,
    @Default(false) bool underReview,
  }) = _Consultation;

  const Consultation._();

  factory Consultation.fromJson(Map<String, dynamic> json) => _$ConsultationFromJson(json);

  ConsultationParticipant? get me => participants.where((p) => p.isMe).firstOrNull;

  ConsultationParticipant? get other => participants.where((p) => !p.isMe).firstOrNull;
}

/// A token for one LiveKit room. It holds no API key or secret.
@freezed
abstract class LiveKitAccess with _$LiveKitAccess {
  const factory LiveKitAccess({
    required String url,
    required String token,
    required String room,
    required String identity,
    required DateTime expiresAt,
    @Default(false) bool publishVideo,
  }) = _LiveKitAccess;

  factory LiveKitAccess.fromJson(Map<String, dynamic> json) => _$LiveKitAccessFromJson(json);
}

/// `POST /bookings/{id}/consultation/join`.
@freezed
abstract class ConsultationJoin with _$ConsultationJoin {
  const factory ConsultationJoin({
    required String kind,
    LiveKitAccess? livekit,
    required Consultation consultation,
  }) = _ConsultationJoin;

  factory ConsultationJoin.fromJson(Map<String, dynamic> json) => _$ConsultationJoinFromJson(json);
}

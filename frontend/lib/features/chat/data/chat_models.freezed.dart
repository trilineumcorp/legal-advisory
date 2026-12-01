// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'chat_models.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$ChatBooking {

 String get id; String get reference; String get status; String get serviceTitle;@JsonKey(fromJson: modeFromJson, toJson: modeToJson) ConsultationMode get mode; DateTime get startAt; DateTime get endAt;
/// Create a copy of ChatBooking
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ChatBookingCopyWith<ChatBooking> get copyWith => _$ChatBookingCopyWithImpl<ChatBooking>(this as ChatBooking, _$identity);

  /// Serializes this ChatBooking to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ChatBooking&&(identical(other.id, id) || other.id == id)&&(identical(other.reference, reference) || other.reference == reference)&&(identical(other.status, status) || other.status == status)&&(identical(other.serviceTitle, serviceTitle) || other.serviceTitle == serviceTitle)&&(identical(other.mode, mode) || other.mode == mode)&&(identical(other.startAt, startAt) || other.startAt == startAt)&&(identical(other.endAt, endAt) || other.endAt == endAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,reference,status,serviceTitle,mode,startAt,endAt);

@override
String toString() {
  return 'ChatBooking(id: $id, reference: $reference, status: $status, serviceTitle: $serviceTitle, mode: $mode, startAt: $startAt, endAt: $endAt)';
}


}

/// @nodoc
abstract mixin class $ChatBookingCopyWith<$Res>  {
  factory $ChatBookingCopyWith(ChatBooking value, $Res Function(ChatBooking) _then) = _$ChatBookingCopyWithImpl;
@useResult
$Res call({
 String id, String reference, String status, String serviceTitle,@JsonKey(fromJson: modeFromJson, toJson: modeToJson) ConsultationMode mode, DateTime startAt, DateTime endAt
});




}
/// @nodoc
class _$ChatBookingCopyWithImpl<$Res>
    implements $ChatBookingCopyWith<$Res> {
  _$ChatBookingCopyWithImpl(this._self, this._then);

  final ChatBooking _self;
  final $Res Function(ChatBooking) _then;

/// Create a copy of ChatBooking
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? reference = null,Object? status = null,Object? serviceTitle = null,Object? mode = null,Object? startAt = null,Object? endAt = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,reference: null == reference ? _self.reference : reference // ignore: cast_nullable_to_non_nullable
as String,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as String,serviceTitle: null == serviceTitle ? _self.serviceTitle : serviceTitle // ignore: cast_nullable_to_non_nullable
as String,mode: null == mode ? _self.mode : mode // ignore: cast_nullable_to_non_nullable
as ConsultationMode,startAt: null == startAt ? _self.startAt : startAt // ignore: cast_nullable_to_non_nullable
as DateTime,endAt: null == endAt ? _self.endAt : endAt // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}

}


/// Adds pattern-matching-related methods to [ChatBooking].
extension ChatBookingPatterns on ChatBooking {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ChatBooking value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ChatBooking() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ChatBooking value)  $default,){
final _that = this;
switch (_that) {
case _ChatBooking():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ChatBooking value)?  $default,){
final _that = this;
switch (_that) {
case _ChatBooking() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String reference,  String status,  String serviceTitle, @JsonKey(fromJson: modeFromJson, toJson: modeToJson)  ConsultationMode mode,  DateTime startAt,  DateTime endAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ChatBooking() when $default != null:
return $default(_that.id,_that.reference,_that.status,_that.serviceTitle,_that.mode,_that.startAt,_that.endAt);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String reference,  String status,  String serviceTitle, @JsonKey(fromJson: modeFromJson, toJson: modeToJson)  ConsultationMode mode,  DateTime startAt,  DateTime endAt)  $default,) {final _that = this;
switch (_that) {
case _ChatBooking():
return $default(_that.id,_that.reference,_that.status,_that.serviceTitle,_that.mode,_that.startAt,_that.endAt);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String reference,  String status,  String serviceTitle, @JsonKey(fromJson: modeFromJson, toJson: modeToJson)  ConsultationMode mode,  DateTime startAt,  DateTime endAt)?  $default,) {final _that = this;
switch (_that) {
case _ChatBooking() when $default != null:
return $default(_that.id,_that.reference,_that.status,_that.serviceTitle,_that.mode,_that.startAt,_that.endAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _ChatBooking implements ChatBooking {
  const _ChatBooking({required this.id, required this.reference, required this.status, this.serviceTitle = '', @JsonKey(fromJson: modeFromJson, toJson: modeToJson) required this.mode, required this.startAt, required this.endAt});
  factory _ChatBooking.fromJson(Map<String, dynamic> json) => _$ChatBookingFromJson(json);

@override final  String id;
@override final  String reference;
@override final  String status;
@override@JsonKey() final  String serviceTitle;
@override@JsonKey(fromJson: modeFromJson, toJson: modeToJson) final  ConsultationMode mode;
@override final  DateTime startAt;
@override final  DateTime endAt;

/// Create a copy of ChatBooking
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ChatBookingCopyWith<_ChatBooking> get copyWith => __$ChatBookingCopyWithImpl<_ChatBooking>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ChatBookingToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _ChatBooking&&(identical(other.id, id) || other.id == id)&&(identical(other.reference, reference) || other.reference == reference)&&(identical(other.status, status) || other.status == status)&&(identical(other.serviceTitle, serviceTitle) || other.serviceTitle == serviceTitle)&&(identical(other.mode, mode) || other.mode == mode)&&(identical(other.startAt, startAt) || other.startAt == startAt)&&(identical(other.endAt, endAt) || other.endAt == endAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,reference,status,serviceTitle,mode,startAt,endAt);

@override
String toString() {
  return 'ChatBooking(id: $id, reference: $reference, status: $status, serviceTitle: $serviceTitle, mode: $mode, startAt: $startAt, endAt: $endAt)';
}


}

/// @nodoc
abstract mixin class _$ChatBookingCopyWith<$Res> implements $ChatBookingCopyWith<$Res> {
  factory _$ChatBookingCopyWith(_ChatBooking value, $Res Function(_ChatBooking) _then) = __$ChatBookingCopyWithImpl;
@override @useResult
$Res call({
 String id, String reference, String status, String serviceTitle,@JsonKey(fromJson: modeFromJson, toJson: modeToJson) ConsultationMode mode, DateTime startAt, DateTime endAt
});




}
/// @nodoc
class __$ChatBookingCopyWithImpl<$Res>
    implements _$ChatBookingCopyWith<$Res> {
  __$ChatBookingCopyWithImpl(this._self, this._then);

  final _ChatBooking _self;
  final $Res Function(_ChatBooking) _then;

/// Create a copy of ChatBooking
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? reference = null,Object? status = null,Object? serviceTitle = null,Object? mode = null,Object? startAt = null,Object? endAt = null,}) {
  return _then(_ChatBooking(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,reference: null == reference ? _self.reference : reference // ignore: cast_nullable_to_non_nullable
as String,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as String,serviceTitle: null == serviceTitle ? _self.serviceTitle : serviceTitle // ignore: cast_nullable_to_non_nullable
as String,mode: null == mode ? _self.mode : mode // ignore: cast_nullable_to_non_nullable
as ConsultationMode,startAt: null == startAt ? _self.startAt : startAt // ignore: cast_nullable_to_non_nullable
as DateTime,endAt: null == endAt ? _self.endAt : endAt // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}


}


/// @nodoc
mixin _$ChatParticipant {

 String get userId;@JsonKey(unknownEnumValue: ChatRole.unknown) ChatRole get role; String get name; String? get lastReadMessageId;
/// Create a copy of ChatParticipant
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ChatParticipantCopyWith<ChatParticipant> get copyWith => _$ChatParticipantCopyWithImpl<ChatParticipant>(this as ChatParticipant, _$identity);

  /// Serializes this ChatParticipant to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ChatParticipant&&(identical(other.userId, userId) || other.userId == userId)&&(identical(other.role, role) || other.role == role)&&(identical(other.name, name) || other.name == name)&&(identical(other.lastReadMessageId, lastReadMessageId) || other.lastReadMessageId == lastReadMessageId));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,userId,role,name,lastReadMessageId);

@override
String toString() {
  return 'ChatParticipant(userId: $userId, role: $role, name: $name, lastReadMessageId: $lastReadMessageId)';
}


}

/// @nodoc
abstract mixin class $ChatParticipantCopyWith<$Res>  {
  factory $ChatParticipantCopyWith(ChatParticipant value, $Res Function(ChatParticipant) _then) = _$ChatParticipantCopyWithImpl;
@useResult
$Res call({
 String userId,@JsonKey(unknownEnumValue: ChatRole.unknown) ChatRole role, String name, String? lastReadMessageId
});




}
/// @nodoc
class _$ChatParticipantCopyWithImpl<$Res>
    implements $ChatParticipantCopyWith<$Res> {
  _$ChatParticipantCopyWithImpl(this._self, this._then);

  final ChatParticipant _self;
  final $Res Function(ChatParticipant) _then;

/// Create a copy of ChatParticipant
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? userId = null,Object? role = null,Object? name = null,Object? lastReadMessageId = freezed,}) {
  return _then(_self.copyWith(
userId: null == userId ? _self.userId : userId // ignore: cast_nullable_to_non_nullable
as String,role: null == role ? _self.role : role // ignore: cast_nullable_to_non_nullable
as ChatRole,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,lastReadMessageId: freezed == lastReadMessageId ? _self.lastReadMessageId : lastReadMessageId // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [ChatParticipant].
extension ChatParticipantPatterns on ChatParticipant {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ChatParticipant value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ChatParticipant() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ChatParticipant value)  $default,){
final _that = this;
switch (_that) {
case _ChatParticipant():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ChatParticipant value)?  $default,){
final _that = this;
switch (_that) {
case _ChatParticipant() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String userId, @JsonKey(unknownEnumValue: ChatRole.unknown)  ChatRole role,  String name,  String? lastReadMessageId)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ChatParticipant() when $default != null:
return $default(_that.userId,_that.role,_that.name,_that.lastReadMessageId);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String userId, @JsonKey(unknownEnumValue: ChatRole.unknown)  ChatRole role,  String name,  String? lastReadMessageId)  $default,) {final _that = this;
switch (_that) {
case _ChatParticipant():
return $default(_that.userId,_that.role,_that.name,_that.lastReadMessageId);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String userId, @JsonKey(unknownEnumValue: ChatRole.unknown)  ChatRole role,  String name,  String? lastReadMessageId)?  $default,) {final _that = this;
switch (_that) {
case _ChatParticipant() when $default != null:
return $default(_that.userId,_that.role,_that.name,_that.lastReadMessageId);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _ChatParticipant implements ChatParticipant {
  const _ChatParticipant({required this.userId, @JsonKey(unknownEnumValue: ChatRole.unknown) required this.role, this.name = '', this.lastReadMessageId});
  factory _ChatParticipant.fromJson(Map<String, dynamic> json) => _$ChatParticipantFromJson(json);

@override final  String userId;
@override@JsonKey(unknownEnumValue: ChatRole.unknown) final  ChatRole role;
@override@JsonKey() final  String name;
@override final  String? lastReadMessageId;

/// Create a copy of ChatParticipant
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ChatParticipantCopyWith<_ChatParticipant> get copyWith => __$ChatParticipantCopyWithImpl<_ChatParticipant>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ChatParticipantToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _ChatParticipant&&(identical(other.userId, userId) || other.userId == userId)&&(identical(other.role, role) || other.role == role)&&(identical(other.name, name) || other.name == name)&&(identical(other.lastReadMessageId, lastReadMessageId) || other.lastReadMessageId == lastReadMessageId));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,userId,role,name,lastReadMessageId);

@override
String toString() {
  return 'ChatParticipant(userId: $userId, role: $role, name: $name, lastReadMessageId: $lastReadMessageId)';
}


}

/// @nodoc
abstract mixin class _$ChatParticipantCopyWith<$Res> implements $ChatParticipantCopyWith<$Res> {
  factory _$ChatParticipantCopyWith(_ChatParticipant value, $Res Function(_ChatParticipant) _then) = __$ChatParticipantCopyWithImpl;
@override @useResult
$Res call({
 String userId,@JsonKey(unknownEnumValue: ChatRole.unknown) ChatRole role, String name, String? lastReadMessageId
});




}
/// @nodoc
class __$ChatParticipantCopyWithImpl<$Res>
    implements _$ChatParticipantCopyWith<$Res> {
  __$ChatParticipantCopyWithImpl(this._self, this._then);

  final _ChatParticipant _self;
  final $Res Function(_ChatParticipant) _then;

/// Create a copy of ChatParticipant
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? userId = null,Object? role = null,Object? name = null,Object? lastReadMessageId = freezed,}) {
  return _then(_ChatParticipant(
userId: null == userId ? _self.userId : userId // ignore: cast_nullable_to_non_nullable
as String,role: null == role ? _self.role : role // ignore: cast_nullable_to_non_nullable
as ChatRole,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,lastReadMessageId: freezed == lastReadMessageId ? _self.lastReadMessageId : lastReadMessageId // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}


/// @nodoc
mixin _$ChatAttachment {

 String get id; String get filename; String get contentType; int get sizeBytes; bool get isImage;
/// Create a copy of ChatAttachment
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ChatAttachmentCopyWith<ChatAttachment> get copyWith => _$ChatAttachmentCopyWithImpl<ChatAttachment>(this as ChatAttachment, _$identity);

  /// Serializes this ChatAttachment to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ChatAttachment&&(identical(other.id, id) || other.id == id)&&(identical(other.filename, filename) || other.filename == filename)&&(identical(other.contentType, contentType) || other.contentType == contentType)&&(identical(other.sizeBytes, sizeBytes) || other.sizeBytes == sizeBytes)&&(identical(other.isImage, isImage) || other.isImage == isImage));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,filename,contentType,sizeBytes,isImage);

@override
String toString() {
  return 'ChatAttachment(id: $id, filename: $filename, contentType: $contentType, sizeBytes: $sizeBytes, isImage: $isImage)';
}


}

/// @nodoc
abstract mixin class $ChatAttachmentCopyWith<$Res>  {
  factory $ChatAttachmentCopyWith(ChatAttachment value, $Res Function(ChatAttachment) _then) = _$ChatAttachmentCopyWithImpl;
@useResult
$Res call({
 String id, String filename, String contentType, int sizeBytes, bool isImage
});




}
/// @nodoc
class _$ChatAttachmentCopyWithImpl<$Res>
    implements $ChatAttachmentCopyWith<$Res> {
  _$ChatAttachmentCopyWithImpl(this._self, this._then);

  final ChatAttachment _self;
  final $Res Function(ChatAttachment) _then;

/// Create a copy of ChatAttachment
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? filename = null,Object? contentType = null,Object? sizeBytes = null,Object? isImage = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,filename: null == filename ? _self.filename : filename // ignore: cast_nullable_to_non_nullable
as String,contentType: null == contentType ? _self.contentType : contentType // ignore: cast_nullable_to_non_nullable
as String,sizeBytes: null == sizeBytes ? _self.sizeBytes : sizeBytes // ignore: cast_nullable_to_non_nullable
as int,isImage: null == isImage ? _self.isImage : isImage // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [ChatAttachment].
extension ChatAttachmentPatterns on ChatAttachment {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ChatAttachment value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ChatAttachment() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ChatAttachment value)  $default,){
final _that = this;
switch (_that) {
case _ChatAttachment():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ChatAttachment value)?  $default,){
final _that = this;
switch (_that) {
case _ChatAttachment() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String filename,  String contentType,  int sizeBytes,  bool isImage)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ChatAttachment() when $default != null:
return $default(_that.id,_that.filename,_that.contentType,_that.sizeBytes,_that.isImage);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String filename,  String contentType,  int sizeBytes,  bool isImage)  $default,) {final _that = this;
switch (_that) {
case _ChatAttachment():
return $default(_that.id,_that.filename,_that.contentType,_that.sizeBytes,_that.isImage);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String filename,  String contentType,  int sizeBytes,  bool isImage)?  $default,) {final _that = this;
switch (_that) {
case _ChatAttachment() when $default != null:
return $default(_that.id,_that.filename,_that.contentType,_that.sizeBytes,_that.isImage);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _ChatAttachment implements ChatAttachment {
  const _ChatAttachment({required this.id, required this.filename, required this.contentType, required this.sizeBytes, this.isImage = false});
  factory _ChatAttachment.fromJson(Map<String, dynamic> json) => _$ChatAttachmentFromJson(json);

@override final  String id;
@override final  String filename;
@override final  String contentType;
@override final  int sizeBytes;
@override@JsonKey() final  bool isImage;

/// Create a copy of ChatAttachment
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ChatAttachmentCopyWith<_ChatAttachment> get copyWith => __$ChatAttachmentCopyWithImpl<_ChatAttachment>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ChatAttachmentToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _ChatAttachment&&(identical(other.id, id) || other.id == id)&&(identical(other.filename, filename) || other.filename == filename)&&(identical(other.contentType, contentType) || other.contentType == contentType)&&(identical(other.sizeBytes, sizeBytes) || other.sizeBytes == sizeBytes)&&(identical(other.isImage, isImage) || other.isImage == isImage));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,filename,contentType,sizeBytes,isImage);

@override
String toString() {
  return 'ChatAttachment(id: $id, filename: $filename, contentType: $contentType, sizeBytes: $sizeBytes, isImage: $isImage)';
}


}

/// @nodoc
abstract mixin class _$ChatAttachmentCopyWith<$Res> implements $ChatAttachmentCopyWith<$Res> {
  factory _$ChatAttachmentCopyWith(_ChatAttachment value, $Res Function(_ChatAttachment) _then) = __$ChatAttachmentCopyWithImpl;
@override @useResult
$Res call({
 String id, String filename, String contentType, int sizeBytes, bool isImage
});




}
/// @nodoc
class __$ChatAttachmentCopyWithImpl<$Res>
    implements _$ChatAttachmentCopyWith<$Res> {
  __$ChatAttachmentCopyWithImpl(this._self, this._then);

  final _ChatAttachment _self;
  final $Res Function(_ChatAttachment) _then;

/// Create a copy of ChatAttachment
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? filename = null,Object? contentType = null,Object? sizeBytes = null,Object? isImage = null,}) {
  return _then(_ChatAttachment(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,filename: null == filename ? _self.filename : filename // ignore: cast_nullable_to_non_nullable
as String,contentType: null == contentType ? _self.contentType : contentType // ignore: cast_nullable_to_non_nullable
as String,sizeBytes: null == sizeBytes ? _self.sizeBytes : sizeBytes // ignore: cast_nullable_to_non_nullable
as int,isImage: null == isImage ? _self.isImage : isImage // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}


/// @nodoc
mixin _$ChatMessage {

 String get id; String get conversationId; String? get senderId;@JsonKey(unknownEnumValue: ChatRole.unknown) ChatRole get senderRole; String get kind; String? get body; bool get bodyUnavailable; bool get deleted; ChatAttachment? get attachment; String? get clientMessageId; DateTime get createdAt;
/// Create a copy of ChatMessage
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ChatMessageCopyWith<ChatMessage> get copyWith => _$ChatMessageCopyWithImpl<ChatMessage>(this as ChatMessage, _$identity);

  /// Serializes this ChatMessage to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ChatMessage&&(identical(other.id, id) || other.id == id)&&(identical(other.conversationId, conversationId) || other.conversationId == conversationId)&&(identical(other.senderId, senderId) || other.senderId == senderId)&&(identical(other.senderRole, senderRole) || other.senderRole == senderRole)&&(identical(other.kind, kind) || other.kind == kind)&&(identical(other.body, body) || other.body == body)&&(identical(other.bodyUnavailable, bodyUnavailable) || other.bodyUnavailable == bodyUnavailable)&&(identical(other.deleted, deleted) || other.deleted == deleted)&&(identical(other.attachment, attachment) || other.attachment == attachment)&&(identical(other.clientMessageId, clientMessageId) || other.clientMessageId == clientMessageId)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,conversationId,senderId,senderRole,kind,body,bodyUnavailable,deleted,attachment,clientMessageId,createdAt);

@override
String toString() {
  return 'ChatMessage(id: $id, conversationId: $conversationId, senderId: $senderId, senderRole: $senderRole, kind: $kind, body: $body, bodyUnavailable: $bodyUnavailable, deleted: $deleted, attachment: $attachment, clientMessageId: $clientMessageId, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class $ChatMessageCopyWith<$Res>  {
  factory $ChatMessageCopyWith(ChatMessage value, $Res Function(ChatMessage) _then) = _$ChatMessageCopyWithImpl;
@useResult
$Res call({
 String id, String conversationId, String? senderId,@JsonKey(unknownEnumValue: ChatRole.unknown) ChatRole senderRole, String kind, String? body, bool bodyUnavailable, bool deleted, ChatAttachment? attachment, String? clientMessageId, DateTime createdAt
});


$ChatAttachmentCopyWith<$Res>? get attachment;

}
/// @nodoc
class _$ChatMessageCopyWithImpl<$Res>
    implements $ChatMessageCopyWith<$Res> {
  _$ChatMessageCopyWithImpl(this._self, this._then);

  final ChatMessage _self;
  final $Res Function(ChatMessage) _then;

/// Create a copy of ChatMessage
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? conversationId = null,Object? senderId = freezed,Object? senderRole = null,Object? kind = null,Object? body = freezed,Object? bodyUnavailable = null,Object? deleted = null,Object? attachment = freezed,Object? clientMessageId = freezed,Object? createdAt = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,conversationId: null == conversationId ? _self.conversationId : conversationId // ignore: cast_nullable_to_non_nullable
as String,senderId: freezed == senderId ? _self.senderId : senderId // ignore: cast_nullable_to_non_nullable
as String?,senderRole: null == senderRole ? _self.senderRole : senderRole // ignore: cast_nullable_to_non_nullable
as ChatRole,kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as String,body: freezed == body ? _self.body : body // ignore: cast_nullable_to_non_nullable
as String?,bodyUnavailable: null == bodyUnavailable ? _self.bodyUnavailable : bodyUnavailable // ignore: cast_nullable_to_non_nullable
as bool,deleted: null == deleted ? _self.deleted : deleted // ignore: cast_nullable_to_non_nullable
as bool,attachment: freezed == attachment ? _self.attachment : attachment // ignore: cast_nullable_to_non_nullable
as ChatAttachment?,clientMessageId: freezed == clientMessageId ? _self.clientMessageId : clientMessageId // ignore: cast_nullable_to_non_nullable
as String?,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}
/// Create a copy of ChatMessage
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ChatAttachmentCopyWith<$Res>? get attachment {
    if (_self.attachment == null) {
    return null;
  }

  return $ChatAttachmentCopyWith<$Res>(_self.attachment!, (value) {
    return _then(_self.copyWith(attachment: value));
  });
}
}


/// Adds pattern-matching-related methods to [ChatMessage].
extension ChatMessagePatterns on ChatMessage {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ChatMessage value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ChatMessage() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ChatMessage value)  $default,){
final _that = this;
switch (_that) {
case _ChatMessage():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ChatMessage value)?  $default,){
final _that = this;
switch (_that) {
case _ChatMessage() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String conversationId,  String? senderId, @JsonKey(unknownEnumValue: ChatRole.unknown)  ChatRole senderRole,  String kind,  String? body,  bool bodyUnavailable,  bool deleted,  ChatAttachment? attachment,  String? clientMessageId,  DateTime createdAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ChatMessage() when $default != null:
return $default(_that.id,_that.conversationId,_that.senderId,_that.senderRole,_that.kind,_that.body,_that.bodyUnavailable,_that.deleted,_that.attachment,_that.clientMessageId,_that.createdAt);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String conversationId,  String? senderId, @JsonKey(unknownEnumValue: ChatRole.unknown)  ChatRole senderRole,  String kind,  String? body,  bool bodyUnavailable,  bool deleted,  ChatAttachment? attachment,  String? clientMessageId,  DateTime createdAt)  $default,) {final _that = this;
switch (_that) {
case _ChatMessage():
return $default(_that.id,_that.conversationId,_that.senderId,_that.senderRole,_that.kind,_that.body,_that.bodyUnavailable,_that.deleted,_that.attachment,_that.clientMessageId,_that.createdAt);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String conversationId,  String? senderId, @JsonKey(unknownEnumValue: ChatRole.unknown)  ChatRole senderRole,  String kind,  String? body,  bool bodyUnavailable,  bool deleted,  ChatAttachment? attachment,  String? clientMessageId,  DateTime createdAt)?  $default,) {final _that = this;
switch (_that) {
case _ChatMessage() when $default != null:
return $default(_that.id,_that.conversationId,_that.senderId,_that.senderRole,_that.kind,_that.body,_that.bodyUnavailable,_that.deleted,_that.attachment,_that.clientMessageId,_that.createdAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _ChatMessage implements ChatMessage {
  const _ChatMessage({required this.id, required this.conversationId, this.senderId, @JsonKey(unknownEnumValue: ChatRole.unknown) required this.senderRole, required this.kind, this.body, this.bodyUnavailable = false, this.deleted = false, this.attachment, this.clientMessageId, required this.createdAt});
  factory _ChatMessage.fromJson(Map<String, dynamic> json) => _$ChatMessageFromJson(json);

@override final  String id;
@override final  String conversationId;
@override final  String? senderId;
@override@JsonKey(unknownEnumValue: ChatRole.unknown) final  ChatRole senderRole;
@override final  String kind;
@override final  String? body;
@override@JsonKey() final  bool bodyUnavailable;
@override@JsonKey() final  bool deleted;
@override final  ChatAttachment? attachment;
@override final  String? clientMessageId;
@override final  DateTime createdAt;

/// Create a copy of ChatMessage
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ChatMessageCopyWith<_ChatMessage> get copyWith => __$ChatMessageCopyWithImpl<_ChatMessage>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ChatMessageToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _ChatMessage&&(identical(other.id, id) || other.id == id)&&(identical(other.conversationId, conversationId) || other.conversationId == conversationId)&&(identical(other.senderId, senderId) || other.senderId == senderId)&&(identical(other.senderRole, senderRole) || other.senderRole == senderRole)&&(identical(other.kind, kind) || other.kind == kind)&&(identical(other.body, body) || other.body == body)&&(identical(other.bodyUnavailable, bodyUnavailable) || other.bodyUnavailable == bodyUnavailable)&&(identical(other.deleted, deleted) || other.deleted == deleted)&&(identical(other.attachment, attachment) || other.attachment == attachment)&&(identical(other.clientMessageId, clientMessageId) || other.clientMessageId == clientMessageId)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,conversationId,senderId,senderRole,kind,body,bodyUnavailable,deleted,attachment,clientMessageId,createdAt);

@override
String toString() {
  return 'ChatMessage(id: $id, conversationId: $conversationId, senderId: $senderId, senderRole: $senderRole, kind: $kind, body: $body, bodyUnavailable: $bodyUnavailable, deleted: $deleted, attachment: $attachment, clientMessageId: $clientMessageId, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class _$ChatMessageCopyWith<$Res> implements $ChatMessageCopyWith<$Res> {
  factory _$ChatMessageCopyWith(_ChatMessage value, $Res Function(_ChatMessage) _then) = __$ChatMessageCopyWithImpl;
@override @useResult
$Res call({
 String id, String conversationId, String? senderId,@JsonKey(unknownEnumValue: ChatRole.unknown) ChatRole senderRole, String kind, String? body, bool bodyUnavailable, bool deleted, ChatAttachment? attachment, String? clientMessageId, DateTime createdAt
});


@override $ChatAttachmentCopyWith<$Res>? get attachment;

}
/// @nodoc
class __$ChatMessageCopyWithImpl<$Res>
    implements _$ChatMessageCopyWith<$Res> {
  __$ChatMessageCopyWithImpl(this._self, this._then);

  final _ChatMessage _self;
  final $Res Function(_ChatMessage) _then;

/// Create a copy of ChatMessage
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? conversationId = null,Object? senderId = freezed,Object? senderRole = null,Object? kind = null,Object? body = freezed,Object? bodyUnavailable = null,Object? deleted = null,Object? attachment = freezed,Object? clientMessageId = freezed,Object? createdAt = null,}) {
  return _then(_ChatMessage(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,conversationId: null == conversationId ? _self.conversationId : conversationId // ignore: cast_nullable_to_non_nullable
as String,senderId: freezed == senderId ? _self.senderId : senderId // ignore: cast_nullable_to_non_nullable
as String?,senderRole: null == senderRole ? _self.senderRole : senderRole // ignore: cast_nullable_to_non_nullable
as ChatRole,kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as String,body: freezed == body ? _self.body : body // ignore: cast_nullable_to_non_nullable
as String?,bodyUnavailable: null == bodyUnavailable ? _self.bodyUnavailable : bodyUnavailable // ignore: cast_nullable_to_non_nullable
as bool,deleted: null == deleted ? _self.deleted : deleted // ignore: cast_nullable_to_non_nullable
as bool,attachment: freezed == attachment ? _self.attachment : attachment // ignore: cast_nullable_to_non_nullable
as ChatAttachment?,clientMessageId: freezed == clientMessageId ? _self.clientMessageId : clientMessageId // ignore: cast_nullable_to_non_nullable
as String?,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}

/// Create a copy of ChatMessage
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ChatAttachmentCopyWith<$Res>? get attachment {
    if (_self.attachment == null) {
    return null;
  }

  return $ChatAttachmentCopyWith<$Res>(_self.attachment!, (value) {
    return _then(_self.copyWith(attachment: value));
  });
}
}


/// @nodoc
mixin _$Conversation {

 String get id; ChatBooking get booking; String get status; bool get canSend; String? get readOnlyReason; DateTime? get closesAt;@JsonKey(unknownEnumValue: ChatRole.unknown) ChatRole get myRole; List<ChatParticipant> get participants; int get unreadCount; ChatMessage? get lastMessage; DateTime? get lastMessageAt; DateTime get createdAt;
/// Create a copy of Conversation
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ConversationCopyWith<Conversation> get copyWith => _$ConversationCopyWithImpl<Conversation>(this as Conversation, _$identity);

  /// Serializes this Conversation to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Conversation&&(identical(other.id, id) || other.id == id)&&(identical(other.booking, booking) || other.booking == booking)&&(identical(other.status, status) || other.status == status)&&(identical(other.canSend, canSend) || other.canSend == canSend)&&(identical(other.readOnlyReason, readOnlyReason) || other.readOnlyReason == readOnlyReason)&&(identical(other.closesAt, closesAt) || other.closesAt == closesAt)&&(identical(other.myRole, myRole) || other.myRole == myRole)&&const DeepCollectionEquality().equals(other.participants, participants)&&(identical(other.unreadCount, unreadCount) || other.unreadCount == unreadCount)&&(identical(other.lastMessage, lastMessage) || other.lastMessage == lastMessage)&&(identical(other.lastMessageAt, lastMessageAt) || other.lastMessageAt == lastMessageAt)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,booking,status,canSend,readOnlyReason,closesAt,myRole,const DeepCollectionEquality().hash(participants),unreadCount,lastMessage,lastMessageAt,createdAt);

@override
String toString() {
  return 'Conversation(id: $id, booking: $booking, status: $status, canSend: $canSend, readOnlyReason: $readOnlyReason, closesAt: $closesAt, myRole: $myRole, participants: $participants, unreadCount: $unreadCount, lastMessage: $lastMessage, lastMessageAt: $lastMessageAt, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class $ConversationCopyWith<$Res>  {
  factory $ConversationCopyWith(Conversation value, $Res Function(Conversation) _then) = _$ConversationCopyWithImpl;
@useResult
$Res call({
 String id, ChatBooking booking, String status, bool canSend, String? readOnlyReason, DateTime? closesAt,@JsonKey(unknownEnumValue: ChatRole.unknown) ChatRole myRole, List<ChatParticipant> participants, int unreadCount, ChatMessage? lastMessage, DateTime? lastMessageAt, DateTime createdAt
});


$ChatBookingCopyWith<$Res> get booking;$ChatMessageCopyWith<$Res>? get lastMessage;

}
/// @nodoc
class _$ConversationCopyWithImpl<$Res>
    implements $ConversationCopyWith<$Res> {
  _$ConversationCopyWithImpl(this._self, this._then);

  final Conversation _self;
  final $Res Function(Conversation) _then;

/// Create a copy of Conversation
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? booking = null,Object? status = null,Object? canSend = null,Object? readOnlyReason = freezed,Object? closesAt = freezed,Object? myRole = null,Object? participants = null,Object? unreadCount = null,Object? lastMessage = freezed,Object? lastMessageAt = freezed,Object? createdAt = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,booking: null == booking ? _self.booking : booking // ignore: cast_nullable_to_non_nullable
as ChatBooking,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as String,canSend: null == canSend ? _self.canSend : canSend // ignore: cast_nullable_to_non_nullable
as bool,readOnlyReason: freezed == readOnlyReason ? _self.readOnlyReason : readOnlyReason // ignore: cast_nullable_to_non_nullable
as String?,closesAt: freezed == closesAt ? _self.closesAt : closesAt // ignore: cast_nullable_to_non_nullable
as DateTime?,myRole: null == myRole ? _self.myRole : myRole // ignore: cast_nullable_to_non_nullable
as ChatRole,participants: null == participants ? _self.participants : participants // ignore: cast_nullable_to_non_nullable
as List<ChatParticipant>,unreadCount: null == unreadCount ? _self.unreadCount : unreadCount // ignore: cast_nullable_to_non_nullable
as int,lastMessage: freezed == lastMessage ? _self.lastMessage : lastMessage // ignore: cast_nullable_to_non_nullable
as ChatMessage?,lastMessageAt: freezed == lastMessageAt ? _self.lastMessageAt : lastMessageAt // ignore: cast_nullable_to_non_nullable
as DateTime?,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}
/// Create a copy of Conversation
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ChatBookingCopyWith<$Res> get booking {
  
  return $ChatBookingCopyWith<$Res>(_self.booking, (value) {
    return _then(_self.copyWith(booking: value));
  });
}/// Create a copy of Conversation
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ChatMessageCopyWith<$Res>? get lastMessage {
    if (_self.lastMessage == null) {
    return null;
  }

  return $ChatMessageCopyWith<$Res>(_self.lastMessage!, (value) {
    return _then(_self.copyWith(lastMessage: value));
  });
}
}


/// Adds pattern-matching-related methods to [Conversation].
extension ConversationPatterns on Conversation {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Conversation value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Conversation() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Conversation value)  $default,){
final _that = this;
switch (_that) {
case _Conversation():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Conversation value)?  $default,){
final _that = this;
switch (_that) {
case _Conversation() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  ChatBooking booking,  String status,  bool canSend,  String? readOnlyReason,  DateTime? closesAt, @JsonKey(unknownEnumValue: ChatRole.unknown)  ChatRole myRole,  List<ChatParticipant> participants,  int unreadCount,  ChatMessage? lastMessage,  DateTime? lastMessageAt,  DateTime createdAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Conversation() when $default != null:
return $default(_that.id,_that.booking,_that.status,_that.canSend,_that.readOnlyReason,_that.closesAt,_that.myRole,_that.participants,_that.unreadCount,_that.lastMessage,_that.lastMessageAt,_that.createdAt);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  ChatBooking booking,  String status,  bool canSend,  String? readOnlyReason,  DateTime? closesAt, @JsonKey(unknownEnumValue: ChatRole.unknown)  ChatRole myRole,  List<ChatParticipant> participants,  int unreadCount,  ChatMessage? lastMessage,  DateTime? lastMessageAt,  DateTime createdAt)  $default,) {final _that = this;
switch (_that) {
case _Conversation():
return $default(_that.id,_that.booking,_that.status,_that.canSend,_that.readOnlyReason,_that.closesAt,_that.myRole,_that.participants,_that.unreadCount,_that.lastMessage,_that.lastMessageAt,_that.createdAt);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  ChatBooking booking,  String status,  bool canSend,  String? readOnlyReason,  DateTime? closesAt, @JsonKey(unknownEnumValue: ChatRole.unknown)  ChatRole myRole,  List<ChatParticipant> participants,  int unreadCount,  ChatMessage? lastMessage,  DateTime? lastMessageAt,  DateTime createdAt)?  $default,) {final _that = this;
switch (_that) {
case _Conversation() when $default != null:
return $default(_that.id,_that.booking,_that.status,_that.canSend,_that.readOnlyReason,_that.closesAt,_that.myRole,_that.participants,_that.unreadCount,_that.lastMessage,_that.lastMessageAt,_that.createdAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _Conversation extends Conversation {
  const _Conversation({required this.id, required this.booking, required this.status, this.canSend = false, this.readOnlyReason, this.closesAt, @JsonKey(unknownEnumValue: ChatRole.unknown) required this.myRole, final  List<ChatParticipant> participants = const <ChatParticipant>[], this.unreadCount = 0, this.lastMessage, this.lastMessageAt, required this.createdAt}): _participants = participants,super._();
  factory _Conversation.fromJson(Map<String, dynamic> json) => _$ConversationFromJson(json);

@override final  String id;
@override final  ChatBooking booking;
@override final  String status;
@override@JsonKey() final  bool canSend;
@override final  String? readOnlyReason;
@override final  DateTime? closesAt;
@override@JsonKey(unknownEnumValue: ChatRole.unknown) final  ChatRole myRole;
 final  List<ChatParticipant> _participants;
@override@JsonKey() List<ChatParticipant> get participants {
  if (_participants is EqualUnmodifiableListView) return _participants;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_participants);
}

@override@JsonKey() final  int unreadCount;
@override final  ChatMessage? lastMessage;
@override final  DateTime? lastMessageAt;
@override final  DateTime createdAt;

/// Create a copy of Conversation
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ConversationCopyWith<_Conversation> get copyWith => __$ConversationCopyWithImpl<_Conversation>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ConversationToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _Conversation&&(identical(other.id, id) || other.id == id)&&(identical(other.booking, booking) || other.booking == booking)&&(identical(other.status, status) || other.status == status)&&(identical(other.canSend, canSend) || other.canSend == canSend)&&(identical(other.readOnlyReason, readOnlyReason) || other.readOnlyReason == readOnlyReason)&&(identical(other.closesAt, closesAt) || other.closesAt == closesAt)&&(identical(other.myRole, myRole) || other.myRole == myRole)&&const DeepCollectionEquality().equals(other._participants, _participants)&&(identical(other.unreadCount, unreadCount) || other.unreadCount == unreadCount)&&(identical(other.lastMessage, lastMessage) || other.lastMessage == lastMessage)&&(identical(other.lastMessageAt, lastMessageAt) || other.lastMessageAt == lastMessageAt)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,booking,status,canSend,readOnlyReason,closesAt,myRole,const DeepCollectionEquality().hash(_participants),unreadCount,lastMessage,lastMessageAt,createdAt);

@override
String toString() {
  return 'Conversation(id: $id, booking: $booking, status: $status, canSend: $canSend, readOnlyReason: $readOnlyReason, closesAt: $closesAt, myRole: $myRole, participants: $participants, unreadCount: $unreadCount, lastMessage: $lastMessage, lastMessageAt: $lastMessageAt, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class _$ConversationCopyWith<$Res> implements $ConversationCopyWith<$Res> {
  factory _$ConversationCopyWith(_Conversation value, $Res Function(_Conversation) _then) = __$ConversationCopyWithImpl;
@override @useResult
$Res call({
 String id, ChatBooking booking, String status, bool canSend, String? readOnlyReason, DateTime? closesAt,@JsonKey(unknownEnumValue: ChatRole.unknown) ChatRole myRole, List<ChatParticipant> participants, int unreadCount, ChatMessage? lastMessage, DateTime? lastMessageAt, DateTime createdAt
});


@override $ChatBookingCopyWith<$Res> get booking;@override $ChatMessageCopyWith<$Res>? get lastMessage;

}
/// @nodoc
class __$ConversationCopyWithImpl<$Res>
    implements _$ConversationCopyWith<$Res> {
  __$ConversationCopyWithImpl(this._self, this._then);

  final _Conversation _self;
  final $Res Function(_Conversation) _then;

/// Create a copy of Conversation
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? booking = null,Object? status = null,Object? canSend = null,Object? readOnlyReason = freezed,Object? closesAt = freezed,Object? myRole = null,Object? participants = null,Object? unreadCount = null,Object? lastMessage = freezed,Object? lastMessageAt = freezed,Object? createdAt = null,}) {
  return _then(_Conversation(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,booking: null == booking ? _self.booking : booking // ignore: cast_nullable_to_non_nullable
as ChatBooking,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as String,canSend: null == canSend ? _self.canSend : canSend // ignore: cast_nullable_to_non_nullable
as bool,readOnlyReason: freezed == readOnlyReason ? _self.readOnlyReason : readOnlyReason // ignore: cast_nullable_to_non_nullable
as String?,closesAt: freezed == closesAt ? _self.closesAt : closesAt // ignore: cast_nullable_to_non_nullable
as DateTime?,myRole: null == myRole ? _self.myRole : myRole // ignore: cast_nullable_to_non_nullable
as ChatRole,participants: null == participants ? _self._participants : participants // ignore: cast_nullable_to_non_nullable
as List<ChatParticipant>,unreadCount: null == unreadCount ? _self.unreadCount : unreadCount // ignore: cast_nullable_to_non_nullable
as int,lastMessage: freezed == lastMessage ? _self.lastMessage : lastMessage // ignore: cast_nullable_to_non_nullable
as ChatMessage?,lastMessageAt: freezed == lastMessageAt ? _self.lastMessageAt : lastMessageAt // ignore: cast_nullable_to_non_nullable
as DateTime?,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}

/// Create a copy of Conversation
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ChatBookingCopyWith<$Res> get booking {
  
  return $ChatBookingCopyWith<$Res>(_self.booking, (value) {
    return _then(_self.copyWith(booking: value));
  });
}/// Create a copy of Conversation
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ChatMessageCopyWith<$Res>? get lastMessage {
    if (_self.lastMessage == null) {
    return null;
  }

  return $ChatMessageCopyWith<$Res>(_self.lastMessage!, (value) {
    return _then(_self.copyWith(lastMessage: value));
  });
}
}


/// @nodoc
mixin _$MessagePage {

 List<ChatMessage> get items; bool get hasMore; String? get nextCursor;
/// Create a copy of MessagePage
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$MessagePageCopyWith<MessagePage> get copyWith => _$MessagePageCopyWithImpl<MessagePage>(this as MessagePage, _$identity);

  /// Serializes this MessagePage to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is MessagePage&&const DeepCollectionEquality().equals(other.items, items)&&(identical(other.hasMore, hasMore) || other.hasMore == hasMore)&&(identical(other.nextCursor, nextCursor) || other.nextCursor == nextCursor));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,const DeepCollectionEquality().hash(items),hasMore,nextCursor);

@override
String toString() {
  return 'MessagePage(items: $items, hasMore: $hasMore, nextCursor: $nextCursor)';
}


}

/// @nodoc
abstract mixin class $MessagePageCopyWith<$Res>  {
  factory $MessagePageCopyWith(MessagePage value, $Res Function(MessagePage) _then) = _$MessagePageCopyWithImpl;
@useResult
$Res call({
 List<ChatMessage> items, bool hasMore, String? nextCursor
});




}
/// @nodoc
class _$MessagePageCopyWithImpl<$Res>
    implements $MessagePageCopyWith<$Res> {
  _$MessagePageCopyWithImpl(this._self, this._then);

  final MessagePage _self;
  final $Res Function(MessagePage) _then;

/// Create a copy of MessagePage
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? items = null,Object? hasMore = null,Object? nextCursor = freezed,}) {
  return _then(_self.copyWith(
items: null == items ? _self.items : items // ignore: cast_nullable_to_non_nullable
as List<ChatMessage>,hasMore: null == hasMore ? _self.hasMore : hasMore // ignore: cast_nullable_to_non_nullable
as bool,nextCursor: freezed == nextCursor ? _self.nextCursor : nextCursor // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [MessagePage].
extension MessagePagePatterns on MessagePage {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _MessagePage value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _MessagePage() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _MessagePage value)  $default,){
final _that = this;
switch (_that) {
case _MessagePage():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _MessagePage value)?  $default,){
final _that = this;
switch (_that) {
case _MessagePage() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( List<ChatMessage> items,  bool hasMore,  String? nextCursor)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _MessagePage() when $default != null:
return $default(_that.items,_that.hasMore,_that.nextCursor);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( List<ChatMessage> items,  bool hasMore,  String? nextCursor)  $default,) {final _that = this;
switch (_that) {
case _MessagePage():
return $default(_that.items,_that.hasMore,_that.nextCursor);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( List<ChatMessage> items,  bool hasMore,  String? nextCursor)?  $default,) {final _that = this;
switch (_that) {
case _MessagePage() when $default != null:
return $default(_that.items,_that.hasMore,_that.nextCursor);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _MessagePage implements MessagePage {
  const _MessagePage({final  List<ChatMessage> items = const <ChatMessage>[], this.hasMore = false, this.nextCursor}): _items = items;
  factory _MessagePage.fromJson(Map<String, dynamic> json) => _$MessagePageFromJson(json);

 final  List<ChatMessage> _items;
@override@JsonKey() List<ChatMessage> get items {
  if (_items is EqualUnmodifiableListView) return _items;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_items);
}

@override@JsonKey() final  bool hasMore;
@override final  String? nextCursor;

/// Create a copy of MessagePage
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$MessagePageCopyWith<_MessagePage> get copyWith => __$MessagePageCopyWithImpl<_MessagePage>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$MessagePageToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _MessagePage&&const DeepCollectionEquality().equals(other._items, _items)&&(identical(other.hasMore, hasMore) || other.hasMore == hasMore)&&(identical(other.nextCursor, nextCursor) || other.nextCursor == nextCursor));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,const DeepCollectionEquality().hash(_items),hasMore,nextCursor);

@override
String toString() {
  return 'MessagePage(items: $items, hasMore: $hasMore, nextCursor: $nextCursor)';
}


}

/// @nodoc
abstract mixin class _$MessagePageCopyWith<$Res> implements $MessagePageCopyWith<$Res> {
  factory _$MessagePageCopyWith(_MessagePage value, $Res Function(_MessagePage) _then) = __$MessagePageCopyWithImpl;
@override @useResult
$Res call({
 List<ChatMessage> items, bool hasMore, String? nextCursor
});




}
/// @nodoc
class __$MessagePageCopyWithImpl<$Res>
    implements _$MessagePageCopyWith<$Res> {
  __$MessagePageCopyWithImpl(this._self, this._then);

  final _MessagePage _self;
  final $Res Function(_MessagePage) _then;

/// Create a copy of MessagePage
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? items = null,Object? hasMore = null,Object? nextCursor = freezed,}) {
  return _then(_MessagePage(
items: null == items ? _self._items : items // ignore: cast_nullable_to_non_nullable
as List<ChatMessage>,hasMore: null == hasMore ? _self.hasMore : hasMore // ignore: cast_nullable_to_non_nullable
as bool,nextCursor: freezed == nextCursor ? _self.nextCursor : nextCursor // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}


/// @nodoc
mixin _$ReadState {

 String get conversationId; String? get lastReadMessageId; int get unreadCount;
/// Create a copy of ReadState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ReadStateCopyWith<ReadState> get copyWith => _$ReadStateCopyWithImpl<ReadState>(this as ReadState, _$identity);

  /// Serializes this ReadState to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ReadState&&(identical(other.conversationId, conversationId) || other.conversationId == conversationId)&&(identical(other.lastReadMessageId, lastReadMessageId) || other.lastReadMessageId == lastReadMessageId)&&(identical(other.unreadCount, unreadCount) || other.unreadCount == unreadCount));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,conversationId,lastReadMessageId,unreadCount);

@override
String toString() {
  return 'ReadState(conversationId: $conversationId, lastReadMessageId: $lastReadMessageId, unreadCount: $unreadCount)';
}


}

/// @nodoc
abstract mixin class $ReadStateCopyWith<$Res>  {
  factory $ReadStateCopyWith(ReadState value, $Res Function(ReadState) _then) = _$ReadStateCopyWithImpl;
@useResult
$Res call({
 String conversationId, String? lastReadMessageId, int unreadCount
});




}
/// @nodoc
class _$ReadStateCopyWithImpl<$Res>
    implements $ReadStateCopyWith<$Res> {
  _$ReadStateCopyWithImpl(this._self, this._then);

  final ReadState _self;
  final $Res Function(ReadState) _then;

/// Create a copy of ReadState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? conversationId = null,Object? lastReadMessageId = freezed,Object? unreadCount = null,}) {
  return _then(_self.copyWith(
conversationId: null == conversationId ? _self.conversationId : conversationId // ignore: cast_nullable_to_non_nullable
as String,lastReadMessageId: freezed == lastReadMessageId ? _self.lastReadMessageId : lastReadMessageId // ignore: cast_nullable_to_non_nullable
as String?,unreadCount: null == unreadCount ? _self.unreadCount : unreadCount // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}


/// Adds pattern-matching-related methods to [ReadState].
extension ReadStatePatterns on ReadState {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ReadState value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ReadState() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ReadState value)  $default,){
final _that = this;
switch (_that) {
case _ReadState():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ReadState value)?  $default,){
final _that = this;
switch (_that) {
case _ReadState() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String conversationId,  String? lastReadMessageId,  int unreadCount)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ReadState() when $default != null:
return $default(_that.conversationId,_that.lastReadMessageId,_that.unreadCount);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String conversationId,  String? lastReadMessageId,  int unreadCount)  $default,) {final _that = this;
switch (_that) {
case _ReadState():
return $default(_that.conversationId,_that.lastReadMessageId,_that.unreadCount);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String conversationId,  String? lastReadMessageId,  int unreadCount)?  $default,) {final _that = this;
switch (_that) {
case _ReadState() when $default != null:
return $default(_that.conversationId,_that.lastReadMessageId,_that.unreadCount);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _ReadState implements ReadState {
  const _ReadState({required this.conversationId, this.lastReadMessageId, this.unreadCount = 0});
  factory _ReadState.fromJson(Map<String, dynamic> json) => _$ReadStateFromJson(json);

@override final  String conversationId;
@override final  String? lastReadMessageId;
@override@JsonKey() final  int unreadCount;

/// Create a copy of ReadState
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ReadStateCopyWith<_ReadState> get copyWith => __$ReadStateCopyWithImpl<_ReadState>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ReadStateToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _ReadState&&(identical(other.conversationId, conversationId) || other.conversationId == conversationId)&&(identical(other.lastReadMessageId, lastReadMessageId) || other.lastReadMessageId == lastReadMessageId)&&(identical(other.unreadCount, unreadCount) || other.unreadCount == unreadCount));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,conversationId,lastReadMessageId,unreadCount);

@override
String toString() {
  return 'ReadState(conversationId: $conversationId, lastReadMessageId: $lastReadMessageId, unreadCount: $unreadCount)';
}


}

/// @nodoc
abstract mixin class _$ReadStateCopyWith<$Res> implements $ReadStateCopyWith<$Res> {
  factory _$ReadStateCopyWith(_ReadState value, $Res Function(_ReadState) _then) = __$ReadStateCopyWithImpl;
@override @useResult
$Res call({
 String conversationId, String? lastReadMessageId, int unreadCount
});




}
/// @nodoc
class __$ReadStateCopyWithImpl<$Res>
    implements _$ReadStateCopyWith<$Res> {
  __$ReadStateCopyWithImpl(this._self, this._then);

  final _ReadState _self;
  final $Res Function(_ReadState) _then;

/// Create a copy of ReadState
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? conversationId = null,Object? lastReadMessageId = freezed,Object? unreadCount = null,}) {
  return _then(_ReadState(
conversationId: null == conversationId ? _self.conversationId : conversationId // ignore: cast_nullable_to_non_nullable
as String,lastReadMessageId: freezed == lastReadMessageId ? _self.lastReadMessageId : lastReadMessageId // ignore: cast_nullable_to_non_nullable
as String?,unreadCount: null == unreadCount ? _self.unreadCount : unreadCount // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}


/// @nodoc
mixin _$UnreadTotals {

 int get conversations; int get messages;
/// Create a copy of UnreadTotals
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$UnreadTotalsCopyWith<UnreadTotals> get copyWith => _$UnreadTotalsCopyWithImpl<UnreadTotals>(this as UnreadTotals, _$identity);

  /// Serializes this UnreadTotals to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is UnreadTotals&&(identical(other.conversations, conversations) || other.conversations == conversations)&&(identical(other.messages, messages) || other.messages == messages));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,conversations,messages);

@override
String toString() {
  return 'UnreadTotals(conversations: $conversations, messages: $messages)';
}


}

/// @nodoc
abstract mixin class $UnreadTotalsCopyWith<$Res>  {
  factory $UnreadTotalsCopyWith(UnreadTotals value, $Res Function(UnreadTotals) _then) = _$UnreadTotalsCopyWithImpl;
@useResult
$Res call({
 int conversations, int messages
});




}
/// @nodoc
class _$UnreadTotalsCopyWithImpl<$Res>
    implements $UnreadTotalsCopyWith<$Res> {
  _$UnreadTotalsCopyWithImpl(this._self, this._then);

  final UnreadTotals _self;
  final $Res Function(UnreadTotals) _then;

/// Create a copy of UnreadTotals
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? conversations = null,Object? messages = null,}) {
  return _then(_self.copyWith(
conversations: null == conversations ? _self.conversations : conversations // ignore: cast_nullable_to_non_nullable
as int,messages: null == messages ? _self.messages : messages // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}


/// Adds pattern-matching-related methods to [UnreadTotals].
extension UnreadTotalsPatterns on UnreadTotals {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _UnreadTotals value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _UnreadTotals() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _UnreadTotals value)  $default,){
final _that = this;
switch (_that) {
case _UnreadTotals():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _UnreadTotals value)?  $default,){
final _that = this;
switch (_that) {
case _UnreadTotals() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int conversations,  int messages)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _UnreadTotals() when $default != null:
return $default(_that.conversations,_that.messages);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int conversations,  int messages)  $default,) {final _that = this;
switch (_that) {
case _UnreadTotals():
return $default(_that.conversations,_that.messages);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int conversations,  int messages)?  $default,) {final _that = this;
switch (_that) {
case _UnreadTotals() when $default != null:
return $default(_that.conversations,_that.messages);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _UnreadTotals implements UnreadTotals {
  const _UnreadTotals({this.conversations = 0, this.messages = 0});
  factory _UnreadTotals.fromJson(Map<String, dynamic> json) => _$UnreadTotalsFromJson(json);

@override@JsonKey() final  int conversations;
@override@JsonKey() final  int messages;

/// Create a copy of UnreadTotals
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$UnreadTotalsCopyWith<_UnreadTotals> get copyWith => __$UnreadTotalsCopyWithImpl<_UnreadTotals>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$UnreadTotalsToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _UnreadTotals&&(identical(other.conversations, conversations) || other.conversations == conversations)&&(identical(other.messages, messages) || other.messages == messages));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,conversations,messages);

@override
String toString() {
  return 'UnreadTotals(conversations: $conversations, messages: $messages)';
}


}

/// @nodoc
abstract mixin class _$UnreadTotalsCopyWith<$Res> implements $UnreadTotalsCopyWith<$Res> {
  factory _$UnreadTotalsCopyWith(_UnreadTotals value, $Res Function(_UnreadTotals) _then) = __$UnreadTotalsCopyWithImpl;
@override @useResult
$Res call({
 int conversations, int messages
});




}
/// @nodoc
class __$UnreadTotalsCopyWithImpl<$Res>
    implements _$UnreadTotalsCopyWith<$Res> {
  __$UnreadTotalsCopyWithImpl(this._self, this._then);

  final _UnreadTotals _self;
  final $Res Function(_UnreadTotals) _then;

/// Create a copy of UnreadTotals
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? conversations = null,Object? messages = null,}) {
  return _then(_UnreadTotals(
conversations: null == conversations ? _self.conversations : conversations // ignore: cast_nullable_to_non_nullable
as int,messages: null == messages ? _self.messages : messages // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

// dart format on

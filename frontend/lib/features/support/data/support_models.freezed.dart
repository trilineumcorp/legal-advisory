// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'support_models.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$SupportTicket {

 String get id; String get reference;@JsonKey(unknownEnumValue: TicketCategory.unknown) TicketCategory get category; String get subject;@JsonKey(unknownEnumValue: TicketStatus.unknown) TicketStatus get status; String? get bookingId; bool get hasDispute; DateTime get createdAt; DateTime get lastActivityAt;
/// Create a copy of SupportTicket
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$SupportTicketCopyWith<SupportTicket> get copyWith => _$SupportTicketCopyWithImpl<SupportTicket>(this as SupportTicket, _$identity);

  /// Serializes this SupportTicket to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is SupportTicket&&(identical(other.id, id) || other.id == id)&&(identical(other.reference, reference) || other.reference == reference)&&(identical(other.category, category) || other.category == category)&&(identical(other.subject, subject) || other.subject == subject)&&(identical(other.status, status) || other.status == status)&&(identical(other.bookingId, bookingId) || other.bookingId == bookingId)&&(identical(other.hasDispute, hasDispute) || other.hasDispute == hasDispute)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.lastActivityAt, lastActivityAt) || other.lastActivityAt == lastActivityAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,reference,category,subject,status,bookingId,hasDispute,createdAt,lastActivityAt);

@override
String toString() {
  return 'SupportTicket(id: $id, reference: $reference, category: $category, subject: $subject, status: $status, bookingId: $bookingId, hasDispute: $hasDispute, createdAt: $createdAt, lastActivityAt: $lastActivityAt)';
}


}

/// @nodoc
abstract mixin class $SupportTicketCopyWith<$Res>  {
  factory $SupportTicketCopyWith(SupportTicket value, $Res Function(SupportTicket) _then) = _$SupportTicketCopyWithImpl;
@useResult
$Res call({
 String id, String reference,@JsonKey(unknownEnumValue: TicketCategory.unknown) TicketCategory category, String subject,@JsonKey(unknownEnumValue: TicketStatus.unknown) TicketStatus status, String? bookingId, bool hasDispute, DateTime createdAt, DateTime lastActivityAt
});




}
/// @nodoc
class _$SupportTicketCopyWithImpl<$Res>
    implements $SupportTicketCopyWith<$Res> {
  _$SupportTicketCopyWithImpl(this._self, this._then);

  final SupportTicket _self;
  final $Res Function(SupportTicket) _then;

/// Create a copy of SupportTicket
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? reference = null,Object? category = null,Object? subject = null,Object? status = null,Object? bookingId = freezed,Object? hasDispute = null,Object? createdAt = null,Object? lastActivityAt = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,reference: null == reference ? _self.reference : reference // ignore: cast_nullable_to_non_nullable
as String,category: null == category ? _self.category : category // ignore: cast_nullable_to_non_nullable
as TicketCategory,subject: null == subject ? _self.subject : subject // ignore: cast_nullable_to_non_nullable
as String,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as TicketStatus,bookingId: freezed == bookingId ? _self.bookingId : bookingId // ignore: cast_nullable_to_non_nullable
as String?,hasDispute: null == hasDispute ? _self.hasDispute : hasDispute // ignore: cast_nullable_to_non_nullable
as bool,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,lastActivityAt: null == lastActivityAt ? _self.lastActivityAt : lastActivityAt // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}

}


/// Adds pattern-matching-related methods to [SupportTicket].
extension SupportTicketPatterns on SupportTicket {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _SupportTicket value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _SupportTicket() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _SupportTicket value)  $default,){
final _that = this;
switch (_that) {
case _SupportTicket():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _SupportTicket value)?  $default,){
final _that = this;
switch (_that) {
case _SupportTicket() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String reference, @JsonKey(unknownEnumValue: TicketCategory.unknown)  TicketCategory category,  String subject, @JsonKey(unknownEnumValue: TicketStatus.unknown)  TicketStatus status,  String? bookingId,  bool hasDispute,  DateTime createdAt,  DateTime lastActivityAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _SupportTicket() when $default != null:
return $default(_that.id,_that.reference,_that.category,_that.subject,_that.status,_that.bookingId,_that.hasDispute,_that.createdAt,_that.lastActivityAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String reference, @JsonKey(unknownEnumValue: TicketCategory.unknown)  TicketCategory category,  String subject, @JsonKey(unknownEnumValue: TicketStatus.unknown)  TicketStatus status,  String? bookingId,  bool hasDispute,  DateTime createdAt,  DateTime lastActivityAt)  $default,) {final _that = this;
switch (_that) {
case _SupportTicket():
return $default(_that.id,_that.reference,_that.category,_that.subject,_that.status,_that.bookingId,_that.hasDispute,_that.createdAt,_that.lastActivityAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String reference, @JsonKey(unknownEnumValue: TicketCategory.unknown)  TicketCategory category,  String subject, @JsonKey(unknownEnumValue: TicketStatus.unknown)  TicketStatus status,  String? bookingId,  bool hasDispute,  DateTime createdAt,  DateTime lastActivityAt)?  $default,) {final _that = this;
switch (_that) {
case _SupportTicket() when $default != null:
return $default(_that.id,_that.reference,_that.category,_that.subject,_that.status,_that.bookingId,_that.hasDispute,_that.createdAt,_that.lastActivityAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _SupportTicket implements SupportTicket {
  const _SupportTicket({required this.id, required this.reference, @JsonKey(unknownEnumValue: TicketCategory.unknown) required this.category, required this.subject, @JsonKey(unknownEnumValue: TicketStatus.unknown) required this.status, this.bookingId, this.hasDispute = false, required this.createdAt, required this.lastActivityAt});
  factory _SupportTicket.fromJson(Map<String, dynamic> json) => _$SupportTicketFromJson(json);

@override final  String id;
@override final  String reference;
@override@JsonKey(unknownEnumValue: TicketCategory.unknown) final  TicketCategory category;
@override final  String subject;
@override@JsonKey(unknownEnumValue: TicketStatus.unknown) final  TicketStatus status;
@override final  String? bookingId;
@override@JsonKey() final  bool hasDispute;
@override final  DateTime createdAt;
@override final  DateTime lastActivityAt;

/// Create a copy of SupportTicket
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$SupportTicketCopyWith<_SupportTicket> get copyWith => __$SupportTicketCopyWithImpl<_SupportTicket>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$SupportTicketToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _SupportTicket&&(identical(other.id, id) || other.id == id)&&(identical(other.reference, reference) || other.reference == reference)&&(identical(other.category, category) || other.category == category)&&(identical(other.subject, subject) || other.subject == subject)&&(identical(other.status, status) || other.status == status)&&(identical(other.bookingId, bookingId) || other.bookingId == bookingId)&&(identical(other.hasDispute, hasDispute) || other.hasDispute == hasDispute)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.lastActivityAt, lastActivityAt) || other.lastActivityAt == lastActivityAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,reference,category,subject,status,bookingId,hasDispute,createdAt,lastActivityAt);

@override
String toString() {
  return 'SupportTicket(id: $id, reference: $reference, category: $category, subject: $subject, status: $status, bookingId: $bookingId, hasDispute: $hasDispute, createdAt: $createdAt, lastActivityAt: $lastActivityAt)';
}


}

/// @nodoc
abstract mixin class _$SupportTicketCopyWith<$Res> implements $SupportTicketCopyWith<$Res> {
  factory _$SupportTicketCopyWith(_SupportTicket value, $Res Function(_SupportTicket) _then) = __$SupportTicketCopyWithImpl;
@override @useResult
$Res call({
 String id, String reference,@JsonKey(unknownEnumValue: TicketCategory.unknown) TicketCategory category, String subject,@JsonKey(unknownEnumValue: TicketStatus.unknown) TicketStatus status, String? bookingId, bool hasDispute, DateTime createdAt, DateTime lastActivityAt
});




}
/// @nodoc
class __$SupportTicketCopyWithImpl<$Res>
    implements _$SupportTicketCopyWith<$Res> {
  __$SupportTicketCopyWithImpl(this._self, this._then);

  final _SupportTicket _self;
  final $Res Function(_SupportTicket) _then;

/// Create a copy of SupportTicket
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? reference = null,Object? category = null,Object? subject = null,Object? status = null,Object? bookingId = freezed,Object? hasDispute = null,Object? createdAt = null,Object? lastActivityAt = null,}) {
  return _then(_SupportTicket(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,reference: null == reference ? _self.reference : reference // ignore: cast_nullable_to_non_nullable
as String,category: null == category ? _self.category : category // ignore: cast_nullable_to_non_nullable
as TicketCategory,subject: null == subject ? _self.subject : subject // ignore: cast_nullable_to_non_nullable
as String,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as TicketStatus,bookingId: freezed == bookingId ? _self.bookingId : bookingId // ignore: cast_nullable_to_non_nullable
as String?,hasDispute: null == hasDispute ? _self.hasDispute : hasDispute // ignore: cast_nullable_to_non_nullable
as bool,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,lastActivityAt: null == lastActivityAt ? _self.lastActivityAt : lastActivityAt // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}


}


/// @nodoc
mixin _$TicketAttachment {

 String get id; String get filename; String get contentType; int get sizeBytes; String get status;
/// Create a copy of TicketAttachment
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$TicketAttachmentCopyWith<TicketAttachment> get copyWith => _$TicketAttachmentCopyWithImpl<TicketAttachment>(this as TicketAttachment, _$identity);

  /// Serializes this TicketAttachment to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is TicketAttachment&&(identical(other.id, id) || other.id == id)&&(identical(other.filename, filename) || other.filename == filename)&&(identical(other.contentType, contentType) || other.contentType == contentType)&&(identical(other.sizeBytes, sizeBytes) || other.sizeBytes == sizeBytes)&&(identical(other.status, status) || other.status == status));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,filename,contentType,sizeBytes,status);

@override
String toString() {
  return 'TicketAttachment(id: $id, filename: $filename, contentType: $contentType, sizeBytes: $sizeBytes, status: $status)';
}


}

/// @nodoc
abstract mixin class $TicketAttachmentCopyWith<$Res>  {
  factory $TicketAttachmentCopyWith(TicketAttachment value, $Res Function(TicketAttachment) _then) = _$TicketAttachmentCopyWithImpl;
@useResult
$Res call({
 String id, String filename, String contentType, int sizeBytes, String status
});




}
/// @nodoc
class _$TicketAttachmentCopyWithImpl<$Res>
    implements $TicketAttachmentCopyWith<$Res> {
  _$TicketAttachmentCopyWithImpl(this._self, this._then);

  final TicketAttachment _self;
  final $Res Function(TicketAttachment) _then;

/// Create a copy of TicketAttachment
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? filename = null,Object? contentType = null,Object? sizeBytes = null,Object? status = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,filename: null == filename ? _self.filename : filename // ignore: cast_nullable_to_non_nullable
as String,contentType: null == contentType ? _self.contentType : contentType // ignore: cast_nullable_to_non_nullable
as String,sizeBytes: null == sizeBytes ? _self.sizeBytes : sizeBytes // ignore: cast_nullable_to_non_nullable
as int,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [TicketAttachment].
extension TicketAttachmentPatterns on TicketAttachment {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _TicketAttachment value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _TicketAttachment() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _TicketAttachment value)  $default,){
final _that = this;
switch (_that) {
case _TicketAttachment():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _TicketAttachment value)?  $default,){
final _that = this;
switch (_that) {
case _TicketAttachment() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String filename,  String contentType,  int sizeBytes,  String status)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _TicketAttachment() when $default != null:
return $default(_that.id,_that.filename,_that.contentType,_that.sizeBytes,_that.status);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String filename,  String contentType,  int sizeBytes,  String status)  $default,) {final _that = this;
switch (_that) {
case _TicketAttachment():
return $default(_that.id,_that.filename,_that.contentType,_that.sizeBytes,_that.status);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String filename,  String contentType,  int sizeBytes,  String status)?  $default,) {final _that = this;
switch (_that) {
case _TicketAttachment() when $default != null:
return $default(_that.id,_that.filename,_that.contentType,_that.sizeBytes,_that.status);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _TicketAttachment implements TicketAttachment {
  const _TicketAttachment({required this.id, required this.filename, required this.contentType, required this.sizeBytes, required this.status});
  factory _TicketAttachment.fromJson(Map<String, dynamic> json) => _$TicketAttachmentFromJson(json);

@override final  String id;
@override final  String filename;
@override final  String contentType;
@override final  int sizeBytes;
@override final  String status;

/// Create a copy of TicketAttachment
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$TicketAttachmentCopyWith<_TicketAttachment> get copyWith => __$TicketAttachmentCopyWithImpl<_TicketAttachment>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$TicketAttachmentToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _TicketAttachment&&(identical(other.id, id) || other.id == id)&&(identical(other.filename, filename) || other.filename == filename)&&(identical(other.contentType, contentType) || other.contentType == contentType)&&(identical(other.sizeBytes, sizeBytes) || other.sizeBytes == sizeBytes)&&(identical(other.status, status) || other.status == status));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,filename,contentType,sizeBytes,status);

@override
String toString() {
  return 'TicketAttachment(id: $id, filename: $filename, contentType: $contentType, sizeBytes: $sizeBytes, status: $status)';
}


}

/// @nodoc
abstract mixin class _$TicketAttachmentCopyWith<$Res> implements $TicketAttachmentCopyWith<$Res> {
  factory _$TicketAttachmentCopyWith(_TicketAttachment value, $Res Function(_TicketAttachment) _then) = __$TicketAttachmentCopyWithImpl;
@override @useResult
$Res call({
 String id, String filename, String contentType, int sizeBytes, String status
});




}
/// @nodoc
class __$TicketAttachmentCopyWithImpl<$Res>
    implements _$TicketAttachmentCopyWith<$Res> {
  __$TicketAttachmentCopyWithImpl(this._self, this._then);

  final _TicketAttachment _self;
  final $Res Function(_TicketAttachment) _then;

/// Create a copy of TicketAttachment
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? filename = null,Object? contentType = null,Object? sizeBytes = null,Object? status = null,}) {
  return _then(_TicketAttachment(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,filename: null == filename ? _self.filename : filename // ignore: cast_nullable_to_non_nullable
as String,contentType: null == contentType ? _self.contentType : contentType // ignore: cast_nullable_to_non_nullable
as String,sizeBytes: null == sizeBytes ? _self.sizeBytes : sizeBytes // ignore: cast_nullable_to_non_nullable
as int,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}


/// @nodoc
mixin _$TicketMessage {

 String get id;@JsonKey(unknownEnumValue: AuthorType.unknown) AuthorType get authorType; String get authorName; String get body; List<TicketAttachment> get attachments; DateTime get createdAt;
/// Create a copy of TicketMessage
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$TicketMessageCopyWith<TicketMessage> get copyWith => _$TicketMessageCopyWithImpl<TicketMessage>(this as TicketMessage, _$identity);

  /// Serializes this TicketMessage to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is TicketMessage&&(identical(other.id, id) || other.id == id)&&(identical(other.authorType, authorType) || other.authorType == authorType)&&(identical(other.authorName, authorName) || other.authorName == authorName)&&(identical(other.body, body) || other.body == body)&&const DeepCollectionEquality().equals(other.attachments, attachments)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,authorType,authorName,body,const DeepCollectionEquality().hash(attachments),createdAt);

@override
String toString() {
  return 'TicketMessage(id: $id, authorType: $authorType, authorName: $authorName, body: $body, attachments: $attachments, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class $TicketMessageCopyWith<$Res>  {
  factory $TicketMessageCopyWith(TicketMessage value, $Res Function(TicketMessage) _then) = _$TicketMessageCopyWithImpl;
@useResult
$Res call({
 String id,@JsonKey(unknownEnumValue: AuthorType.unknown) AuthorType authorType, String authorName, String body, List<TicketAttachment> attachments, DateTime createdAt
});




}
/// @nodoc
class _$TicketMessageCopyWithImpl<$Res>
    implements $TicketMessageCopyWith<$Res> {
  _$TicketMessageCopyWithImpl(this._self, this._then);

  final TicketMessage _self;
  final $Res Function(TicketMessage) _then;

/// Create a copy of TicketMessage
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? authorType = null,Object? authorName = null,Object? body = null,Object? attachments = null,Object? createdAt = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,authorType: null == authorType ? _self.authorType : authorType // ignore: cast_nullable_to_non_nullable
as AuthorType,authorName: null == authorName ? _self.authorName : authorName // ignore: cast_nullable_to_non_nullable
as String,body: null == body ? _self.body : body // ignore: cast_nullable_to_non_nullable
as String,attachments: null == attachments ? _self.attachments : attachments // ignore: cast_nullable_to_non_nullable
as List<TicketAttachment>,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}

}


/// Adds pattern-matching-related methods to [TicketMessage].
extension TicketMessagePatterns on TicketMessage {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _TicketMessage value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _TicketMessage() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _TicketMessage value)  $default,){
final _that = this;
switch (_that) {
case _TicketMessage():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _TicketMessage value)?  $default,){
final _that = this;
switch (_that) {
case _TicketMessage() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id, @JsonKey(unknownEnumValue: AuthorType.unknown)  AuthorType authorType,  String authorName,  String body,  List<TicketAttachment> attachments,  DateTime createdAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _TicketMessage() when $default != null:
return $default(_that.id,_that.authorType,_that.authorName,_that.body,_that.attachments,_that.createdAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id, @JsonKey(unknownEnumValue: AuthorType.unknown)  AuthorType authorType,  String authorName,  String body,  List<TicketAttachment> attachments,  DateTime createdAt)  $default,) {final _that = this;
switch (_that) {
case _TicketMessage():
return $default(_that.id,_that.authorType,_that.authorName,_that.body,_that.attachments,_that.createdAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id, @JsonKey(unknownEnumValue: AuthorType.unknown)  AuthorType authorType,  String authorName,  String body,  List<TicketAttachment> attachments,  DateTime createdAt)?  $default,) {final _that = this;
switch (_that) {
case _TicketMessage() when $default != null:
return $default(_that.id,_that.authorType,_that.authorName,_that.body,_that.attachments,_that.createdAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _TicketMessage implements TicketMessage {
  const _TicketMessage({required this.id, @JsonKey(unknownEnumValue: AuthorType.unknown) required this.authorType, required this.authorName, this.body = '', final  List<TicketAttachment> attachments = const <TicketAttachment>[], required this.createdAt}): _attachments = attachments;
  factory _TicketMessage.fromJson(Map<String, dynamic> json) => _$TicketMessageFromJson(json);

@override final  String id;
@override@JsonKey(unknownEnumValue: AuthorType.unknown) final  AuthorType authorType;
@override final  String authorName;
@override@JsonKey() final  String body;
 final  List<TicketAttachment> _attachments;
@override@JsonKey() List<TicketAttachment> get attachments {
  if (_attachments is EqualUnmodifiableListView) return _attachments;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_attachments);
}

@override final  DateTime createdAt;

/// Create a copy of TicketMessage
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$TicketMessageCopyWith<_TicketMessage> get copyWith => __$TicketMessageCopyWithImpl<_TicketMessage>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$TicketMessageToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _TicketMessage&&(identical(other.id, id) || other.id == id)&&(identical(other.authorType, authorType) || other.authorType == authorType)&&(identical(other.authorName, authorName) || other.authorName == authorName)&&(identical(other.body, body) || other.body == body)&&const DeepCollectionEquality().equals(other._attachments, _attachments)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,authorType,authorName,body,const DeepCollectionEquality().hash(_attachments),createdAt);

@override
String toString() {
  return 'TicketMessage(id: $id, authorType: $authorType, authorName: $authorName, body: $body, attachments: $attachments, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class _$TicketMessageCopyWith<$Res> implements $TicketMessageCopyWith<$Res> {
  factory _$TicketMessageCopyWith(_TicketMessage value, $Res Function(_TicketMessage) _then) = __$TicketMessageCopyWithImpl;
@override @useResult
$Res call({
 String id,@JsonKey(unknownEnumValue: AuthorType.unknown) AuthorType authorType, String authorName, String body, List<TicketAttachment> attachments, DateTime createdAt
});




}
/// @nodoc
class __$TicketMessageCopyWithImpl<$Res>
    implements _$TicketMessageCopyWith<$Res> {
  __$TicketMessageCopyWithImpl(this._self, this._then);

  final _TicketMessage _self;
  final $Res Function(_TicketMessage) _then;

/// Create a copy of TicketMessage
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? authorType = null,Object? authorName = null,Object? body = null,Object? attachments = null,Object? createdAt = null,}) {
  return _then(_TicketMessage(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,authorType: null == authorType ? _self.authorType : authorType // ignore: cast_nullable_to_non_nullable
as AuthorType,authorName: null == authorName ? _self.authorName : authorName // ignore: cast_nullable_to_non_nullable
as String,body: null == body ? _self.body : body // ignore: cast_nullable_to_non_nullable
as String,attachments: null == attachments ? _self._attachments : attachments // ignore: cast_nullable_to_non_nullable
as List<TicketAttachment>,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}


}


/// @nodoc
mixin _$TicketEvent {

 String get id; String get actorType; String get actorName; String get action; String? get from; String? get to; DateTime get createdAt;
/// Create a copy of TicketEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$TicketEventCopyWith<TicketEvent> get copyWith => _$TicketEventCopyWithImpl<TicketEvent>(this as TicketEvent, _$identity);

  /// Serializes this TicketEvent to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is TicketEvent&&(identical(other.id, id) || other.id == id)&&(identical(other.actorType, actorType) || other.actorType == actorType)&&(identical(other.actorName, actorName) || other.actorName == actorName)&&(identical(other.action, action) || other.action == action)&&(identical(other.from, from) || other.from == from)&&(identical(other.to, to) || other.to == to)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,actorType,actorName,action,from,to,createdAt);

@override
String toString() {
  return 'TicketEvent(id: $id, actorType: $actorType, actorName: $actorName, action: $action, from: $from, to: $to, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class $TicketEventCopyWith<$Res>  {
  factory $TicketEventCopyWith(TicketEvent value, $Res Function(TicketEvent) _then) = _$TicketEventCopyWithImpl;
@useResult
$Res call({
 String id, String actorType, String actorName, String action, String? from, String? to, DateTime createdAt
});




}
/// @nodoc
class _$TicketEventCopyWithImpl<$Res>
    implements $TicketEventCopyWith<$Res> {
  _$TicketEventCopyWithImpl(this._self, this._then);

  final TicketEvent _self;
  final $Res Function(TicketEvent) _then;

/// Create a copy of TicketEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? actorType = null,Object? actorName = null,Object? action = null,Object? from = freezed,Object? to = freezed,Object? createdAt = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,actorType: null == actorType ? _self.actorType : actorType // ignore: cast_nullable_to_non_nullable
as String,actorName: null == actorName ? _self.actorName : actorName // ignore: cast_nullable_to_non_nullable
as String,action: null == action ? _self.action : action // ignore: cast_nullable_to_non_nullable
as String,from: freezed == from ? _self.from : from // ignore: cast_nullable_to_non_nullable
as String?,to: freezed == to ? _self.to : to // ignore: cast_nullable_to_non_nullable
as String?,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}

}


/// Adds pattern-matching-related methods to [TicketEvent].
extension TicketEventPatterns on TicketEvent {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _TicketEvent value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _TicketEvent() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _TicketEvent value)  $default,){
final _that = this;
switch (_that) {
case _TicketEvent():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _TicketEvent value)?  $default,){
final _that = this;
switch (_that) {
case _TicketEvent() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String actorType,  String actorName,  String action,  String? from,  String? to,  DateTime createdAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _TicketEvent() when $default != null:
return $default(_that.id,_that.actorType,_that.actorName,_that.action,_that.from,_that.to,_that.createdAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String actorType,  String actorName,  String action,  String? from,  String? to,  DateTime createdAt)  $default,) {final _that = this;
switch (_that) {
case _TicketEvent():
return $default(_that.id,_that.actorType,_that.actorName,_that.action,_that.from,_that.to,_that.createdAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String actorType,  String actorName,  String action,  String? from,  String? to,  DateTime createdAt)?  $default,) {final _that = this;
switch (_that) {
case _TicketEvent() when $default != null:
return $default(_that.id,_that.actorType,_that.actorName,_that.action,_that.from,_that.to,_that.createdAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _TicketEvent implements TicketEvent {
  const _TicketEvent({required this.id, required this.actorType, required this.actorName, required this.action, this.from, this.to, required this.createdAt});
  factory _TicketEvent.fromJson(Map<String, dynamic> json) => _$TicketEventFromJson(json);

@override final  String id;
@override final  String actorType;
@override final  String actorName;
@override final  String action;
@override final  String? from;
@override final  String? to;
@override final  DateTime createdAt;

/// Create a copy of TicketEvent
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$TicketEventCopyWith<_TicketEvent> get copyWith => __$TicketEventCopyWithImpl<_TicketEvent>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$TicketEventToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _TicketEvent&&(identical(other.id, id) || other.id == id)&&(identical(other.actorType, actorType) || other.actorType == actorType)&&(identical(other.actorName, actorName) || other.actorName == actorName)&&(identical(other.action, action) || other.action == action)&&(identical(other.from, from) || other.from == from)&&(identical(other.to, to) || other.to == to)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,actorType,actorName,action,from,to,createdAt);

@override
String toString() {
  return 'TicketEvent(id: $id, actorType: $actorType, actorName: $actorName, action: $action, from: $from, to: $to, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class _$TicketEventCopyWith<$Res> implements $TicketEventCopyWith<$Res> {
  factory _$TicketEventCopyWith(_TicketEvent value, $Res Function(_TicketEvent) _then) = __$TicketEventCopyWithImpl;
@override @useResult
$Res call({
 String id, String actorType, String actorName, String action, String? from, String? to, DateTime createdAt
});




}
/// @nodoc
class __$TicketEventCopyWithImpl<$Res>
    implements _$TicketEventCopyWith<$Res> {
  __$TicketEventCopyWithImpl(this._self, this._then);

  final _TicketEvent _self;
  final $Res Function(_TicketEvent) _then;

/// Create a copy of TicketEvent
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? actorType = null,Object? actorName = null,Object? action = null,Object? from = freezed,Object? to = freezed,Object? createdAt = null,}) {
  return _then(_TicketEvent(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,actorType: null == actorType ? _self.actorType : actorType // ignore: cast_nullable_to_non_nullable
as String,actorName: null == actorName ? _self.actorName : actorName // ignore: cast_nullable_to_non_nullable
as String,action: null == action ? _self.action : action // ignore: cast_nullable_to_non_nullable
as String,from: freezed == from ? _self.from : from // ignore: cast_nullable_to_non_nullable
as String?,to: freezed == to ? _self.to : to // ignore: cast_nullable_to_non_nullable
as String?,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}


}


/// @nodoc
mixin _$Dispute {

 String get id; String get bookingId; String? get ticketId;@JsonKey(unknownEnumValue: DisputeReason.unknown) DisputeReason get reason; String get description;@JsonKey(unknownEnumValue: RequestedOutcome.unknown) RequestedOutcome get requestedOutcome;@JsonKey(unknownEnumValue: DisputeStatus.unknown) DisputeStatus get status; String? get lawyerResponse; bool get lawyerResponded; DateTime? get lawyerRespondedAt;@JsonKey(unknownEnumValue: DisputeOutcome.unknown) DisputeOutcome? get outcome; int get refundAmount; String? get resolution; DateTime get createdAt; DateTime? get decidedAt;
/// Create a copy of Dispute
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$DisputeCopyWith<Dispute> get copyWith => _$DisputeCopyWithImpl<Dispute>(this as Dispute, _$identity);

  /// Serializes this Dispute to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Dispute&&(identical(other.id, id) || other.id == id)&&(identical(other.bookingId, bookingId) || other.bookingId == bookingId)&&(identical(other.ticketId, ticketId) || other.ticketId == ticketId)&&(identical(other.reason, reason) || other.reason == reason)&&(identical(other.description, description) || other.description == description)&&(identical(other.requestedOutcome, requestedOutcome) || other.requestedOutcome == requestedOutcome)&&(identical(other.status, status) || other.status == status)&&(identical(other.lawyerResponse, lawyerResponse) || other.lawyerResponse == lawyerResponse)&&(identical(other.lawyerResponded, lawyerResponded) || other.lawyerResponded == lawyerResponded)&&(identical(other.lawyerRespondedAt, lawyerRespondedAt) || other.lawyerRespondedAt == lawyerRespondedAt)&&(identical(other.outcome, outcome) || other.outcome == outcome)&&(identical(other.refundAmount, refundAmount) || other.refundAmount == refundAmount)&&(identical(other.resolution, resolution) || other.resolution == resolution)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.decidedAt, decidedAt) || other.decidedAt == decidedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,bookingId,ticketId,reason,description,requestedOutcome,status,lawyerResponse,lawyerResponded,lawyerRespondedAt,outcome,refundAmount,resolution,createdAt,decidedAt);

@override
String toString() {
  return 'Dispute(id: $id, bookingId: $bookingId, ticketId: $ticketId, reason: $reason, description: $description, requestedOutcome: $requestedOutcome, status: $status, lawyerResponse: $lawyerResponse, lawyerResponded: $lawyerResponded, lawyerRespondedAt: $lawyerRespondedAt, outcome: $outcome, refundAmount: $refundAmount, resolution: $resolution, createdAt: $createdAt, decidedAt: $decidedAt)';
}


}

/// @nodoc
abstract mixin class $DisputeCopyWith<$Res>  {
  factory $DisputeCopyWith(Dispute value, $Res Function(Dispute) _then) = _$DisputeCopyWithImpl;
@useResult
$Res call({
 String id, String bookingId, String? ticketId,@JsonKey(unknownEnumValue: DisputeReason.unknown) DisputeReason reason, String description,@JsonKey(unknownEnumValue: RequestedOutcome.unknown) RequestedOutcome requestedOutcome,@JsonKey(unknownEnumValue: DisputeStatus.unknown) DisputeStatus status, String? lawyerResponse, bool lawyerResponded, DateTime? lawyerRespondedAt,@JsonKey(unknownEnumValue: DisputeOutcome.unknown) DisputeOutcome? outcome, int refundAmount, String? resolution, DateTime createdAt, DateTime? decidedAt
});




}
/// @nodoc
class _$DisputeCopyWithImpl<$Res>
    implements $DisputeCopyWith<$Res> {
  _$DisputeCopyWithImpl(this._self, this._then);

  final Dispute _self;
  final $Res Function(Dispute) _then;

/// Create a copy of Dispute
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? bookingId = null,Object? ticketId = freezed,Object? reason = null,Object? description = null,Object? requestedOutcome = null,Object? status = null,Object? lawyerResponse = freezed,Object? lawyerResponded = null,Object? lawyerRespondedAt = freezed,Object? outcome = freezed,Object? refundAmount = null,Object? resolution = freezed,Object? createdAt = null,Object? decidedAt = freezed,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,bookingId: null == bookingId ? _self.bookingId : bookingId // ignore: cast_nullable_to_non_nullable
as String,ticketId: freezed == ticketId ? _self.ticketId : ticketId // ignore: cast_nullable_to_non_nullable
as String?,reason: null == reason ? _self.reason : reason // ignore: cast_nullable_to_non_nullable
as DisputeReason,description: null == description ? _self.description : description // ignore: cast_nullable_to_non_nullable
as String,requestedOutcome: null == requestedOutcome ? _self.requestedOutcome : requestedOutcome // ignore: cast_nullable_to_non_nullable
as RequestedOutcome,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as DisputeStatus,lawyerResponse: freezed == lawyerResponse ? _self.lawyerResponse : lawyerResponse // ignore: cast_nullable_to_non_nullable
as String?,lawyerResponded: null == lawyerResponded ? _self.lawyerResponded : lawyerResponded // ignore: cast_nullable_to_non_nullable
as bool,lawyerRespondedAt: freezed == lawyerRespondedAt ? _self.lawyerRespondedAt : lawyerRespondedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,outcome: freezed == outcome ? _self.outcome : outcome // ignore: cast_nullable_to_non_nullable
as DisputeOutcome?,refundAmount: null == refundAmount ? _self.refundAmount : refundAmount // ignore: cast_nullable_to_non_nullable
as int,resolution: freezed == resolution ? _self.resolution : resolution // ignore: cast_nullable_to_non_nullable
as String?,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,decidedAt: freezed == decidedAt ? _self.decidedAt : decidedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}

}


/// Adds pattern-matching-related methods to [Dispute].
extension DisputePatterns on Dispute {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Dispute value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Dispute() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Dispute value)  $default,){
final _that = this;
switch (_that) {
case _Dispute():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Dispute value)?  $default,){
final _that = this;
switch (_that) {
case _Dispute() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String bookingId,  String? ticketId, @JsonKey(unknownEnumValue: DisputeReason.unknown)  DisputeReason reason,  String description, @JsonKey(unknownEnumValue: RequestedOutcome.unknown)  RequestedOutcome requestedOutcome, @JsonKey(unknownEnumValue: DisputeStatus.unknown)  DisputeStatus status,  String? lawyerResponse,  bool lawyerResponded,  DateTime? lawyerRespondedAt, @JsonKey(unknownEnumValue: DisputeOutcome.unknown)  DisputeOutcome? outcome,  int refundAmount,  String? resolution,  DateTime createdAt,  DateTime? decidedAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Dispute() when $default != null:
return $default(_that.id,_that.bookingId,_that.ticketId,_that.reason,_that.description,_that.requestedOutcome,_that.status,_that.lawyerResponse,_that.lawyerResponded,_that.lawyerRespondedAt,_that.outcome,_that.refundAmount,_that.resolution,_that.createdAt,_that.decidedAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String bookingId,  String? ticketId, @JsonKey(unknownEnumValue: DisputeReason.unknown)  DisputeReason reason,  String description, @JsonKey(unknownEnumValue: RequestedOutcome.unknown)  RequestedOutcome requestedOutcome, @JsonKey(unknownEnumValue: DisputeStatus.unknown)  DisputeStatus status,  String? lawyerResponse,  bool lawyerResponded,  DateTime? lawyerRespondedAt, @JsonKey(unknownEnumValue: DisputeOutcome.unknown)  DisputeOutcome? outcome,  int refundAmount,  String? resolution,  DateTime createdAt,  DateTime? decidedAt)  $default,) {final _that = this;
switch (_that) {
case _Dispute():
return $default(_that.id,_that.bookingId,_that.ticketId,_that.reason,_that.description,_that.requestedOutcome,_that.status,_that.lawyerResponse,_that.lawyerResponded,_that.lawyerRespondedAt,_that.outcome,_that.refundAmount,_that.resolution,_that.createdAt,_that.decidedAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String bookingId,  String? ticketId, @JsonKey(unknownEnumValue: DisputeReason.unknown)  DisputeReason reason,  String description, @JsonKey(unknownEnumValue: RequestedOutcome.unknown)  RequestedOutcome requestedOutcome, @JsonKey(unknownEnumValue: DisputeStatus.unknown)  DisputeStatus status,  String? lawyerResponse,  bool lawyerResponded,  DateTime? lawyerRespondedAt, @JsonKey(unknownEnumValue: DisputeOutcome.unknown)  DisputeOutcome? outcome,  int refundAmount,  String? resolution,  DateTime createdAt,  DateTime? decidedAt)?  $default,) {final _that = this;
switch (_that) {
case _Dispute() when $default != null:
return $default(_that.id,_that.bookingId,_that.ticketId,_that.reason,_that.description,_that.requestedOutcome,_that.status,_that.lawyerResponse,_that.lawyerResponded,_that.lawyerRespondedAt,_that.outcome,_that.refundAmount,_that.resolution,_that.createdAt,_that.decidedAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _Dispute implements Dispute {
  const _Dispute({required this.id, required this.bookingId, this.ticketId, @JsonKey(unknownEnumValue: DisputeReason.unknown) required this.reason, required this.description, @JsonKey(unknownEnumValue: RequestedOutcome.unknown) required this.requestedOutcome, @JsonKey(unknownEnumValue: DisputeStatus.unknown) required this.status, this.lawyerResponse, this.lawyerResponded = false, this.lawyerRespondedAt, @JsonKey(unknownEnumValue: DisputeOutcome.unknown) this.outcome, this.refundAmount = 0, this.resolution, required this.createdAt, this.decidedAt});
  factory _Dispute.fromJson(Map<String, dynamic> json) => _$DisputeFromJson(json);

@override final  String id;
@override final  String bookingId;
@override final  String? ticketId;
@override@JsonKey(unknownEnumValue: DisputeReason.unknown) final  DisputeReason reason;
@override final  String description;
@override@JsonKey(unknownEnumValue: RequestedOutcome.unknown) final  RequestedOutcome requestedOutcome;
@override@JsonKey(unknownEnumValue: DisputeStatus.unknown) final  DisputeStatus status;
@override final  String? lawyerResponse;
@override@JsonKey() final  bool lawyerResponded;
@override final  DateTime? lawyerRespondedAt;
@override@JsonKey(unknownEnumValue: DisputeOutcome.unknown) final  DisputeOutcome? outcome;
@override@JsonKey() final  int refundAmount;
@override final  String? resolution;
@override final  DateTime createdAt;
@override final  DateTime? decidedAt;

/// Create a copy of Dispute
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$DisputeCopyWith<_Dispute> get copyWith => __$DisputeCopyWithImpl<_Dispute>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$DisputeToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _Dispute&&(identical(other.id, id) || other.id == id)&&(identical(other.bookingId, bookingId) || other.bookingId == bookingId)&&(identical(other.ticketId, ticketId) || other.ticketId == ticketId)&&(identical(other.reason, reason) || other.reason == reason)&&(identical(other.description, description) || other.description == description)&&(identical(other.requestedOutcome, requestedOutcome) || other.requestedOutcome == requestedOutcome)&&(identical(other.status, status) || other.status == status)&&(identical(other.lawyerResponse, lawyerResponse) || other.lawyerResponse == lawyerResponse)&&(identical(other.lawyerResponded, lawyerResponded) || other.lawyerResponded == lawyerResponded)&&(identical(other.lawyerRespondedAt, lawyerRespondedAt) || other.lawyerRespondedAt == lawyerRespondedAt)&&(identical(other.outcome, outcome) || other.outcome == outcome)&&(identical(other.refundAmount, refundAmount) || other.refundAmount == refundAmount)&&(identical(other.resolution, resolution) || other.resolution == resolution)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.decidedAt, decidedAt) || other.decidedAt == decidedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,bookingId,ticketId,reason,description,requestedOutcome,status,lawyerResponse,lawyerResponded,lawyerRespondedAt,outcome,refundAmount,resolution,createdAt,decidedAt);

@override
String toString() {
  return 'Dispute(id: $id, bookingId: $bookingId, ticketId: $ticketId, reason: $reason, description: $description, requestedOutcome: $requestedOutcome, status: $status, lawyerResponse: $lawyerResponse, lawyerResponded: $lawyerResponded, lawyerRespondedAt: $lawyerRespondedAt, outcome: $outcome, refundAmount: $refundAmount, resolution: $resolution, createdAt: $createdAt, decidedAt: $decidedAt)';
}


}

/// @nodoc
abstract mixin class _$DisputeCopyWith<$Res> implements $DisputeCopyWith<$Res> {
  factory _$DisputeCopyWith(_Dispute value, $Res Function(_Dispute) _then) = __$DisputeCopyWithImpl;
@override @useResult
$Res call({
 String id, String bookingId, String? ticketId,@JsonKey(unknownEnumValue: DisputeReason.unknown) DisputeReason reason, String description,@JsonKey(unknownEnumValue: RequestedOutcome.unknown) RequestedOutcome requestedOutcome,@JsonKey(unknownEnumValue: DisputeStatus.unknown) DisputeStatus status, String? lawyerResponse, bool lawyerResponded, DateTime? lawyerRespondedAt,@JsonKey(unknownEnumValue: DisputeOutcome.unknown) DisputeOutcome? outcome, int refundAmount, String? resolution, DateTime createdAt, DateTime? decidedAt
});




}
/// @nodoc
class __$DisputeCopyWithImpl<$Res>
    implements _$DisputeCopyWith<$Res> {
  __$DisputeCopyWithImpl(this._self, this._then);

  final _Dispute _self;
  final $Res Function(_Dispute) _then;

/// Create a copy of Dispute
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? bookingId = null,Object? ticketId = freezed,Object? reason = null,Object? description = null,Object? requestedOutcome = null,Object? status = null,Object? lawyerResponse = freezed,Object? lawyerResponded = null,Object? lawyerRespondedAt = freezed,Object? outcome = freezed,Object? refundAmount = null,Object? resolution = freezed,Object? createdAt = null,Object? decidedAt = freezed,}) {
  return _then(_Dispute(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,bookingId: null == bookingId ? _self.bookingId : bookingId // ignore: cast_nullable_to_non_nullable
as String,ticketId: freezed == ticketId ? _self.ticketId : ticketId // ignore: cast_nullable_to_non_nullable
as String?,reason: null == reason ? _self.reason : reason // ignore: cast_nullable_to_non_nullable
as DisputeReason,description: null == description ? _self.description : description // ignore: cast_nullable_to_non_nullable
as String,requestedOutcome: null == requestedOutcome ? _self.requestedOutcome : requestedOutcome // ignore: cast_nullable_to_non_nullable
as RequestedOutcome,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as DisputeStatus,lawyerResponse: freezed == lawyerResponse ? _self.lawyerResponse : lawyerResponse // ignore: cast_nullable_to_non_nullable
as String?,lawyerResponded: null == lawyerResponded ? _self.lawyerResponded : lawyerResponded // ignore: cast_nullable_to_non_nullable
as bool,lawyerRespondedAt: freezed == lawyerRespondedAt ? _self.lawyerRespondedAt : lawyerRespondedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,outcome: freezed == outcome ? _self.outcome : outcome // ignore: cast_nullable_to_non_nullable
as DisputeOutcome?,refundAmount: null == refundAmount ? _self.refundAmount : refundAmount // ignore: cast_nullable_to_non_nullable
as int,resolution: freezed == resolution ? _self.resolution : resolution // ignore: cast_nullable_to_non_nullable
as String?,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,decidedAt: freezed == decidedAt ? _self.decidedAt : decidedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}


/// @nodoc
mixin _$BookingDispute {

 Dispute? get dispute; bool get canDispute; String get reason;
/// Create a copy of BookingDispute
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$BookingDisputeCopyWith<BookingDispute> get copyWith => _$BookingDisputeCopyWithImpl<BookingDispute>(this as BookingDispute, _$identity);

  /// Serializes this BookingDispute to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is BookingDispute&&(identical(other.dispute, dispute) || other.dispute == dispute)&&(identical(other.canDispute, canDispute) || other.canDispute == canDispute)&&(identical(other.reason, reason) || other.reason == reason));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,dispute,canDispute,reason);

@override
String toString() {
  return 'BookingDispute(dispute: $dispute, canDispute: $canDispute, reason: $reason)';
}


}

/// @nodoc
abstract mixin class $BookingDisputeCopyWith<$Res>  {
  factory $BookingDisputeCopyWith(BookingDispute value, $Res Function(BookingDispute) _then) = _$BookingDisputeCopyWithImpl;
@useResult
$Res call({
 Dispute? dispute, bool canDispute, String reason
});


$DisputeCopyWith<$Res>? get dispute;

}
/// @nodoc
class _$BookingDisputeCopyWithImpl<$Res>
    implements $BookingDisputeCopyWith<$Res> {
  _$BookingDisputeCopyWithImpl(this._self, this._then);

  final BookingDispute _self;
  final $Res Function(BookingDispute) _then;

/// Create a copy of BookingDispute
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? dispute = freezed,Object? canDispute = null,Object? reason = null,}) {
  return _then(_self.copyWith(
dispute: freezed == dispute ? _self.dispute : dispute // ignore: cast_nullable_to_non_nullable
as Dispute?,canDispute: null == canDispute ? _self.canDispute : canDispute // ignore: cast_nullable_to_non_nullable
as bool,reason: null == reason ? _self.reason : reason // ignore: cast_nullable_to_non_nullable
as String,
  ));
}
/// Create a copy of BookingDispute
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$DisputeCopyWith<$Res>? get dispute {
    if (_self.dispute == null) {
    return null;
  }

  return $DisputeCopyWith<$Res>(_self.dispute!, (value) {
    return _then(_self.copyWith(dispute: value));
  });
}
}


/// Adds pattern-matching-related methods to [BookingDispute].
extension BookingDisputePatterns on BookingDispute {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _BookingDispute value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _BookingDispute() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _BookingDispute value)  $default,){
final _that = this;
switch (_that) {
case _BookingDispute():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _BookingDispute value)?  $default,){
final _that = this;
switch (_that) {
case _BookingDispute() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( Dispute? dispute,  bool canDispute,  String reason)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _BookingDispute() when $default != null:
return $default(_that.dispute,_that.canDispute,_that.reason);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( Dispute? dispute,  bool canDispute,  String reason)  $default,) {final _that = this;
switch (_that) {
case _BookingDispute():
return $default(_that.dispute,_that.canDispute,_that.reason);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( Dispute? dispute,  bool canDispute,  String reason)?  $default,) {final _that = this;
switch (_that) {
case _BookingDispute() when $default != null:
return $default(_that.dispute,_that.canDispute,_that.reason);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _BookingDispute implements BookingDispute {
  const _BookingDispute({this.dispute, this.canDispute = false, this.reason = ''});
  factory _BookingDispute.fromJson(Map<String, dynamic> json) => _$BookingDisputeFromJson(json);

@override final  Dispute? dispute;
@override@JsonKey() final  bool canDispute;
@override@JsonKey() final  String reason;

/// Create a copy of BookingDispute
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$BookingDisputeCopyWith<_BookingDispute> get copyWith => __$BookingDisputeCopyWithImpl<_BookingDispute>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$BookingDisputeToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _BookingDispute&&(identical(other.dispute, dispute) || other.dispute == dispute)&&(identical(other.canDispute, canDispute) || other.canDispute == canDispute)&&(identical(other.reason, reason) || other.reason == reason));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,dispute,canDispute,reason);

@override
String toString() {
  return 'BookingDispute(dispute: $dispute, canDispute: $canDispute, reason: $reason)';
}


}

/// @nodoc
abstract mixin class _$BookingDisputeCopyWith<$Res> implements $BookingDisputeCopyWith<$Res> {
  factory _$BookingDisputeCopyWith(_BookingDispute value, $Res Function(_BookingDispute) _then) = __$BookingDisputeCopyWithImpl;
@override @useResult
$Res call({
 Dispute? dispute, bool canDispute, String reason
});


@override $DisputeCopyWith<$Res>? get dispute;

}
/// @nodoc
class __$BookingDisputeCopyWithImpl<$Res>
    implements _$BookingDisputeCopyWith<$Res> {
  __$BookingDisputeCopyWithImpl(this._self, this._then);

  final _BookingDispute _self;
  final $Res Function(_BookingDispute) _then;

/// Create a copy of BookingDispute
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? dispute = freezed,Object? canDispute = null,Object? reason = null,}) {
  return _then(_BookingDispute(
dispute: freezed == dispute ? _self.dispute : dispute // ignore: cast_nullable_to_non_nullable
as Dispute?,canDispute: null == canDispute ? _self.canDispute : canDispute // ignore: cast_nullable_to_non_nullable
as bool,reason: null == reason ? _self.reason : reason // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

/// Create a copy of BookingDispute
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$DisputeCopyWith<$Res>? get dispute {
    if (_self.dispute == null) {
    return null;
  }

  return $DisputeCopyWith<$Res>(_self.dispute!, (value) {
    return _then(_self.copyWith(dispute: value));
  });
}
}


/// @nodoc
mixin _$TicketDetail {

 SupportTicket get ticket; List<TicketMessage> get messages; List<TicketEvent> get events; Dispute? get dispute;
/// Create a copy of TicketDetail
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$TicketDetailCopyWith<TicketDetail> get copyWith => _$TicketDetailCopyWithImpl<TicketDetail>(this as TicketDetail, _$identity);

  /// Serializes this TicketDetail to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is TicketDetail&&(identical(other.ticket, ticket) || other.ticket == ticket)&&const DeepCollectionEquality().equals(other.messages, messages)&&const DeepCollectionEquality().equals(other.events, events)&&(identical(other.dispute, dispute) || other.dispute == dispute));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,ticket,const DeepCollectionEquality().hash(messages),const DeepCollectionEquality().hash(events),dispute);

@override
String toString() {
  return 'TicketDetail(ticket: $ticket, messages: $messages, events: $events, dispute: $dispute)';
}


}

/// @nodoc
abstract mixin class $TicketDetailCopyWith<$Res>  {
  factory $TicketDetailCopyWith(TicketDetail value, $Res Function(TicketDetail) _then) = _$TicketDetailCopyWithImpl;
@useResult
$Res call({
 SupportTicket ticket, List<TicketMessage> messages, List<TicketEvent> events, Dispute? dispute
});


$SupportTicketCopyWith<$Res> get ticket;$DisputeCopyWith<$Res>? get dispute;

}
/// @nodoc
class _$TicketDetailCopyWithImpl<$Res>
    implements $TicketDetailCopyWith<$Res> {
  _$TicketDetailCopyWithImpl(this._self, this._then);

  final TicketDetail _self;
  final $Res Function(TicketDetail) _then;

/// Create a copy of TicketDetail
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? ticket = null,Object? messages = null,Object? events = null,Object? dispute = freezed,}) {
  return _then(_self.copyWith(
ticket: null == ticket ? _self.ticket : ticket // ignore: cast_nullable_to_non_nullable
as SupportTicket,messages: null == messages ? _self.messages : messages // ignore: cast_nullable_to_non_nullable
as List<TicketMessage>,events: null == events ? _self.events : events // ignore: cast_nullable_to_non_nullable
as List<TicketEvent>,dispute: freezed == dispute ? _self.dispute : dispute // ignore: cast_nullable_to_non_nullable
as Dispute?,
  ));
}
/// Create a copy of TicketDetail
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$SupportTicketCopyWith<$Res> get ticket {
  
  return $SupportTicketCopyWith<$Res>(_self.ticket, (value) {
    return _then(_self.copyWith(ticket: value));
  });
}/// Create a copy of TicketDetail
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$DisputeCopyWith<$Res>? get dispute {
    if (_self.dispute == null) {
    return null;
  }

  return $DisputeCopyWith<$Res>(_self.dispute!, (value) {
    return _then(_self.copyWith(dispute: value));
  });
}
}


/// Adds pattern-matching-related methods to [TicketDetail].
extension TicketDetailPatterns on TicketDetail {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _TicketDetail value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _TicketDetail() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _TicketDetail value)  $default,){
final _that = this;
switch (_that) {
case _TicketDetail():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _TicketDetail value)?  $default,){
final _that = this;
switch (_that) {
case _TicketDetail() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( SupportTicket ticket,  List<TicketMessage> messages,  List<TicketEvent> events,  Dispute? dispute)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _TicketDetail() when $default != null:
return $default(_that.ticket,_that.messages,_that.events,_that.dispute);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( SupportTicket ticket,  List<TicketMessage> messages,  List<TicketEvent> events,  Dispute? dispute)  $default,) {final _that = this;
switch (_that) {
case _TicketDetail():
return $default(_that.ticket,_that.messages,_that.events,_that.dispute);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( SupportTicket ticket,  List<TicketMessage> messages,  List<TicketEvent> events,  Dispute? dispute)?  $default,) {final _that = this;
switch (_that) {
case _TicketDetail() when $default != null:
return $default(_that.ticket,_that.messages,_that.events,_that.dispute);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _TicketDetail implements TicketDetail {
  const _TicketDetail({required this.ticket, final  List<TicketMessage> messages = const <TicketMessage>[], final  List<TicketEvent> events = const <TicketEvent>[], this.dispute}): _messages = messages,_events = events;
  factory _TicketDetail.fromJson(Map<String, dynamic> json) => _$TicketDetailFromJson(json);

@override final  SupportTicket ticket;
 final  List<TicketMessage> _messages;
@override@JsonKey() List<TicketMessage> get messages {
  if (_messages is EqualUnmodifiableListView) return _messages;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_messages);
}

 final  List<TicketEvent> _events;
@override@JsonKey() List<TicketEvent> get events {
  if (_events is EqualUnmodifiableListView) return _events;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_events);
}

@override final  Dispute? dispute;

/// Create a copy of TicketDetail
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$TicketDetailCopyWith<_TicketDetail> get copyWith => __$TicketDetailCopyWithImpl<_TicketDetail>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$TicketDetailToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _TicketDetail&&(identical(other.ticket, ticket) || other.ticket == ticket)&&const DeepCollectionEquality().equals(other._messages, _messages)&&const DeepCollectionEquality().equals(other._events, _events)&&(identical(other.dispute, dispute) || other.dispute == dispute));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,ticket,const DeepCollectionEquality().hash(_messages),const DeepCollectionEquality().hash(_events),dispute);

@override
String toString() {
  return 'TicketDetail(ticket: $ticket, messages: $messages, events: $events, dispute: $dispute)';
}


}

/// @nodoc
abstract mixin class _$TicketDetailCopyWith<$Res> implements $TicketDetailCopyWith<$Res> {
  factory _$TicketDetailCopyWith(_TicketDetail value, $Res Function(_TicketDetail) _then) = __$TicketDetailCopyWithImpl;
@override @useResult
$Res call({
 SupportTicket ticket, List<TicketMessage> messages, List<TicketEvent> events, Dispute? dispute
});


@override $SupportTicketCopyWith<$Res> get ticket;@override $DisputeCopyWith<$Res>? get dispute;

}
/// @nodoc
class __$TicketDetailCopyWithImpl<$Res>
    implements _$TicketDetailCopyWith<$Res> {
  __$TicketDetailCopyWithImpl(this._self, this._then);

  final _TicketDetail _self;
  final $Res Function(_TicketDetail) _then;

/// Create a copy of TicketDetail
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? ticket = null,Object? messages = null,Object? events = null,Object? dispute = freezed,}) {
  return _then(_TicketDetail(
ticket: null == ticket ? _self.ticket : ticket // ignore: cast_nullable_to_non_nullable
as SupportTicket,messages: null == messages ? _self._messages : messages // ignore: cast_nullable_to_non_nullable
as List<TicketMessage>,events: null == events ? _self._events : events // ignore: cast_nullable_to_non_nullable
as List<TicketEvent>,dispute: freezed == dispute ? _self.dispute : dispute // ignore: cast_nullable_to_non_nullable
as Dispute?,
  ));
}

/// Create a copy of TicketDetail
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$SupportTicketCopyWith<$Res> get ticket {
  
  return $SupportTicketCopyWith<$Res>(_self.ticket, (value) {
    return _then(_self.copyWith(ticket: value));
  });
}/// Create a copy of TicketDetail
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$DisputeCopyWith<$Res>? get dispute {
    if (_self.dispute == null) {
    return null;
  }

  return $DisputeCopyWith<$Res>(_self.dispute!, (value) {
    return _then(_self.copyWith(dispute: value));
  });
}
}


/// @nodoc
mixin _$TicketPage {

 List<SupportTicket> get items; int get page; int get pageSize; int get total;
/// Create a copy of TicketPage
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$TicketPageCopyWith<TicketPage> get copyWith => _$TicketPageCopyWithImpl<TicketPage>(this as TicketPage, _$identity);

  /// Serializes this TicketPage to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is TicketPage&&const DeepCollectionEquality().equals(other.items, items)&&(identical(other.page, page) || other.page == page)&&(identical(other.pageSize, pageSize) || other.pageSize == pageSize)&&(identical(other.total, total) || other.total == total));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,const DeepCollectionEquality().hash(items),page,pageSize,total);

@override
String toString() {
  return 'TicketPage(items: $items, page: $page, pageSize: $pageSize, total: $total)';
}


}

/// @nodoc
abstract mixin class $TicketPageCopyWith<$Res>  {
  factory $TicketPageCopyWith(TicketPage value, $Res Function(TicketPage) _then) = _$TicketPageCopyWithImpl;
@useResult
$Res call({
 List<SupportTicket> items, int page, int pageSize, int total
});




}
/// @nodoc
class _$TicketPageCopyWithImpl<$Res>
    implements $TicketPageCopyWith<$Res> {
  _$TicketPageCopyWithImpl(this._self, this._then);

  final TicketPage _self;
  final $Res Function(TicketPage) _then;

/// Create a copy of TicketPage
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? items = null,Object? page = null,Object? pageSize = null,Object? total = null,}) {
  return _then(_self.copyWith(
items: null == items ? _self.items : items // ignore: cast_nullable_to_non_nullable
as List<SupportTicket>,page: null == page ? _self.page : page // ignore: cast_nullable_to_non_nullable
as int,pageSize: null == pageSize ? _self.pageSize : pageSize // ignore: cast_nullable_to_non_nullable
as int,total: null == total ? _self.total : total // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}


/// Adds pattern-matching-related methods to [TicketPage].
extension TicketPagePatterns on TicketPage {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _TicketPage value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _TicketPage() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _TicketPage value)  $default,){
final _that = this;
switch (_that) {
case _TicketPage():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _TicketPage value)?  $default,){
final _that = this;
switch (_that) {
case _TicketPage() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( List<SupportTicket> items,  int page,  int pageSize,  int total)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _TicketPage() when $default != null:
return $default(_that.items,_that.page,_that.pageSize,_that.total);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( List<SupportTicket> items,  int page,  int pageSize,  int total)  $default,) {final _that = this;
switch (_that) {
case _TicketPage():
return $default(_that.items,_that.page,_that.pageSize,_that.total);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( List<SupportTicket> items,  int page,  int pageSize,  int total)?  $default,) {final _that = this;
switch (_that) {
case _TicketPage() when $default != null:
return $default(_that.items,_that.page,_that.pageSize,_that.total);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _TicketPage extends TicketPage {
  const _TicketPage({final  List<SupportTicket> items = const <SupportTicket>[], required this.page, required this.pageSize, required this.total}): _items = items,super._();
  factory _TicketPage.fromJson(Map<String, dynamic> json) => _$TicketPageFromJson(json);

 final  List<SupportTicket> _items;
@override@JsonKey() List<SupportTicket> get items {
  if (_items is EqualUnmodifiableListView) return _items;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_items);
}

@override final  int page;
@override final  int pageSize;
@override final  int total;

/// Create a copy of TicketPage
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$TicketPageCopyWith<_TicketPage> get copyWith => __$TicketPageCopyWithImpl<_TicketPage>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$TicketPageToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _TicketPage&&const DeepCollectionEquality().equals(other._items, _items)&&(identical(other.page, page) || other.page == page)&&(identical(other.pageSize, pageSize) || other.pageSize == pageSize)&&(identical(other.total, total) || other.total == total));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,const DeepCollectionEquality().hash(_items),page,pageSize,total);

@override
String toString() {
  return 'TicketPage(items: $items, page: $page, pageSize: $pageSize, total: $total)';
}


}

/// @nodoc
abstract mixin class _$TicketPageCopyWith<$Res> implements $TicketPageCopyWith<$Res> {
  factory _$TicketPageCopyWith(_TicketPage value, $Res Function(_TicketPage) _then) = __$TicketPageCopyWithImpl;
@override @useResult
$Res call({
 List<SupportTicket> items, int page, int pageSize, int total
});




}
/// @nodoc
class __$TicketPageCopyWithImpl<$Res>
    implements _$TicketPageCopyWith<$Res> {
  __$TicketPageCopyWithImpl(this._self, this._then);

  final _TicketPage _self;
  final $Res Function(_TicketPage) _then;

/// Create a copy of TicketPage
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? items = null,Object? page = null,Object? pageSize = null,Object? total = null,}) {
  return _then(_TicketPage(
items: null == items ? _self._items : items // ignore: cast_nullable_to_non_nullable
as List<SupportTicket>,page: null == page ? _self.page : page // ignore: cast_nullable_to_non_nullable
as int,pageSize: null == pageSize ? _self.pageSize : pageSize // ignore: cast_nullable_to_non_nullable
as int,total: null == total ? _self.total : total // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

// dart format on

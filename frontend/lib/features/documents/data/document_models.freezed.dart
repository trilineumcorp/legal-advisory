// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'document_models.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$DocumentUploader {

 String get role; String get name; bool get isMe;
/// Create a copy of DocumentUploader
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$DocumentUploaderCopyWith<DocumentUploader> get copyWith => _$DocumentUploaderCopyWithImpl<DocumentUploader>(this as DocumentUploader, _$identity);

  /// Serializes this DocumentUploader to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is DocumentUploader&&(identical(other.role, role) || other.role == role)&&(identical(other.name, name) || other.name == name)&&(identical(other.isMe, isMe) || other.isMe == isMe));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,role,name,isMe);

@override
String toString() {
  return 'DocumentUploader(role: $role, name: $name, isMe: $isMe)';
}


}

/// @nodoc
abstract mixin class $DocumentUploaderCopyWith<$Res>  {
  factory $DocumentUploaderCopyWith(DocumentUploader value, $Res Function(DocumentUploader) _then) = _$DocumentUploaderCopyWithImpl;
@useResult
$Res call({
 String role, String name, bool isMe
});




}
/// @nodoc
class _$DocumentUploaderCopyWithImpl<$Res>
    implements $DocumentUploaderCopyWith<$Res> {
  _$DocumentUploaderCopyWithImpl(this._self, this._then);

  final DocumentUploader _self;
  final $Res Function(DocumentUploader) _then;

/// Create a copy of DocumentUploader
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? role = null,Object? name = null,Object? isMe = null,}) {
  return _then(_self.copyWith(
role: null == role ? _self.role : role // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,isMe: null == isMe ? _self.isMe : isMe // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [DocumentUploader].
extension DocumentUploaderPatterns on DocumentUploader {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _DocumentUploader value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _DocumentUploader() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _DocumentUploader value)  $default,){
final _that = this;
switch (_that) {
case _DocumentUploader():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _DocumentUploader value)?  $default,){
final _that = this;
switch (_that) {
case _DocumentUploader() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String role,  String name,  bool isMe)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _DocumentUploader() when $default != null:
return $default(_that.role,_that.name,_that.isMe);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String role,  String name,  bool isMe)  $default,) {final _that = this;
switch (_that) {
case _DocumentUploader():
return $default(_that.role,_that.name,_that.isMe);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String role,  String name,  bool isMe)?  $default,) {final _that = this;
switch (_that) {
case _DocumentUploader() when $default != null:
return $default(_that.role,_that.name,_that.isMe);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _DocumentUploader implements DocumentUploader {
  const _DocumentUploader({required this.role, this.name = '', this.isMe = false});
  factory _DocumentUploader.fromJson(Map<String, dynamic> json) => _$DocumentUploaderFromJson(json);

@override final  String role;
@override@JsonKey() final  String name;
@override@JsonKey() final  bool isMe;

/// Create a copy of DocumentUploader
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$DocumentUploaderCopyWith<_DocumentUploader> get copyWith => __$DocumentUploaderCopyWithImpl<_DocumentUploader>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$DocumentUploaderToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _DocumentUploader&&(identical(other.role, role) || other.role == role)&&(identical(other.name, name) || other.name == name)&&(identical(other.isMe, isMe) || other.isMe == isMe));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,role,name,isMe);

@override
String toString() {
  return 'DocumentUploader(role: $role, name: $name, isMe: $isMe)';
}


}

/// @nodoc
abstract mixin class _$DocumentUploaderCopyWith<$Res> implements $DocumentUploaderCopyWith<$Res> {
  factory _$DocumentUploaderCopyWith(_DocumentUploader value, $Res Function(_DocumentUploader) _then) = __$DocumentUploaderCopyWithImpl;
@override @useResult
$Res call({
 String role, String name, bool isMe
});




}
/// @nodoc
class __$DocumentUploaderCopyWithImpl<$Res>
    implements _$DocumentUploaderCopyWith<$Res> {
  __$DocumentUploaderCopyWithImpl(this._self, this._then);

  final _DocumentUploader _self;
  final $Res Function(_DocumentUploader) _then;

/// Create a copy of DocumentUploader
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? role = null,Object? name = null,Object? isMe = null,}) {
  return _then(_DocumentUploader(
role: null == role ? _self.role : role // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,isMe: null == isMe ? _self.isMe : isMe // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}


/// @nodoc
mixin _$BookingDocument {

 String get id; String get bookingId; String get filename; String get contentType; int get sizeBytes; bool get isImage;@JsonKey(unknownEnumValue: DocumentStatus.unknown) DocumentStatus get status; DocumentUploader get uploadedBy; bool get canDelete; DateTime get createdAt;
/// Create a copy of BookingDocument
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$BookingDocumentCopyWith<BookingDocument> get copyWith => _$BookingDocumentCopyWithImpl<BookingDocument>(this as BookingDocument, _$identity);

  /// Serializes this BookingDocument to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is BookingDocument&&(identical(other.id, id) || other.id == id)&&(identical(other.bookingId, bookingId) || other.bookingId == bookingId)&&(identical(other.filename, filename) || other.filename == filename)&&(identical(other.contentType, contentType) || other.contentType == contentType)&&(identical(other.sizeBytes, sizeBytes) || other.sizeBytes == sizeBytes)&&(identical(other.isImage, isImage) || other.isImage == isImage)&&(identical(other.status, status) || other.status == status)&&(identical(other.uploadedBy, uploadedBy) || other.uploadedBy == uploadedBy)&&(identical(other.canDelete, canDelete) || other.canDelete == canDelete)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,bookingId,filename,contentType,sizeBytes,isImage,status,uploadedBy,canDelete,createdAt);

@override
String toString() {
  return 'BookingDocument(id: $id, bookingId: $bookingId, filename: $filename, contentType: $contentType, sizeBytes: $sizeBytes, isImage: $isImage, status: $status, uploadedBy: $uploadedBy, canDelete: $canDelete, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class $BookingDocumentCopyWith<$Res>  {
  factory $BookingDocumentCopyWith(BookingDocument value, $Res Function(BookingDocument) _then) = _$BookingDocumentCopyWithImpl;
@useResult
$Res call({
 String id, String bookingId, String filename, String contentType, int sizeBytes, bool isImage,@JsonKey(unknownEnumValue: DocumentStatus.unknown) DocumentStatus status, DocumentUploader uploadedBy, bool canDelete, DateTime createdAt
});


$DocumentUploaderCopyWith<$Res> get uploadedBy;

}
/// @nodoc
class _$BookingDocumentCopyWithImpl<$Res>
    implements $BookingDocumentCopyWith<$Res> {
  _$BookingDocumentCopyWithImpl(this._self, this._then);

  final BookingDocument _self;
  final $Res Function(BookingDocument) _then;

/// Create a copy of BookingDocument
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? bookingId = null,Object? filename = null,Object? contentType = null,Object? sizeBytes = null,Object? isImage = null,Object? status = null,Object? uploadedBy = null,Object? canDelete = null,Object? createdAt = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,bookingId: null == bookingId ? _self.bookingId : bookingId // ignore: cast_nullable_to_non_nullable
as String,filename: null == filename ? _self.filename : filename // ignore: cast_nullable_to_non_nullable
as String,contentType: null == contentType ? _self.contentType : contentType // ignore: cast_nullable_to_non_nullable
as String,sizeBytes: null == sizeBytes ? _self.sizeBytes : sizeBytes // ignore: cast_nullable_to_non_nullable
as int,isImage: null == isImage ? _self.isImage : isImage // ignore: cast_nullable_to_non_nullable
as bool,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as DocumentStatus,uploadedBy: null == uploadedBy ? _self.uploadedBy : uploadedBy // ignore: cast_nullable_to_non_nullable
as DocumentUploader,canDelete: null == canDelete ? _self.canDelete : canDelete // ignore: cast_nullable_to_non_nullable
as bool,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}
/// Create a copy of BookingDocument
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$DocumentUploaderCopyWith<$Res> get uploadedBy {
  
  return $DocumentUploaderCopyWith<$Res>(_self.uploadedBy, (value) {
    return _then(_self.copyWith(uploadedBy: value));
  });
}
}


/// Adds pattern-matching-related methods to [BookingDocument].
extension BookingDocumentPatterns on BookingDocument {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _BookingDocument value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _BookingDocument() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _BookingDocument value)  $default,){
final _that = this;
switch (_that) {
case _BookingDocument():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _BookingDocument value)?  $default,){
final _that = this;
switch (_that) {
case _BookingDocument() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String bookingId,  String filename,  String contentType,  int sizeBytes,  bool isImage, @JsonKey(unknownEnumValue: DocumentStatus.unknown)  DocumentStatus status,  DocumentUploader uploadedBy,  bool canDelete,  DateTime createdAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _BookingDocument() when $default != null:
return $default(_that.id,_that.bookingId,_that.filename,_that.contentType,_that.sizeBytes,_that.isImage,_that.status,_that.uploadedBy,_that.canDelete,_that.createdAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String bookingId,  String filename,  String contentType,  int sizeBytes,  bool isImage, @JsonKey(unknownEnumValue: DocumentStatus.unknown)  DocumentStatus status,  DocumentUploader uploadedBy,  bool canDelete,  DateTime createdAt)  $default,) {final _that = this;
switch (_that) {
case _BookingDocument():
return $default(_that.id,_that.bookingId,_that.filename,_that.contentType,_that.sizeBytes,_that.isImage,_that.status,_that.uploadedBy,_that.canDelete,_that.createdAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String bookingId,  String filename,  String contentType,  int sizeBytes,  bool isImage, @JsonKey(unknownEnumValue: DocumentStatus.unknown)  DocumentStatus status,  DocumentUploader uploadedBy,  bool canDelete,  DateTime createdAt)?  $default,) {final _that = this;
switch (_that) {
case _BookingDocument() when $default != null:
return $default(_that.id,_that.bookingId,_that.filename,_that.contentType,_that.sizeBytes,_that.isImage,_that.status,_that.uploadedBy,_that.canDelete,_that.createdAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _BookingDocument implements BookingDocument {
  const _BookingDocument({required this.id, required this.bookingId, required this.filename, required this.contentType, required this.sizeBytes, this.isImage = false, @JsonKey(unknownEnumValue: DocumentStatus.unknown) required this.status, required this.uploadedBy, this.canDelete = false, required this.createdAt});
  factory _BookingDocument.fromJson(Map<String, dynamic> json) => _$BookingDocumentFromJson(json);

@override final  String id;
@override final  String bookingId;
@override final  String filename;
@override final  String contentType;
@override final  int sizeBytes;
@override@JsonKey() final  bool isImage;
@override@JsonKey(unknownEnumValue: DocumentStatus.unknown) final  DocumentStatus status;
@override final  DocumentUploader uploadedBy;
@override@JsonKey() final  bool canDelete;
@override final  DateTime createdAt;

/// Create a copy of BookingDocument
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$BookingDocumentCopyWith<_BookingDocument> get copyWith => __$BookingDocumentCopyWithImpl<_BookingDocument>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$BookingDocumentToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _BookingDocument&&(identical(other.id, id) || other.id == id)&&(identical(other.bookingId, bookingId) || other.bookingId == bookingId)&&(identical(other.filename, filename) || other.filename == filename)&&(identical(other.contentType, contentType) || other.contentType == contentType)&&(identical(other.sizeBytes, sizeBytes) || other.sizeBytes == sizeBytes)&&(identical(other.isImage, isImage) || other.isImage == isImage)&&(identical(other.status, status) || other.status == status)&&(identical(other.uploadedBy, uploadedBy) || other.uploadedBy == uploadedBy)&&(identical(other.canDelete, canDelete) || other.canDelete == canDelete)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,bookingId,filename,contentType,sizeBytes,isImage,status,uploadedBy,canDelete,createdAt);

@override
String toString() {
  return 'BookingDocument(id: $id, bookingId: $bookingId, filename: $filename, contentType: $contentType, sizeBytes: $sizeBytes, isImage: $isImage, status: $status, uploadedBy: $uploadedBy, canDelete: $canDelete, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class _$BookingDocumentCopyWith<$Res> implements $BookingDocumentCopyWith<$Res> {
  factory _$BookingDocumentCopyWith(_BookingDocument value, $Res Function(_BookingDocument) _then) = __$BookingDocumentCopyWithImpl;
@override @useResult
$Res call({
 String id, String bookingId, String filename, String contentType, int sizeBytes, bool isImage,@JsonKey(unknownEnumValue: DocumentStatus.unknown) DocumentStatus status, DocumentUploader uploadedBy, bool canDelete, DateTime createdAt
});


@override $DocumentUploaderCopyWith<$Res> get uploadedBy;

}
/// @nodoc
class __$BookingDocumentCopyWithImpl<$Res>
    implements _$BookingDocumentCopyWith<$Res> {
  __$BookingDocumentCopyWithImpl(this._self, this._then);

  final _BookingDocument _self;
  final $Res Function(_BookingDocument) _then;

/// Create a copy of BookingDocument
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? bookingId = null,Object? filename = null,Object? contentType = null,Object? sizeBytes = null,Object? isImage = null,Object? status = null,Object? uploadedBy = null,Object? canDelete = null,Object? createdAt = null,}) {
  return _then(_BookingDocument(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,bookingId: null == bookingId ? _self.bookingId : bookingId // ignore: cast_nullable_to_non_nullable
as String,filename: null == filename ? _self.filename : filename // ignore: cast_nullable_to_non_nullable
as String,contentType: null == contentType ? _self.contentType : contentType // ignore: cast_nullable_to_non_nullable
as String,sizeBytes: null == sizeBytes ? _self.sizeBytes : sizeBytes // ignore: cast_nullable_to_non_nullable
as int,isImage: null == isImage ? _self.isImage : isImage // ignore: cast_nullable_to_non_nullable
as bool,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as DocumentStatus,uploadedBy: null == uploadedBy ? _self.uploadedBy : uploadedBy // ignore: cast_nullable_to_non_nullable
as DocumentUploader,canDelete: null == canDelete ? _self.canDelete : canDelete // ignore: cast_nullable_to_non_nullable
as bool,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}

/// Create a copy of BookingDocument
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$DocumentUploaderCopyWith<$Res> get uploadedBy {
  
  return $DocumentUploaderCopyWith<$Res>(_self.uploadedBy, (value) {
    return _then(_self.copyWith(uploadedBy: value));
  });
}
}


/// @nodoc
mixin _$DocumentLimits {

 int get maxBytes; int get maxDocuments; List<String> get contentTypes;
/// Create a copy of DocumentLimits
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$DocumentLimitsCopyWith<DocumentLimits> get copyWith => _$DocumentLimitsCopyWithImpl<DocumentLimits>(this as DocumentLimits, _$identity);

  /// Serializes this DocumentLimits to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is DocumentLimits&&(identical(other.maxBytes, maxBytes) || other.maxBytes == maxBytes)&&(identical(other.maxDocuments, maxDocuments) || other.maxDocuments == maxDocuments)&&const DeepCollectionEquality().equals(other.contentTypes, contentTypes));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,maxBytes,maxDocuments,const DeepCollectionEquality().hash(contentTypes));

@override
String toString() {
  return 'DocumentLimits(maxBytes: $maxBytes, maxDocuments: $maxDocuments, contentTypes: $contentTypes)';
}


}

/// @nodoc
abstract mixin class $DocumentLimitsCopyWith<$Res>  {
  factory $DocumentLimitsCopyWith(DocumentLimits value, $Res Function(DocumentLimits) _then) = _$DocumentLimitsCopyWithImpl;
@useResult
$Res call({
 int maxBytes, int maxDocuments, List<String> contentTypes
});




}
/// @nodoc
class _$DocumentLimitsCopyWithImpl<$Res>
    implements $DocumentLimitsCopyWith<$Res> {
  _$DocumentLimitsCopyWithImpl(this._self, this._then);

  final DocumentLimits _self;
  final $Res Function(DocumentLimits) _then;

/// Create a copy of DocumentLimits
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? maxBytes = null,Object? maxDocuments = null,Object? contentTypes = null,}) {
  return _then(_self.copyWith(
maxBytes: null == maxBytes ? _self.maxBytes : maxBytes // ignore: cast_nullable_to_non_nullable
as int,maxDocuments: null == maxDocuments ? _self.maxDocuments : maxDocuments // ignore: cast_nullable_to_non_nullable
as int,contentTypes: null == contentTypes ? _self.contentTypes : contentTypes // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}

}


/// Adds pattern-matching-related methods to [DocumentLimits].
extension DocumentLimitsPatterns on DocumentLimits {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _DocumentLimits value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _DocumentLimits() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _DocumentLimits value)  $default,){
final _that = this;
switch (_that) {
case _DocumentLimits():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _DocumentLimits value)?  $default,){
final _that = this;
switch (_that) {
case _DocumentLimits() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int maxBytes,  int maxDocuments,  List<String> contentTypes)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _DocumentLimits() when $default != null:
return $default(_that.maxBytes,_that.maxDocuments,_that.contentTypes);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int maxBytes,  int maxDocuments,  List<String> contentTypes)  $default,) {final _that = this;
switch (_that) {
case _DocumentLimits():
return $default(_that.maxBytes,_that.maxDocuments,_that.contentTypes);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int maxBytes,  int maxDocuments,  List<String> contentTypes)?  $default,) {final _that = this;
switch (_that) {
case _DocumentLimits() when $default != null:
return $default(_that.maxBytes,_that.maxDocuments,_that.contentTypes);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _DocumentLimits implements DocumentLimits {
  const _DocumentLimits({this.maxBytes = 10 * 1024 * 1024, this.maxDocuments = 50, final  List<String> contentTypes = const <String>[]}): _contentTypes = contentTypes;
  factory _DocumentLimits.fromJson(Map<String, dynamic> json) => _$DocumentLimitsFromJson(json);

@override@JsonKey() final  int maxBytes;
@override@JsonKey() final  int maxDocuments;
 final  List<String> _contentTypes;
@override@JsonKey() List<String> get contentTypes {
  if (_contentTypes is EqualUnmodifiableListView) return _contentTypes;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_contentTypes);
}


/// Create a copy of DocumentLimits
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$DocumentLimitsCopyWith<_DocumentLimits> get copyWith => __$DocumentLimitsCopyWithImpl<_DocumentLimits>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$DocumentLimitsToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _DocumentLimits&&(identical(other.maxBytes, maxBytes) || other.maxBytes == maxBytes)&&(identical(other.maxDocuments, maxDocuments) || other.maxDocuments == maxDocuments)&&const DeepCollectionEquality().equals(other._contentTypes, _contentTypes));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,maxBytes,maxDocuments,const DeepCollectionEquality().hash(_contentTypes));

@override
String toString() {
  return 'DocumentLimits(maxBytes: $maxBytes, maxDocuments: $maxDocuments, contentTypes: $contentTypes)';
}


}

/// @nodoc
abstract mixin class _$DocumentLimitsCopyWith<$Res> implements $DocumentLimitsCopyWith<$Res> {
  factory _$DocumentLimitsCopyWith(_DocumentLimits value, $Res Function(_DocumentLimits) _then) = __$DocumentLimitsCopyWithImpl;
@override @useResult
$Res call({
 int maxBytes, int maxDocuments, List<String> contentTypes
});




}
/// @nodoc
class __$DocumentLimitsCopyWithImpl<$Res>
    implements _$DocumentLimitsCopyWith<$Res> {
  __$DocumentLimitsCopyWithImpl(this._self, this._then);

  final _DocumentLimits _self;
  final $Res Function(_DocumentLimits) _then;

/// Create a copy of DocumentLimits
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? maxBytes = null,Object? maxDocuments = null,Object? contentTypes = null,}) {
  return _then(_DocumentLimits(
maxBytes: null == maxBytes ? _self.maxBytes : maxBytes // ignore: cast_nullable_to_non_nullable
as int,maxDocuments: null == maxDocuments ? _self.maxDocuments : maxDocuments // ignore: cast_nullable_to_non_nullable
as int,contentTypes: null == contentTypes ? _self._contentTypes : contentTypes // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}


}


/// @nodoc
mixin _$DocumentList {

 List<BookingDocument> get items; bool get canUpload; String? get readOnlyReason; DocumentLimits get limits;
/// Create a copy of DocumentList
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$DocumentListCopyWith<DocumentList> get copyWith => _$DocumentListCopyWithImpl<DocumentList>(this as DocumentList, _$identity);

  /// Serializes this DocumentList to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is DocumentList&&const DeepCollectionEquality().equals(other.items, items)&&(identical(other.canUpload, canUpload) || other.canUpload == canUpload)&&(identical(other.readOnlyReason, readOnlyReason) || other.readOnlyReason == readOnlyReason)&&(identical(other.limits, limits) || other.limits == limits));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,const DeepCollectionEquality().hash(items),canUpload,readOnlyReason,limits);

@override
String toString() {
  return 'DocumentList(items: $items, canUpload: $canUpload, readOnlyReason: $readOnlyReason, limits: $limits)';
}


}

/// @nodoc
abstract mixin class $DocumentListCopyWith<$Res>  {
  factory $DocumentListCopyWith(DocumentList value, $Res Function(DocumentList) _then) = _$DocumentListCopyWithImpl;
@useResult
$Res call({
 List<BookingDocument> items, bool canUpload, String? readOnlyReason, DocumentLimits limits
});


$DocumentLimitsCopyWith<$Res> get limits;

}
/// @nodoc
class _$DocumentListCopyWithImpl<$Res>
    implements $DocumentListCopyWith<$Res> {
  _$DocumentListCopyWithImpl(this._self, this._then);

  final DocumentList _self;
  final $Res Function(DocumentList) _then;

/// Create a copy of DocumentList
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? items = null,Object? canUpload = null,Object? readOnlyReason = freezed,Object? limits = null,}) {
  return _then(_self.copyWith(
items: null == items ? _self.items : items // ignore: cast_nullable_to_non_nullable
as List<BookingDocument>,canUpload: null == canUpload ? _self.canUpload : canUpload // ignore: cast_nullable_to_non_nullable
as bool,readOnlyReason: freezed == readOnlyReason ? _self.readOnlyReason : readOnlyReason // ignore: cast_nullable_to_non_nullable
as String?,limits: null == limits ? _self.limits : limits // ignore: cast_nullable_to_non_nullable
as DocumentLimits,
  ));
}
/// Create a copy of DocumentList
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$DocumentLimitsCopyWith<$Res> get limits {
  
  return $DocumentLimitsCopyWith<$Res>(_self.limits, (value) {
    return _then(_self.copyWith(limits: value));
  });
}
}


/// Adds pattern-matching-related methods to [DocumentList].
extension DocumentListPatterns on DocumentList {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _DocumentList value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _DocumentList() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _DocumentList value)  $default,){
final _that = this;
switch (_that) {
case _DocumentList():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _DocumentList value)?  $default,){
final _that = this;
switch (_that) {
case _DocumentList() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( List<BookingDocument> items,  bool canUpload,  String? readOnlyReason,  DocumentLimits limits)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _DocumentList() when $default != null:
return $default(_that.items,_that.canUpload,_that.readOnlyReason,_that.limits);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( List<BookingDocument> items,  bool canUpload,  String? readOnlyReason,  DocumentLimits limits)  $default,) {final _that = this;
switch (_that) {
case _DocumentList():
return $default(_that.items,_that.canUpload,_that.readOnlyReason,_that.limits);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( List<BookingDocument> items,  bool canUpload,  String? readOnlyReason,  DocumentLimits limits)?  $default,) {final _that = this;
switch (_that) {
case _DocumentList() when $default != null:
return $default(_that.items,_that.canUpload,_that.readOnlyReason,_that.limits);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _DocumentList implements DocumentList {
  const _DocumentList({final  List<BookingDocument> items = const <BookingDocument>[], this.canUpload = false, this.readOnlyReason, this.limits = const DocumentLimits()}): _items = items;
  factory _DocumentList.fromJson(Map<String, dynamic> json) => _$DocumentListFromJson(json);

 final  List<BookingDocument> _items;
@override@JsonKey() List<BookingDocument> get items {
  if (_items is EqualUnmodifiableListView) return _items;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_items);
}

@override@JsonKey() final  bool canUpload;
@override final  String? readOnlyReason;
@override@JsonKey() final  DocumentLimits limits;

/// Create a copy of DocumentList
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$DocumentListCopyWith<_DocumentList> get copyWith => __$DocumentListCopyWithImpl<_DocumentList>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$DocumentListToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _DocumentList&&const DeepCollectionEquality().equals(other._items, _items)&&(identical(other.canUpload, canUpload) || other.canUpload == canUpload)&&(identical(other.readOnlyReason, readOnlyReason) || other.readOnlyReason == readOnlyReason)&&(identical(other.limits, limits) || other.limits == limits));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,const DeepCollectionEquality().hash(_items),canUpload,readOnlyReason,limits);

@override
String toString() {
  return 'DocumentList(items: $items, canUpload: $canUpload, readOnlyReason: $readOnlyReason, limits: $limits)';
}


}

/// @nodoc
abstract mixin class _$DocumentListCopyWith<$Res> implements $DocumentListCopyWith<$Res> {
  factory _$DocumentListCopyWith(_DocumentList value, $Res Function(_DocumentList) _then) = __$DocumentListCopyWithImpl;
@override @useResult
$Res call({
 List<BookingDocument> items, bool canUpload, String? readOnlyReason, DocumentLimits limits
});


@override $DocumentLimitsCopyWith<$Res> get limits;

}
/// @nodoc
class __$DocumentListCopyWithImpl<$Res>
    implements _$DocumentListCopyWith<$Res> {
  __$DocumentListCopyWithImpl(this._self, this._then);

  final _DocumentList _self;
  final $Res Function(_DocumentList) _then;

/// Create a copy of DocumentList
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? items = null,Object? canUpload = null,Object? readOnlyReason = freezed,Object? limits = null,}) {
  return _then(_DocumentList(
items: null == items ? _self._items : items // ignore: cast_nullable_to_non_nullable
as List<BookingDocument>,canUpload: null == canUpload ? _self.canUpload : canUpload // ignore: cast_nullable_to_non_nullable
as bool,readOnlyReason: freezed == readOnlyReason ? _self.readOnlyReason : readOnlyReason // ignore: cast_nullable_to_non_nullable
as String?,limits: null == limits ? _self.limits : limits // ignore: cast_nullable_to_non_nullable
as DocumentLimits,
  ));
}

/// Create a copy of DocumentList
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$DocumentLimitsCopyWith<$Res> get limits {
  
  return $DocumentLimitsCopyWith<$Res>(_self.limits, (value) {
    return _then(_self.copyWith(limits: value));
  });
}
}

// dart format on

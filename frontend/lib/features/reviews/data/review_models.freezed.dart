// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'review_models.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$OwnReview {

 String get id; String get bookingId; int get rating; int get professionalism; int get communication; int get timeliness; String? get comment;@JsonKey(unknownEnumValue: ReviewStatus.unknown) ReviewStatus get status; bool get canEdit; DateTime get editableUntil; DateTime? get editedAt; DateTime get createdAt;
/// Create a copy of OwnReview
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$OwnReviewCopyWith<OwnReview> get copyWith => _$OwnReviewCopyWithImpl<OwnReview>(this as OwnReview, _$identity);

  /// Serializes this OwnReview to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is OwnReview&&(identical(other.id, id) || other.id == id)&&(identical(other.bookingId, bookingId) || other.bookingId == bookingId)&&(identical(other.rating, rating) || other.rating == rating)&&(identical(other.professionalism, professionalism) || other.professionalism == professionalism)&&(identical(other.communication, communication) || other.communication == communication)&&(identical(other.timeliness, timeliness) || other.timeliness == timeliness)&&(identical(other.comment, comment) || other.comment == comment)&&(identical(other.status, status) || other.status == status)&&(identical(other.canEdit, canEdit) || other.canEdit == canEdit)&&(identical(other.editableUntil, editableUntil) || other.editableUntil == editableUntil)&&(identical(other.editedAt, editedAt) || other.editedAt == editedAt)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,bookingId,rating,professionalism,communication,timeliness,comment,status,canEdit,editableUntil,editedAt,createdAt);

@override
String toString() {
  return 'OwnReview(id: $id, bookingId: $bookingId, rating: $rating, professionalism: $professionalism, communication: $communication, timeliness: $timeliness, comment: $comment, status: $status, canEdit: $canEdit, editableUntil: $editableUntil, editedAt: $editedAt, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class $OwnReviewCopyWith<$Res>  {
  factory $OwnReviewCopyWith(OwnReview value, $Res Function(OwnReview) _then) = _$OwnReviewCopyWithImpl;
@useResult
$Res call({
 String id, String bookingId, int rating, int professionalism, int communication, int timeliness, String? comment,@JsonKey(unknownEnumValue: ReviewStatus.unknown) ReviewStatus status, bool canEdit, DateTime editableUntil, DateTime? editedAt, DateTime createdAt
});




}
/// @nodoc
class _$OwnReviewCopyWithImpl<$Res>
    implements $OwnReviewCopyWith<$Res> {
  _$OwnReviewCopyWithImpl(this._self, this._then);

  final OwnReview _self;
  final $Res Function(OwnReview) _then;

/// Create a copy of OwnReview
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? bookingId = null,Object? rating = null,Object? professionalism = null,Object? communication = null,Object? timeliness = null,Object? comment = freezed,Object? status = null,Object? canEdit = null,Object? editableUntil = null,Object? editedAt = freezed,Object? createdAt = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,bookingId: null == bookingId ? _self.bookingId : bookingId // ignore: cast_nullable_to_non_nullable
as String,rating: null == rating ? _self.rating : rating // ignore: cast_nullable_to_non_nullable
as int,professionalism: null == professionalism ? _self.professionalism : professionalism // ignore: cast_nullable_to_non_nullable
as int,communication: null == communication ? _self.communication : communication // ignore: cast_nullable_to_non_nullable
as int,timeliness: null == timeliness ? _self.timeliness : timeliness // ignore: cast_nullable_to_non_nullable
as int,comment: freezed == comment ? _self.comment : comment // ignore: cast_nullable_to_non_nullable
as String?,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as ReviewStatus,canEdit: null == canEdit ? _self.canEdit : canEdit // ignore: cast_nullable_to_non_nullable
as bool,editableUntil: null == editableUntil ? _self.editableUntil : editableUntil // ignore: cast_nullable_to_non_nullable
as DateTime,editedAt: freezed == editedAt ? _self.editedAt : editedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}

}


/// Adds pattern-matching-related methods to [OwnReview].
extension OwnReviewPatterns on OwnReview {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _OwnReview value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _OwnReview() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _OwnReview value)  $default,){
final _that = this;
switch (_that) {
case _OwnReview():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _OwnReview value)?  $default,){
final _that = this;
switch (_that) {
case _OwnReview() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String bookingId,  int rating,  int professionalism,  int communication,  int timeliness,  String? comment, @JsonKey(unknownEnumValue: ReviewStatus.unknown)  ReviewStatus status,  bool canEdit,  DateTime editableUntil,  DateTime? editedAt,  DateTime createdAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _OwnReview() when $default != null:
return $default(_that.id,_that.bookingId,_that.rating,_that.professionalism,_that.communication,_that.timeliness,_that.comment,_that.status,_that.canEdit,_that.editableUntil,_that.editedAt,_that.createdAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String bookingId,  int rating,  int professionalism,  int communication,  int timeliness,  String? comment, @JsonKey(unknownEnumValue: ReviewStatus.unknown)  ReviewStatus status,  bool canEdit,  DateTime editableUntil,  DateTime? editedAt,  DateTime createdAt)  $default,) {final _that = this;
switch (_that) {
case _OwnReview():
return $default(_that.id,_that.bookingId,_that.rating,_that.professionalism,_that.communication,_that.timeliness,_that.comment,_that.status,_that.canEdit,_that.editableUntil,_that.editedAt,_that.createdAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String bookingId,  int rating,  int professionalism,  int communication,  int timeliness,  String? comment, @JsonKey(unknownEnumValue: ReviewStatus.unknown)  ReviewStatus status,  bool canEdit,  DateTime editableUntil,  DateTime? editedAt,  DateTime createdAt)?  $default,) {final _that = this;
switch (_that) {
case _OwnReview() when $default != null:
return $default(_that.id,_that.bookingId,_that.rating,_that.professionalism,_that.communication,_that.timeliness,_that.comment,_that.status,_that.canEdit,_that.editableUntil,_that.editedAt,_that.createdAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _OwnReview implements OwnReview {
  const _OwnReview({required this.id, required this.bookingId, required this.rating, required this.professionalism, required this.communication, required this.timeliness, this.comment, @JsonKey(unknownEnumValue: ReviewStatus.unknown) required this.status, this.canEdit = false, required this.editableUntil, this.editedAt, required this.createdAt});
  factory _OwnReview.fromJson(Map<String, dynamic> json) => _$OwnReviewFromJson(json);

@override final  String id;
@override final  String bookingId;
@override final  int rating;
@override final  int professionalism;
@override final  int communication;
@override final  int timeliness;
@override final  String? comment;
@override@JsonKey(unknownEnumValue: ReviewStatus.unknown) final  ReviewStatus status;
@override@JsonKey() final  bool canEdit;
@override final  DateTime editableUntil;
@override final  DateTime? editedAt;
@override final  DateTime createdAt;

/// Create a copy of OwnReview
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$OwnReviewCopyWith<_OwnReview> get copyWith => __$OwnReviewCopyWithImpl<_OwnReview>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$OwnReviewToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _OwnReview&&(identical(other.id, id) || other.id == id)&&(identical(other.bookingId, bookingId) || other.bookingId == bookingId)&&(identical(other.rating, rating) || other.rating == rating)&&(identical(other.professionalism, professionalism) || other.professionalism == professionalism)&&(identical(other.communication, communication) || other.communication == communication)&&(identical(other.timeliness, timeliness) || other.timeliness == timeliness)&&(identical(other.comment, comment) || other.comment == comment)&&(identical(other.status, status) || other.status == status)&&(identical(other.canEdit, canEdit) || other.canEdit == canEdit)&&(identical(other.editableUntil, editableUntil) || other.editableUntil == editableUntil)&&(identical(other.editedAt, editedAt) || other.editedAt == editedAt)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,bookingId,rating,professionalism,communication,timeliness,comment,status,canEdit,editableUntil,editedAt,createdAt);

@override
String toString() {
  return 'OwnReview(id: $id, bookingId: $bookingId, rating: $rating, professionalism: $professionalism, communication: $communication, timeliness: $timeliness, comment: $comment, status: $status, canEdit: $canEdit, editableUntil: $editableUntil, editedAt: $editedAt, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class _$OwnReviewCopyWith<$Res> implements $OwnReviewCopyWith<$Res> {
  factory _$OwnReviewCopyWith(_OwnReview value, $Res Function(_OwnReview) _then) = __$OwnReviewCopyWithImpl;
@override @useResult
$Res call({
 String id, String bookingId, int rating, int professionalism, int communication, int timeliness, String? comment,@JsonKey(unknownEnumValue: ReviewStatus.unknown) ReviewStatus status, bool canEdit, DateTime editableUntil, DateTime? editedAt, DateTime createdAt
});




}
/// @nodoc
class __$OwnReviewCopyWithImpl<$Res>
    implements _$OwnReviewCopyWith<$Res> {
  __$OwnReviewCopyWithImpl(this._self, this._then);

  final _OwnReview _self;
  final $Res Function(_OwnReview) _then;

/// Create a copy of OwnReview
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? bookingId = null,Object? rating = null,Object? professionalism = null,Object? communication = null,Object? timeliness = null,Object? comment = freezed,Object? status = null,Object? canEdit = null,Object? editableUntil = null,Object? editedAt = freezed,Object? createdAt = null,}) {
  return _then(_OwnReview(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,bookingId: null == bookingId ? _self.bookingId : bookingId // ignore: cast_nullable_to_non_nullable
as String,rating: null == rating ? _self.rating : rating // ignore: cast_nullable_to_non_nullable
as int,professionalism: null == professionalism ? _self.professionalism : professionalism // ignore: cast_nullable_to_non_nullable
as int,communication: null == communication ? _self.communication : communication // ignore: cast_nullable_to_non_nullable
as int,timeliness: null == timeliness ? _self.timeliness : timeliness // ignore: cast_nullable_to_non_nullable
as int,comment: freezed == comment ? _self.comment : comment // ignore: cast_nullable_to_non_nullable
as String?,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as ReviewStatus,canEdit: null == canEdit ? _self.canEdit : canEdit // ignore: cast_nullable_to_non_nullable
as bool,editableUntil: null == editableUntil ? _self.editableUntil : editableUntil // ignore: cast_nullable_to_non_nullable
as DateTime,editedAt: freezed == editedAt ? _self.editedAt : editedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}


}


/// @nodoc
mixin _$BookingReview {

 OwnReview? get review; bool get canReview;@JsonKey(unknownEnumValue: ReviewBlocked.unknown) ReviewBlocked? get blockedReason; DateTime? get reviewUntil;
/// Create a copy of BookingReview
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$BookingReviewCopyWith<BookingReview> get copyWith => _$BookingReviewCopyWithImpl<BookingReview>(this as BookingReview, _$identity);

  /// Serializes this BookingReview to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is BookingReview&&(identical(other.review, review) || other.review == review)&&(identical(other.canReview, canReview) || other.canReview == canReview)&&(identical(other.blockedReason, blockedReason) || other.blockedReason == blockedReason)&&(identical(other.reviewUntil, reviewUntil) || other.reviewUntil == reviewUntil));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,review,canReview,blockedReason,reviewUntil);

@override
String toString() {
  return 'BookingReview(review: $review, canReview: $canReview, blockedReason: $blockedReason, reviewUntil: $reviewUntil)';
}


}

/// @nodoc
abstract mixin class $BookingReviewCopyWith<$Res>  {
  factory $BookingReviewCopyWith(BookingReview value, $Res Function(BookingReview) _then) = _$BookingReviewCopyWithImpl;
@useResult
$Res call({
 OwnReview? review, bool canReview,@JsonKey(unknownEnumValue: ReviewBlocked.unknown) ReviewBlocked? blockedReason, DateTime? reviewUntil
});


$OwnReviewCopyWith<$Res>? get review;

}
/// @nodoc
class _$BookingReviewCopyWithImpl<$Res>
    implements $BookingReviewCopyWith<$Res> {
  _$BookingReviewCopyWithImpl(this._self, this._then);

  final BookingReview _self;
  final $Res Function(BookingReview) _then;

/// Create a copy of BookingReview
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? review = freezed,Object? canReview = null,Object? blockedReason = freezed,Object? reviewUntil = freezed,}) {
  return _then(_self.copyWith(
review: freezed == review ? _self.review : review // ignore: cast_nullable_to_non_nullable
as OwnReview?,canReview: null == canReview ? _self.canReview : canReview // ignore: cast_nullable_to_non_nullable
as bool,blockedReason: freezed == blockedReason ? _self.blockedReason : blockedReason // ignore: cast_nullable_to_non_nullable
as ReviewBlocked?,reviewUntil: freezed == reviewUntil ? _self.reviewUntil : reviewUntil // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}
/// Create a copy of BookingReview
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$OwnReviewCopyWith<$Res>? get review {
    if (_self.review == null) {
    return null;
  }

  return $OwnReviewCopyWith<$Res>(_self.review!, (value) {
    return _then(_self.copyWith(review: value));
  });
}
}


/// Adds pattern-matching-related methods to [BookingReview].
extension BookingReviewPatterns on BookingReview {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _BookingReview value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _BookingReview() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _BookingReview value)  $default,){
final _that = this;
switch (_that) {
case _BookingReview():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _BookingReview value)?  $default,){
final _that = this;
switch (_that) {
case _BookingReview() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( OwnReview? review,  bool canReview, @JsonKey(unknownEnumValue: ReviewBlocked.unknown)  ReviewBlocked? blockedReason,  DateTime? reviewUntil)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _BookingReview() when $default != null:
return $default(_that.review,_that.canReview,_that.blockedReason,_that.reviewUntil);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( OwnReview? review,  bool canReview, @JsonKey(unknownEnumValue: ReviewBlocked.unknown)  ReviewBlocked? blockedReason,  DateTime? reviewUntil)  $default,) {final _that = this;
switch (_that) {
case _BookingReview():
return $default(_that.review,_that.canReview,_that.blockedReason,_that.reviewUntil);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( OwnReview? review,  bool canReview, @JsonKey(unknownEnumValue: ReviewBlocked.unknown)  ReviewBlocked? blockedReason,  DateTime? reviewUntil)?  $default,) {final _that = this;
switch (_that) {
case _BookingReview() when $default != null:
return $default(_that.review,_that.canReview,_that.blockedReason,_that.reviewUntil);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _BookingReview implements BookingReview {
  const _BookingReview({this.review, this.canReview = false, @JsonKey(unknownEnumValue: ReviewBlocked.unknown) this.blockedReason, this.reviewUntil});
  factory _BookingReview.fromJson(Map<String, dynamic> json) => _$BookingReviewFromJson(json);

@override final  OwnReview? review;
@override@JsonKey() final  bool canReview;
@override@JsonKey(unknownEnumValue: ReviewBlocked.unknown) final  ReviewBlocked? blockedReason;
@override final  DateTime? reviewUntil;

/// Create a copy of BookingReview
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$BookingReviewCopyWith<_BookingReview> get copyWith => __$BookingReviewCopyWithImpl<_BookingReview>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$BookingReviewToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _BookingReview&&(identical(other.review, review) || other.review == review)&&(identical(other.canReview, canReview) || other.canReview == canReview)&&(identical(other.blockedReason, blockedReason) || other.blockedReason == blockedReason)&&(identical(other.reviewUntil, reviewUntil) || other.reviewUntil == reviewUntil));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,review,canReview,blockedReason,reviewUntil);

@override
String toString() {
  return 'BookingReview(review: $review, canReview: $canReview, blockedReason: $blockedReason, reviewUntil: $reviewUntil)';
}


}

/// @nodoc
abstract mixin class _$BookingReviewCopyWith<$Res> implements $BookingReviewCopyWith<$Res> {
  factory _$BookingReviewCopyWith(_BookingReview value, $Res Function(_BookingReview) _then) = __$BookingReviewCopyWithImpl;
@override @useResult
$Res call({
 OwnReview? review, bool canReview,@JsonKey(unknownEnumValue: ReviewBlocked.unknown) ReviewBlocked? blockedReason, DateTime? reviewUntil
});


@override $OwnReviewCopyWith<$Res>? get review;

}
/// @nodoc
class __$BookingReviewCopyWithImpl<$Res>
    implements _$BookingReviewCopyWith<$Res> {
  __$BookingReviewCopyWithImpl(this._self, this._then);

  final _BookingReview _self;
  final $Res Function(_BookingReview) _then;

/// Create a copy of BookingReview
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? review = freezed,Object? canReview = null,Object? blockedReason = freezed,Object? reviewUntil = freezed,}) {
  return _then(_BookingReview(
review: freezed == review ? _self.review : review // ignore: cast_nullable_to_non_nullable
as OwnReview?,canReview: null == canReview ? _self.canReview : canReview // ignore: cast_nullable_to_non_nullable
as bool,blockedReason: freezed == blockedReason ? _self.blockedReason : blockedReason // ignore: cast_nullable_to_non_nullable
as ReviewBlocked?,reviewUntil: freezed == reviewUntil ? _self.reviewUntil : reviewUntil // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}

/// Create a copy of BookingReview
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$OwnReviewCopyWith<$Res>? get review {
    if (_self.review == null) {
    return null;
  }

  return $OwnReviewCopyWith<$Res>(_self.review!, (value) {
    return _then(_self.copyWith(review: value));
  });
}
}

// dart format on

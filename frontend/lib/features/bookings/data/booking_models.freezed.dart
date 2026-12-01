// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'booking_models.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$BookingCancellation {

 String get by; String? get reason; DateTime get at;
/// Create a copy of BookingCancellation
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$BookingCancellationCopyWith<BookingCancellation> get copyWith => _$BookingCancellationCopyWithImpl<BookingCancellation>(this as BookingCancellation, _$identity);

  /// Serializes this BookingCancellation to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is BookingCancellation&&(identical(other.by, by) || other.by == by)&&(identical(other.reason, reason) || other.reason == reason)&&(identical(other.at, at) || other.at == at));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,by,reason,at);

@override
String toString() {
  return 'BookingCancellation(by: $by, reason: $reason, at: $at)';
}


}

/// @nodoc
abstract mixin class $BookingCancellationCopyWith<$Res>  {
  factory $BookingCancellationCopyWith(BookingCancellation value, $Res Function(BookingCancellation) _then) = _$BookingCancellationCopyWithImpl;
@useResult
$Res call({
 String by, String? reason, DateTime at
});




}
/// @nodoc
class _$BookingCancellationCopyWithImpl<$Res>
    implements $BookingCancellationCopyWith<$Res> {
  _$BookingCancellationCopyWithImpl(this._self, this._then);

  final BookingCancellation _self;
  final $Res Function(BookingCancellation) _then;

/// Create a copy of BookingCancellation
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? by = null,Object? reason = freezed,Object? at = null,}) {
  return _then(_self.copyWith(
by: null == by ? _self.by : by // ignore: cast_nullable_to_non_nullable
as String,reason: freezed == reason ? _self.reason : reason // ignore: cast_nullable_to_non_nullable
as String?,at: null == at ? _self.at : at // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}

}


/// Adds pattern-matching-related methods to [BookingCancellation].
extension BookingCancellationPatterns on BookingCancellation {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _BookingCancellation value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _BookingCancellation() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _BookingCancellation value)  $default,){
final _that = this;
switch (_that) {
case _BookingCancellation():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _BookingCancellation value)?  $default,){
final _that = this;
switch (_that) {
case _BookingCancellation() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String by,  String? reason,  DateTime at)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _BookingCancellation() when $default != null:
return $default(_that.by,_that.reason,_that.at);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String by,  String? reason,  DateTime at)  $default,) {final _that = this;
switch (_that) {
case _BookingCancellation():
return $default(_that.by,_that.reason,_that.at);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String by,  String? reason,  DateTime at)?  $default,) {final _that = this;
switch (_that) {
case _BookingCancellation() when $default != null:
return $default(_that.by,_that.reason,_that.at);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _BookingCancellation implements BookingCancellation {
  const _BookingCancellation({required this.by, this.reason, required this.at});
  factory _BookingCancellation.fromJson(Map<String, dynamic> json) => _$BookingCancellationFromJson(json);

@override final  String by;
@override final  String? reason;
@override final  DateTime at;

/// Create a copy of BookingCancellation
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$BookingCancellationCopyWith<_BookingCancellation> get copyWith => __$BookingCancellationCopyWithImpl<_BookingCancellation>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$BookingCancellationToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _BookingCancellation&&(identical(other.by, by) || other.by == by)&&(identical(other.reason, reason) || other.reason == reason)&&(identical(other.at, at) || other.at == at));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,by,reason,at);

@override
String toString() {
  return 'BookingCancellation(by: $by, reason: $reason, at: $at)';
}


}

/// @nodoc
abstract mixin class _$BookingCancellationCopyWith<$Res> implements $BookingCancellationCopyWith<$Res> {
  factory _$BookingCancellationCopyWith(_BookingCancellation value, $Res Function(_BookingCancellation) _then) = __$BookingCancellationCopyWithImpl;
@override @useResult
$Res call({
 String by, String? reason, DateTime at
});




}
/// @nodoc
class __$BookingCancellationCopyWithImpl<$Res>
    implements _$BookingCancellationCopyWith<$Res> {
  __$BookingCancellationCopyWithImpl(this._self, this._then);

  final _BookingCancellation _self;
  final $Res Function(_BookingCancellation) _then;

/// Create a copy of BookingCancellation
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? by = null,Object? reason = freezed,Object? at = null,}) {
  return _then(_BookingCancellation(
by: null == by ? _self.by : by // ignore: cast_nullable_to_non_nullable
as String,reason: freezed == reason ? _self.reason : reason // ignore: cast_nullable_to_non_nullable
as String?,at: null == at ? _self.at : at // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}


}


/// @nodoc
mixin _$RescheduleRequest {

 DateTime get startAt; DateTime get endAt; String get requestedBy; DateTime get requestedAt; String? get reason;
/// Create a copy of RescheduleRequest
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$RescheduleRequestCopyWith<RescheduleRequest> get copyWith => _$RescheduleRequestCopyWithImpl<RescheduleRequest>(this as RescheduleRequest, _$identity);

  /// Serializes this RescheduleRequest to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is RescheduleRequest&&(identical(other.startAt, startAt) || other.startAt == startAt)&&(identical(other.endAt, endAt) || other.endAt == endAt)&&(identical(other.requestedBy, requestedBy) || other.requestedBy == requestedBy)&&(identical(other.requestedAt, requestedAt) || other.requestedAt == requestedAt)&&(identical(other.reason, reason) || other.reason == reason));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,startAt,endAt,requestedBy,requestedAt,reason);

@override
String toString() {
  return 'RescheduleRequest(startAt: $startAt, endAt: $endAt, requestedBy: $requestedBy, requestedAt: $requestedAt, reason: $reason)';
}


}

/// @nodoc
abstract mixin class $RescheduleRequestCopyWith<$Res>  {
  factory $RescheduleRequestCopyWith(RescheduleRequest value, $Res Function(RescheduleRequest) _then) = _$RescheduleRequestCopyWithImpl;
@useResult
$Res call({
 DateTime startAt, DateTime endAt, String requestedBy, DateTime requestedAt, String? reason
});




}
/// @nodoc
class _$RescheduleRequestCopyWithImpl<$Res>
    implements $RescheduleRequestCopyWith<$Res> {
  _$RescheduleRequestCopyWithImpl(this._self, this._then);

  final RescheduleRequest _self;
  final $Res Function(RescheduleRequest) _then;

/// Create a copy of RescheduleRequest
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? startAt = null,Object? endAt = null,Object? requestedBy = null,Object? requestedAt = null,Object? reason = freezed,}) {
  return _then(_self.copyWith(
startAt: null == startAt ? _self.startAt : startAt // ignore: cast_nullable_to_non_nullable
as DateTime,endAt: null == endAt ? _self.endAt : endAt // ignore: cast_nullable_to_non_nullable
as DateTime,requestedBy: null == requestedBy ? _self.requestedBy : requestedBy // ignore: cast_nullable_to_non_nullable
as String,requestedAt: null == requestedAt ? _self.requestedAt : requestedAt // ignore: cast_nullable_to_non_nullable
as DateTime,reason: freezed == reason ? _self.reason : reason // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [RescheduleRequest].
extension RescheduleRequestPatterns on RescheduleRequest {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _RescheduleRequest value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _RescheduleRequest() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _RescheduleRequest value)  $default,){
final _that = this;
switch (_that) {
case _RescheduleRequest():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _RescheduleRequest value)?  $default,){
final _that = this;
switch (_that) {
case _RescheduleRequest() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( DateTime startAt,  DateTime endAt,  String requestedBy,  DateTime requestedAt,  String? reason)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _RescheduleRequest() when $default != null:
return $default(_that.startAt,_that.endAt,_that.requestedBy,_that.requestedAt,_that.reason);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( DateTime startAt,  DateTime endAt,  String requestedBy,  DateTime requestedAt,  String? reason)  $default,) {final _that = this;
switch (_that) {
case _RescheduleRequest():
return $default(_that.startAt,_that.endAt,_that.requestedBy,_that.requestedAt,_that.reason);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( DateTime startAt,  DateTime endAt,  String requestedBy,  DateTime requestedAt,  String? reason)?  $default,) {final _that = this;
switch (_that) {
case _RescheduleRequest() when $default != null:
return $default(_that.startAt,_that.endAt,_that.requestedBy,_that.requestedAt,_that.reason);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _RescheduleRequest implements RescheduleRequest {
  const _RescheduleRequest({required this.startAt, required this.endAt, required this.requestedBy, required this.requestedAt, this.reason});
  factory _RescheduleRequest.fromJson(Map<String, dynamic> json) => _$RescheduleRequestFromJson(json);

@override final  DateTime startAt;
@override final  DateTime endAt;
@override final  String requestedBy;
@override final  DateTime requestedAt;
@override final  String? reason;

/// Create a copy of RescheduleRequest
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$RescheduleRequestCopyWith<_RescheduleRequest> get copyWith => __$RescheduleRequestCopyWithImpl<_RescheduleRequest>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$RescheduleRequestToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _RescheduleRequest&&(identical(other.startAt, startAt) || other.startAt == startAt)&&(identical(other.endAt, endAt) || other.endAt == endAt)&&(identical(other.requestedBy, requestedBy) || other.requestedBy == requestedBy)&&(identical(other.requestedAt, requestedAt) || other.requestedAt == requestedAt)&&(identical(other.reason, reason) || other.reason == reason));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,startAt,endAt,requestedBy,requestedAt,reason);

@override
String toString() {
  return 'RescheduleRequest(startAt: $startAt, endAt: $endAt, requestedBy: $requestedBy, requestedAt: $requestedAt, reason: $reason)';
}


}

/// @nodoc
abstract mixin class _$RescheduleRequestCopyWith<$Res> implements $RescheduleRequestCopyWith<$Res> {
  factory _$RescheduleRequestCopyWith(_RescheduleRequest value, $Res Function(_RescheduleRequest) _then) = __$RescheduleRequestCopyWithImpl;
@override @useResult
$Res call({
 DateTime startAt, DateTime endAt, String requestedBy, DateTime requestedAt, String? reason
});




}
/// @nodoc
class __$RescheduleRequestCopyWithImpl<$Res>
    implements _$RescheduleRequestCopyWith<$Res> {
  __$RescheduleRequestCopyWithImpl(this._self, this._then);

  final _RescheduleRequest _self;
  final $Res Function(_RescheduleRequest) _then;

/// Create a copy of RescheduleRequest
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? startAt = null,Object? endAt = null,Object? requestedBy = null,Object? requestedAt = null,Object? reason = freezed,}) {
  return _then(_RescheduleRequest(
startAt: null == startAt ? _self.startAt : startAt // ignore: cast_nullable_to_non_nullable
as DateTime,endAt: null == endAt ? _self.endAt : endAt // ignore: cast_nullable_to_non_nullable
as DateTime,requestedBy: null == requestedBy ? _self.requestedBy : requestedBy // ignore: cast_nullable_to_non_nullable
as String,requestedAt: null == requestedAt ? _self.requestedAt : requestedAt // ignore: cast_nullable_to_non_nullable
as DateTime,reason: freezed == reason ? _self.reason : reason // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}


/// @nodoc
mixin _$Booking {

 String get id; String get reference;@JsonKey(unknownEnumValue: BookingStatus.unknown) BookingStatus get status; String get lawyerId; String get lawyerName;/// Shown to the lawyer only.
 String? get clientName; String get lawyerServiceId; String get serviceTitle;@JsonKey(fromJson: modeFromJson, toJson: modeToJson) ConsultationMode get mode; DateTime get startAt; DateTime get endAt; DateTime? get holdExpiresAt; DateTime? get acceptBy; ClientPrice get price; int get refundAmount; BookingCancellation? get cancellation; String? get rejectionReason; RescheduleRequest? get reschedule; int get rescheduleCount; DateTime? get paidAt; DateTime? get acceptedAt; DateTime? get startedAt; DateTime? get completedAt; DateTime? get refundedAt; List<String> get allowedActions; DateTime get createdAt;
/// Create a copy of Booking
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$BookingCopyWith<Booking> get copyWith => _$BookingCopyWithImpl<Booking>(this as Booking, _$identity);

  /// Serializes this Booking to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Booking&&(identical(other.id, id) || other.id == id)&&(identical(other.reference, reference) || other.reference == reference)&&(identical(other.status, status) || other.status == status)&&(identical(other.lawyerId, lawyerId) || other.lawyerId == lawyerId)&&(identical(other.lawyerName, lawyerName) || other.lawyerName == lawyerName)&&(identical(other.clientName, clientName) || other.clientName == clientName)&&(identical(other.lawyerServiceId, lawyerServiceId) || other.lawyerServiceId == lawyerServiceId)&&(identical(other.serviceTitle, serviceTitle) || other.serviceTitle == serviceTitle)&&(identical(other.mode, mode) || other.mode == mode)&&(identical(other.startAt, startAt) || other.startAt == startAt)&&(identical(other.endAt, endAt) || other.endAt == endAt)&&(identical(other.holdExpiresAt, holdExpiresAt) || other.holdExpiresAt == holdExpiresAt)&&(identical(other.acceptBy, acceptBy) || other.acceptBy == acceptBy)&&(identical(other.price, price) || other.price == price)&&(identical(other.refundAmount, refundAmount) || other.refundAmount == refundAmount)&&(identical(other.cancellation, cancellation) || other.cancellation == cancellation)&&(identical(other.rejectionReason, rejectionReason) || other.rejectionReason == rejectionReason)&&(identical(other.reschedule, reschedule) || other.reschedule == reschedule)&&(identical(other.rescheduleCount, rescheduleCount) || other.rescheduleCount == rescheduleCount)&&(identical(other.paidAt, paidAt) || other.paidAt == paidAt)&&(identical(other.acceptedAt, acceptedAt) || other.acceptedAt == acceptedAt)&&(identical(other.startedAt, startedAt) || other.startedAt == startedAt)&&(identical(other.completedAt, completedAt) || other.completedAt == completedAt)&&(identical(other.refundedAt, refundedAt) || other.refundedAt == refundedAt)&&const DeepCollectionEquality().equals(other.allowedActions, allowedActions)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hashAll([runtimeType,id,reference,status,lawyerId,lawyerName,clientName,lawyerServiceId,serviceTitle,mode,startAt,endAt,holdExpiresAt,acceptBy,price,refundAmount,cancellation,rejectionReason,reschedule,rescheduleCount,paidAt,acceptedAt,startedAt,completedAt,refundedAt,const DeepCollectionEquality().hash(allowedActions),createdAt]);

@override
String toString() {
  return 'Booking(id: $id, reference: $reference, status: $status, lawyerId: $lawyerId, lawyerName: $lawyerName, clientName: $clientName, lawyerServiceId: $lawyerServiceId, serviceTitle: $serviceTitle, mode: $mode, startAt: $startAt, endAt: $endAt, holdExpiresAt: $holdExpiresAt, acceptBy: $acceptBy, price: $price, refundAmount: $refundAmount, cancellation: $cancellation, rejectionReason: $rejectionReason, reschedule: $reschedule, rescheduleCount: $rescheduleCount, paidAt: $paidAt, acceptedAt: $acceptedAt, startedAt: $startedAt, completedAt: $completedAt, refundedAt: $refundedAt, allowedActions: $allowedActions, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class $BookingCopyWith<$Res>  {
  factory $BookingCopyWith(Booking value, $Res Function(Booking) _then) = _$BookingCopyWithImpl;
@useResult
$Res call({
 String id, String reference,@JsonKey(unknownEnumValue: BookingStatus.unknown) BookingStatus status, String lawyerId, String lawyerName, String? clientName, String lawyerServiceId, String serviceTitle,@JsonKey(fromJson: modeFromJson, toJson: modeToJson) ConsultationMode mode, DateTime startAt, DateTime endAt, DateTime? holdExpiresAt, DateTime? acceptBy, ClientPrice price, int refundAmount, BookingCancellation? cancellation, String? rejectionReason, RescheduleRequest? reschedule, int rescheduleCount, DateTime? paidAt, DateTime? acceptedAt, DateTime? startedAt, DateTime? completedAt, DateTime? refundedAt, List<String> allowedActions, DateTime createdAt
});


$ClientPriceCopyWith<$Res> get price;$BookingCancellationCopyWith<$Res>? get cancellation;$RescheduleRequestCopyWith<$Res>? get reschedule;

}
/// @nodoc
class _$BookingCopyWithImpl<$Res>
    implements $BookingCopyWith<$Res> {
  _$BookingCopyWithImpl(this._self, this._then);

  final Booking _self;
  final $Res Function(Booking) _then;

/// Create a copy of Booking
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? reference = null,Object? status = null,Object? lawyerId = null,Object? lawyerName = null,Object? clientName = freezed,Object? lawyerServiceId = null,Object? serviceTitle = null,Object? mode = null,Object? startAt = null,Object? endAt = null,Object? holdExpiresAt = freezed,Object? acceptBy = freezed,Object? price = null,Object? refundAmount = null,Object? cancellation = freezed,Object? rejectionReason = freezed,Object? reschedule = freezed,Object? rescheduleCount = null,Object? paidAt = freezed,Object? acceptedAt = freezed,Object? startedAt = freezed,Object? completedAt = freezed,Object? refundedAt = freezed,Object? allowedActions = null,Object? createdAt = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,reference: null == reference ? _self.reference : reference // ignore: cast_nullable_to_non_nullable
as String,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as BookingStatus,lawyerId: null == lawyerId ? _self.lawyerId : lawyerId // ignore: cast_nullable_to_non_nullable
as String,lawyerName: null == lawyerName ? _self.lawyerName : lawyerName // ignore: cast_nullable_to_non_nullable
as String,clientName: freezed == clientName ? _self.clientName : clientName // ignore: cast_nullable_to_non_nullable
as String?,lawyerServiceId: null == lawyerServiceId ? _self.lawyerServiceId : lawyerServiceId // ignore: cast_nullable_to_non_nullable
as String,serviceTitle: null == serviceTitle ? _self.serviceTitle : serviceTitle // ignore: cast_nullable_to_non_nullable
as String,mode: null == mode ? _self.mode : mode // ignore: cast_nullable_to_non_nullable
as ConsultationMode,startAt: null == startAt ? _self.startAt : startAt // ignore: cast_nullable_to_non_nullable
as DateTime,endAt: null == endAt ? _self.endAt : endAt // ignore: cast_nullable_to_non_nullable
as DateTime,holdExpiresAt: freezed == holdExpiresAt ? _self.holdExpiresAt : holdExpiresAt // ignore: cast_nullable_to_non_nullable
as DateTime?,acceptBy: freezed == acceptBy ? _self.acceptBy : acceptBy // ignore: cast_nullable_to_non_nullable
as DateTime?,price: null == price ? _self.price : price // ignore: cast_nullable_to_non_nullable
as ClientPrice,refundAmount: null == refundAmount ? _self.refundAmount : refundAmount // ignore: cast_nullable_to_non_nullable
as int,cancellation: freezed == cancellation ? _self.cancellation : cancellation // ignore: cast_nullable_to_non_nullable
as BookingCancellation?,rejectionReason: freezed == rejectionReason ? _self.rejectionReason : rejectionReason // ignore: cast_nullable_to_non_nullable
as String?,reschedule: freezed == reschedule ? _self.reschedule : reschedule // ignore: cast_nullable_to_non_nullable
as RescheduleRequest?,rescheduleCount: null == rescheduleCount ? _self.rescheduleCount : rescheduleCount // ignore: cast_nullable_to_non_nullable
as int,paidAt: freezed == paidAt ? _self.paidAt : paidAt // ignore: cast_nullable_to_non_nullable
as DateTime?,acceptedAt: freezed == acceptedAt ? _self.acceptedAt : acceptedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,startedAt: freezed == startedAt ? _self.startedAt : startedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,completedAt: freezed == completedAt ? _self.completedAt : completedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,refundedAt: freezed == refundedAt ? _self.refundedAt : refundedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,allowedActions: null == allowedActions ? _self.allowedActions : allowedActions // ignore: cast_nullable_to_non_nullable
as List<String>,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}
/// Create a copy of Booking
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ClientPriceCopyWith<$Res> get price {
  
  return $ClientPriceCopyWith<$Res>(_self.price, (value) {
    return _then(_self.copyWith(price: value));
  });
}/// Create a copy of Booking
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$BookingCancellationCopyWith<$Res>? get cancellation {
    if (_self.cancellation == null) {
    return null;
  }

  return $BookingCancellationCopyWith<$Res>(_self.cancellation!, (value) {
    return _then(_self.copyWith(cancellation: value));
  });
}/// Create a copy of Booking
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$RescheduleRequestCopyWith<$Res>? get reschedule {
    if (_self.reschedule == null) {
    return null;
  }

  return $RescheduleRequestCopyWith<$Res>(_self.reschedule!, (value) {
    return _then(_self.copyWith(reschedule: value));
  });
}
}


/// Adds pattern-matching-related methods to [Booking].
extension BookingPatterns on Booking {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Booking value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Booking() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Booking value)  $default,){
final _that = this;
switch (_that) {
case _Booking():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Booking value)?  $default,){
final _that = this;
switch (_that) {
case _Booking() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String reference, @JsonKey(unknownEnumValue: BookingStatus.unknown)  BookingStatus status,  String lawyerId,  String lawyerName,  String? clientName,  String lawyerServiceId,  String serviceTitle, @JsonKey(fromJson: modeFromJson, toJson: modeToJson)  ConsultationMode mode,  DateTime startAt,  DateTime endAt,  DateTime? holdExpiresAt,  DateTime? acceptBy,  ClientPrice price,  int refundAmount,  BookingCancellation? cancellation,  String? rejectionReason,  RescheduleRequest? reschedule,  int rescheduleCount,  DateTime? paidAt,  DateTime? acceptedAt,  DateTime? startedAt,  DateTime? completedAt,  DateTime? refundedAt,  List<String> allowedActions,  DateTime createdAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Booking() when $default != null:
return $default(_that.id,_that.reference,_that.status,_that.lawyerId,_that.lawyerName,_that.clientName,_that.lawyerServiceId,_that.serviceTitle,_that.mode,_that.startAt,_that.endAt,_that.holdExpiresAt,_that.acceptBy,_that.price,_that.refundAmount,_that.cancellation,_that.rejectionReason,_that.reschedule,_that.rescheduleCount,_that.paidAt,_that.acceptedAt,_that.startedAt,_that.completedAt,_that.refundedAt,_that.allowedActions,_that.createdAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String reference, @JsonKey(unknownEnumValue: BookingStatus.unknown)  BookingStatus status,  String lawyerId,  String lawyerName,  String? clientName,  String lawyerServiceId,  String serviceTitle, @JsonKey(fromJson: modeFromJson, toJson: modeToJson)  ConsultationMode mode,  DateTime startAt,  DateTime endAt,  DateTime? holdExpiresAt,  DateTime? acceptBy,  ClientPrice price,  int refundAmount,  BookingCancellation? cancellation,  String? rejectionReason,  RescheduleRequest? reschedule,  int rescheduleCount,  DateTime? paidAt,  DateTime? acceptedAt,  DateTime? startedAt,  DateTime? completedAt,  DateTime? refundedAt,  List<String> allowedActions,  DateTime createdAt)  $default,) {final _that = this;
switch (_that) {
case _Booking():
return $default(_that.id,_that.reference,_that.status,_that.lawyerId,_that.lawyerName,_that.clientName,_that.lawyerServiceId,_that.serviceTitle,_that.mode,_that.startAt,_that.endAt,_that.holdExpiresAt,_that.acceptBy,_that.price,_that.refundAmount,_that.cancellation,_that.rejectionReason,_that.reschedule,_that.rescheduleCount,_that.paidAt,_that.acceptedAt,_that.startedAt,_that.completedAt,_that.refundedAt,_that.allowedActions,_that.createdAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String reference, @JsonKey(unknownEnumValue: BookingStatus.unknown)  BookingStatus status,  String lawyerId,  String lawyerName,  String? clientName,  String lawyerServiceId,  String serviceTitle, @JsonKey(fromJson: modeFromJson, toJson: modeToJson)  ConsultationMode mode,  DateTime startAt,  DateTime endAt,  DateTime? holdExpiresAt,  DateTime? acceptBy,  ClientPrice price,  int refundAmount,  BookingCancellation? cancellation,  String? rejectionReason,  RescheduleRequest? reschedule,  int rescheduleCount,  DateTime? paidAt,  DateTime? acceptedAt,  DateTime? startedAt,  DateTime? completedAt,  DateTime? refundedAt,  List<String> allowedActions,  DateTime createdAt)?  $default,) {final _that = this;
switch (_that) {
case _Booking() when $default != null:
return $default(_that.id,_that.reference,_that.status,_that.lawyerId,_that.lawyerName,_that.clientName,_that.lawyerServiceId,_that.serviceTitle,_that.mode,_that.startAt,_that.endAt,_that.holdExpiresAt,_that.acceptBy,_that.price,_that.refundAmount,_that.cancellation,_that.rejectionReason,_that.reschedule,_that.rescheduleCount,_that.paidAt,_that.acceptedAt,_that.startedAt,_that.completedAt,_that.refundedAt,_that.allowedActions,_that.createdAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _Booking extends Booking {
  const _Booking({required this.id, required this.reference, @JsonKey(unknownEnumValue: BookingStatus.unknown) required this.status, required this.lawyerId, required this.lawyerName, this.clientName, required this.lawyerServiceId, required this.serviceTitle, @JsonKey(fromJson: modeFromJson, toJson: modeToJson) required this.mode, required this.startAt, required this.endAt, this.holdExpiresAt, this.acceptBy, required this.price, this.refundAmount = 0, this.cancellation, this.rejectionReason, this.reschedule, this.rescheduleCount = 0, this.paidAt, this.acceptedAt, this.startedAt, this.completedAt, this.refundedAt, final  List<String> allowedActions = const <String>[], required this.createdAt}): _allowedActions = allowedActions,super._();
  factory _Booking.fromJson(Map<String, dynamic> json) => _$BookingFromJson(json);

@override final  String id;
@override final  String reference;
@override@JsonKey(unknownEnumValue: BookingStatus.unknown) final  BookingStatus status;
@override final  String lawyerId;
@override final  String lawyerName;
/// Shown to the lawyer only.
@override final  String? clientName;
@override final  String lawyerServiceId;
@override final  String serviceTitle;
@override@JsonKey(fromJson: modeFromJson, toJson: modeToJson) final  ConsultationMode mode;
@override final  DateTime startAt;
@override final  DateTime endAt;
@override final  DateTime? holdExpiresAt;
@override final  DateTime? acceptBy;
@override final  ClientPrice price;
@override@JsonKey() final  int refundAmount;
@override final  BookingCancellation? cancellation;
@override final  String? rejectionReason;
@override final  RescheduleRequest? reschedule;
@override@JsonKey() final  int rescheduleCount;
@override final  DateTime? paidAt;
@override final  DateTime? acceptedAt;
@override final  DateTime? startedAt;
@override final  DateTime? completedAt;
@override final  DateTime? refundedAt;
 final  List<String> _allowedActions;
@override@JsonKey() List<String> get allowedActions {
  if (_allowedActions is EqualUnmodifiableListView) return _allowedActions;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_allowedActions);
}

@override final  DateTime createdAt;

/// Create a copy of Booking
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$BookingCopyWith<_Booking> get copyWith => __$BookingCopyWithImpl<_Booking>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$BookingToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _Booking&&(identical(other.id, id) || other.id == id)&&(identical(other.reference, reference) || other.reference == reference)&&(identical(other.status, status) || other.status == status)&&(identical(other.lawyerId, lawyerId) || other.lawyerId == lawyerId)&&(identical(other.lawyerName, lawyerName) || other.lawyerName == lawyerName)&&(identical(other.clientName, clientName) || other.clientName == clientName)&&(identical(other.lawyerServiceId, lawyerServiceId) || other.lawyerServiceId == lawyerServiceId)&&(identical(other.serviceTitle, serviceTitle) || other.serviceTitle == serviceTitle)&&(identical(other.mode, mode) || other.mode == mode)&&(identical(other.startAt, startAt) || other.startAt == startAt)&&(identical(other.endAt, endAt) || other.endAt == endAt)&&(identical(other.holdExpiresAt, holdExpiresAt) || other.holdExpiresAt == holdExpiresAt)&&(identical(other.acceptBy, acceptBy) || other.acceptBy == acceptBy)&&(identical(other.price, price) || other.price == price)&&(identical(other.refundAmount, refundAmount) || other.refundAmount == refundAmount)&&(identical(other.cancellation, cancellation) || other.cancellation == cancellation)&&(identical(other.rejectionReason, rejectionReason) || other.rejectionReason == rejectionReason)&&(identical(other.reschedule, reschedule) || other.reschedule == reschedule)&&(identical(other.rescheduleCount, rescheduleCount) || other.rescheduleCount == rescheduleCount)&&(identical(other.paidAt, paidAt) || other.paidAt == paidAt)&&(identical(other.acceptedAt, acceptedAt) || other.acceptedAt == acceptedAt)&&(identical(other.startedAt, startedAt) || other.startedAt == startedAt)&&(identical(other.completedAt, completedAt) || other.completedAt == completedAt)&&(identical(other.refundedAt, refundedAt) || other.refundedAt == refundedAt)&&const DeepCollectionEquality().equals(other._allowedActions, _allowedActions)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hashAll([runtimeType,id,reference,status,lawyerId,lawyerName,clientName,lawyerServiceId,serviceTitle,mode,startAt,endAt,holdExpiresAt,acceptBy,price,refundAmount,cancellation,rejectionReason,reschedule,rescheduleCount,paidAt,acceptedAt,startedAt,completedAt,refundedAt,const DeepCollectionEquality().hash(_allowedActions),createdAt]);

@override
String toString() {
  return 'Booking(id: $id, reference: $reference, status: $status, lawyerId: $lawyerId, lawyerName: $lawyerName, clientName: $clientName, lawyerServiceId: $lawyerServiceId, serviceTitle: $serviceTitle, mode: $mode, startAt: $startAt, endAt: $endAt, holdExpiresAt: $holdExpiresAt, acceptBy: $acceptBy, price: $price, refundAmount: $refundAmount, cancellation: $cancellation, rejectionReason: $rejectionReason, reschedule: $reschedule, rescheduleCount: $rescheduleCount, paidAt: $paidAt, acceptedAt: $acceptedAt, startedAt: $startedAt, completedAt: $completedAt, refundedAt: $refundedAt, allowedActions: $allowedActions, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class _$BookingCopyWith<$Res> implements $BookingCopyWith<$Res> {
  factory _$BookingCopyWith(_Booking value, $Res Function(_Booking) _then) = __$BookingCopyWithImpl;
@override @useResult
$Res call({
 String id, String reference,@JsonKey(unknownEnumValue: BookingStatus.unknown) BookingStatus status, String lawyerId, String lawyerName, String? clientName, String lawyerServiceId, String serviceTitle,@JsonKey(fromJson: modeFromJson, toJson: modeToJson) ConsultationMode mode, DateTime startAt, DateTime endAt, DateTime? holdExpiresAt, DateTime? acceptBy, ClientPrice price, int refundAmount, BookingCancellation? cancellation, String? rejectionReason, RescheduleRequest? reschedule, int rescheduleCount, DateTime? paidAt, DateTime? acceptedAt, DateTime? startedAt, DateTime? completedAt, DateTime? refundedAt, List<String> allowedActions, DateTime createdAt
});


@override $ClientPriceCopyWith<$Res> get price;@override $BookingCancellationCopyWith<$Res>? get cancellation;@override $RescheduleRequestCopyWith<$Res>? get reschedule;

}
/// @nodoc
class __$BookingCopyWithImpl<$Res>
    implements _$BookingCopyWith<$Res> {
  __$BookingCopyWithImpl(this._self, this._then);

  final _Booking _self;
  final $Res Function(_Booking) _then;

/// Create a copy of Booking
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? reference = null,Object? status = null,Object? lawyerId = null,Object? lawyerName = null,Object? clientName = freezed,Object? lawyerServiceId = null,Object? serviceTitle = null,Object? mode = null,Object? startAt = null,Object? endAt = null,Object? holdExpiresAt = freezed,Object? acceptBy = freezed,Object? price = null,Object? refundAmount = null,Object? cancellation = freezed,Object? rejectionReason = freezed,Object? reschedule = freezed,Object? rescheduleCount = null,Object? paidAt = freezed,Object? acceptedAt = freezed,Object? startedAt = freezed,Object? completedAt = freezed,Object? refundedAt = freezed,Object? allowedActions = null,Object? createdAt = null,}) {
  return _then(_Booking(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,reference: null == reference ? _self.reference : reference // ignore: cast_nullable_to_non_nullable
as String,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as BookingStatus,lawyerId: null == lawyerId ? _self.lawyerId : lawyerId // ignore: cast_nullable_to_non_nullable
as String,lawyerName: null == lawyerName ? _self.lawyerName : lawyerName // ignore: cast_nullable_to_non_nullable
as String,clientName: freezed == clientName ? _self.clientName : clientName // ignore: cast_nullable_to_non_nullable
as String?,lawyerServiceId: null == lawyerServiceId ? _self.lawyerServiceId : lawyerServiceId // ignore: cast_nullable_to_non_nullable
as String,serviceTitle: null == serviceTitle ? _self.serviceTitle : serviceTitle // ignore: cast_nullable_to_non_nullable
as String,mode: null == mode ? _self.mode : mode // ignore: cast_nullable_to_non_nullable
as ConsultationMode,startAt: null == startAt ? _self.startAt : startAt // ignore: cast_nullable_to_non_nullable
as DateTime,endAt: null == endAt ? _self.endAt : endAt // ignore: cast_nullable_to_non_nullable
as DateTime,holdExpiresAt: freezed == holdExpiresAt ? _self.holdExpiresAt : holdExpiresAt // ignore: cast_nullable_to_non_nullable
as DateTime?,acceptBy: freezed == acceptBy ? _self.acceptBy : acceptBy // ignore: cast_nullable_to_non_nullable
as DateTime?,price: null == price ? _self.price : price // ignore: cast_nullable_to_non_nullable
as ClientPrice,refundAmount: null == refundAmount ? _self.refundAmount : refundAmount // ignore: cast_nullable_to_non_nullable
as int,cancellation: freezed == cancellation ? _self.cancellation : cancellation // ignore: cast_nullable_to_non_nullable
as BookingCancellation?,rejectionReason: freezed == rejectionReason ? _self.rejectionReason : rejectionReason // ignore: cast_nullable_to_non_nullable
as String?,reschedule: freezed == reschedule ? _self.reschedule : reschedule // ignore: cast_nullable_to_non_nullable
as RescheduleRequest?,rescheduleCount: null == rescheduleCount ? _self.rescheduleCount : rescheduleCount // ignore: cast_nullable_to_non_nullable
as int,paidAt: freezed == paidAt ? _self.paidAt : paidAt // ignore: cast_nullable_to_non_nullable
as DateTime?,acceptedAt: freezed == acceptedAt ? _self.acceptedAt : acceptedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,startedAt: freezed == startedAt ? _self.startedAt : startedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,completedAt: freezed == completedAt ? _self.completedAt : completedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,refundedAt: freezed == refundedAt ? _self.refundedAt : refundedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,allowedActions: null == allowedActions ? _self._allowedActions : allowedActions // ignore: cast_nullable_to_non_nullable
as List<String>,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}

/// Create a copy of Booking
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ClientPriceCopyWith<$Res> get price {
  
  return $ClientPriceCopyWith<$Res>(_self.price, (value) {
    return _then(_self.copyWith(price: value));
  });
}/// Create a copy of Booking
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$BookingCancellationCopyWith<$Res>? get cancellation {
    if (_self.cancellation == null) {
    return null;
  }

  return $BookingCancellationCopyWith<$Res>(_self.cancellation!, (value) {
    return _then(_self.copyWith(cancellation: value));
  });
}/// Create a copy of Booking
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$RescheduleRequestCopyWith<$Res>? get reschedule {
    if (_self.reschedule == null) {
    return null;
  }

  return $RescheduleRequestCopyWith<$Res>(_self.reschedule!, (value) {
    return _then(_self.copyWith(reschedule: value));
  });
}
}

// dart format on

// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'consultation_models.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$ConsultationParticipant {

@JsonKey(unknownEnumValue: ConsultationRole.unknown) ConsultationRole get role; String get name; bool get isMe; bool get inRoom; DateTime? get firstJoinedAt; DateTime? get lastLeftAt; int get totalSeconds; int get lateBySeconds; int get leftEarlyBySeconds;
/// Create a copy of ConsultationParticipant
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ConsultationParticipantCopyWith<ConsultationParticipant> get copyWith => _$ConsultationParticipantCopyWithImpl<ConsultationParticipant>(this as ConsultationParticipant, _$identity);

  /// Serializes this ConsultationParticipant to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ConsultationParticipant&&(identical(other.role, role) || other.role == role)&&(identical(other.name, name) || other.name == name)&&(identical(other.isMe, isMe) || other.isMe == isMe)&&(identical(other.inRoom, inRoom) || other.inRoom == inRoom)&&(identical(other.firstJoinedAt, firstJoinedAt) || other.firstJoinedAt == firstJoinedAt)&&(identical(other.lastLeftAt, lastLeftAt) || other.lastLeftAt == lastLeftAt)&&(identical(other.totalSeconds, totalSeconds) || other.totalSeconds == totalSeconds)&&(identical(other.lateBySeconds, lateBySeconds) || other.lateBySeconds == lateBySeconds)&&(identical(other.leftEarlyBySeconds, leftEarlyBySeconds) || other.leftEarlyBySeconds == leftEarlyBySeconds));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,role,name,isMe,inRoom,firstJoinedAt,lastLeftAt,totalSeconds,lateBySeconds,leftEarlyBySeconds);

@override
String toString() {
  return 'ConsultationParticipant(role: $role, name: $name, isMe: $isMe, inRoom: $inRoom, firstJoinedAt: $firstJoinedAt, lastLeftAt: $lastLeftAt, totalSeconds: $totalSeconds, lateBySeconds: $lateBySeconds, leftEarlyBySeconds: $leftEarlyBySeconds)';
}


}

/// @nodoc
abstract mixin class $ConsultationParticipantCopyWith<$Res>  {
  factory $ConsultationParticipantCopyWith(ConsultationParticipant value, $Res Function(ConsultationParticipant) _then) = _$ConsultationParticipantCopyWithImpl;
@useResult
$Res call({
@JsonKey(unknownEnumValue: ConsultationRole.unknown) ConsultationRole role, String name, bool isMe, bool inRoom, DateTime? firstJoinedAt, DateTime? lastLeftAt, int totalSeconds, int lateBySeconds, int leftEarlyBySeconds
});




}
/// @nodoc
class _$ConsultationParticipantCopyWithImpl<$Res>
    implements $ConsultationParticipantCopyWith<$Res> {
  _$ConsultationParticipantCopyWithImpl(this._self, this._then);

  final ConsultationParticipant _self;
  final $Res Function(ConsultationParticipant) _then;

/// Create a copy of ConsultationParticipant
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? role = null,Object? name = null,Object? isMe = null,Object? inRoom = null,Object? firstJoinedAt = freezed,Object? lastLeftAt = freezed,Object? totalSeconds = null,Object? lateBySeconds = null,Object? leftEarlyBySeconds = null,}) {
  return _then(_self.copyWith(
role: null == role ? _self.role : role // ignore: cast_nullable_to_non_nullable
as ConsultationRole,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,isMe: null == isMe ? _self.isMe : isMe // ignore: cast_nullable_to_non_nullable
as bool,inRoom: null == inRoom ? _self.inRoom : inRoom // ignore: cast_nullable_to_non_nullable
as bool,firstJoinedAt: freezed == firstJoinedAt ? _self.firstJoinedAt : firstJoinedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,lastLeftAt: freezed == lastLeftAt ? _self.lastLeftAt : lastLeftAt // ignore: cast_nullable_to_non_nullable
as DateTime?,totalSeconds: null == totalSeconds ? _self.totalSeconds : totalSeconds // ignore: cast_nullable_to_non_nullable
as int,lateBySeconds: null == lateBySeconds ? _self.lateBySeconds : lateBySeconds // ignore: cast_nullable_to_non_nullable
as int,leftEarlyBySeconds: null == leftEarlyBySeconds ? _self.leftEarlyBySeconds : leftEarlyBySeconds // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}


/// Adds pattern-matching-related methods to [ConsultationParticipant].
extension ConsultationParticipantPatterns on ConsultationParticipant {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ConsultationParticipant value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ConsultationParticipant() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ConsultationParticipant value)  $default,){
final _that = this;
switch (_that) {
case _ConsultationParticipant():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ConsultationParticipant value)?  $default,){
final _that = this;
switch (_that) {
case _ConsultationParticipant() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function(@JsonKey(unknownEnumValue: ConsultationRole.unknown)  ConsultationRole role,  String name,  bool isMe,  bool inRoom,  DateTime? firstJoinedAt,  DateTime? lastLeftAt,  int totalSeconds,  int lateBySeconds,  int leftEarlyBySeconds)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ConsultationParticipant() when $default != null:
return $default(_that.role,_that.name,_that.isMe,_that.inRoom,_that.firstJoinedAt,_that.lastLeftAt,_that.totalSeconds,_that.lateBySeconds,_that.leftEarlyBySeconds);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function(@JsonKey(unknownEnumValue: ConsultationRole.unknown)  ConsultationRole role,  String name,  bool isMe,  bool inRoom,  DateTime? firstJoinedAt,  DateTime? lastLeftAt,  int totalSeconds,  int lateBySeconds,  int leftEarlyBySeconds)  $default,) {final _that = this;
switch (_that) {
case _ConsultationParticipant():
return $default(_that.role,_that.name,_that.isMe,_that.inRoom,_that.firstJoinedAt,_that.lastLeftAt,_that.totalSeconds,_that.lateBySeconds,_that.leftEarlyBySeconds);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function(@JsonKey(unknownEnumValue: ConsultationRole.unknown)  ConsultationRole role,  String name,  bool isMe,  bool inRoom,  DateTime? firstJoinedAt,  DateTime? lastLeftAt,  int totalSeconds,  int lateBySeconds,  int leftEarlyBySeconds)?  $default,) {final _that = this;
switch (_that) {
case _ConsultationParticipant() when $default != null:
return $default(_that.role,_that.name,_that.isMe,_that.inRoom,_that.firstJoinedAt,_that.lastLeftAt,_that.totalSeconds,_that.lateBySeconds,_that.leftEarlyBySeconds);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _ConsultationParticipant implements ConsultationParticipant {
  const _ConsultationParticipant({@JsonKey(unknownEnumValue: ConsultationRole.unknown) required this.role, this.name = '', this.isMe = false, this.inRoom = false, this.firstJoinedAt, this.lastLeftAt, this.totalSeconds = 0, this.lateBySeconds = 0, this.leftEarlyBySeconds = 0});
  factory _ConsultationParticipant.fromJson(Map<String, dynamic> json) => _$ConsultationParticipantFromJson(json);

@override@JsonKey(unknownEnumValue: ConsultationRole.unknown) final  ConsultationRole role;
@override@JsonKey() final  String name;
@override@JsonKey() final  bool isMe;
@override@JsonKey() final  bool inRoom;
@override final  DateTime? firstJoinedAt;
@override final  DateTime? lastLeftAt;
@override@JsonKey() final  int totalSeconds;
@override@JsonKey() final  int lateBySeconds;
@override@JsonKey() final  int leftEarlyBySeconds;

/// Create a copy of ConsultationParticipant
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ConsultationParticipantCopyWith<_ConsultationParticipant> get copyWith => __$ConsultationParticipantCopyWithImpl<_ConsultationParticipant>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ConsultationParticipantToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _ConsultationParticipant&&(identical(other.role, role) || other.role == role)&&(identical(other.name, name) || other.name == name)&&(identical(other.isMe, isMe) || other.isMe == isMe)&&(identical(other.inRoom, inRoom) || other.inRoom == inRoom)&&(identical(other.firstJoinedAt, firstJoinedAt) || other.firstJoinedAt == firstJoinedAt)&&(identical(other.lastLeftAt, lastLeftAt) || other.lastLeftAt == lastLeftAt)&&(identical(other.totalSeconds, totalSeconds) || other.totalSeconds == totalSeconds)&&(identical(other.lateBySeconds, lateBySeconds) || other.lateBySeconds == lateBySeconds)&&(identical(other.leftEarlyBySeconds, leftEarlyBySeconds) || other.leftEarlyBySeconds == leftEarlyBySeconds));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,role,name,isMe,inRoom,firstJoinedAt,lastLeftAt,totalSeconds,lateBySeconds,leftEarlyBySeconds);

@override
String toString() {
  return 'ConsultationParticipant(role: $role, name: $name, isMe: $isMe, inRoom: $inRoom, firstJoinedAt: $firstJoinedAt, lastLeftAt: $lastLeftAt, totalSeconds: $totalSeconds, lateBySeconds: $lateBySeconds, leftEarlyBySeconds: $leftEarlyBySeconds)';
}


}

/// @nodoc
abstract mixin class _$ConsultationParticipantCopyWith<$Res> implements $ConsultationParticipantCopyWith<$Res> {
  factory _$ConsultationParticipantCopyWith(_ConsultationParticipant value, $Res Function(_ConsultationParticipant) _then) = __$ConsultationParticipantCopyWithImpl;
@override @useResult
$Res call({
@JsonKey(unknownEnumValue: ConsultationRole.unknown) ConsultationRole role, String name, bool isMe, bool inRoom, DateTime? firstJoinedAt, DateTime? lastLeftAt, int totalSeconds, int lateBySeconds, int leftEarlyBySeconds
});




}
/// @nodoc
class __$ConsultationParticipantCopyWithImpl<$Res>
    implements _$ConsultationParticipantCopyWith<$Res> {
  __$ConsultationParticipantCopyWithImpl(this._self, this._then);

  final _ConsultationParticipant _self;
  final $Res Function(_ConsultationParticipant) _then;

/// Create a copy of ConsultationParticipant
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? role = null,Object? name = null,Object? isMe = null,Object? inRoom = null,Object? firstJoinedAt = freezed,Object? lastLeftAt = freezed,Object? totalSeconds = null,Object? lateBySeconds = null,Object? leftEarlyBySeconds = null,}) {
  return _then(_ConsultationParticipant(
role: null == role ? _self.role : role // ignore: cast_nullable_to_non_nullable
as ConsultationRole,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,isMe: null == isMe ? _self.isMe : isMe // ignore: cast_nullable_to_non_nullable
as bool,inRoom: null == inRoom ? _self.inRoom : inRoom // ignore: cast_nullable_to_non_nullable
as bool,firstJoinedAt: freezed == firstJoinedAt ? _self.firstJoinedAt : firstJoinedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,lastLeftAt: freezed == lastLeftAt ? _self.lastLeftAt : lastLeftAt // ignore: cast_nullable_to_non_nullable
as DateTime?,totalSeconds: null == totalSeconds ? _self.totalSeconds : totalSeconds // ignore: cast_nullable_to_non_nullable
as int,lateBySeconds: null == lateBySeconds ? _self.lateBySeconds : lateBySeconds // ignore: cast_nullable_to_non_nullable
as int,leftEarlyBySeconds: null == leftEarlyBySeconds ? _self.leftEarlyBySeconds : leftEarlyBySeconds // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}


/// @nodoc
mixin _$ConsultationEvent {

 String get type;@JsonKey(unknownEnumValue: ConsultationRole.unknown) ConsultationRole? get role; DateTime get at;
/// Create a copy of ConsultationEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ConsultationEventCopyWith<ConsultationEvent> get copyWith => _$ConsultationEventCopyWithImpl<ConsultationEvent>(this as ConsultationEvent, _$identity);

  /// Serializes this ConsultationEvent to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ConsultationEvent&&(identical(other.type, type) || other.type == type)&&(identical(other.role, role) || other.role == role)&&(identical(other.at, at) || other.at == at));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,type,role,at);

@override
String toString() {
  return 'ConsultationEvent(type: $type, role: $role, at: $at)';
}


}

/// @nodoc
abstract mixin class $ConsultationEventCopyWith<$Res>  {
  factory $ConsultationEventCopyWith(ConsultationEvent value, $Res Function(ConsultationEvent) _then) = _$ConsultationEventCopyWithImpl;
@useResult
$Res call({
 String type,@JsonKey(unknownEnumValue: ConsultationRole.unknown) ConsultationRole? role, DateTime at
});




}
/// @nodoc
class _$ConsultationEventCopyWithImpl<$Res>
    implements $ConsultationEventCopyWith<$Res> {
  _$ConsultationEventCopyWithImpl(this._self, this._then);

  final ConsultationEvent _self;
  final $Res Function(ConsultationEvent) _then;

/// Create a copy of ConsultationEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? type = null,Object? role = freezed,Object? at = null,}) {
  return _then(_self.copyWith(
type: null == type ? _self.type : type // ignore: cast_nullable_to_non_nullable
as String,role: freezed == role ? _self.role : role // ignore: cast_nullable_to_non_nullable
as ConsultationRole?,at: null == at ? _self.at : at // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}

}


/// Adds pattern-matching-related methods to [ConsultationEvent].
extension ConsultationEventPatterns on ConsultationEvent {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ConsultationEvent value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ConsultationEvent() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ConsultationEvent value)  $default,){
final _that = this;
switch (_that) {
case _ConsultationEvent():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ConsultationEvent value)?  $default,){
final _that = this;
switch (_that) {
case _ConsultationEvent() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String type, @JsonKey(unknownEnumValue: ConsultationRole.unknown)  ConsultationRole? role,  DateTime at)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ConsultationEvent() when $default != null:
return $default(_that.type,_that.role,_that.at);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String type, @JsonKey(unknownEnumValue: ConsultationRole.unknown)  ConsultationRole? role,  DateTime at)  $default,) {final _that = this;
switch (_that) {
case _ConsultationEvent():
return $default(_that.type,_that.role,_that.at);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String type, @JsonKey(unknownEnumValue: ConsultationRole.unknown)  ConsultationRole? role,  DateTime at)?  $default,) {final _that = this;
switch (_that) {
case _ConsultationEvent() when $default != null:
return $default(_that.type,_that.role,_that.at);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _ConsultationEvent implements ConsultationEvent {
  const _ConsultationEvent({required this.type, @JsonKey(unknownEnumValue: ConsultationRole.unknown) this.role, required this.at});
  factory _ConsultationEvent.fromJson(Map<String, dynamic> json) => _$ConsultationEventFromJson(json);

@override final  String type;
@override@JsonKey(unknownEnumValue: ConsultationRole.unknown) final  ConsultationRole? role;
@override final  DateTime at;

/// Create a copy of ConsultationEvent
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ConsultationEventCopyWith<_ConsultationEvent> get copyWith => __$ConsultationEventCopyWithImpl<_ConsultationEvent>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ConsultationEventToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _ConsultationEvent&&(identical(other.type, type) || other.type == type)&&(identical(other.role, role) || other.role == role)&&(identical(other.at, at) || other.at == at));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,type,role,at);

@override
String toString() {
  return 'ConsultationEvent(type: $type, role: $role, at: $at)';
}


}

/// @nodoc
abstract mixin class _$ConsultationEventCopyWith<$Res> implements $ConsultationEventCopyWith<$Res> {
  factory _$ConsultationEventCopyWith(_ConsultationEvent value, $Res Function(_ConsultationEvent) _then) = __$ConsultationEventCopyWithImpl;
@override @useResult
$Res call({
 String type,@JsonKey(unknownEnumValue: ConsultationRole.unknown) ConsultationRole? role, DateTime at
});




}
/// @nodoc
class __$ConsultationEventCopyWithImpl<$Res>
    implements _$ConsultationEventCopyWith<$Res> {
  __$ConsultationEventCopyWithImpl(this._self, this._then);

  final _ConsultationEvent _self;
  final $Res Function(_ConsultationEvent) _then;

/// Create a copy of ConsultationEvent
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? type = null,Object? role = freezed,Object? at = null,}) {
  return _then(_ConsultationEvent(
type: null == type ? _self.type : type // ignore: cast_nullable_to_non_nullable
as String,role: freezed == role ? _self.role : role // ignore: cast_nullable_to_non_nullable
as ConsultationRole?,at: null == at ? _self.at : at // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}


}


/// @nodoc
mixin _$OfficeLocationAddress {

 String get line1; String? get line2; String get city; String get state; String get postalCode;
/// Create a copy of OfficeLocationAddress
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$OfficeLocationAddressCopyWith<OfficeLocationAddress> get copyWith => _$OfficeLocationAddressCopyWithImpl<OfficeLocationAddress>(this as OfficeLocationAddress, _$identity);

  /// Serializes this OfficeLocationAddress to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is OfficeLocationAddress&&(identical(other.line1, line1) || other.line1 == line1)&&(identical(other.line2, line2) || other.line2 == line2)&&(identical(other.city, city) || other.city == city)&&(identical(other.state, state) || other.state == state)&&(identical(other.postalCode, postalCode) || other.postalCode == postalCode));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,line1,line2,city,state,postalCode);

@override
String toString() {
  return 'OfficeLocationAddress(line1: $line1, line2: $line2, city: $city, state: $state, postalCode: $postalCode)';
}


}

/// @nodoc
abstract mixin class $OfficeLocationAddressCopyWith<$Res>  {
  factory $OfficeLocationAddressCopyWith(OfficeLocationAddress value, $Res Function(OfficeLocationAddress) _then) = _$OfficeLocationAddressCopyWithImpl;
@useResult
$Res call({
 String line1, String? line2, String city, String state, String postalCode
});




}
/// @nodoc
class _$OfficeLocationAddressCopyWithImpl<$Res>
    implements $OfficeLocationAddressCopyWith<$Res> {
  _$OfficeLocationAddressCopyWithImpl(this._self, this._then);

  final OfficeLocationAddress _self;
  final $Res Function(OfficeLocationAddress) _then;

/// Create a copy of OfficeLocationAddress
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? line1 = null,Object? line2 = freezed,Object? city = null,Object? state = null,Object? postalCode = null,}) {
  return _then(_self.copyWith(
line1: null == line1 ? _self.line1 : line1 // ignore: cast_nullable_to_non_nullable
as String,line2: freezed == line2 ? _self.line2 : line2 // ignore: cast_nullable_to_non_nullable
as String?,city: null == city ? _self.city : city // ignore: cast_nullable_to_non_nullable
as String,state: null == state ? _self.state : state // ignore: cast_nullable_to_non_nullable
as String,postalCode: null == postalCode ? _self.postalCode : postalCode // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [OfficeLocationAddress].
extension OfficeLocationAddressPatterns on OfficeLocationAddress {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _OfficeLocationAddress value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _OfficeLocationAddress() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _OfficeLocationAddress value)  $default,){
final _that = this;
switch (_that) {
case _OfficeLocationAddress():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _OfficeLocationAddress value)?  $default,){
final _that = this;
switch (_that) {
case _OfficeLocationAddress() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String line1,  String? line2,  String city,  String state,  String postalCode)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _OfficeLocationAddress() when $default != null:
return $default(_that.line1,_that.line2,_that.city,_that.state,_that.postalCode);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String line1,  String? line2,  String city,  String state,  String postalCode)  $default,) {final _that = this;
switch (_that) {
case _OfficeLocationAddress():
return $default(_that.line1,_that.line2,_that.city,_that.state,_that.postalCode);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String line1,  String? line2,  String city,  String state,  String postalCode)?  $default,) {final _that = this;
switch (_that) {
case _OfficeLocationAddress() when $default != null:
return $default(_that.line1,_that.line2,_that.city,_that.state,_that.postalCode);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _OfficeLocationAddress extends OfficeLocationAddress {
  const _OfficeLocationAddress({this.line1 = '', this.line2, this.city = '', this.state = '', this.postalCode = ''}): super._();
  factory _OfficeLocationAddress.fromJson(Map<String, dynamic> json) => _$OfficeLocationAddressFromJson(json);

@override@JsonKey() final  String line1;
@override final  String? line2;
@override@JsonKey() final  String city;
@override@JsonKey() final  String state;
@override@JsonKey() final  String postalCode;

/// Create a copy of OfficeLocationAddress
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$OfficeLocationAddressCopyWith<_OfficeLocationAddress> get copyWith => __$OfficeLocationAddressCopyWithImpl<_OfficeLocationAddress>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$OfficeLocationAddressToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _OfficeLocationAddress&&(identical(other.line1, line1) || other.line1 == line1)&&(identical(other.line2, line2) || other.line2 == line2)&&(identical(other.city, city) || other.city == city)&&(identical(other.state, state) || other.state == state)&&(identical(other.postalCode, postalCode) || other.postalCode == postalCode));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,line1,line2,city,state,postalCode);

@override
String toString() {
  return 'OfficeLocationAddress(line1: $line1, line2: $line2, city: $city, state: $state, postalCode: $postalCode)';
}


}

/// @nodoc
abstract mixin class _$OfficeLocationAddressCopyWith<$Res> implements $OfficeLocationAddressCopyWith<$Res> {
  factory _$OfficeLocationAddressCopyWith(_OfficeLocationAddress value, $Res Function(_OfficeLocationAddress) _then) = __$OfficeLocationAddressCopyWithImpl;
@override @useResult
$Res call({
 String line1, String? line2, String city, String state, String postalCode
});




}
/// @nodoc
class __$OfficeLocationAddressCopyWithImpl<$Res>
    implements _$OfficeLocationAddressCopyWith<$Res> {
  __$OfficeLocationAddressCopyWithImpl(this._self, this._then);

  final _OfficeLocationAddress _self;
  final $Res Function(_OfficeLocationAddress) _then;

/// Create a copy of OfficeLocationAddress
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? line1 = null,Object? line2 = freezed,Object? city = null,Object? state = null,Object? postalCode = null,}) {
  return _then(_OfficeLocationAddress(
line1: null == line1 ? _self.line1 : line1 // ignore: cast_nullable_to_non_nullable
as String,line2: freezed == line2 ? _self.line2 : line2 // ignore: cast_nullable_to_non_nullable
as String?,city: null == city ? _self.city : city // ignore: cast_nullable_to_non_nullable
as String,state: null == state ? _self.state : state // ignore: cast_nullable_to_non_nullable
as String,postalCode: null == postalCode ? _self.postalCode : postalCode // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}


/// @nodoc
mixin _$GeoCoordinates {

 double get lat; double get lng;
/// Create a copy of GeoCoordinates
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$GeoCoordinatesCopyWith<GeoCoordinates> get copyWith => _$GeoCoordinatesCopyWithImpl<GeoCoordinates>(this as GeoCoordinates, _$identity);

  /// Serializes this GeoCoordinates to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is GeoCoordinates&&(identical(other.lat, lat) || other.lat == lat)&&(identical(other.lng, lng) || other.lng == lng));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,lat,lng);

@override
String toString() {
  return 'GeoCoordinates(lat: $lat, lng: $lng)';
}


}

/// @nodoc
abstract mixin class $GeoCoordinatesCopyWith<$Res>  {
  factory $GeoCoordinatesCopyWith(GeoCoordinates value, $Res Function(GeoCoordinates) _then) = _$GeoCoordinatesCopyWithImpl;
@useResult
$Res call({
 double lat, double lng
});




}
/// @nodoc
class _$GeoCoordinatesCopyWithImpl<$Res>
    implements $GeoCoordinatesCopyWith<$Res> {
  _$GeoCoordinatesCopyWithImpl(this._self, this._then);

  final GeoCoordinates _self;
  final $Res Function(GeoCoordinates) _then;

/// Create a copy of GeoCoordinates
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? lat = null,Object? lng = null,}) {
  return _then(_self.copyWith(
lat: null == lat ? _self.lat : lat // ignore: cast_nullable_to_non_nullable
as double,lng: null == lng ? _self.lng : lng // ignore: cast_nullable_to_non_nullable
as double,
  ));
}

}


/// Adds pattern-matching-related methods to [GeoCoordinates].
extension GeoCoordinatesPatterns on GeoCoordinates {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _GeoCoordinates value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _GeoCoordinates() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _GeoCoordinates value)  $default,){
final _that = this;
switch (_that) {
case _GeoCoordinates():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _GeoCoordinates value)?  $default,){
final _that = this;
switch (_that) {
case _GeoCoordinates() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( double lat,  double lng)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _GeoCoordinates() when $default != null:
return $default(_that.lat,_that.lng);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( double lat,  double lng)  $default,) {final _that = this;
switch (_that) {
case _GeoCoordinates():
return $default(_that.lat,_that.lng);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( double lat,  double lng)?  $default,) {final _that = this;
switch (_that) {
case _GeoCoordinates() when $default != null:
return $default(_that.lat,_that.lng);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _GeoCoordinates implements GeoCoordinates {
  const _GeoCoordinates({required this.lat, required this.lng});
  factory _GeoCoordinates.fromJson(Map<String, dynamic> json) => _$GeoCoordinatesFromJson(json);

@override final  double lat;
@override final  double lng;

/// Create a copy of GeoCoordinates
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$GeoCoordinatesCopyWith<_GeoCoordinates> get copyWith => __$GeoCoordinatesCopyWithImpl<_GeoCoordinates>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$GeoCoordinatesToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _GeoCoordinates&&(identical(other.lat, lat) || other.lat == lat)&&(identical(other.lng, lng) || other.lng == lng));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,lat,lng);

@override
String toString() {
  return 'GeoCoordinates(lat: $lat, lng: $lng)';
}


}

/// @nodoc
abstract mixin class _$GeoCoordinatesCopyWith<$Res> implements $GeoCoordinatesCopyWith<$Res> {
  factory _$GeoCoordinatesCopyWith(_GeoCoordinates value, $Res Function(_GeoCoordinates) _then) = __$GeoCoordinatesCopyWithImpl;
@override @useResult
$Res call({
 double lat, double lng
});




}
/// @nodoc
class __$GeoCoordinatesCopyWithImpl<$Res>
    implements _$GeoCoordinatesCopyWith<$Res> {
  __$GeoCoordinatesCopyWithImpl(this._self, this._then);

  final _GeoCoordinates _self;
  final $Res Function(_GeoCoordinates) _then;

/// Create a copy of GeoCoordinates
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? lat = null,Object? lng = null,}) {
  return _then(_GeoCoordinates(
lat: null == lat ? _self.lat : lat // ignore: cast_nullable_to_non_nullable
as double,lng: null == lng ? _self.lng : lng // ignore: cast_nullable_to_non_nullable
as double,
  ));
}


}


/// @nodoc
mixin _$ConsultationLocation {

 OfficeLocationAddress get address; GeoCoordinates? get point;
/// Create a copy of ConsultationLocation
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ConsultationLocationCopyWith<ConsultationLocation> get copyWith => _$ConsultationLocationCopyWithImpl<ConsultationLocation>(this as ConsultationLocation, _$identity);

  /// Serializes this ConsultationLocation to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ConsultationLocation&&(identical(other.address, address) || other.address == address)&&(identical(other.point, point) || other.point == point));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,address,point);

@override
String toString() {
  return 'ConsultationLocation(address: $address, point: $point)';
}


}

/// @nodoc
abstract mixin class $ConsultationLocationCopyWith<$Res>  {
  factory $ConsultationLocationCopyWith(ConsultationLocation value, $Res Function(ConsultationLocation) _then) = _$ConsultationLocationCopyWithImpl;
@useResult
$Res call({
 OfficeLocationAddress address, GeoCoordinates? point
});


$OfficeLocationAddressCopyWith<$Res> get address;$GeoCoordinatesCopyWith<$Res>? get point;

}
/// @nodoc
class _$ConsultationLocationCopyWithImpl<$Res>
    implements $ConsultationLocationCopyWith<$Res> {
  _$ConsultationLocationCopyWithImpl(this._self, this._then);

  final ConsultationLocation _self;
  final $Res Function(ConsultationLocation) _then;

/// Create a copy of ConsultationLocation
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? address = null,Object? point = freezed,}) {
  return _then(_self.copyWith(
address: null == address ? _self.address : address // ignore: cast_nullable_to_non_nullable
as OfficeLocationAddress,point: freezed == point ? _self.point : point // ignore: cast_nullable_to_non_nullable
as GeoCoordinates?,
  ));
}
/// Create a copy of ConsultationLocation
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$OfficeLocationAddressCopyWith<$Res> get address {
  
  return $OfficeLocationAddressCopyWith<$Res>(_self.address, (value) {
    return _then(_self.copyWith(address: value));
  });
}/// Create a copy of ConsultationLocation
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$GeoCoordinatesCopyWith<$Res>? get point {
    if (_self.point == null) {
    return null;
  }

  return $GeoCoordinatesCopyWith<$Res>(_self.point!, (value) {
    return _then(_self.copyWith(point: value));
  });
}
}


/// Adds pattern-matching-related methods to [ConsultationLocation].
extension ConsultationLocationPatterns on ConsultationLocation {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ConsultationLocation value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ConsultationLocation() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ConsultationLocation value)  $default,){
final _that = this;
switch (_that) {
case _ConsultationLocation():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ConsultationLocation value)?  $default,){
final _that = this;
switch (_that) {
case _ConsultationLocation() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( OfficeLocationAddress address,  GeoCoordinates? point)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ConsultationLocation() when $default != null:
return $default(_that.address,_that.point);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( OfficeLocationAddress address,  GeoCoordinates? point)  $default,) {final _that = this;
switch (_that) {
case _ConsultationLocation():
return $default(_that.address,_that.point);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( OfficeLocationAddress address,  GeoCoordinates? point)?  $default,) {final _that = this;
switch (_that) {
case _ConsultationLocation() when $default != null:
return $default(_that.address,_that.point);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _ConsultationLocation implements ConsultationLocation {
  const _ConsultationLocation({required this.address, this.point});
  factory _ConsultationLocation.fromJson(Map<String, dynamic> json) => _$ConsultationLocationFromJson(json);

@override final  OfficeLocationAddress address;
@override final  GeoCoordinates? point;

/// Create a copy of ConsultationLocation
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ConsultationLocationCopyWith<_ConsultationLocation> get copyWith => __$ConsultationLocationCopyWithImpl<_ConsultationLocation>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ConsultationLocationToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _ConsultationLocation&&(identical(other.address, address) || other.address == address)&&(identical(other.point, point) || other.point == point));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,address,point);

@override
String toString() {
  return 'ConsultationLocation(address: $address, point: $point)';
}


}

/// @nodoc
abstract mixin class _$ConsultationLocationCopyWith<$Res> implements $ConsultationLocationCopyWith<$Res> {
  factory _$ConsultationLocationCopyWith(_ConsultationLocation value, $Res Function(_ConsultationLocation) _then) = __$ConsultationLocationCopyWithImpl;
@override @useResult
$Res call({
 OfficeLocationAddress address, GeoCoordinates? point
});


@override $OfficeLocationAddressCopyWith<$Res> get address;@override $GeoCoordinatesCopyWith<$Res>? get point;

}
/// @nodoc
class __$ConsultationLocationCopyWithImpl<$Res>
    implements _$ConsultationLocationCopyWith<$Res> {
  __$ConsultationLocationCopyWithImpl(this._self, this._then);

  final _ConsultationLocation _self;
  final $Res Function(_ConsultationLocation) _then;

/// Create a copy of ConsultationLocation
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? address = null,Object? point = freezed,}) {
  return _then(_ConsultationLocation(
address: null == address ? _self.address : address // ignore: cast_nullable_to_non_nullable
as OfficeLocationAddress,point: freezed == point ? _self.point : point // ignore: cast_nullable_to_non_nullable
as GeoCoordinates?,
  ));
}

/// Create a copy of ConsultationLocation
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$OfficeLocationAddressCopyWith<$Res> get address {
  
  return $OfficeLocationAddressCopyWith<$Res>(_self.address, (value) {
    return _then(_self.copyWith(address: value));
  });
}/// Create a copy of ConsultationLocation
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$GeoCoordinatesCopyWith<$Res>? get point {
    if (_self.point == null) {
    return null;
  }

  return $GeoCoordinatesCopyWith<$Res>(_self.point!, (value) {
    return _then(_self.copyWith(point: value));
  });
}
}


/// @nodoc
mixin _$Consultation {

 String get bookingId; String get reference;@JsonKey(fromJson: modeFromJson, toJson: modeToJson) ConsultationMode get mode;@JsonKey(unknownEnumValue: ConsultationStatus.unknown) ConsultationStatus get status; String get serviceTitle; DateTime get startAt; DateTime get endAt; DateTime get opensAt; DateTime get closesAt; bool get canJoin;@JsonKey(unknownEnumValue: JoinBlocked.unknown) JoinBlocked? get joinBlockedReason; bool get canEnd;@JsonKey(unknownEnumValue: ConsultationRole.unknown) ConsultationRole get myRole; List<ConsultationParticipant> get participants; List<ConsultationEvent> get timeline; ConsultationLocation? get location; bool get underReview;
/// Create a copy of Consultation
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ConsultationCopyWith<Consultation> get copyWith => _$ConsultationCopyWithImpl<Consultation>(this as Consultation, _$identity);

  /// Serializes this Consultation to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Consultation&&(identical(other.bookingId, bookingId) || other.bookingId == bookingId)&&(identical(other.reference, reference) || other.reference == reference)&&(identical(other.mode, mode) || other.mode == mode)&&(identical(other.status, status) || other.status == status)&&(identical(other.serviceTitle, serviceTitle) || other.serviceTitle == serviceTitle)&&(identical(other.startAt, startAt) || other.startAt == startAt)&&(identical(other.endAt, endAt) || other.endAt == endAt)&&(identical(other.opensAt, opensAt) || other.opensAt == opensAt)&&(identical(other.closesAt, closesAt) || other.closesAt == closesAt)&&(identical(other.canJoin, canJoin) || other.canJoin == canJoin)&&(identical(other.joinBlockedReason, joinBlockedReason) || other.joinBlockedReason == joinBlockedReason)&&(identical(other.canEnd, canEnd) || other.canEnd == canEnd)&&(identical(other.myRole, myRole) || other.myRole == myRole)&&const DeepCollectionEquality().equals(other.participants, participants)&&const DeepCollectionEquality().equals(other.timeline, timeline)&&(identical(other.location, location) || other.location == location)&&(identical(other.underReview, underReview) || other.underReview == underReview));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,bookingId,reference,mode,status,serviceTitle,startAt,endAt,opensAt,closesAt,canJoin,joinBlockedReason,canEnd,myRole,const DeepCollectionEquality().hash(participants),const DeepCollectionEquality().hash(timeline),location,underReview);

@override
String toString() {
  return 'Consultation(bookingId: $bookingId, reference: $reference, mode: $mode, status: $status, serviceTitle: $serviceTitle, startAt: $startAt, endAt: $endAt, opensAt: $opensAt, closesAt: $closesAt, canJoin: $canJoin, joinBlockedReason: $joinBlockedReason, canEnd: $canEnd, myRole: $myRole, participants: $participants, timeline: $timeline, location: $location, underReview: $underReview)';
}


}

/// @nodoc
abstract mixin class $ConsultationCopyWith<$Res>  {
  factory $ConsultationCopyWith(Consultation value, $Res Function(Consultation) _then) = _$ConsultationCopyWithImpl;
@useResult
$Res call({
 String bookingId, String reference,@JsonKey(fromJson: modeFromJson, toJson: modeToJson) ConsultationMode mode,@JsonKey(unknownEnumValue: ConsultationStatus.unknown) ConsultationStatus status, String serviceTitle, DateTime startAt, DateTime endAt, DateTime opensAt, DateTime closesAt, bool canJoin,@JsonKey(unknownEnumValue: JoinBlocked.unknown) JoinBlocked? joinBlockedReason, bool canEnd,@JsonKey(unknownEnumValue: ConsultationRole.unknown) ConsultationRole myRole, List<ConsultationParticipant> participants, List<ConsultationEvent> timeline, ConsultationLocation? location, bool underReview
});


$ConsultationLocationCopyWith<$Res>? get location;

}
/// @nodoc
class _$ConsultationCopyWithImpl<$Res>
    implements $ConsultationCopyWith<$Res> {
  _$ConsultationCopyWithImpl(this._self, this._then);

  final Consultation _self;
  final $Res Function(Consultation) _then;

/// Create a copy of Consultation
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? bookingId = null,Object? reference = null,Object? mode = null,Object? status = null,Object? serviceTitle = null,Object? startAt = null,Object? endAt = null,Object? opensAt = null,Object? closesAt = null,Object? canJoin = null,Object? joinBlockedReason = freezed,Object? canEnd = null,Object? myRole = null,Object? participants = null,Object? timeline = null,Object? location = freezed,Object? underReview = null,}) {
  return _then(_self.copyWith(
bookingId: null == bookingId ? _self.bookingId : bookingId // ignore: cast_nullable_to_non_nullable
as String,reference: null == reference ? _self.reference : reference // ignore: cast_nullable_to_non_nullable
as String,mode: null == mode ? _self.mode : mode // ignore: cast_nullable_to_non_nullable
as ConsultationMode,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as ConsultationStatus,serviceTitle: null == serviceTitle ? _self.serviceTitle : serviceTitle // ignore: cast_nullable_to_non_nullable
as String,startAt: null == startAt ? _self.startAt : startAt // ignore: cast_nullable_to_non_nullable
as DateTime,endAt: null == endAt ? _self.endAt : endAt // ignore: cast_nullable_to_non_nullable
as DateTime,opensAt: null == opensAt ? _self.opensAt : opensAt // ignore: cast_nullable_to_non_nullable
as DateTime,closesAt: null == closesAt ? _self.closesAt : closesAt // ignore: cast_nullable_to_non_nullable
as DateTime,canJoin: null == canJoin ? _self.canJoin : canJoin // ignore: cast_nullable_to_non_nullable
as bool,joinBlockedReason: freezed == joinBlockedReason ? _self.joinBlockedReason : joinBlockedReason // ignore: cast_nullable_to_non_nullable
as JoinBlocked?,canEnd: null == canEnd ? _self.canEnd : canEnd // ignore: cast_nullable_to_non_nullable
as bool,myRole: null == myRole ? _self.myRole : myRole // ignore: cast_nullable_to_non_nullable
as ConsultationRole,participants: null == participants ? _self.participants : participants // ignore: cast_nullable_to_non_nullable
as List<ConsultationParticipant>,timeline: null == timeline ? _self.timeline : timeline // ignore: cast_nullable_to_non_nullable
as List<ConsultationEvent>,location: freezed == location ? _self.location : location // ignore: cast_nullable_to_non_nullable
as ConsultationLocation?,underReview: null == underReview ? _self.underReview : underReview // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}
/// Create a copy of Consultation
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ConsultationLocationCopyWith<$Res>? get location {
    if (_self.location == null) {
    return null;
  }

  return $ConsultationLocationCopyWith<$Res>(_self.location!, (value) {
    return _then(_self.copyWith(location: value));
  });
}
}


/// Adds pattern-matching-related methods to [Consultation].
extension ConsultationPatterns on Consultation {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Consultation value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Consultation() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Consultation value)  $default,){
final _that = this;
switch (_that) {
case _Consultation():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Consultation value)?  $default,){
final _that = this;
switch (_that) {
case _Consultation() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String bookingId,  String reference, @JsonKey(fromJson: modeFromJson, toJson: modeToJson)  ConsultationMode mode, @JsonKey(unknownEnumValue: ConsultationStatus.unknown)  ConsultationStatus status,  String serviceTitle,  DateTime startAt,  DateTime endAt,  DateTime opensAt,  DateTime closesAt,  bool canJoin, @JsonKey(unknownEnumValue: JoinBlocked.unknown)  JoinBlocked? joinBlockedReason,  bool canEnd, @JsonKey(unknownEnumValue: ConsultationRole.unknown)  ConsultationRole myRole,  List<ConsultationParticipant> participants,  List<ConsultationEvent> timeline,  ConsultationLocation? location,  bool underReview)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Consultation() when $default != null:
return $default(_that.bookingId,_that.reference,_that.mode,_that.status,_that.serviceTitle,_that.startAt,_that.endAt,_that.opensAt,_that.closesAt,_that.canJoin,_that.joinBlockedReason,_that.canEnd,_that.myRole,_that.participants,_that.timeline,_that.location,_that.underReview);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String bookingId,  String reference, @JsonKey(fromJson: modeFromJson, toJson: modeToJson)  ConsultationMode mode, @JsonKey(unknownEnumValue: ConsultationStatus.unknown)  ConsultationStatus status,  String serviceTitle,  DateTime startAt,  DateTime endAt,  DateTime opensAt,  DateTime closesAt,  bool canJoin, @JsonKey(unknownEnumValue: JoinBlocked.unknown)  JoinBlocked? joinBlockedReason,  bool canEnd, @JsonKey(unknownEnumValue: ConsultationRole.unknown)  ConsultationRole myRole,  List<ConsultationParticipant> participants,  List<ConsultationEvent> timeline,  ConsultationLocation? location,  bool underReview)  $default,) {final _that = this;
switch (_that) {
case _Consultation():
return $default(_that.bookingId,_that.reference,_that.mode,_that.status,_that.serviceTitle,_that.startAt,_that.endAt,_that.opensAt,_that.closesAt,_that.canJoin,_that.joinBlockedReason,_that.canEnd,_that.myRole,_that.participants,_that.timeline,_that.location,_that.underReview);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String bookingId,  String reference, @JsonKey(fromJson: modeFromJson, toJson: modeToJson)  ConsultationMode mode, @JsonKey(unknownEnumValue: ConsultationStatus.unknown)  ConsultationStatus status,  String serviceTitle,  DateTime startAt,  DateTime endAt,  DateTime opensAt,  DateTime closesAt,  bool canJoin, @JsonKey(unknownEnumValue: JoinBlocked.unknown)  JoinBlocked? joinBlockedReason,  bool canEnd, @JsonKey(unknownEnumValue: ConsultationRole.unknown)  ConsultationRole myRole,  List<ConsultationParticipant> participants,  List<ConsultationEvent> timeline,  ConsultationLocation? location,  bool underReview)?  $default,) {final _that = this;
switch (_that) {
case _Consultation() when $default != null:
return $default(_that.bookingId,_that.reference,_that.mode,_that.status,_that.serviceTitle,_that.startAt,_that.endAt,_that.opensAt,_that.closesAt,_that.canJoin,_that.joinBlockedReason,_that.canEnd,_that.myRole,_that.participants,_that.timeline,_that.location,_that.underReview);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _Consultation extends Consultation {
  const _Consultation({required this.bookingId, this.reference = '', @JsonKey(fromJson: modeFromJson, toJson: modeToJson) required this.mode, @JsonKey(unknownEnumValue: ConsultationStatus.unknown) required this.status, this.serviceTitle = '', required this.startAt, required this.endAt, required this.opensAt, required this.closesAt, this.canJoin = false, @JsonKey(unknownEnumValue: JoinBlocked.unknown) this.joinBlockedReason, this.canEnd = false, @JsonKey(unknownEnumValue: ConsultationRole.unknown) required this.myRole, final  List<ConsultationParticipant> participants = const <ConsultationParticipant>[], final  List<ConsultationEvent> timeline = const <ConsultationEvent>[], this.location, this.underReview = false}): _participants = participants,_timeline = timeline,super._();
  factory _Consultation.fromJson(Map<String, dynamic> json) => _$ConsultationFromJson(json);

@override final  String bookingId;
@override@JsonKey() final  String reference;
@override@JsonKey(fromJson: modeFromJson, toJson: modeToJson) final  ConsultationMode mode;
@override@JsonKey(unknownEnumValue: ConsultationStatus.unknown) final  ConsultationStatus status;
@override@JsonKey() final  String serviceTitle;
@override final  DateTime startAt;
@override final  DateTime endAt;
@override final  DateTime opensAt;
@override final  DateTime closesAt;
@override@JsonKey() final  bool canJoin;
@override@JsonKey(unknownEnumValue: JoinBlocked.unknown) final  JoinBlocked? joinBlockedReason;
@override@JsonKey() final  bool canEnd;
@override@JsonKey(unknownEnumValue: ConsultationRole.unknown) final  ConsultationRole myRole;
 final  List<ConsultationParticipant> _participants;
@override@JsonKey() List<ConsultationParticipant> get participants {
  if (_participants is EqualUnmodifiableListView) return _participants;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_participants);
}

 final  List<ConsultationEvent> _timeline;
@override@JsonKey() List<ConsultationEvent> get timeline {
  if (_timeline is EqualUnmodifiableListView) return _timeline;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_timeline);
}

@override final  ConsultationLocation? location;
@override@JsonKey() final  bool underReview;

/// Create a copy of Consultation
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ConsultationCopyWith<_Consultation> get copyWith => __$ConsultationCopyWithImpl<_Consultation>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ConsultationToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _Consultation&&(identical(other.bookingId, bookingId) || other.bookingId == bookingId)&&(identical(other.reference, reference) || other.reference == reference)&&(identical(other.mode, mode) || other.mode == mode)&&(identical(other.status, status) || other.status == status)&&(identical(other.serviceTitle, serviceTitle) || other.serviceTitle == serviceTitle)&&(identical(other.startAt, startAt) || other.startAt == startAt)&&(identical(other.endAt, endAt) || other.endAt == endAt)&&(identical(other.opensAt, opensAt) || other.opensAt == opensAt)&&(identical(other.closesAt, closesAt) || other.closesAt == closesAt)&&(identical(other.canJoin, canJoin) || other.canJoin == canJoin)&&(identical(other.joinBlockedReason, joinBlockedReason) || other.joinBlockedReason == joinBlockedReason)&&(identical(other.canEnd, canEnd) || other.canEnd == canEnd)&&(identical(other.myRole, myRole) || other.myRole == myRole)&&const DeepCollectionEquality().equals(other._participants, _participants)&&const DeepCollectionEquality().equals(other._timeline, _timeline)&&(identical(other.location, location) || other.location == location)&&(identical(other.underReview, underReview) || other.underReview == underReview));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,bookingId,reference,mode,status,serviceTitle,startAt,endAt,opensAt,closesAt,canJoin,joinBlockedReason,canEnd,myRole,const DeepCollectionEquality().hash(_participants),const DeepCollectionEquality().hash(_timeline),location,underReview);

@override
String toString() {
  return 'Consultation(bookingId: $bookingId, reference: $reference, mode: $mode, status: $status, serviceTitle: $serviceTitle, startAt: $startAt, endAt: $endAt, opensAt: $opensAt, closesAt: $closesAt, canJoin: $canJoin, joinBlockedReason: $joinBlockedReason, canEnd: $canEnd, myRole: $myRole, participants: $participants, timeline: $timeline, location: $location, underReview: $underReview)';
}


}

/// @nodoc
abstract mixin class _$ConsultationCopyWith<$Res> implements $ConsultationCopyWith<$Res> {
  factory _$ConsultationCopyWith(_Consultation value, $Res Function(_Consultation) _then) = __$ConsultationCopyWithImpl;
@override @useResult
$Res call({
 String bookingId, String reference,@JsonKey(fromJson: modeFromJson, toJson: modeToJson) ConsultationMode mode,@JsonKey(unknownEnumValue: ConsultationStatus.unknown) ConsultationStatus status, String serviceTitle, DateTime startAt, DateTime endAt, DateTime opensAt, DateTime closesAt, bool canJoin,@JsonKey(unknownEnumValue: JoinBlocked.unknown) JoinBlocked? joinBlockedReason, bool canEnd,@JsonKey(unknownEnumValue: ConsultationRole.unknown) ConsultationRole myRole, List<ConsultationParticipant> participants, List<ConsultationEvent> timeline, ConsultationLocation? location, bool underReview
});


@override $ConsultationLocationCopyWith<$Res>? get location;

}
/// @nodoc
class __$ConsultationCopyWithImpl<$Res>
    implements _$ConsultationCopyWith<$Res> {
  __$ConsultationCopyWithImpl(this._self, this._then);

  final _Consultation _self;
  final $Res Function(_Consultation) _then;

/// Create a copy of Consultation
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? bookingId = null,Object? reference = null,Object? mode = null,Object? status = null,Object? serviceTitle = null,Object? startAt = null,Object? endAt = null,Object? opensAt = null,Object? closesAt = null,Object? canJoin = null,Object? joinBlockedReason = freezed,Object? canEnd = null,Object? myRole = null,Object? participants = null,Object? timeline = null,Object? location = freezed,Object? underReview = null,}) {
  return _then(_Consultation(
bookingId: null == bookingId ? _self.bookingId : bookingId // ignore: cast_nullable_to_non_nullable
as String,reference: null == reference ? _self.reference : reference // ignore: cast_nullable_to_non_nullable
as String,mode: null == mode ? _self.mode : mode // ignore: cast_nullable_to_non_nullable
as ConsultationMode,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as ConsultationStatus,serviceTitle: null == serviceTitle ? _self.serviceTitle : serviceTitle // ignore: cast_nullable_to_non_nullable
as String,startAt: null == startAt ? _self.startAt : startAt // ignore: cast_nullable_to_non_nullable
as DateTime,endAt: null == endAt ? _self.endAt : endAt // ignore: cast_nullable_to_non_nullable
as DateTime,opensAt: null == opensAt ? _self.opensAt : opensAt // ignore: cast_nullable_to_non_nullable
as DateTime,closesAt: null == closesAt ? _self.closesAt : closesAt // ignore: cast_nullable_to_non_nullable
as DateTime,canJoin: null == canJoin ? _self.canJoin : canJoin // ignore: cast_nullable_to_non_nullable
as bool,joinBlockedReason: freezed == joinBlockedReason ? _self.joinBlockedReason : joinBlockedReason // ignore: cast_nullable_to_non_nullable
as JoinBlocked?,canEnd: null == canEnd ? _self.canEnd : canEnd // ignore: cast_nullable_to_non_nullable
as bool,myRole: null == myRole ? _self.myRole : myRole // ignore: cast_nullable_to_non_nullable
as ConsultationRole,participants: null == participants ? _self._participants : participants // ignore: cast_nullable_to_non_nullable
as List<ConsultationParticipant>,timeline: null == timeline ? _self._timeline : timeline // ignore: cast_nullable_to_non_nullable
as List<ConsultationEvent>,location: freezed == location ? _self.location : location // ignore: cast_nullable_to_non_nullable
as ConsultationLocation?,underReview: null == underReview ? _self.underReview : underReview // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

/// Create a copy of Consultation
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ConsultationLocationCopyWith<$Res>? get location {
    if (_self.location == null) {
    return null;
  }

  return $ConsultationLocationCopyWith<$Res>(_self.location!, (value) {
    return _then(_self.copyWith(location: value));
  });
}
}


/// @nodoc
mixin _$LiveKitAccess {

 String get url; String get token; String get room; String get identity; DateTime get expiresAt; bool get publishVideo;
/// Create a copy of LiveKitAccess
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LiveKitAccessCopyWith<LiveKitAccess> get copyWith => _$LiveKitAccessCopyWithImpl<LiveKitAccess>(this as LiveKitAccess, _$identity);

  /// Serializes this LiveKitAccess to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is LiveKitAccess&&(identical(other.url, url) || other.url == url)&&(identical(other.token, token) || other.token == token)&&(identical(other.room, room) || other.room == room)&&(identical(other.identity, identity) || other.identity == identity)&&(identical(other.expiresAt, expiresAt) || other.expiresAt == expiresAt)&&(identical(other.publishVideo, publishVideo) || other.publishVideo == publishVideo));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,url,token,room,identity,expiresAt,publishVideo);

@override
String toString() {
  return 'LiveKitAccess(url: $url, token: $token, room: $room, identity: $identity, expiresAt: $expiresAt, publishVideo: $publishVideo)';
}


}

/// @nodoc
abstract mixin class $LiveKitAccessCopyWith<$Res>  {
  factory $LiveKitAccessCopyWith(LiveKitAccess value, $Res Function(LiveKitAccess) _then) = _$LiveKitAccessCopyWithImpl;
@useResult
$Res call({
 String url, String token, String room, String identity, DateTime expiresAt, bool publishVideo
});




}
/// @nodoc
class _$LiveKitAccessCopyWithImpl<$Res>
    implements $LiveKitAccessCopyWith<$Res> {
  _$LiveKitAccessCopyWithImpl(this._self, this._then);

  final LiveKitAccess _self;
  final $Res Function(LiveKitAccess) _then;

/// Create a copy of LiveKitAccess
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? url = null,Object? token = null,Object? room = null,Object? identity = null,Object? expiresAt = null,Object? publishVideo = null,}) {
  return _then(_self.copyWith(
url: null == url ? _self.url : url // ignore: cast_nullable_to_non_nullable
as String,token: null == token ? _self.token : token // ignore: cast_nullable_to_non_nullable
as String,room: null == room ? _self.room : room // ignore: cast_nullable_to_non_nullable
as String,identity: null == identity ? _self.identity : identity // ignore: cast_nullable_to_non_nullable
as String,expiresAt: null == expiresAt ? _self.expiresAt : expiresAt // ignore: cast_nullable_to_non_nullable
as DateTime,publishVideo: null == publishVideo ? _self.publishVideo : publishVideo // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [LiveKitAccess].
extension LiveKitAccessPatterns on LiveKitAccess {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _LiveKitAccess value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _LiveKitAccess() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _LiveKitAccess value)  $default,){
final _that = this;
switch (_that) {
case _LiveKitAccess():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _LiveKitAccess value)?  $default,){
final _that = this;
switch (_that) {
case _LiveKitAccess() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String url,  String token,  String room,  String identity,  DateTime expiresAt,  bool publishVideo)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _LiveKitAccess() when $default != null:
return $default(_that.url,_that.token,_that.room,_that.identity,_that.expiresAt,_that.publishVideo);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String url,  String token,  String room,  String identity,  DateTime expiresAt,  bool publishVideo)  $default,) {final _that = this;
switch (_that) {
case _LiveKitAccess():
return $default(_that.url,_that.token,_that.room,_that.identity,_that.expiresAt,_that.publishVideo);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String url,  String token,  String room,  String identity,  DateTime expiresAt,  bool publishVideo)?  $default,) {final _that = this;
switch (_that) {
case _LiveKitAccess() when $default != null:
return $default(_that.url,_that.token,_that.room,_that.identity,_that.expiresAt,_that.publishVideo);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _LiveKitAccess implements LiveKitAccess {
  const _LiveKitAccess({required this.url, required this.token, required this.room, required this.identity, required this.expiresAt, this.publishVideo = false});
  factory _LiveKitAccess.fromJson(Map<String, dynamic> json) => _$LiveKitAccessFromJson(json);

@override final  String url;
@override final  String token;
@override final  String room;
@override final  String identity;
@override final  DateTime expiresAt;
@override@JsonKey() final  bool publishVideo;

/// Create a copy of LiveKitAccess
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$LiveKitAccessCopyWith<_LiveKitAccess> get copyWith => __$LiveKitAccessCopyWithImpl<_LiveKitAccess>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$LiveKitAccessToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _LiveKitAccess&&(identical(other.url, url) || other.url == url)&&(identical(other.token, token) || other.token == token)&&(identical(other.room, room) || other.room == room)&&(identical(other.identity, identity) || other.identity == identity)&&(identical(other.expiresAt, expiresAt) || other.expiresAt == expiresAt)&&(identical(other.publishVideo, publishVideo) || other.publishVideo == publishVideo));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,url,token,room,identity,expiresAt,publishVideo);

@override
String toString() {
  return 'LiveKitAccess(url: $url, token: $token, room: $room, identity: $identity, expiresAt: $expiresAt, publishVideo: $publishVideo)';
}


}

/// @nodoc
abstract mixin class _$LiveKitAccessCopyWith<$Res> implements $LiveKitAccessCopyWith<$Res> {
  factory _$LiveKitAccessCopyWith(_LiveKitAccess value, $Res Function(_LiveKitAccess) _then) = __$LiveKitAccessCopyWithImpl;
@override @useResult
$Res call({
 String url, String token, String room, String identity, DateTime expiresAt, bool publishVideo
});




}
/// @nodoc
class __$LiveKitAccessCopyWithImpl<$Res>
    implements _$LiveKitAccessCopyWith<$Res> {
  __$LiveKitAccessCopyWithImpl(this._self, this._then);

  final _LiveKitAccess _self;
  final $Res Function(_LiveKitAccess) _then;

/// Create a copy of LiveKitAccess
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? url = null,Object? token = null,Object? room = null,Object? identity = null,Object? expiresAt = null,Object? publishVideo = null,}) {
  return _then(_LiveKitAccess(
url: null == url ? _self.url : url // ignore: cast_nullable_to_non_nullable
as String,token: null == token ? _self.token : token // ignore: cast_nullable_to_non_nullable
as String,room: null == room ? _self.room : room // ignore: cast_nullable_to_non_nullable
as String,identity: null == identity ? _self.identity : identity // ignore: cast_nullable_to_non_nullable
as String,expiresAt: null == expiresAt ? _self.expiresAt : expiresAt // ignore: cast_nullable_to_non_nullable
as DateTime,publishVideo: null == publishVideo ? _self.publishVideo : publishVideo // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}


/// @nodoc
mixin _$ConsultationJoin {

 String get kind; LiveKitAccess? get livekit; Consultation get consultation;
/// Create a copy of ConsultationJoin
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ConsultationJoinCopyWith<ConsultationJoin> get copyWith => _$ConsultationJoinCopyWithImpl<ConsultationJoin>(this as ConsultationJoin, _$identity);

  /// Serializes this ConsultationJoin to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ConsultationJoin&&(identical(other.kind, kind) || other.kind == kind)&&(identical(other.livekit, livekit) || other.livekit == livekit)&&(identical(other.consultation, consultation) || other.consultation == consultation));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,kind,livekit,consultation);

@override
String toString() {
  return 'ConsultationJoin(kind: $kind, livekit: $livekit, consultation: $consultation)';
}


}

/// @nodoc
abstract mixin class $ConsultationJoinCopyWith<$Res>  {
  factory $ConsultationJoinCopyWith(ConsultationJoin value, $Res Function(ConsultationJoin) _then) = _$ConsultationJoinCopyWithImpl;
@useResult
$Res call({
 String kind, LiveKitAccess? livekit, Consultation consultation
});


$LiveKitAccessCopyWith<$Res>? get livekit;$ConsultationCopyWith<$Res> get consultation;

}
/// @nodoc
class _$ConsultationJoinCopyWithImpl<$Res>
    implements $ConsultationJoinCopyWith<$Res> {
  _$ConsultationJoinCopyWithImpl(this._self, this._then);

  final ConsultationJoin _self;
  final $Res Function(ConsultationJoin) _then;

/// Create a copy of ConsultationJoin
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? kind = null,Object? livekit = freezed,Object? consultation = null,}) {
  return _then(_self.copyWith(
kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as String,livekit: freezed == livekit ? _self.livekit : livekit // ignore: cast_nullable_to_non_nullable
as LiveKitAccess?,consultation: null == consultation ? _self.consultation : consultation // ignore: cast_nullable_to_non_nullable
as Consultation,
  ));
}
/// Create a copy of ConsultationJoin
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$LiveKitAccessCopyWith<$Res>? get livekit {
    if (_self.livekit == null) {
    return null;
  }

  return $LiveKitAccessCopyWith<$Res>(_self.livekit!, (value) {
    return _then(_self.copyWith(livekit: value));
  });
}/// Create a copy of ConsultationJoin
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ConsultationCopyWith<$Res> get consultation {
  
  return $ConsultationCopyWith<$Res>(_self.consultation, (value) {
    return _then(_self.copyWith(consultation: value));
  });
}
}


/// Adds pattern-matching-related methods to [ConsultationJoin].
extension ConsultationJoinPatterns on ConsultationJoin {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ConsultationJoin value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ConsultationJoin() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ConsultationJoin value)  $default,){
final _that = this;
switch (_that) {
case _ConsultationJoin():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ConsultationJoin value)?  $default,){
final _that = this;
switch (_that) {
case _ConsultationJoin() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String kind,  LiveKitAccess? livekit,  Consultation consultation)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ConsultationJoin() when $default != null:
return $default(_that.kind,_that.livekit,_that.consultation);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String kind,  LiveKitAccess? livekit,  Consultation consultation)  $default,) {final _that = this;
switch (_that) {
case _ConsultationJoin():
return $default(_that.kind,_that.livekit,_that.consultation);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String kind,  LiveKitAccess? livekit,  Consultation consultation)?  $default,) {final _that = this;
switch (_that) {
case _ConsultationJoin() when $default != null:
return $default(_that.kind,_that.livekit,_that.consultation);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _ConsultationJoin implements ConsultationJoin {
  const _ConsultationJoin({required this.kind, this.livekit, required this.consultation});
  factory _ConsultationJoin.fromJson(Map<String, dynamic> json) => _$ConsultationJoinFromJson(json);

@override final  String kind;
@override final  LiveKitAccess? livekit;
@override final  Consultation consultation;

/// Create a copy of ConsultationJoin
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ConsultationJoinCopyWith<_ConsultationJoin> get copyWith => __$ConsultationJoinCopyWithImpl<_ConsultationJoin>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ConsultationJoinToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _ConsultationJoin&&(identical(other.kind, kind) || other.kind == kind)&&(identical(other.livekit, livekit) || other.livekit == livekit)&&(identical(other.consultation, consultation) || other.consultation == consultation));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,kind,livekit,consultation);

@override
String toString() {
  return 'ConsultationJoin(kind: $kind, livekit: $livekit, consultation: $consultation)';
}


}

/// @nodoc
abstract mixin class _$ConsultationJoinCopyWith<$Res> implements $ConsultationJoinCopyWith<$Res> {
  factory _$ConsultationJoinCopyWith(_ConsultationJoin value, $Res Function(_ConsultationJoin) _then) = __$ConsultationJoinCopyWithImpl;
@override @useResult
$Res call({
 String kind, LiveKitAccess? livekit, Consultation consultation
});


@override $LiveKitAccessCopyWith<$Res>? get livekit;@override $ConsultationCopyWith<$Res> get consultation;

}
/// @nodoc
class __$ConsultationJoinCopyWithImpl<$Res>
    implements _$ConsultationJoinCopyWith<$Res> {
  __$ConsultationJoinCopyWithImpl(this._self, this._then);

  final _ConsultationJoin _self;
  final $Res Function(_ConsultationJoin) _then;

/// Create a copy of ConsultationJoin
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? kind = null,Object? livekit = freezed,Object? consultation = null,}) {
  return _then(_ConsultationJoin(
kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as String,livekit: freezed == livekit ? _self.livekit : livekit // ignore: cast_nullable_to_non_nullable
as LiveKitAccess?,consultation: null == consultation ? _self.consultation : consultation // ignore: cast_nullable_to_non_nullable
as Consultation,
  ));
}

/// Create a copy of ConsultationJoin
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$LiveKitAccessCopyWith<$Res>? get livekit {
    if (_self.livekit == null) {
    return null;
  }

  return $LiveKitAccessCopyWith<$Res>(_self.livekit!, (value) {
    return _then(_self.copyWith(livekit: value));
  });
}/// Create a copy of ConsultationJoin
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ConsultationCopyWith<$Res> get consultation {
  
  return $ConsultationCopyWith<$Res>(_self.consultation, (value) {
    return _then(_self.copyWith(consultation: value));
  });
}
}

// dart format on

// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'auth_flow.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$AuthFlow {

 OtpPurpose get purpose;/// E.164 phone number the code was sent to.
 String get phone; DateTime get codeSentAt;/// The account type chosen for registration.
 AccountType get accountType; PhoneVerification? get verification; DateTime? get verifiedAt;
/// Create a copy of AuthFlow
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AuthFlowCopyWith<AuthFlow> get copyWith => _$AuthFlowCopyWithImpl<AuthFlow>(this as AuthFlow, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AuthFlow&&(identical(other.purpose, purpose) || other.purpose == purpose)&&(identical(other.phone, phone) || other.phone == phone)&&(identical(other.codeSentAt, codeSentAt) || other.codeSentAt == codeSentAt)&&(identical(other.accountType, accountType) || other.accountType == accountType)&&(identical(other.verification, verification) || other.verification == verification)&&(identical(other.verifiedAt, verifiedAt) || other.verifiedAt == verifiedAt));
}


@override
int get hashCode => Object.hash(runtimeType,purpose,phone,codeSentAt,accountType,verification,verifiedAt);

@override
String toString() {
  return 'AuthFlow(purpose: $purpose, phone: $phone, codeSentAt: $codeSentAt, accountType: $accountType, verification: $verification, verifiedAt: $verifiedAt)';
}


}

/// @nodoc
abstract mixin class $AuthFlowCopyWith<$Res>  {
  factory $AuthFlowCopyWith(AuthFlow value, $Res Function(AuthFlow) _then) = _$AuthFlowCopyWithImpl;
@useResult
$Res call({
 OtpPurpose purpose, String phone, DateTime codeSentAt, AccountType accountType, PhoneVerification? verification, DateTime? verifiedAt
});


$PhoneVerificationCopyWith<$Res>? get verification;

}
/// @nodoc
class _$AuthFlowCopyWithImpl<$Res>
    implements $AuthFlowCopyWith<$Res> {
  _$AuthFlowCopyWithImpl(this._self, this._then);

  final AuthFlow _self;
  final $Res Function(AuthFlow) _then;

/// Create a copy of AuthFlow
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? purpose = null,Object? phone = null,Object? codeSentAt = null,Object? accountType = null,Object? verification = freezed,Object? verifiedAt = freezed,}) {
  return _then(_self.copyWith(
purpose: null == purpose ? _self.purpose : purpose // ignore: cast_nullable_to_non_nullable
as OtpPurpose,phone: null == phone ? _self.phone : phone // ignore: cast_nullable_to_non_nullable
as String,codeSentAt: null == codeSentAt ? _self.codeSentAt : codeSentAt // ignore: cast_nullable_to_non_nullable
as DateTime,accountType: null == accountType ? _self.accountType : accountType // ignore: cast_nullable_to_non_nullable
as AccountType,verification: freezed == verification ? _self.verification : verification // ignore: cast_nullable_to_non_nullable
as PhoneVerification?,verifiedAt: freezed == verifiedAt ? _self.verifiedAt : verifiedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}
/// Create a copy of AuthFlow
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$PhoneVerificationCopyWith<$Res>? get verification {
    if (_self.verification == null) {
    return null;
  }

  return $PhoneVerificationCopyWith<$Res>(_self.verification!, (value) {
    return _then(_self.copyWith(verification: value));
  });
}
}


/// Adds pattern-matching-related methods to [AuthFlow].
extension AuthFlowPatterns on AuthFlow {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _AuthFlow value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _AuthFlow() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _AuthFlow value)  $default,){
final _that = this;
switch (_that) {
case _AuthFlow():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _AuthFlow value)?  $default,){
final _that = this;
switch (_that) {
case _AuthFlow() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( OtpPurpose purpose,  String phone,  DateTime codeSentAt,  AccountType accountType,  PhoneVerification? verification,  DateTime? verifiedAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _AuthFlow() when $default != null:
return $default(_that.purpose,_that.phone,_that.codeSentAt,_that.accountType,_that.verification,_that.verifiedAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( OtpPurpose purpose,  String phone,  DateTime codeSentAt,  AccountType accountType,  PhoneVerification? verification,  DateTime? verifiedAt)  $default,) {final _that = this;
switch (_that) {
case _AuthFlow():
return $default(_that.purpose,_that.phone,_that.codeSentAt,_that.accountType,_that.verification,_that.verifiedAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( OtpPurpose purpose,  String phone,  DateTime codeSentAt,  AccountType accountType,  PhoneVerification? verification,  DateTime? verifiedAt)?  $default,) {final _that = this;
switch (_that) {
case _AuthFlow() when $default != null:
return $default(_that.purpose,_that.phone,_that.codeSentAt,_that.accountType,_that.verification,_that.verifiedAt);case _:
  return null;

}
}

}

/// @nodoc


class _AuthFlow extends AuthFlow {
  const _AuthFlow({required this.purpose, required this.phone, required this.codeSentAt, this.accountType = AccountType.client, this.verification, this.verifiedAt}): super._();
  

@override final  OtpPurpose purpose;
/// E.164 phone number the code was sent to.
@override final  String phone;
@override final  DateTime codeSentAt;
/// The account type chosen for registration.
@override@JsonKey() final  AccountType accountType;
@override final  PhoneVerification? verification;
@override final  DateTime? verifiedAt;

/// Create a copy of AuthFlow
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$AuthFlowCopyWith<_AuthFlow> get copyWith => __$AuthFlowCopyWithImpl<_AuthFlow>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _AuthFlow&&(identical(other.purpose, purpose) || other.purpose == purpose)&&(identical(other.phone, phone) || other.phone == phone)&&(identical(other.codeSentAt, codeSentAt) || other.codeSentAt == codeSentAt)&&(identical(other.accountType, accountType) || other.accountType == accountType)&&(identical(other.verification, verification) || other.verification == verification)&&(identical(other.verifiedAt, verifiedAt) || other.verifiedAt == verifiedAt));
}


@override
int get hashCode => Object.hash(runtimeType,purpose,phone,codeSentAt,accountType,verification,verifiedAt);

@override
String toString() {
  return 'AuthFlow(purpose: $purpose, phone: $phone, codeSentAt: $codeSentAt, accountType: $accountType, verification: $verification, verifiedAt: $verifiedAt)';
}


}

/// @nodoc
abstract mixin class _$AuthFlowCopyWith<$Res> implements $AuthFlowCopyWith<$Res> {
  factory _$AuthFlowCopyWith(_AuthFlow value, $Res Function(_AuthFlow) _then) = __$AuthFlowCopyWithImpl;
@override @useResult
$Res call({
 OtpPurpose purpose, String phone, DateTime codeSentAt, AccountType accountType, PhoneVerification? verification, DateTime? verifiedAt
});


@override $PhoneVerificationCopyWith<$Res>? get verification;

}
/// @nodoc
class __$AuthFlowCopyWithImpl<$Res>
    implements _$AuthFlowCopyWith<$Res> {
  __$AuthFlowCopyWithImpl(this._self, this._then);

  final _AuthFlow _self;
  final $Res Function(_AuthFlow) _then;

/// Create a copy of AuthFlow
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? purpose = null,Object? phone = null,Object? codeSentAt = null,Object? accountType = null,Object? verification = freezed,Object? verifiedAt = freezed,}) {
  return _then(_AuthFlow(
purpose: null == purpose ? _self.purpose : purpose // ignore: cast_nullable_to_non_nullable
as OtpPurpose,phone: null == phone ? _self.phone : phone // ignore: cast_nullable_to_non_nullable
as String,codeSentAt: null == codeSentAt ? _self.codeSentAt : codeSentAt // ignore: cast_nullable_to_non_nullable
as DateTime,accountType: null == accountType ? _self.accountType : accountType // ignore: cast_nullable_to_non_nullable
as AccountType,verification: freezed == verification ? _self.verification : verification // ignore: cast_nullable_to_non_nullable
as PhoneVerification?,verifiedAt: freezed == verifiedAt ? _self.verifiedAt : verifiedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}

/// Create a copy of AuthFlow
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$PhoneVerificationCopyWith<$Res>? get verification {
    if (_self.verification == null) {
    return null;
  }

  return $PhoneVerificationCopyWith<$Res>(_self.verification!, (value) {
    return _then(_self.copyWith(verification: value));
  });
}
}

// dart format on

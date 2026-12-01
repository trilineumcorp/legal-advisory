// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'lawyer_account_models.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$OnboardingStepState {

@JsonKey(unknownEnumValue: OnboardingStep.unknown) OnboardingStep get step; bool get complete; bool get editable; List<String> get missing;
/// Create a copy of OnboardingStepState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$OnboardingStepStateCopyWith<OnboardingStepState> get copyWith => _$OnboardingStepStateCopyWithImpl<OnboardingStepState>(this as OnboardingStepState, _$identity);

  /// Serializes this OnboardingStepState to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is OnboardingStepState&&(identical(other.step, step) || other.step == step)&&(identical(other.complete, complete) || other.complete == complete)&&(identical(other.editable, editable) || other.editable == editable)&&const DeepCollectionEquality().equals(other.missing, missing));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,step,complete,editable,const DeepCollectionEquality().hash(missing));

@override
String toString() {
  return 'OnboardingStepState(step: $step, complete: $complete, editable: $editable, missing: $missing)';
}


}

/// @nodoc
abstract mixin class $OnboardingStepStateCopyWith<$Res>  {
  factory $OnboardingStepStateCopyWith(OnboardingStepState value, $Res Function(OnboardingStepState) _then) = _$OnboardingStepStateCopyWithImpl;
@useResult
$Res call({
@JsonKey(unknownEnumValue: OnboardingStep.unknown) OnboardingStep step, bool complete, bool editable, List<String> missing
});




}
/// @nodoc
class _$OnboardingStepStateCopyWithImpl<$Res>
    implements $OnboardingStepStateCopyWith<$Res> {
  _$OnboardingStepStateCopyWithImpl(this._self, this._then);

  final OnboardingStepState _self;
  final $Res Function(OnboardingStepState) _then;

/// Create a copy of OnboardingStepState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? step = null,Object? complete = null,Object? editable = null,Object? missing = null,}) {
  return _then(_self.copyWith(
step: null == step ? _self.step : step // ignore: cast_nullable_to_non_nullable
as OnboardingStep,complete: null == complete ? _self.complete : complete // ignore: cast_nullable_to_non_nullable
as bool,editable: null == editable ? _self.editable : editable // ignore: cast_nullable_to_non_nullable
as bool,missing: null == missing ? _self.missing : missing // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}

}


/// Adds pattern-matching-related methods to [OnboardingStepState].
extension OnboardingStepStatePatterns on OnboardingStepState {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _OnboardingStepState value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _OnboardingStepState() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _OnboardingStepState value)  $default,){
final _that = this;
switch (_that) {
case _OnboardingStepState():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _OnboardingStepState value)?  $default,){
final _that = this;
switch (_that) {
case _OnboardingStepState() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function(@JsonKey(unknownEnumValue: OnboardingStep.unknown)  OnboardingStep step,  bool complete,  bool editable,  List<String> missing)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _OnboardingStepState() when $default != null:
return $default(_that.step,_that.complete,_that.editable,_that.missing);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function(@JsonKey(unknownEnumValue: OnboardingStep.unknown)  OnboardingStep step,  bool complete,  bool editable,  List<String> missing)  $default,) {final _that = this;
switch (_that) {
case _OnboardingStepState():
return $default(_that.step,_that.complete,_that.editable,_that.missing);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function(@JsonKey(unknownEnumValue: OnboardingStep.unknown)  OnboardingStep step,  bool complete,  bool editable,  List<String> missing)?  $default,) {final _that = this;
switch (_that) {
case _OnboardingStepState() when $default != null:
return $default(_that.step,_that.complete,_that.editable,_that.missing);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _OnboardingStepState implements OnboardingStepState {
  const _OnboardingStepState({@JsonKey(unknownEnumValue: OnboardingStep.unknown) required this.step, this.complete = false, this.editable = true, final  List<String> missing = const <String>[]}): _missing = missing;
  factory _OnboardingStepState.fromJson(Map<String, dynamic> json) => _$OnboardingStepStateFromJson(json);

@override@JsonKey(unknownEnumValue: OnboardingStep.unknown) final  OnboardingStep step;
@override@JsonKey() final  bool complete;
@override@JsonKey() final  bool editable;
 final  List<String> _missing;
@override@JsonKey() List<String> get missing {
  if (_missing is EqualUnmodifiableListView) return _missing;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_missing);
}


/// Create a copy of OnboardingStepState
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$OnboardingStepStateCopyWith<_OnboardingStepState> get copyWith => __$OnboardingStepStateCopyWithImpl<_OnboardingStepState>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$OnboardingStepStateToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _OnboardingStepState&&(identical(other.step, step) || other.step == step)&&(identical(other.complete, complete) || other.complete == complete)&&(identical(other.editable, editable) || other.editable == editable)&&const DeepCollectionEquality().equals(other._missing, _missing));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,step,complete,editable,const DeepCollectionEquality().hash(_missing));

@override
String toString() {
  return 'OnboardingStepState(step: $step, complete: $complete, editable: $editable, missing: $missing)';
}


}

/// @nodoc
abstract mixin class _$OnboardingStepStateCopyWith<$Res> implements $OnboardingStepStateCopyWith<$Res> {
  factory _$OnboardingStepStateCopyWith(_OnboardingStepState value, $Res Function(_OnboardingStepState) _then) = __$OnboardingStepStateCopyWithImpl;
@override @useResult
$Res call({
@JsonKey(unknownEnumValue: OnboardingStep.unknown) OnboardingStep step, bool complete, bool editable, List<String> missing
});




}
/// @nodoc
class __$OnboardingStepStateCopyWithImpl<$Res>
    implements _$OnboardingStepStateCopyWith<$Res> {
  __$OnboardingStepStateCopyWithImpl(this._self, this._then);

  final _OnboardingStepState _self;
  final $Res Function(_OnboardingStepState) _then;

/// Create a copy of OnboardingStepState
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? step = null,Object? complete = null,Object? editable = null,Object? missing = null,}) {
  return _then(_OnboardingStepState(
step: null == step ? _self.step : step // ignore: cast_nullable_to_non_nullable
as OnboardingStep,complete: null == complete ? _self.complete : complete // ignore: cast_nullable_to_non_nullable
as bool,editable: null == editable ? _self.editable : editable // ignore: cast_nullable_to_non_nullable
as bool,missing: null == missing ? _self._missing : missing // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}


}


/// @nodoc
mixin _$VerificationDecision {

 int get attemptNo; String get status; String? get reason; DateTime? get decidedAt;
/// Create a copy of VerificationDecision
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$VerificationDecisionCopyWith<VerificationDecision> get copyWith => _$VerificationDecisionCopyWithImpl<VerificationDecision>(this as VerificationDecision, _$identity);

  /// Serializes this VerificationDecision to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is VerificationDecision&&(identical(other.attemptNo, attemptNo) || other.attemptNo == attemptNo)&&(identical(other.status, status) || other.status == status)&&(identical(other.reason, reason) || other.reason == reason)&&(identical(other.decidedAt, decidedAt) || other.decidedAt == decidedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,attemptNo,status,reason,decidedAt);

@override
String toString() {
  return 'VerificationDecision(attemptNo: $attemptNo, status: $status, reason: $reason, decidedAt: $decidedAt)';
}


}

/// @nodoc
abstract mixin class $VerificationDecisionCopyWith<$Res>  {
  factory $VerificationDecisionCopyWith(VerificationDecision value, $Res Function(VerificationDecision) _then) = _$VerificationDecisionCopyWithImpl;
@useResult
$Res call({
 int attemptNo, String status, String? reason, DateTime? decidedAt
});




}
/// @nodoc
class _$VerificationDecisionCopyWithImpl<$Res>
    implements $VerificationDecisionCopyWith<$Res> {
  _$VerificationDecisionCopyWithImpl(this._self, this._then);

  final VerificationDecision _self;
  final $Res Function(VerificationDecision) _then;

/// Create a copy of VerificationDecision
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? attemptNo = null,Object? status = null,Object? reason = freezed,Object? decidedAt = freezed,}) {
  return _then(_self.copyWith(
attemptNo: null == attemptNo ? _self.attemptNo : attemptNo // ignore: cast_nullable_to_non_nullable
as int,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as String,reason: freezed == reason ? _self.reason : reason // ignore: cast_nullable_to_non_nullable
as String?,decidedAt: freezed == decidedAt ? _self.decidedAt : decidedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}

}


/// Adds pattern-matching-related methods to [VerificationDecision].
extension VerificationDecisionPatterns on VerificationDecision {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _VerificationDecision value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _VerificationDecision() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _VerificationDecision value)  $default,){
final _that = this;
switch (_that) {
case _VerificationDecision():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _VerificationDecision value)?  $default,){
final _that = this;
switch (_that) {
case _VerificationDecision() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int attemptNo,  String status,  String? reason,  DateTime? decidedAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _VerificationDecision() when $default != null:
return $default(_that.attemptNo,_that.status,_that.reason,_that.decidedAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int attemptNo,  String status,  String? reason,  DateTime? decidedAt)  $default,) {final _that = this;
switch (_that) {
case _VerificationDecision():
return $default(_that.attemptNo,_that.status,_that.reason,_that.decidedAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int attemptNo,  String status,  String? reason,  DateTime? decidedAt)?  $default,) {final _that = this;
switch (_that) {
case _VerificationDecision() when $default != null:
return $default(_that.attemptNo,_that.status,_that.reason,_that.decidedAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _VerificationDecision implements VerificationDecision {
  const _VerificationDecision({this.attemptNo = 0, this.status = '', this.reason, this.decidedAt});
  factory _VerificationDecision.fromJson(Map<String, dynamic> json) => _$VerificationDecisionFromJson(json);

@override@JsonKey() final  int attemptNo;
@override@JsonKey() final  String status;
@override final  String? reason;
@override final  DateTime? decidedAt;

/// Create a copy of VerificationDecision
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$VerificationDecisionCopyWith<_VerificationDecision> get copyWith => __$VerificationDecisionCopyWithImpl<_VerificationDecision>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$VerificationDecisionToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _VerificationDecision&&(identical(other.attemptNo, attemptNo) || other.attemptNo == attemptNo)&&(identical(other.status, status) || other.status == status)&&(identical(other.reason, reason) || other.reason == reason)&&(identical(other.decidedAt, decidedAt) || other.decidedAt == decidedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,attemptNo,status,reason,decidedAt);

@override
String toString() {
  return 'VerificationDecision(attemptNo: $attemptNo, status: $status, reason: $reason, decidedAt: $decidedAt)';
}


}

/// @nodoc
abstract mixin class _$VerificationDecisionCopyWith<$Res> implements $VerificationDecisionCopyWith<$Res> {
  factory _$VerificationDecisionCopyWith(_VerificationDecision value, $Res Function(_VerificationDecision) _then) = __$VerificationDecisionCopyWithImpl;
@override @useResult
$Res call({
 int attemptNo, String status, String? reason, DateTime? decidedAt
});




}
/// @nodoc
class __$VerificationDecisionCopyWithImpl<$Res>
    implements _$VerificationDecisionCopyWith<$Res> {
  __$VerificationDecisionCopyWithImpl(this._self, this._then);

  final _VerificationDecision _self;
  final $Res Function(_VerificationDecision) _then;

/// Create a copy of VerificationDecision
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? attemptNo = null,Object? status = null,Object? reason = freezed,Object? decidedAt = freezed,}) {
  return _then(_VerificationDecision(
attemptNo: null == attemptNo ? _self.attemptNo : attemptNo // ignore: cast_nullable_to_non_nullable
as int,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as String,reason: freezed == reason ? _self.reason : reason // ignore: cast_nullable_to_non_nullable
as String?,decidedAt: freezed == decidedAt ? _self.decidedAt : decidedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}


/// @nodoc
mixin _$Onboarding {

@JsonKey(fromJson: _statusFromJson, toJson: _statusToJson) VerificationStatus get verificationStatus;@JsonKey(unknownEnumValue: OnboardingStep.unknown) OnboardingStep get currentStep; bool get canSubmit; List<OnboardingStepState> get steps; VerificationDecision? get latestDecision;
/// Create a copy of Onboarding
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$OnboardingCopyWith<Onboarding> get copyWith => _$OnboardingCopyWithImpl<Onboarding>(this as Onboarding, _$identity);

  /// Serializes this Onboarding to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Onboarding&&(identical(other.verificationStatus, verificationStatus) || other.verificationStatus == verificationStatus)&&(identical(other.currentStep, currentStep) || other.currentStep == currentStep)&&(identical(other.canSubmit, canSubmit) || other.canSubmit == canSubmit)&&const DeepCollectionEquality().equals(other.steps, steps)&&(identical(other.latestDecision, latestDecision) || other.latestDecision == latestDecision));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,verificationStatus,currentStep,canSubmit,const DeepCollectionEquality().hash(steps),latestDecision);

@override
String toString() {
  return 'Onboarding(verificationStatus: $verificationStatus, currentStep: $currentStep, canSubmit: $canSubmit, steps: $steps, latestDecision: $latestDecision)';
}


}

/// @nodoc
abstract mixin class $OnboardingCopyWith<$Res>  {
  factory $OnboardingCopyWith(Onboarding value, $Res Function(Onboarding) _then) = _$OnboardingCopyWithImpl;
@useResult
$Res call({
@JsonKey(fromJson: _statusFromJson, toJson: _statusToJson) VerificationStatus verificationStatus,@JsonKey(unknownEnumValue: OnboardingStep.unknown) OnboardingStep currentStep, bool canSubmit, List<OnboardingStepState> steps, VerificationDecision? latestDecision
});


$VerificationDecisionCopyWith<$Res>? get latestDecision;

}
/// @nodoc
class _$OnboardingCopyWithImpl<$Res>
    implements $OnboardingCopyWith<$Res> {
  _$OnboardingCopyWithImpl(this._self, this._then);

  final Onboarding _self;
  final $Res Function(Onboarding) _then;

/// Create a copy of Onboarding
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? verificationStatus = null,Object? currentStep = null,Object? canSubmit = null,Object? steps = null,Object? latestDecision = freezed,}) {
  return _then(_self.copyWith(
verificationStatus: null == verificationStatus ? _self.verificationStatus : verificationStatus // ignore: cast_nullable_to_non_nullable
as VerificationStatus,currentStep: null == currentStep ? _self.currentStep : currentStep // ignore: cast_nullable_to_non_nullable
as OnboardingStep,canSubmit: null == canSubmit ? _self.canSubmit : canSubmit // ignore: cast_nullable_to_non_nullable
as bool,steps: null == steps ? _self.steps : steps // ignore: cast_nullable_to_non_nullable
as List<OnboardingStepState>,latestDecision: freezed == latestDecision ? _self.latestDecision : latestDecision // ignore: cast_nullable_to_non_nullable
as VerificationDecision?,
  ));
}
/// Create a copy of Onboarding
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$VerificationDecisionCopyWith<$Res>? get latestDecision {
    if (_self.latestDecision == null) {
    return null;
  }

  return $VerificationDecisionCopyWith<$Res>(_self.latestDecision!, (value) {
    return _then(_self.copyWith(latestDecision: value));
  });
}
}


/// Adds pattern-matching-related methods to [Onboarding].
extension OnboardingPatterns on Onboarding {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Onboarding value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Onboarding() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Onboarding value)  $default,){
final _that = this;
switch (_that) {
case _Onboarding():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Onboarding value)?  $default,){
final _that = this;
switch (_that) {
case _Onboarding() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function(@JsonKey(fromJson: _statusFromJson, toJson: _statusToJson)  VerificationStatus verificationStatus, @JsonKey(unknownEnumValue: OnboardingStep.unknown)  OnboardingStep currentStep,  bool canSubmit,  List<OnboardingStepState> steps,  VerificationDecision? latestDecision)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Onboarding() when $default != null:
return $default(_that.verificationStatus,_that.currentStep,_that.canSubmit,_that.steps,_that.latestDecision);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function(@JsonKey(fromJson: _statusFromJson, toJson: _statusToJson)  VerificationStatus verificationStatus, @JsonKey(unknownEnumValue: OnboardingStep.unknown)  OnboardingStep currentStep,  bool canSubmit,  List<OnboardingStepState> steps,  VerificationDecision? latestDecision)  $default,) {final _that = this;
switch (_that) {
case _Onboarding():
return $default(_that.verificationStatus,_that.currentStep,_that.canSubmit,_that.steps,_that.latestDecision);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function(@JsonKey(fromJson: _statusFromJson, toJson: _statusToJson)  VerificationStatus verificationStatus, @JsonKey(unknownEnumValue: OnboardingStep.unknown)  OnboardingStep currentStep,  bool canSubmit,  List<OnboardingStepState> steps,  VerificationDecision? latestDecision)?  $default,) {final _that = this;
switch (_that) {
case _Onboarding() when $default != null:
return $default(_that.verificationStatus,_that.currentStep,_that.canSubmit,_that.steps,_that.latestDecision);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _Onboarding extends Onboarding {
  const _Onboarding({@JsonKey(fromJson: _statusFromJson, toJson: _statusToJson) required this.verificationStatus, @JsonKey(unknownEnumValue: OnboardingStep.unknown) required this.currentStep, this.canSubmit = false, final  List<OnboardingStepState> steps = const <OnboardingStepState>[], this.latestDecision}): _steps = steps,super._();
  factory _Onboarding.fromJson(Map<String, dynamic> json) => _$OnboardingFromJson(json);

@override@JsonKey(fromJson: _statusFromJson, toJson: _statusToJson) final  VerificationStatus verificationStatus;
@override@JsonKey(unknownEnumValue: OnboardingStep.unknown) final  OnboardingStep currentStep;
@override@JsonKey() final  bool canSubmit;
 final  List<OnboardingStepState> _steps;
@override@JsonKey() List<OnboardingStepState> get steps {
  if (_steps is EqualUnmodifiableListView) return _steps;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_steps);
}

@override final  VerificationDecision? latestDecision;

/// Create a copy of Onboarding
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$OnboardingCopyWith<_Onboarding> get copyWith => __$OnboardingCopyWithImpl<_Onboarding>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$OnboardingToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _Onboarding&&(identical(other.verificationStatus, verificationStatus) || other.verificationStatus == verificationStatus)&&(identical(other.currentStep, currentStep) || other.currentStep == currentStep)&&(identical(other.canSubmit, canSubmit) || other.canSubmit == canSubmit)&&const DeepCollectionEquality().equals(other._steps, _steps)&&(identical(other.latestDecision, latestDecision) || other.latestDecision == latestDecision));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,verificationStatus,currentStep,canSubmit,const DeepCollectionEquality().hash(_steps),latestDecision);

@override
String toString() {
  return 'Onboarding(verificationStatus: $verificationStatus, currentStep: $currentStep, canSubmit: $canSubmit, steps: $steps, latestDecision: $latestDecision)';
}


}

/// @nodoc
abstract mixin class _$OnboardingCopyWith<$Res> implements $OnboardingCopyWith<$Res> {
  factory _$OnboardingCopyWith(_Onboarding value, $Res Function(_Onboarding) _then) = __$OnboardingCopyWithImpl;
@override @useResult
$Res call({
@JsonKey(fromJson: _statusFromJson, toJson: _statusToJson) VerificationStatus verificationStatus,@JsonKey(unknownEnumValue: OnboardingStep.unknown) OnboardingStep currentStep, bool canSubmit, List<OnboardingStepState> steps, VerificationDecision? latestDecision
});


@override $VerificationDecisionCopyWith<$Res>? get latestDecision;

}
/// @nodoc
class __$OnboardingCopyWithImpl<$Res>
    implements _$OnboardingCopyWith<$Res> {
  __$OnboardingCopyWithImpl(this._self, this._then);

  final _Onboarding _self;
  final $Res Function(_Onboarding) _then;

/// Create a copy of Onboarding
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? verificationStatus = null,Object? currentStep = null,Object? canSubmit = null,Object? steps = null,Object? latestDecision = freezed,}) {
  return _then(_Onboarding(
verificationStatus: null == verificationStatus ? _self.verificationStatus : verificationStatus // ignore: cast_nullable_to_non_nullable
as VerificationStatus,currentStep: null == currentStep ? _self.currentStep : currentStep // ignore: cast_nullable_to_non_nullable
as OnboardingStep,canSubmit: null == canSubmit ? _self.canSubmit : canSubmit // ignore: cast_nullable_to_non_nullable
as bool,steps: null == steps ? _self._steps : steps // ignore: cast_nullable_to_non_nullable
as List<OnboardingStepState>,latestDecision: freezed == latestDecision ? _self.latestDecision : latestDecision // ignore: cast_nullable_to_non_nullable
as VerificationDecision?,
  ));
}

/// Create a copy of Onboarding
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$VerificationDecisionCopyWith<$Res>? get latestDecision {
    if (_self.latestDecision == null) {
    return null;
  }

  return $VerificationDecisionCopyWith<$Res>(_self.latestDecision!, (value) {
    return _then(_self.copyWith(latestDecision: value));
  });
}
}


/// @nodoc
mixin _$Education {

 String get degree; String get institution; int get year;
/// Create a copy of Education
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$EducationCopyWith<Education> get copyWith => _$EducationCopyWithImpl<Education>(this as Education, _$identity);

  /// Serializes this Education to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Education&&(identical(other.degree, degree) || other.degree == degree)&&(identical(other.institution, institution) || other.institution == institution)&&(identical(other.year, year) || other.year == year));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,degree,institution,year);

@override
String toString() {
  return 'Education(degree: $degree, institution: $institution, year: $year)';
}


}

/// @nodoc
abstract mixin class $EducationCopyWith<$Res>  {
  factory $EducationCopyWith(Education value, $Res Function(Education) _then) = _$EducationCopyWithImpl;
@useResult
$Res call({
 String degree, String institution, int year
});




}
/// @nodoc
class _$EducationCopyWithImpl<$Res>
    implements $EducationCopyWith<$Res> {
  _$EducationCopyWithImpl(this._self, this._then);

  final Education _self;
  final $Res Function(Education) _then;

/// Create a copy of Education
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? degree = null,Object? institution = null,Object? year = null,}) {
  return _then(_self.copyWith(
degree: null == degree ? _self.degree : degree // ignore: cast_nullable_to_non_nullable
as String,institution: null == institution ? _self.institution : institution // ignore: cast_nullable_to_non_nullable
as String,year: null == year ? _self.year : year // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}


/// Adds pattern-matching-related methods to [Education].
extension EducationPatterns on Education {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Education value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Education() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Education value)  $default,){
final _that = this;
switch (_that) {
case _Education():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Education value)?  $default,){
final _that = this;
switch (_that) {
case _Education() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String degree,  String institution,  int year)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Education() when $default != null:
return $default(_that.degree,_that.institution,_that.year);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String degree,  String institution,  int year)  $default,) {final _that = this;
switch (_that) {
case _Education():
return $default(_that.degree,_that.institution,_that.year);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String degree,  String institution,  int year)?  $default,) {final _that = this;
switch (_that) {
case _Education() when $default != null:
return $default(_that.degree,_that.institution,_that.year);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _Education implements Education {
  const _Education({required this.degree, required this.institution, required this.year});
  factory _Education.fromJson(Map<String, dynamic> json) => _$EducationFromJson(json);

@override final  String degree;
@override final  String institution;
@override final  int year;

/// Create a copy of Education
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$EducationCopyWith<_Education> get copyWith => __$EducationCopyWithImpl<_Education>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$EducationToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _Education&&(identical(other.degree, degree) || other.degree == degree)&&(identical(other.institution, institution) || other.institution == institution)&&(identical(other.year, year) || other.year == year));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,degree,institution,year);

@override
String toString() {
  return 'Education(degree: $degree, institution: $institution, year: $year)';
}


}

/// @nodoc
abstract mixin class _$EducationCopyWith<$Res> implements $EducationCopyWith<$Res> {
  factory _$EducationCopyWith(_Education value, $Res Function(_Education) _then) = __$EducationCopyWithImpl;
@override @useResult
$Res call({
 String degree, String institution, int year
});




}
/// @nodoc
class __$EducationCopyWithImpl<$Res>
    implements _$EducationCopyWith<$Res> {
  __$EducationCopyWithImpl(this._self, this._then);

  final _Education _self;
  final $Res Function(_Education) _then;

/// Create a copy of Education
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? degree = null,Object? institution = null,Object? year = null,}) {
  return _then(_Education(
degree: null == degree ? _self.degree : degree // ignore: cast_nullable_to_non_nullable
as String,institution: null == institution ? _self.institution : institution // ignore: cast_nullable_to_non_nullable
as String,year: null == year ? _self.year : year // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}


/// @nodoc
mixin _$PersonalSection {

 String get displayName; String? get gender;
/// Create a copy of PersonalSection
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PersonalSectionCopyWith<PersonalSection> get copyWith => _$PersonalSectionCopyWithImpl<PersonalSection>(this as PersonalSection, _$identity);

  /// Serializes this PersonalSection to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is PersonalSection&&(identical(other.displayName, displayName) || other.displayName == displayName)&&(identical(other.gender, gender) || other.gender == gender));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,displayName,gender);

@override
String toString() {
  return 'PersonalSection(displayName: $displayName, gender: $gender)';
}


}

/// @nodoc
abstract mixin class $PersonalSectionCopyWith<$Res>  {
  factory $PersonalSectionCopyWith(PersonalSection value, $Res Function(PersonalSection) _then) = _$PersonalSectionCopyWithImpl;
@useResult
$Res call({
 String displayName, String? gender
});




}
/// @nodoc
class _$PersonalSectionCopyWithImpl<$Res>
    implements $PersonalSectionCopyWith<$Res> {
  _$PersonalSectionCopyWithImpl(this._self, this._then);

  final PersonalSection _self;
  final $Res Function(PersonalSection) _then;

/// Create a copy of PersonalSection
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? displayName = null,Object? gender = freezed,}) {
  return _then(_self.copyWith(
displayName: null == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String,gender: freezed == gender ? _self.gender : gender // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [PersonalSection].
extension PersonalSectionPatterns on PersonalSection {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _PersonalSection value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _PersonalSection() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _PersonalSection value)  $default,){
final _that = this;
switch (_that) {
case _PersonalSection():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _PersonalSection value)?  $default,){
final _that = this;
switch (_that) {
case _PersonalSection() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String displayName,  String? gender)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _PersonalSection() when $default != null:
return $default(_that.displayName,_that.gender);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String displayName,  String? gender)  $default,) {final _that = this;
switch (_that) {
case _PersonalSection():
return $default(_that.displayName,_that.gender);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String displayName,  String? gender)?  $default,) {final _that = this;
switch (_that) {
case _PersonalSection() when $default != null:
return $default(_that.displayName,_that.gender);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _PersonalSection implements PersonalSection {
  const _PersonalSection({this.displayName = '', this.gender});
  factory _PersonalSection.fromJson(Map<String, dynamic> json) => _$PersonalSectionFromJson(json);

@override@JsonKey() final  String displayName;
@override final  String? gender;

/// Create a copy of PersonalSection
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$PersonalSectionCopyWith<_PersonalSection> get copyWith => __$PersonalSectionCopyWithImpl<_PersonalSection>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$PersonalSectionToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _PersonalSection&&(identical(other.displayName, displayName) || other.displayName == displayName)&&(identical(other.gender, gender) || other.gender == gender));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,displayName,gender);

@override
String toString() {
  return 'PersonalSection(displayName: $displayName, gender: $gender)';
}


}

/// @nodoc
abstract mixin class _$PersonalSectionCopyWith<$Res> implements $PersonalSectionCopyWith<$Res> {
  factory _$PersonalSectionCopyWith(_PersonalSection value, $Res Function(_PersonalSection) _then) = __$PersonalSectionCopyWithImpl;
@override @useResult
$Res call({
 String displayName, String? gender
});




}
/// @nodoc
class __$PersonalSectionCopyWithImpl<$Res>
    implements _$PersonalSectionCopyWith<$Res> {
  __$PersonalSectionCopyWithImpl(this._self, this._then);

  final _PersonalSection _self;
  final $Res Function(_PersonalSection) _then;

/// Create a copy of PersonalSection
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? displayName = null,Object? gender = freezed,}) {
  return _then(_PersonalSection(
displayName: null == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String,gender: freezed == gender ? _self.gender : gender // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}


/// @nodoc
mixin _$ProfessionalSection {

 String? get headline; String? get bio; int get experienceYears; List<Education> get education;
/// Create a copy of ProfessionalSection
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ProfessionalSectionCopyWith<ProfessionalSection> get copyWith => _$ProfessionalSectionCopyWithImpl<ProfessionalSection>(this as ProfessionalSection, _$identity);

  /// Serializes this ProfessionalSection to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ProfessionalSection&&(identical(other.headline, headline) || other.headline == headline)&&(identical(other.bio, bio) || other.bio == bio)&&(identical(other.experienceYears, experienceYears) || other.experienceYears == experienceYears)&&const DeepCollectionEquality().equals(other.education, education));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,headline,bio,experienceYears,const DeepCollectionEquality().hash(education));

@override
String toString() {
  return 'ProfessionalSection(headline: $headline, bio: $bio, experienceYears: $experienceYears, education: $education)';
}


}

/// @nodoc
abstract mixin class $ProfessionalSectionCopyWith<$Res>  {
  factory $ProfessionalSectionCopyWith(ProfessionalSection value, $Res Function(ProfessionalSection) _then) = _$ProfessionalSectionCopyWithImpl;
@useResult
$Res call({
 String? headline, String? bio, int experienceYears, List<Education> education
});




}
/// @nodoc
class _$ProfessionalSectionCopyWithImpl<$Res>
    implements $ProfessionalSectionCopyWith<$Res> {
  _$ProfessionalSectionCopyWithImpl(this._self, this._then);

  final ProfessionalSection _self;
  final $Res Function(ProfessionalSection) _then;

/// Create a copy of ProfessionalSection
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? headline = freezed,Object? bio = freezed,Object? experienceYears = null,Object? education = null,}) {
  return _then(_self.copyWith(
headline: freezed == headline ? _self.headline : headline // ignore: cast_nullable_to_non_nullable
as String?,bio: freezed == bio ? _self.bio : bio // ignore: cast_nullable_to_non_nullable
as String?,experienceYears: null == experienceYears ? _self.experienceYears : experienceYears // ignore: cast_nullable_to_non_nullable
as int,education: null == education ? _self.education : education // ignore: cast_nullable_to_non_nullable
as List<Education>,
  ));
}

}


/// Adds pattern-matching-related methods to [ProfessionalSection].
extension ProfessionalSectionPatterns on ProfessionalSection {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ProfessionalSection value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ProfessionalSection() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ProfessionalSection value)  $default,){
final _that = this;
switch (_that) {
case _ProfessionalSection():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ProfessionalSection value)?  $default,){
final _that = this;
switch (_that) {
case _ProfessionalSection() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String? headline,  String? bio,  int experienceYears,  List<Education> education)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ProfessionalSection() when $default != null:
return $default(_that.headline,_that.bio,_that.experienceYears,_that.education);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String? headline,  String? bio,  int experienceYears,  List<Education> education)  $default,) {final _that = this;
switch (_that) {
case _ProfessionalSection():
return $default(_that.headline,_that.bio,_that.experienceYears,_that.education);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String? headline,  String? bio,  int experienceYears,  List<Education> education)?  $default,) {final _that = this;
switch (_that) {
case _ProfessionalSection() when $default != null:
return $default(_that.headline,_that.bio,_that.experienceYears,_that.education);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _ProfessionalSection implements ProfessionalSection {
  const _ProfessionalSection({this.headline, this.bio, this.experienceYears = 0, final  List<Education> education = const <Education>[]}): _education = education;
  factory _ProfessionalSection.fromJson(Map<String, dynamic> json) => _$ProfessionalSectionFromJson(json);

@override final  String? headline;
@override final  String? bio;
@override@JsonKey() final  int experienceYears;
 final  List<Education> _education;
@override@JsonKey() List<Education> get education {
  if (_education is EqualUnmodifiableListView) return _education;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_education);
}


/// Create a copy of ProfessionalSection
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ProfessionalSectionCopyWith<_ProfessionalSection> get copyWith => __$ProfessionalSectionCopyWithImpl<_ProfessionalSection>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ProfessionalSectionToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _ProfessionalSection&&(identical(other.headline, headline) || other.headline == headline)&&(identical(other.bio, bio) || other.bio == bio)&&(identical(other.experienceYears, experienceYears) || other.experienceYears == experienceYears)&&const DeepCollectionEquality().equals(other._education, _education));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,headline,bio,experienceYears,const DeepCollectionEquality().hash(_education));

@override
String toString() {
  return 'ProfessionalSection(headline: $headline, bio: $bio, experienceYears: $experienceYears, education: $education)';
}


}

/// @nodoc
abstract mixin class _$ProfessionalSectionCopyWith<$Res> implements $ProfessionalSectionCopyWith<$Res> {
  factory _$ProfessionalSectionCopyWith(_ProfessionalSection value, $Res Function(_ProfessionalSection) _then) = __$ProfessionalSectionCopyWithImpl;
@override @useResult
$Res call({
 String? headline, String? bio, int experienceYears, List<Education> education
});




}
/// @nodoc
class __$ProfessionalSectionCopyWithImpl<$Res>
    implements _$ProfessionalSectionCopyWith<$Res> {
  __$ProfessionalSectionCopyWithImpl(this._self, this._then);

  final _ProfessionalSection _self;
  final $Res Function(_ProfessionalSection) _then;

/// Create a copy of ProfessionalSection
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? headline = freezed,Object? bio = freezed,Object? experienceYears = null,Object? education = null,}) {
  return _then(_ProfessionalSection(
headline: freezed == headline ? _self.headline : headline // ignore: cast_nullable_to_non_nullable
as String?,bio: freezed == bio ? _self.bio : bio // ignore: cast_nullable_to_non_nullable
as String?,experienceYears: null == experienceYears ? _self.experienceYears : experienceYears // ignore: cast_nullable_to_non_nullable
as int,education: null == education ? _self._education : education // ignore: cast_nullable_to_non_nullable
as List<Education>,
  ));
}


}


/// @nodoc
mixin _$BarEnrolmentSection {

 String? get barCouncilState; String? get enrolmentNumber; String? get enrolmentDate;
/// Create a copy of BarEnrolmentSection
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$BarEnrolmentSectionCopyWith<BarEnrolmentSection> get copyWith => _$BarEnrolmentSectionCopyWithImpl<BarEnrolmentSection>(this as BarEnrolmentSection, _$identity);

  /// Serializes this BarEnrolmentSection to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is BarEnrolmentSection&&(identical(other.barCouncilState, barCouncilState) || other.barCouncilState == barCouncilState)&&(identical(other.enrolmentNumber, enrolmentNumber) || other.enrolmentNumber == enrolmentNumber)&&(identical(other.enrolmentDate, enrolmentDate) || other.enrolmentDate == enrolmentDate));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,barCouncilState,enrolmentNumber,enrolmentDate);

@override
String toString() {
  return 'BarEnrolmentSection(barCouncilState: $barCouncilState, enrolmentNumber: $enrolmentNumber, enrolmentDate: $enrolmentDate)';
}


}

/// @nodoc
abstract mixin class $BarEnrolmentSectionCopyWith<$Res>  {
  factory $BarEnrolmentSectionCopyWith(BarEnrolmentSection value, $Res Function(BarEnrolmentSection) _then) = _$BarEnrolmentSectionCopyWithImpl;
@useResult
$Res call({
 String? barCouncilState, String? enrolmentNumber, String? enrolmentDate
});




}
/// @nodoc
class _$BarEnrolmentSectionCopyWithImpl<$Res>
    implements $BarEnrolmentSectionCopyWith<$Res> {
  _$BarEnrolmentSectionCopyWithImpl(this._self, this._then);

  final BarEnrolmentSection _self;
  final $Res Function(BarEnrolmentSection) _then;

/// Create a copy of BarEnrolmentSection
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? barCouncilState = freezed,Object? enrolmentNumber = freezed,Object? enrolmentDate = freezed,}) {
  return _then(_self.copyWith(
barCouncilState: freezed == barCouncilState ? _self.barCouncilState : barCouncilState // ignore: cast_nullable_to_non_nullable
as String?,enrolmentNumber: freezed == enrolmentNumber ? _self.enrolmentNumber : enrolmentNumber // ignore: cast_nullable_to_non_nullable
as String?,enrolmentDate: freezed == enrolmentDate ? _self.enrolmentDate : enrolmentDate // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [BarEnrolmentSection].
extension BarEnrolmentSectionPatterns on BarEnrolmentSection {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _BarEnrolmentSection value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _BarEnrolmentSection() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _BarEnrolmentSection value)  $default,){
final _that = this;
switch (_that) {
case _BarEnrolmentSection():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _BarEnrolmentSection value)?  $default,){
final _that = this;
switch (_that) {
case _BarEnrolmentSection() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String? barCouncilState,  String? enrolmentNumber,  String? enrolmentDate)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _BarEnrolmentSection() when $default != null:
return $default(_that.barCouncilState,_that.enrolmentNumber,_that.enrolmentDate);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String? barCouncilState,  String? enrolmentNumber,  String? enrolmentDate)  $default,) {final _that = this;
switch (_that) {
case _BarEnrolmentSection():
return $default(_that.barCouncilState,_that.enrolmentNumber,_that.enrolmentDate);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String? barCouncilState,  String? enrolmentNumber,  String? enrolmentDate)?  $default,) {final _that = this;
switch (_that) {
case _BarEnrolmentSection() when $default != null:
return $default(_that.barCouncilState,_that.enrolmentNumber,_that.enrolmentDate);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _BarEnrolmentSection implements BarEnrolmentSection {
  const _BarEnrolmentSection({this.barCouncilState, this.enrolmentNumber, this.enrolmentDate});
  factory _BarEnrolmentSection.fromJson(Map<String, dynamic> json) => _$BarEnrolmentSectionFromJson(json);

@override final  String? barCouncilState;
@override final  String? enrolmentNumber;
@override final  String? enrolmentDate;

/// Create a copy of BarEnrolmentSection
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$BarEnrolmentSectionCopyWith<_BarEnrolmentSection> get copyWith => __$BarEnrolmentSectionCopyWithImpl<_BarEnrolmentSection>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$BarEnrolmentSectionToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _BarEnrolmentSection&&(identical(other.barCouncilState, barCouncilState) || other.barCouncilState == barCouncilState)&&(identical(other.enrolmentNumber, enrolmentNumber) || other.enrolmentNumber == enrolmentNumber)&&(identical(other.enrolmentDate, enrolmentDate) || other.enrolmentDate == enrolmentDate));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,barCouncilState,enrolmentNumber,enrolmentDate);

@override
String toString() {
  return 'BarEnrolmentSection(barCouncilState: $barCouncilState, enrolmentNumber: $enrolmentNumber, enrolmentDate: $enrolmentDate)';
}


}

/// @nodoc
abstract mixin class _$BarEnrolmentSectionCopyWith<$Res> implements $BarEnrolmentSectionCopyWith<$Res> {
  factory _$BarEnrolmentSectionCopyWith(_BarEnrolmentSection value, $Res Function(_BarEnrolmentSection) _then) = __$BarEnrolmentSectionCopyWithImpl;
@override @useResult
$Res call({
 String? barCouncilState, String? enrolmentNumber, String? enrolmentDate
});




}
/// @nodoc
class __$BarEnrolmentSectionCopyWithImpl<$Res>
    implements _$BarEnrolmentSectionCopyWith<$Res> {
  __$BarEnrolmentSectionCopyWithImpl(this._self, this._then);

  final _BarEnrolmentSection _self;
  final $Res Function(_BarEnrolmentSection) _then;

/// Create a copy of BarEnrolmentSection
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? barCouncilState = freezed,Object? enrolmentNumber = freezed,Object? enrolmentDate = freezed,}) {
  return _then(_BarEnrolmentSection(
barCouncilState: freezed == barCouncilState ? _self.barCouncilState : barCouncilState // ignore: cast_nullable_to_non_nullable
as String?,enrolmentNumber: freezed == enrolmentNumber ? _self.enrolmentNumber : enrolmentNumber // ignore: cast_nullable_to_non_nullable
as String?,enrolmentDate: freezed == enrolmentDate ? _self.enrolmentDate : enrolmentDate // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}


/// @nodoc
mixin _$JurisdictionSection {

 List<String> get courts; List<String> get practiceStates;
/// Create a copy of JurisdictionSection
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$JurisdictionSectionCopyWith<JurisdictionSection> get copyWith => _$JurisdictionSectionCopyWithImpl<JurisdictionSection>(this as JurisdictionSection, _$identity);

  /// Serializes this JurisdictionSection to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is JurisdictionSection&&const DeepCollectionEquality().equals(other.courts, courts)&&const DeepCollectionEquality().equals(other.practiceStates, practiceStates));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,const DeepCollectionEquality().hash(courts),const DeepCollectionEquality().hash(practiceStates));

@override
String toString() {
  return 'JurisdictionSection(courts: $courts, practiceStates: $practiceStates)';
}


}

/// @nodoc
abstract mixin class $JurisdictionSectionCopyWith<$Res>  {
  factory $JurisdictionSectionCopyWith(JurisdictionSection value, $Res Function(JurisdictionSection) _then) = _$JurisdictionSectionCopyWithImpl;
@useResult
$Res call({
 List<String> courts, List<String> practiceStates
});




}
/// @nodoc
class _$JurisdictionSectionCopyWithImpl<$Res>
    implements $JurisdictionSectionCopyWith<$Res> {
  _$JurisdictionSectionCopyWithImpl(this._self, this._then);

  final JurisdictionSection _self;
  final $Res Function(JurisdictionSection) _then;

/// Create a copy of JurisdictionSection
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? courts = null,Object? practiceStates = null,}) {
  return _then(_self.copyWith(
courts: null == courts ? _self.courts : courts // ignore: cast_nullable_to_non_nullable
as List<String>,practiceStates: null == practiceStates ? _self.practiceStates : practiceStates // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}

}


/// Adds pattern-matching-related methods to [JurisdictionSection].
extension JurisdictionSectionPatterns on JurisdictionSection {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _JurisdictionSection value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _JurisdictionSection() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _JurisdictionSection value)  $default,){
final _that = this;
switch (_that) {
case _JurisdictionSection():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _JurisdictionSection value)?  $default,){
final _that = this;
switch (_that) {
case _JurisdictionSection() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( List<String> courts,  List<String> practiceStates)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _JurisdictionSection() when $default != null:
return $default(_that.courts,_that.practiceStates);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( List<String> courts,  List<String> practiceStates)  $default,) {final _that = this;
switch (_that) {
case _JurisdictionSection():
return $default(_that.courts,_that.practiceStates);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( List<String> courts,  List<String> practiceStates)?  $default,) {final _that = this;
switch (_that) {
case _JurisdictionSection() when $default != null:
return $default(_that.courts,_that.practiceStates);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _JurisdictionSection implements JurisdictionSection {
  const _JurisdictionSection({final  List<String> courts = const <String>[], final  List<String> practiceStates = const <String>[]}): _courts = courts,_practiceStates = practiceStates;
  factory _JurisdictionSection.fromJson(Map<String, dynamic> json) => _$JurisdictionSectionFromJson(json);

 final  List<String> _courts;
@override@JsonKey() List<String> get courts {
  if (_courts is EqualUnmodifiableListView) return _courts;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_courts);
}

 final  List<String> _practiceStates;
@override@JsonKey() List<String> get practiceStates {
  if (_practiceStates is EqualUnmodifiableListView) return _practiceStates;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_practiceStates);
}


/// Create a copy of JurisdictionSection
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$JurisdictionSectionCopyWith<_JurisdictionSection> get copyWith => __$JurisdictionSectionCopyWithImpl<_JurisdictionSection>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$JurisdictionSectionToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _JurisdictionSection&&const DeepCollectionEquality().equals(other._courts, _courts)&&const DeepCollectionEquality().equals(other._practiceStates, _practiceStates));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,const DeepCollectionEquality().hash(_courts),const DeepCollectionEquality().hash(_practiceStates));

@override
String toString() {
  return 'JurisdictionSection(courts: $courts, practiceStates: $practiceStates)';
}


}

/// @nodoc
abstract mixin class _$JurisdictionSectionCopyWith<$Res> implements $JurisdictionSectionCopyWith<$Res> {
  factory _$JurisdictionSectionCopyWith(_JurisdictionSection value, $Res Function(_JurisdictionSection) _then) = __$JurisdictionSectionCopyWithImpl;
@override @useResult
$Res call({
 List<String> courts, List<String> practiceStates
});




}
/// @nodoc
class __$JurisdictionSectionCopyWithImpl<$Res>
    implements _$JurisdictionSectionCopyWith<$Res> {
  __$JurisdictionSectionCopyWithImpl(this._self, this._then);

  final _JurisdictionSection _self;
  final $Res Function(_JurisdictionSection) _then;

/// Create a copy of JurisdictionSection
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? courts = null,Object? practiceStates = null,}) {
  return _then(_JurisdictionSection(
courts: null == courts ? _self._courts : courts // ignore: cast_nullable_to_non_nullable
as List<String>,practiceStates: null == practiceStates ? _self._practiceStates : practiceStates // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}


}


/// @nodoc
mixin _$OfficeAddress {

 String get line1; String? get line2; String get city; String get state; String get postalCode;
/// Create a copy of OfficeAddress
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$OfficeAddressCopyWith<OfficeAddress> get copyWith => _$OfficeAddressCopyWithImpl<OfficeAddress>(this as OfficeAddress, _$identity);

  /// Serializes this OfficeAddress to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is OfficeAddress&&(identical(other.line1, line1) || other.line1 == line1)&&(identical(other.line2, line2) || other.line2 == line2)&&(identical(other.city, city) || other.city == city)&&(identical(other.state, state) || other.state == state)&&(identical(other.postalCode, postalCode) || other.postalCode == postalCode));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,line1,line2,city,state,postalCode);

@override
String toString() {
  return 'OfficeAddress(line1: $line1, line2: $line2, city: $city, state: $state, postalCode: $postalCode)';
}


}

/// @nodoc
abstract mixin class $OfficeAddressCopyWith<$Res>  {
  factory $OfficeAddressCopyWith(OfficeAddress value, $Res Function(OfficeAddress) _then) = _$OfficeAddressCopyWithImpl;
@useResult
$Res call({
 String line1, String? line2, String city, String state, String postalCode
});




}
/// @nodoc
class _$OfficeAddressCopyWithImpl<$Res>
    implements $OfficeAddressCopyWith<$Res> {
  _$OfficeAddressCopyWithImpl(this._self, this._then);

  final OfficeAddress _self;
  final $Res Function(OfficeAddress) _then;

/// Create a copy of OfficeAddress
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


/// Adds pattern-matching-related methods to [OfficeAddress].
extension OfficeAddressPatterns on OfficeAddress {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _OfficeAddress value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _OfficeAddress() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _OfficeAddress value)  $default,){
final _that = this;
switch (_that) {
case _OfficeAddress():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _OfficeAddress value)?  $default,){
final _that = this;
switch (_that) {
case _OfficeAddress() when $default != null:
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
case _OfficeAddress() when $default != null:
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
case _OfficeAddress():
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
case _OfficeAddress() when $default != null:
return $default(_that.line1,_that.line2,_that.city,_that.state,_that.postalCode);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _OfficeAddress implements OfficeAddress {
  const _OfficeAddress({this.line1 = '', this.line2, this.city = '', this.state = '', this.postalCode = ''});
  factory _OfficeAddress.fromJson(Map<String, dynamic> json) => _$OfficeAddressFromJson(json);

@override@JsonKey() final  String line1;
@override final  String? line2;
@override@JsonKey() final  String city;
@override@JsonKey() final  String state;
@override@JsonKey() final  String postalCode;

/// Create a copy of OfficeAddress
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$OfficeAddressCopyWith<_OfficeAddress> get copyWith => __$OfficeAddressCopyWithImpl<_OfficeAddress>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$OfficeAddressToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _OfficeAddress&&(identical(other.line1, line1) || other.line1 == line1)&&(identical(other.line2, line2) || other.line2 == line2)&&(identical(other.city, city) || other.city == city)&&(identical(other.state, state) || other.state == state)&&(identical(other.postalCode, postalCode) || other.postalCode == postalCode));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,line1,line2,city,state,postalCode);

@override
String toString() {
  return 'OfficeAddress(line1: $line1, line2: $line2, city: $city, state: $state, postalCode: $postalCode)';
}


}

/// @nodoc
abstract mixin class _$OfficeAddressCopyWith<$Res> implements $OfficeAddressCopyWith<$Res> {
  factory _$OfficeAddressCopyWith(_OfficeAddress value, $Res Function(_OfficeAddress) _then) = __$OfficeAddressCopyWithImpl;
@override @useResult
$Res call({
 String line1, String? line2, String city, String state, String postalCode
});




}
/// @nodoc
class __$OfficeAddressCopyWithImpl<$Res>
    implements _$OfficeAddressCopyWith<$Res> {
  __$OfficeAddressCopyWithImpl(this._self, this._then);

  final _OfficeAddress _self;
  final $Res Function(_OfficeAddress) _then;

/// Create a copy of OfficeAddress
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? line1 = null,Object? line2 = freezed,Object? city = null,Object? state = null,Object? postalCode = null,}) {
  return _then(_OfficeAddress(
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
mixin _$OfficeSection {

 OfficeAddress get address; String get timezone; Map<String, double>? get location;
/// Create a copy of OfficeSection
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$OfficeSectionCopyWith<OfficeSection> get copyWith => _$OfficeSectionCopyWithImpl<OfficeSection>(this as OfficeSection, _$identity);

  /// Serializes this OfficeSection to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is OfficeSection&&(identical(other.address, address) || other.address == address)&&(identical(other.timezone, timezone) || other.timezone == timezone)&&const DeepCollectionEquality().equals(other.location, location));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,address,timezone,const DeepCollectionEquality().hash(location));

@override
String toString() {
  return 'OfficeSection(address: $address, timezone: $timezone, location: $location)';
}


}

/// @nodoc
abstract mixin class $OfficeSectionCopyWith<$Res>  {
  factory $OfficeSectionCopyWith(OfficeSection value, $Res Function(OfficeSection) _then) = _$OfficeSectionCopyWithImpl;
@useResult
$Res call({
 OfficeAddress address, String timezone, Map<String, double>? location
});


$OfficeAddressCopyWith<$Res> get address;

}
/// @nodoc
class _$OfficeSectionCopyWithImpl<$Res>
    implements $OfficeSectionCopyWith<$Res> {
  _$OfficeSectionCopyWithImpl(this._self, this._then);

  final OfficeSection _self;
  final $Res Function(OfficeSection) _then;

/// Create a copy of OfficeSection
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? address = null,Object? timezone = null,Object? location = freezed,}) {
  return _then(_self.copyWith(
address: null == address ? _self.address : address // ignore: cast_nullable_to_non_nullable
as OfficeAddress,timezone: null == timezone ? _self.timezone : timezone // ignore: cast_nullable_to_non_nullable
as String,location: freezed == location ? _self.location : location // ignore: cast_nullable_to_non_nullable
as Map<String, double>?,
  ));
}
/// Create a copy of OfficeSection
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$OfficeAddressCopyWith<$Res> get address {
  
  return $OfficeAddressCopyWith<$Res>(_self.address, (value) {
    return _then(_self.copyWith(address: value));
  });
}
}


/// Adds pattern-matching-related methods to [OfficeSection].
extension OfficeSectionPatterns on OfficeSection {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _OfficeSection value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _OfficeSection() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _OfficeSection value)  $default,){
final _that = this;
switch (_that) {
case _OfficeSection():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _OfficeSection value)?  $default,){
final _that = this;
switch (_that) {
case _OfficeSection() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( OfficeAddress address,  String timezone,  Map<String, double>? location)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _OfficeSection() when $default != null:
return $default(_that.address,_that.timezone,_that.location);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( OfficeAddress address,  String timezone,  Map<String, double>? location)  $default,) {final _that = this;
switch (_that) {
case _OfficeSection():
return $default(_that.address,_that.timezone,_that.location);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( OfficeAddress address,  String timezone,  Map<String, double>? location)?  $default,) {final _that = this;
switch (_that) {
case _OfficeSection() when $default != null:
return $default(_that.address,_that.timezone,_that.location);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _OfficeSection implements OfficeSection {
  const _OfficeSection({required this.address, this.timezone = 'Asia/Kolkata', final  Map<String, double>? location}): _location = location;
  factory _OfficeSection.fromJson(Map<String, dynamic> json) => _$OfficeSectionFromJson(json);

@override final  OfficeAddress address;
@override@JsonKey() final  String timezone;
 final  Map<String, double>? _location;
@override Map<String, double>? get location {
  final value = _location;
  if (value == null) return null;
  if (_location is EqualUnmodifiableMapView) return _location;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(value);
}


/// Create a copy of OfficeSection
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$OfficeSectionCopyWith<_OfficeSection> get copyWith => __$OfficeSectionCopyWithImpl<_OfficeSection>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$OfficeSectionToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _OfficeSection&&(identical(other.address, address) || other.address == address)&&(identical(other.timezone, timezone) || other.timezone == timezone)&&const DeepCollectionEquality().equals(other._location, _location));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,address,timezone,const DeepCollectionEquality().hash(_location));

@override
String toString() {
  return 'OfficeSection(address: $address, timezone: $timezone, location: $location)';
}


}

/// @nodoc
abstract mixin class _$OfficeSectionCopyWith<$Res> implements $OfficeSectionCopyWith<$Res> {
  factory _$OfficeSectionCopyWith(_OfficeSection value, $Res Function(_OfficeSection) _then) = __$OfficeSectionCopyWithImpl;
@override @useResult
$Res call({
 OfficeAddress address, String timezone, Map<String, double>? location
});


@override $OfficeAddressCopyWith<$Res> get address;

}
/// @nodoc
class __$OfficeSectionCopyWithImpl<$Res>
    implements _$OfficeSectionCopyWith<$Res> {
  __$OfficeSectionCopyWithImpl(this._self, this._then);

  final _OfficeSection _self;
  final $Res Function(_OfficeSection) _then;

/// Create a copy of OfficeSection
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? address = null,Object? timezone = null,Object? location = freezed,}) {
  return _then(_OfficeSection(
address: null == address ? _self.address : address // ignore: cast_nullable_to_non_nullable
as OfficeAddress,timezone: null == timezone ? _self.timezone : timezone // ignore: cast_nullable_to_non_nullable
as String,location: freezed == location ? _self._location : location // ignore: cast_nullable_to_non_nullable
as Map<String, double>?,
  ));
}

/// Create a copy of OfficeSection
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$OfficeAddressCopyWith<$Res> get address {
  
  return $OfficeAddressCopyWith<$Res>(_self.address, (value) {
    return _then(_self.copyWith(address: value));
  });
}
}


/// @nodoc
mixin _$OwnLawyerProfile {

 String get id; String get slug;@JsonKey(fromJson: _statusFromJson, toJson: _statusToJson) VerificationStatus get verificationStatus;@JsonKey(unknownEnumValue: OnboardingStep.unknown) OnboardingStep get onboardingStep; DateTime? get verifiedAt; PersonalSection get personal; ProfessionalSection get professional; BarEnrolmentSection get barEnrolment; List<PracticeArea> get practiceAreas; List<LawyerLanguage> get languages; JurisdictionSection get jurisdiction; OfficeSection? get office;@JsonKey(fromJson: modesFromJson, toJson: modesToJson) List<ConsultationMode> get consultationModes; bool get isAcceptingBookings;
/// Create a copy of OwnLawyerProfile
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$OwnLawyerProfileCopyWith<OwnLawyerProfile> get copyWith => _$OwnLawyerProfileCopyWithImpl<OwnLawyerProfile>(this as OwnLawyerProfile, _$identity);

  /// Serializes this OwnLawyerProfile to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is OwnLawyerProfile&&(identical(other.id, id) || other.id == id)&&(identical(other.slug, slug) || other.slug == slug)&&(identical(other.verificationStatus, verificationStatus) || other.verificationStatus == verificationStatus)&&(identical(other.onboardingStep, onboardingStep) || other.onboardingStep == onboardingStep)&&(identical(other.verifiedAt, verifiedAt) || other.verifiedAt == verifiedAt)&&(identical(other.personal, personal) || other.personal == personal)&&(identical(other.professional, professional) || other.professional == professional)&&(identical(other.barEnrolment, barEnrolment) || other.barEnrolment == barEnrolment)&&const DeepCollectionEquality().equals(other.practiceAreas, practiceAreas)&&const DeepCollectionEquality().equals(other.languages, languages)&&(identical(other.jurisdiction, jurisdiction) || other.jurisdiction == jurisdiction)&&(identical(other.office, office) || other.office == office)&&const DeepCollectionEquality().equals(other.consultationModes, consultationModes)&&(identical(other.isAcceptingBookings, isAcceptingBookings) || other.isAcceptingBookings == isAcceptingBookings));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,slug,verificationStatus,onboardingStep,verifiedAt,personal,professional,barEnrolment,const DeepCollectionEquality().hash(practiceAreas),const DeepCollectionEquality().hash(languages),jurisdiction,office,const DeepCollectionEquality().hash(consultationModes),isAcceptingBookings);

@override
String toString() {
  return 'OwnLawyerProfile(id: $id, slug: $slug, verificationStatus: $verificationStatus, onboardingStep: $onboardingStep, verifiedAt: $verifiedAt, personal: $personal, professional: $professional, barEnrolment: $barEnrolment, practiceAreas: $practiceAreas, languages: $languages, jurisdiction: $jurisdiction, office: $office, consultationModes: $consultationModes, isAcceptingBookings: $isAcceptingBookings)';
}


}

/// @nodoc
abstract mixin class $OwnLawyerProfileCopyWith<$Res>  {
  factory $OwnLawyerProfileCopyWith(OwnLawyerProfile value, $Res Function(OwnLawyerProfile) _then) = _$OwnLawyerProfileCopyWithImpl;
@useResult
$Res call({
 String id, String slug,@JsonKey(fromJson: _statusFromJson, toJson: _statusToJson) VerificationStatus verificationStatus,@JsonKey(unknownEnumValue: OnboardingStep.unknown) OnboardingStep onboardingStep, DateTime? verifiedAt, PersonalSection personal, ProfessionalSection professional, BarEnrolmentSection barEnrolment, List<PracticeArea> practiceAreas, List<LawyerLanguage> languages, JurisdictionSection jurisdiction, OfficeSection? office,@JsonKey(fromJson: modesFromJson, toJson: modesToJson) List<ConsultationMode> consultationModes, bool isAcceptingBookings
});


$PersonalSectionCopyWith<$Res> get personal;$ProfessionalSectionCopyWith<$Res> get professional;$BarEnrolmentSectionCopyWith<$Res> get barEnrolment;$JurisdictionSectionCopyWith<$Res> get jurisdiction;$OfficeSectionCopyWith<$Res>? get office;

}
/// @nodoc
class _$OwnLawyerProfileCopyWithImpl<$Res>
    implements $OwnLawyerProfileCopyWith<$Res> {
  _$OwnLawyerProfileCopyWithImpl(this._self, this._then);

  final OwnLawyerProfile _self;
  final $Res Function(OwnLawyerProfile) _then;

/// Create a copy of OwnLawyerProfile
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? slug = null,Object? verificationStatus = null,Object? onboardingStep = null,Object? verifiedAt = freezed,Object? personal = null,Object? professional = null,Object? barEnrolment = null,Object? practiceAreas = null,Object? languages = null,Object? jurisdiction = null,Object? office = freezed,Object? consultationModes = null,Object? isAcceptingBookings = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,slug: null == slug ? _self.slug : slug // ignore: cast_nullable_to_non_nullable
as String,verificationStatus: null == verificationStatus ? _self.verificationStatus : verificationStatus // ignore: cast_nullable_to_non_nullable
as VerificationStatus,onboardingStep: null == onboardingStep ? _self.onboardingStep : onboardingStep // ignore: cast_nullable_to_non_nullable
as OnboardingStep,verifiedAt: freezed == verifiedAt ? _self.verifiedAt : verifiedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,personal: null == personal ? _self.personal : personal // ignore: cast_nullable_to_non_nullable
as PersonalSection,professional: null == professional ? _self.professional : professional // ignore: cast_nullable_to_non_nullable
as ProfessionalSection,barEnrolment: null == barEnrolment ? _self.barEnrolment : barEnrolment // ignore: cast_nullable_to_non_nullable
as BarEnrolmentSection,practiceAreas: null == practiceAreas ? _self.practiceAreas : practiceAreas // ignore: cast_nullable_to_non_nullable
as List<PracticeArea>,languages: null == languages ? _self.languages : languages // ignore: cast_nullable_to_non_nullable
as List<LawyerLanguage>,jurisdiction: null == jurisdiction ? _self.jurisdiction : jurisdiction // ignore: cast_nullable_to_non_nullable
as JurisdictionSection,office: freezed == office ? _self.office : office // ignore: cast_nullable_to_non_nullable
as OfficeSection?,consultationModes: null == consultationModes ? _self.consultationModes : consultationModes // ignore: cast_nullable_to_non_nullable
as List<ConsultationMode>,isAcceptingBookings: null == isAcceptingBookings ? _self.isAcceptingBookings : isAcceptingBookings // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}
/// Create a copy of OwnLawyerProfile
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$PersonalSectionCopyWith<$Res> get personal {
  
  return $PersonalSectionCopyWith<$Res>(_self.personal, (value) {
    return _then(_self.copyWith(personal: value));
  });
}/// Create a copy of OwnLawyerProfile
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ProfessionalSectionCopyWith<$Res> get professional {
  
  return $ProfessionalSectionCopyWith<$Res>(_self.professional, (value) {
    return _then(_self.copyWith(professional: value));
  });
}/// Create a copy of OwnLawyerProfile
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$BarEnrolmentSectionCopyWith<$Res> get barEnrolment {
  
  return $BarEnrolmentSectionCopyWith<$Res>(_self.barEnrolment, (value) {
    return _then(_self.copyWith(barEnrolment: value));
  });
}/// Create a copy of OwnLawyerProfile
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$JurisdictionSectionCopyWith<$Res> get jurisdiction {
  
  return $JurisdictionSectionCopyWith<$Res>(_self.jurisdiction, (value) {
    return _then(_self.copyWith(jurisdiction: value));
  });
}/// Create a copy of OwnLawyerProfile
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$OfficeSectionCopyWith<$Res>? get office {
    if (_self.office == null) {
    return null;
  }

  return $OfficeSectionCopyWith<$Res>(_self.office!, (value) {
    return _then(_self.copyWith(office: value));
  });
}
}


/// Adds pattern-matching-related methods to [OwnLawyerProfile].
extension OwnLawyerProfilePatterns on OwnLawyerProfile {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _OwnLawyerProfile value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _OwnLawyerProfile() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _OwnLawyerProfile value)  $default,){
final _that = this;
switch (_that) {
case _OwnLawyerProfile():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _OwnLawyerProfile value)?  $default,){
final _that = this;
switch (_that) {
case _OwnLawyerProfile() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String slug, @JsonKey(fromJson: _statusFromJson, toJson: _statusToJson)  VerificationStatus verificationStatus, @JsonKey(unknownEnumValue: OnboardingStep.unknown)  OnboardingStep onboardingStep,  DateTime? verifiedAt,  PersonalSection personal,  ProfessionalSection professional,  BarEnrolmentSection barEnrolment,  List<PracticeArea> practiceAreas,  List<LawyerLanguage> languages,  JurisdictionSection jurisdiction,  OfficeSection? office, @JsonKey(fromJson: modesFromJson, toJson: modesToJson)  List<ConsultationMode> consultationModes,  bool isAcceptingBookings)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _OwnLawyerProfile() when $default != null:
return $default(_that.id,_that.slug,_that.verificationStatus,_that.onboardingStep,_that.verifiedAt,_that.personal,_that.professional,_that.barEnrolment,_that.practiceAreas,_that.languages,_that.jurisdiction,_that.office,_that.consultationModes,_that.isAcceptingBookings);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String slug, @JsonKey(fromJson: _statusFromJson, toJson: _statusToJson)  VerificationStatus verificationStatus, @JsonKey(unknownEnumValue: OnboardingStep.unknown)  OnboardingStep onboardingStep,  DateTime? verifiedAt,  PersonalSection personal,  ProfessionalSection professional,  BarEnrolmentSection barEnrolment,  List<PracticeArea> practiceAreas,  List<LawyerLanguage> languages,  JurisdictionSection jurisdiction,  OfficeSection? office, @JsonKey(fromJson: modesFromJson, toJson: modesToJson)  List<ConsultationMode> consultationModes,  bool isAcceptingBookings)  $default,) {final _that = this;
switch (_that) {
case _OwnLawyerProfile():
return $default(_that.id,_that.slug,_that.verificationStatus,_that.onboardingStep,_that.verifiedAt,_that.personal,_that.professional,_that.barEnrolment,_that.practiceAreas,_that.languages,_that.jurisdiction,_that.office,_that.consultationModes,_that.isAcceptingBookings);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String slug, @JsonKey(fromJson: _statusFromJson, toJson: _statusToJson)  VerificationStatus verificationStatus, @JsonKey(unknownEnumValue: OnboardingStep.unknown)  OnboardingStep onboardingStep,  DateTime? verifiedAt,  PersonalSection personal,  ProfessionalSection professional,  BarEnrolmentSection barEnrolment,  List<PracticeArea> practiceAreas,  List<LawyerLanguage> languages,  JurisdictionSection jurisdiction,  OfficeSection? office, @JsonKey(fromJson: modesFromJson, toJson: modesToJson)  List<ConsultationMode> consultationModes,  bool isAcceptingBookings)?  $default,) {final _that = this;
switch (_that) {
case _OwnLawyerProfile() when $default != null:
return $default(_that.id,_that.slug,_that.verificationStatus,_that.onboardingStep,_that.verifiedAt,_that.personal,_that.professional,_that.barEnrolment,_that.practiceAreas,_that.languages,_that.jurisdiction,_that.office,_that.consultationModes,_that.isAcceptingBookings);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _OwnLawyerProfile implements OwnLawyerProfile {
  const _OwnLawyerProfile({required this.id, required this.slug, @JsonKey(fromJson: _statusFromJson, toJson: _statusToJson) required this.verificationStatus, @JsonKey(unknownEnumValue: OnboardingStep.unknown) required this.onboardingStep, this.verifiedAt, this.personal = const PersonalSection(), this.professional = const ProfessionalSection(), this.barEnrolment = const BarEnrolmentSection(), final  List<PracticeArea> practiceAreas = const <PracticeArea>[], final  List<LawyerLanguage> languages = const <LawyerLanguage>[], this.jurisdiction = const JurisdictionSection(), this.office, @JsonKey(fromJson: modesFromJson, toJson: modesToJson) final  List<ConsultationMode> consultationModes = const <ConsultationMode>[], this.isAcceptingBookings = false}): _practiceAreas = practiceAreas,_languages = languages,_consultationModes = consultationModes;
  factory _OwnLawyerProfile.fromJson(Map<String, dynamic> json) => _$OwnLawyerProfileFromJson(json);

@override final  String id;
@override final  String slug;
@override@JsonKey(fromJson: _statusFromJson, toJson: _statusToJson) final  VerificationStatus verificationStatus;
@override@JsonKey(unknownEnumValue: OnboardingStep.unknown) final  OnboardingStep onboardingStep;
@override final  DateTime? verifiedAt;
@override@JsonKey() final  PersonalSection personal;
@override@JsonKey() final  ProfessionalSection professional;
@override@JsonKey() final  BarEnrolmentSection barEnrolment;
 final  List<PracticeArea> _practiceAreas;
@override@JsonKey() List<PracticeArea> get practiceAreas {
  if (_practiceAreas is EqualUnmodifiableListView) return _practiceAreas;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_practiceAreas);
}

 final  List<LawyerLanguage> _languages;
@override@JsonKey() List<LawyerLanguage> get languages {
  if (_languages is EqualUnmodifiableListView) return _languages;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_languages);
}

@override@JsonKey() final  JurisdictionSection jurisdiction;
@override final  OfficeSection? office;
 final  List<ConsultationMode> _consultationModes;
@override@JsonKey(fromJson: modesFromJson, toJson: modesToJson) List<ConsultationMode> get consultationModes {
  if (_consultationModes is EqualUnmodifiableListView) return _consultationModes;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_consultationModes);
}

@override@JsonKey() final  bool isAcceptingBookings;

/// Create a copy of OwnLawyerProfile
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$OwnLawyerProfileCopyWith<_OwnLawyerProfile> get copyWith => __$OwnLawyerProfileCopyWithImpl<_OwnLawyerProfile>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$OwnLawyerProfileToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _OwnLawyerProfile&&(identical(other.id, id) || other.id == id)&&(identical(other.slug, slug) || other.slug == slug)&&(identical(other.verificationStatus, verificationStatus) || other.verificationStatus == verificationStatus)&&(identical(other.onboardingStep, onboardingStep) || other.onboardingStep == onboardingStep)&&(identical(other.verifiedAt, verifiedAt) || other.verifiedAt == verifiedAt)&&(identical(other.personal, personal) || other.personal == personal)&&(identical(other.professional, professional) || other.professional == professional)&&(identical(other.barEnrolment, barEnrolment) || other.barEnrolment == barEnrolment)&&const DeepCollectionEquality().equals(other._practiceAreas, _practiceAreas)&&const DeepCollectionEquality().equals(other._languages, _languages)&&(identical(other.jurisdiction, jurisdiction) || other.jurisdiction == jurisdiction)&&(identical(other.office, office) || other.office == office)&&const DeepCollectionEquality().equals(other._consultationModes, _consultationModes)&&(identical(other.isAcceptingBookings, isAcceptingBookings) || other.isAcceptingBookings == isAcceptingBookings));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,slug,verificationStatus,onboardingStep,verifiedAt,personal,professional,barEnrolment,const DeepCollectionEquality().hash(_practiceAreas),const DeepCollectionEquality().hash(_languages),jurisdiction,office,const DeepCollectionEquality().hash(_consultationModes),isAcceptingBookings);

@override
String toString() {
  return 'OwnLawyerProfile(id: $id, slug: $slug, verificationStatus: $verificationStatus, onboardingStep: $onboardingStep, verifiedAt: $verifiedAt, personal: $personal, professional: $professional, barEnrolment: $barEnrolment, practiceAreas: $practiceAreas, languages: $languages, jurisdiction: $jurisdiction, office: $office, consultationModes: $consultationModes, isAcceptingBookings: $isAcceptingBookings)';
}


}

/// @nodoc
abstract mixin class _$OwnLawyerProfileCopyWith<$Res> implements $OwnLawyerProfileCopyWith<$Res> {
  factory _$OwnLawyerProfileCopyWith(_OwnLawyerProfile value, $Res Function(_OwnLawyerProfile) _then) = __$OwnLawyerProfileCopyWithImpl;
@override @useResult
$Res call({
 String id, String slug,@JsonKey(fromJson: _statusFromJson, toJson: _statusToJson) VerificationStatus verificationStatus,@JsonKey(unknownEnumValue: OnboardingStep.unknown) OnboardingStep onboardingStep, DateTime? verifiedAt, PersonalSection personal, ProfessionalSection professional, BarEnrolmentSection barEnrolment, List<PracticeArea> practiceAreas, List<LawyerLanguage> languages, JurisdictionSection jurisdiction, OfficeSection? office,@JsonKey(fromJson: modesFromJson, toJson: modesToJson) List<ConsultationMode> consultationModes, bool isAcceptingBookings
});


@override $PersonalSectionCopyWith<$Res> get personal;@override $ProfessionalSectionCopyWith<$Res> get professional;@override $BarEnrolmentSectionCopyWith<$Res> get barEnrolment;@override $JurisdictionSectionCopyWith<$Res> get jurisdiction;@override $OfficeSectionCopyWith<$Res>? get office;

}
/// @nodoc
class __$OwnLawyerProfileCopyWithImpl<$Res>
    implements _$OwnLawyerProfileCopyWith<$Res> {
  __$OwnLawyerProfileCopyWithImpl(this._self, this._then);

  final _OwnLawyerProfile _self;
  final $Res Function(_OwnLawyerProfile) _then;

/// Create a copy of OwnLawyerProfile
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? slug = null,Object? verificationStatus = null,Object? onboardingStep = null,Object? verifiedAt = freezed,Object? personal = null,Object? professional = null,Object? barEnrolment = null,Object? practiceAreas = null,Object? languages = null,Object? jurisdiction = null,Object? office = freezed,Object? consultationModes = null,Object? isAcceptingBookings = null,}) {
  return _then(_OwnLawyerProfile(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,slug: null == slug ? _self.slug : slug // ignore: cast_nullable_to_non_nullable
as String,verificationStatus: null == verificationStatus ? _self.verificationStatus : verificationStatus // ignore: cast_nullable_to_non_nullable
as VerificationStatus,onboardingStep: null == onboardingStep ? _self.onboardingStep : onboardingStep // ignore: cast_nullable_to_non_nullable
as OnboardingStep,verifiedAt: freezed == verifiedAt ? _self.verifiedAt : verifiedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,personal: null == personal ? _self.personal : personal // ignore: cast_nullable_to_non_nullable
as PersonalSection,professional: null == professional ? _self.professional : professional // ignore: cast_nullable_to_non_nullable
as ProfessionalSection,barEnrolment: null == barEnrolment ? _self.barEnrolment : barEnrolment // ignore: cast_nullable_to_non_nullable
as BarEnrolmentSection,practiceAreas: null == practiceAreas ? _self._practiceAreas : practiceAreas // ignore: cast_nullable_to_non_nullable
as List<PracticeArea>,languages: null == languages ? _self._languages : languages // ignore: cast_nullable_to_non_nullable
as List<LawyerLanguage>,jurisdiction: null == jurisdiction ? _self.jurisdiction : jurisdiction // ignore: cast_nullable_to_non_nullable
as JurisdictionSection,office: freezed == office ? _self.office : office // ignore: cast_nullable_to_non_nullable
as OfficeSection?,consultationModes: null == consultationModes ? _self._consultationModes : consultationModes // ignore: cast_nullable_to_non_nullable
as List<ConsultationMode>,isAcceptingBookings: null == isAcceptingBookings ? _self.isAcceptingBookings : isAcceptingBookings // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

/// Create a copy of OwnLawyerProfile
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$PersonalSectionCopyWith<$Res> get personal {
  
  return $PersonalSectionCopyWith<$Res>(_self.personal, (value) {
    return _then(_self.copyWith(personal: value));
  });
}/// Create a copy of OwnLawyerProfile
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ProfessionalSectionCopyWith<$Res> get professional {
  
  return $ProfessionalSectionCopyWith<$Res>(_self.professional, (value) {
    return _then(_self.copyWith(professional: value));
  });
}/// Create a copy of OwnLawyerProfile
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$BarEnrolmentSectionCopyWith<$Res> get barEnrolment {
  
  return $BarEnrolmentSectionCopyWith<$Res>(_self.barEnrolment, (value) {
    return _then(_self.copyWith(barEnrolment: value));
  });
}/// Create a copy of OwnLawyerProfile
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$JurisdictionSectionCopyWith<$Res> get jurisdiction {
  
  return $JurisdictionSectionCopyWith<$Res>(_self.jurisdiction, (value) {
    return _then(_self.copyWith(jurisdiction: value));
  });
}/// Create a copy of OwnLawyerProfile
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$OfficeSectionCopyWith<$Res>? get office {
    if (_self.office == null) {
    return null;
  }

  return $OfficeSectionCopyWith<$Res>(_self.office!, (value) {
    return _then(_self.copyWith(office: value));
  });
}
}


/// @nodoc
mixin _$LawyerPrice {

 int get consultationFee; int get platformFee; int get tax; int get total; String get currency; int get commissionRateBps; int get commission; int get lawyerEarnings;
/// Create a copy of LawyerPrice
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LawyerPriceCopyWith<LawyerPrice> get copyWith => _$LawyerPriceCopyWithImpl<LawyerPrice>(this as LawyerPrice, _$identity);

  /// Serializes this LawyerPrice to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is LawyerPrice&&(identical(other.consultationFee, consultationFee) || other.consultationFee == consultationFee)&&(identical(other.platformFee, platformFee) || other.platformFee == platformFee)&&(identical(other.tax, tax) || other.tax == tax)&&(identical(other.total, total) || other.total == total)&&(identical(other.currency, currency) || other.currency == currency)&&(identical(other.commissionRateBps, commissionRateBps) || other.commissionRateBps == commissionRateBps)&&(identical(other.commission, commission) || other.commission == commission)&&(identical(other.lawyerEarnings, lawyerEarnings) || other.lawyerEarnings == lawyerEarnings));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,consultationFee,platformFee,tax,total,currency,commissionRateBps,commission,lawyerEarnings);

@override
String toString() {
  return 'LawyerPrice(consultationFee: $consultationFee, platformFee: $platformFee, tax: $tax, total: $total, currency: $currency, commissionRateBps: $commissionRateBps, commission: $commission, lawyerEarnings: $lawyerEarnings)';
}


}

/// @nodoc
abstract mixin class $LawyerPriceCopyWith<$Res>  {
  factory $LawyerPriceCopyWith(LawyerPrice value, $Res Function(LawyerPrice) _then) = _$LawyerPriceCopyWithImpl;
@useResult
$Res call({
 int consultationFee, int platformFee, int tax, int total, String currency, int commissionRateBps, int commission, int lawyerEarnings
});




}
/// @nodoc
class _$LawyerPriceCopyWithImpl<$Res>
    implements $LawyerPriceCopyWith<$Res> {
  _$LawyerPriceCopyWithImpl(this._self, this._then);

  final LawyerPrice _self;
  final $Res Function(LawyerPrice) _then;

/// Create a copy of LawyerPrice
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? consultationFee = null,Object? platformFee = null,Object? tax = null,Object? total = null,Object? currency = null,Object? commissionRateBps = null,Object? commission = null,Object? lawyerEarnings = null,}) {
  return _then(_self.copyWith(
consultationFee: null == consultationFee ? _self.consultationFee : consultationFee // ignore: cast_nullable_to_non_nullable
as int,platformFee: null == platformFee ? _self.platformFee : platformFee // ignore: cast_nullable_to_non_nullable
as int,tax: null == tax ? _self.tax : tax // ignore: cast_nullable_to_non_nullable
as int,total: null == total ? _self.total : total // ignore: cast_nullable_to_non_nullable
as int,currency: null == currency ? _self.currency : currency // ignore: cast_nullable_to_non_nullable
as String,commissionRateBps: null == commissionRateBps ? _self.commissionRateBps : commissionRateBps // ignore: cast_nullable_to_non_nullable
as int,commission: null == commission ? _self.commission : commission // ignore: cast_nullable_to_non_nullable
as int,lawyerEarnings: null == lawyerEarnings ? _self.lawyerEarnings : lawyerEarnings // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}


/// Adds pattern-matching-related methods to [LawyerPrice].
extension LawyerPricePatterns on LawyerPrice {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _LawyerPrice value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _LawyerPrice() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _LawyerPrice value)  $default,){
final _that = this;
switch (_that) {
case _LawyerPrice():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _LawyerPrice value)?  $default,){
final _that = this;
switch (_that) {
case _LawyerPrice() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int consultationFee,  int platformFee,  int tax,  int total,  String currency,  int commissionRateBps,  int commission,  int lawyerEarnings)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _LawyerPrice() when $default != null:
return $default(_that.consultationFee,_that.platformFee,_that.tax,_that.total,_that.currency,_that.commissionRateBps,_that.commission,_that.lawyerEarnings);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int consultationFee,  int platformFee,  int tax,  int total,  String currency,  int commissionRateBps,  int commission,  int lawyerEarnings)  $default,) {final _that = this;
switch (_that) {
case _LawyerPrice():
return $default(_that.consultationFee,_that.platformFee,_that.tax,_that.total,_that.currency,_that.commissionRateBps,_that.commission,_that.lawyerEarnings);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int consultationFee,  int platformFee,  int tax,  int total,  String currency,  int commissionRateBps,  int commission,  int lawyerEarnings)?  $default,) {final _that = this;
switch (_that) {
case _LawyerPrice() when $default != null:
return $default(_that.consultationFee,_that.platformFee,_that.tax,_that.total,_that.currency,_that.commissionRateBps,_that.commission,_that.lawyerEarnings);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _LawyerPrice extends LawyerPrice {
  const _LawyerPrice({required this.consultationFee, this.platformFee = 0, this.tax = 0, required this.total, this.currency = 'INR', this.commissionRateBps = 0, this.commission = 0, required this.lawyerEarnings}): super._();
  factory _LawyerPrice.fromJson(Map<String, dynamic> json) => _$LawyerPriceFromJson(json);

@override final  int consultationFee;
@override@JsonKey() final  int platformFee;
@override@JsonKey() final  int tax;
@override final  int total;
@override@JsonKey() final  String currency;
@override@JsonKey() final  int commissionRateBps;
@override@JsonKey() final  int commission;
@override final  int lawyerEarnings;

/// Create a copy of LawyerPrice
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$LawyerPriceCopyWith<_LawyerPrice> get copyWith => __$LawyerPriceCopyWithImpl<_LawyerPrice>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$LawyerPriceToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _LawyerPrice&&(identical(other.consultationFee, consultationFee) || other.consultationFee == consultationFee)&&(identical(other.platformFee, platformFee) || other.platformFee == platformFee)&&(identical(other.tax, tax) || other.tax == tax)&&(identical(other.total, total) || other.total == total)&&(identical(other.currency, currency) || other.currency == currency)&&(identical(other.commissionRateBps, commissionRateBps) || other.commissionRateBps == commissionRateBps)&&(identical(other.commission, commission) || other.commission == commission)&&(identical(other.lawyerEarnings, lawyerEarnings) || other.lawyerEarnings == lawyerEarnings));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,consultationFee,platformFee,tax,total,currency,commissionRateBps,commission,lawyerEarnings);

@override
String toString() {
  return 'LawyerPrice(consultationFee: $consultationFee, platformFee: $platformFee, tax: $tax, total: $total, currency: $currency, commissionRateBps: $commissionRateBps, commission: $commission, lawyerEarnings: $lawyerEarnings)';
}


}

/// @nodoc
abstract mixin class _$LawyerPriceCopyWith<$Res> implements $LawyerPriceCopyWith<$Res> {
  factory _$LawyerPriceCopyWith(_LawyerPrice value, $Res Function(_LawyerPrice) _then) = __$LawyerPriceCopyWithImpl;
@override @useResult
$Res call({
 int consultationFee, int platformFee, int tax, int total, String currency, int commissionRateBps, int commission, int lawyerEarnings
});




}
/// @nodoc
class __$LawyerPriceCopyWithImpl<$Res>
    implements _$LawyerPriceCopyWith<$Res> {
  __$LawyerPriceCopyWithImpl(this._self, this._then);

  final _LawyerPrice _self;
  final $Res Function(_LawyerPrice) _then;

/// Create a copy of LawyerPrice
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? consultationFee = null,Object? platformFee = null,Object? tax = null,Object? total = null,Object? currency = null,Object? commissionRateBps = null,Object? commission = null,Object? lawyerEarnings = null,}) {
  return _then(_LawyerPrice(
consultationFee: null == consultationFee ? _self.consultationFee : consultationFee // ignore: cast_nullable_to_non_nullable
as int,platformFee: null == platformFee ? _self.platformFee : platformFee // ignore: cast_nullable_to_non_nullable
as int,tax: null == tax ? _self.tax : tax // ignore: cast_nullable_to_non_nullable
as int,total: null == total ? _self.total : total // ignore: cast_nullable_to_non_nullable
as int,currency: null == currency ? _self.currency : currency // ignore: cast_nullable_to_non_nullable
as String,commissionRateBps: null == commissionRateBps ? _self.commissionRateBps : commissionRateBps // ignore: cast_nullable_to_non_nullable
as int,commission: null == commission ? _self.commission : commission // ignore: cast_nullable_to_non_nullable
as int,lawyerEarnings: null == lawyerEarnings ? _self.lawyerEarnings : lawyerEarnings // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}


/// @nodoc
mixin _$OwnService {

 String get id; String get legalServiceId; String get templateName; String get title; String? get description;@JsonKey(fromJson: modeFromJson, toJson: modeToJson) ConsultationMode get mode; int get durationMinutes; Money get price; bool get isActive; LawyerPrice? get pricing;
/// Create a copy of OwnService
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$OwnServiceCopyWith<OwnService> get copyWith => _$OwnServiceCopyWithImpl<OwnService>(this as OwnService, _$identity);

  /// Serializes this OwnService to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is OwnService&&(identical(other.id, id) || other.id == id)&&(identical(other.legalServiceId, legalServiceId) || other.legalServiceId == legalServiceId)&&(identical(other.templateName, templateName) || other.templateName == templateName)&&(identical(other.title, title) || other.title == title)&&(identical(other.description, description) || other.description == description)&&(identical(other.mode, mode) || other.mode == mode)&&(identical(other.durationMinutes, durationMinutes) || other.durationMinutes == durationMinutes)&&(identical(other.price, price) || other.price == price)&&(identical(other.isActive, isActive) || other.isActive == isActive)&&(identical(other.pricing, pricing) || other.pricing == pricing));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,legalServiceId,templateName,title,description,mode,durationMinutes,price,isActive,pricing);

@override
String toString() {
  return 'OwnService(id: $id, legalServiceId: $legalServiceId, templateName: $templateName, title: $title, description: $description, mode: $mode, durationMinutes: $durationMinutes, price: $price, isActive: $isActive, pricing: $pricing)';
}


}

/// @nodoc
abstract mixin class $OwnServiceCopyWith<$Res>  {
  factory $OwnServiceCopyWith(OwnService value, $Res Function(OwnService) _then) = _$OwnServiceCopyWithImpl;
@useResult
$Res call({
 String id, String legalServiceId, String templateName, String title, String? description,@JsonKey(fromJson: modeFromJson, toJson: modeToJson) ConsultationMode mode, int durationMinutes, Money price, bool isActive, LawyerPrice? pricing
});


$LawyerPriceCopyWith<$Res>? get pricing;

}
/// @nodoc
class _$OwnServiceCopyWithImpl<$Res>
    implements $OwnServiceCopyWith<$Res> {
  _$OwnServiceCopyWithImpl(this._self, this._then);

  final OwnService _self;
  final $Res Function(OwnService) _then;

/// Create a copy of OwnService
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? legalServiceId = null,Object? templateName = null,Object? title = null,Object? description = freezed,Object? mode = null,Object? durationMinutes = null,Object? price = null,Object? isActive = null,Object? pricing = freezed,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,legalServiceId: null == legalServiceId ? _self.legalServiceId : legalServiceId // ignore: cast_nullable_to_non_nullable
as String,templateName: null == templateName ? _self.templateName : templateName // ignore: cast_nullable_to_non_nullable
as String,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,description: freezed == description ? _self.description : description // ignore: cast_nullable_to_non_nullable
as String?,mode: null == mode ? _self.mode : mode // ignore: cast_nullable_to_non_nullable
as ConsultationMode,durationMinutes: null == durationMinutes ? _self.durationMinutes : durationMinutes // ignore: cast_nullable_to_non_nullable
as int,price: null == price ? _self.price : price // ignore: cast_nullable_to_non_nullable
as Money,isActive: null == isActive ? _self.isActive : isActive // ignore: cast_nullable_to_non_nullable
as bool,pricing: freezed == pricing ? _self.pricing : pricing // ignore: cast_nullable_to_non_nullable
as LawyerPrice?,
  ));
}
/// Create a copy of OwnService
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$LawyerPriceCopyWith<$Res>? get pricing {
    if (_self.pricing == null) {
    return null;
  }

  return $LawyerPriceCopyWith<$Res>(_self.pricing!, (value) {
    return _then(_self.copyWith(pricing: value));
  });
}
}


/// Adds pattern-matching-related methods to [OwnService].
extension OwnServicePatterns on OwnService {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _OwnService value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _OwnService() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _OwnService value)  $default,){
final _that = this;
switch (_that) {
case _OwnService():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _OwnService value)?  $default,){
final _that = this;
switch (_that) {
case _OwnService() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String legalServiceId,  String templateName,  String title,  String? description, @JsonKey(fromJson: modeFromJson, toJson: modeToJson)  ConsultationMode mode,  int durationMinutes,  Money price,  bool isActive,  LawyerPrice? pricing)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _OwnService() when $default != null:
return $default(_that.id,_that.legalServiceId,_that.templateName,_that.title,_that.description,_that.mode,_that.durationMinutes,_that.price,_that.isActive,_that.pricing);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String legalServiceId,  String templateName,  String title,  String? description, @JsonKey(fromJson: modeFromJson, toJson: modeToJson)  ConsultationMode mode,  int durationMinutes,  Money price,  bool isActive,  LawyerPrice? pricing)  $default,) {final _that = this;
switch (_that) {
case _OwnService():
return $default(_that.id,_that.legalServiceId,_that.templateName,_that.title,_that.description,_that.mode,_that.durationMinutes,_that.price,_that.isActive,_that.pricing);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String legalServiceId,  String templateName,  String title,  String? description, @JsonKey(fromJson: modeFromJson, toJson: modeToJson)  ConsultationMode mode,  int durationMinutes,  Money price,  bool isActive,  LawyerPrice? pricing)?  $default,) {final _that = this;
switch (_that) {
case _OwnService() when $default != null:
return $default(_that.id,_that.legalServiceId,_that.templateName,_that.title,_that.description,_that.mode,_that.durationMinutes,_that.price,_that.isActive,_that.pricing);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _OwnService implements OwnService {
  const _OwnService({required this.id, required this.legalServiceId, this.templateName = '', required this.title, this.description, @JsonKey(fromJson: modeFromJson, toJson: modeToJson) required this.mode, required this.durationMinutes, required this.price, this.isActive = true, this.pricing});
  factory _OwnService.fromJson(Map<String, dynamic> json) => _$OwnServiceFromJson(json);

@override final  String id;
@override final  String legalServiceId;
@override@JsonKey() final  String templateName;
@override final  String title;
@override final  String? description;
@override@JsonKey(fromJson: modeFromJson, toJson: modeToJson) final  ConsultationMode mode;
@override final  int durationMinutes;
@override final  Money price;
@override@JsonKey() final  bool isActive;
@override final  LawyerPrice? pricing;

/// Create a copy of OwnService
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$OwnServiceCopyWith<_OwnService> get copyWith => __$OwnServiceCopyWithImpl<_OwnService>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$OwnServiceToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _OwnService&&(identical(other.id, id) || other.id == id)&&(identical(other.legalServiceId, legalServiceId) || other.legalServiceId == legalServiceId)&&(identical(other.templateName, templateName) || other.templateName == templateName)&&(identical(other.title, title) || other.title == title)&&(identical(other.description, description) || other.description == description)&&(identical(other.mode, mode) || other.mode == mode)&&(identical(other.durationMinutes, durationMinutes) || other.durationMinutes == durationMinutes)&&(identical(other.price, price) || other.price == price)&&(identical(other.isActive, isActive) || other.isActive == isActive)&&(identical(other.pricing, pricing) || other.pricing == pricing));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,legalServiceId,templateName,title,description,mode,durationMinutes,price,isActive,pricing);

@override
String toString() {
  return 'OwnService(id: $id, legalServiceId: $legalServiceId, templateName: $templateName, title: $title, description: $description, mode: $mode, durationMinutes: $durationMinutes, price: $price, isActive: $isActive, pricing: $pricing)';
}


}

/// @nodoc
abstract mixin class _$OwnServiceCopyWith<$Res> implements $OwnServiceCopyWith<$Res> {
  factory _$OwnServiceCopyWith(_OwnService value, $Res Function(_OwnService) _then) = __$OwnServiceCopyWithImpl;
@override @useResult
$Res call({
 String id, String legalServiceId, String templateName, String title, String? description,@JsonKey(fromJson: modeFromJson, toJson: modeToJson) ConsultationMode mode, int durationMinutes, Money price, bool isActive, LawyerPrice? pricing
});


@override $LawyerPriceCopyWith<$Res>? get pricing;

}
/// @nodoc
class __$OwnServiceCopyWithImpl<$Res>
    implements _$OwnServiceCopyWith<$Res> {
  __$OwnServiceCopyWithImpl(this._self, this._then);

  final _OwnService _self;
  final $Res Function(_OwnService) _then;

/// Create a copy of OwnService
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? legalServiceId = null,Object? templateName = null,Object? title = null,Object? description = freezed,Object? mode = null,Object? durationMinutes = null,Object? price = null,Object? isActive = null,Object? pricing = freezed,}) {
  return _then(_OwnService(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,legalServiceId: null == legalServiceId ? _self.legalServiceId : legalServiceId // ignore: cast_nullable_to_non_nullable
as String,templateName: null == templateName ? _self.templateName : templateName // ignore: cast_nullable_to_non_nullable
as String,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,description: freezed == description ? _self.description : description // ignore: cast_nullable_to_non_nullable
as String?,mode: null == mode ? _self.mode : mode // ignore: cast_nullable_to_non_nullable
as ConsultationMode,durationMinutes: null == durationMinutes ? _self.durationMinutes : durationMinutes // ignore: cast_nullable_to_non_nullable
as int,price: null == price ? _self.price : price // ignore: cast_nullable_to_non_nullable
as Money,isActive: null == isActive ? _self.isActive : isActive // ignore: cast_nullable_to_non_nullable
as bool,pricing: freezed == pricing ? _self.pricing : pricing // ignore: cast_nullable_to_non_nullable
as LawyerPrice?,
  ));
}

/// Create a copy of OwnService
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$LawyerPriceCopyWith<$Res>? get pricing {
    if (_self.pricing == null) {
    return null;
  }

  return $LawyerPriceCopyWith<$Res>(_self.pricing!, (value) {
    return _then(_self.copyWith(pricing: value));
  });
}
}


/// @nodoc
mixin _$AvailabilityRule {

 String get id; int get weekday; String get start; String get end;
/// Create a copy of AvailabilityRule
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AvailabilityRuleCopyWith<AvailabilityRule> get copyWith => _$AvailabilityRuleCopyWithImpl<AvailabilityRule>(this as AvailabilityRule, _$identity);

  /// Serializes this AvailabilityRule to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AvailabilityRule&&(identical(other.id, id) || other.id == id)&&(identical(other.weekday, weekday) || other.weekday == weekday)&&(identical(other.start, start) || other.start == start)&&(identical(other.end, end) || other.end == end));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,weekday,start,end);

@override
String toString() {
  return 'AvailabilityRule(id: $id, weekday: $weekday, start: $start, end: $end)';
}


}

/// @nodoc
abstract mixin class $AvailabilityRuleCopyWith<$Res>  {
  factory $AvailabilityRuleCopyWith(AvailabilityRule value, $Res Function(AvailabilityRule) _then) = _$AvailabilityRuleCopyWithImpl;
@useResult
$Res call({
 String id, int weekday, String start, String end
});




}
/// @nodoc
class _$AvailabilityRuleCopyWithImpl<$Res>
    implements $AvailabilityRuleCopyWith<$Res> {
  _$AvailabilityRuleCopyWithImpl(this._self, this._then);

  final AvailabilityRule _self;
  final $Res Function(AvailabilityRule) _then;

/// Create a copy of AvailabilityRule
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? weekday = null,Object? start = null,Object? end = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,weekday: null == weekday ? _self.weekday : weekday // ignore: cast_nullable_to_non_nullable
as int,start: null == start ? _self.start : start // ignore: cast_nullable_to_non_nullable
as String,end: null == end ? _self.end : end // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [AvailabilityRule].
extension AvailabilityRulePatterns on AvailabilityRule {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _AvailabilityRule value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _AvailabilityRule() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _AvailabilityRule value)  $default,){
final _that = this;
switch (_that) {
case _AvailabilityRule():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _AvailabilityRule value)?  $default,){
final _that = this;
switch (_that) {
case _AvailabilityRule() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  int weekday,  String start,  String end)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _AvailabilityRule() when $default != null:
return $default(_that.id,_that.weekday,_that.start,_that.end);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  int weekday,  String start,  String end)  $default,) {final _that = this;
switch (_that) {
case _AvailabilityRule():
return $default(_that.id,_that.weekday,_that.start,_that.end);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  int weekday,  String start,  String end)?  $default,) {final _that = this;
switch (_that) {
case _AvailabilityRule() when $default != null:
return $default(_that.id,_that.weekday,_that.start,_that.end);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _AvailabilityRule implements AvailabilityRule {
  const _AvailabilityRule({required this.id, required this.weekday, required this.start, required this.end});
  factory _AvailabilityRule.fromJson(Map<String, dynamic> json) => _$AvailabilityRuleFromJson(json);

@override final  String id;
@override final  int weekday;
@override final  String start;
@override final  String end;

/// Create a copy of AvailabilityRule
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$AvailabilityRuleCopyWith<_AvailabilityRule> get copyWith => __$AvailabilityRuleCopyWithImpl<_AvailabilityRule>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$AvailabilityRuleToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _AvailabilityRule&&(identical(other.id, id) || other.id == id)&&(identical(other.weekday, weekday) || other.weekday == weekday)&&(identical(other.start, start) || other.start == start)&&(identical(other.end, end) || other.end == end));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,weekday,start,end);

@override
String toString() {
  return 'AvailabilityRule(id: $id, weekday: $weekday, start: $start, end: $end)';
}


}

/// @nodoc
abstract mixin class _$AvailabilityRuleCopyWith<$Res> implements $AvailabilityRuleCopyWith<$Res> {
  factory _$AvailabilityRuleCopyWith(_AvailabilityRule value, $Res Function(_AvailabilityRule) _then) = __$AvailabilityRuleCopyWithImpl;
@override @useResult
$Res call({
 String id, int weekday, String start, String end
});




}
/// @nodoc
class __$AvailabilityRuleCopyWithImpl<$Res>
    implements _$AvailabilityRuleCopyWith<$Res> {
  __$AvailabilityRuleCopyWithImpl(this._self, this._then);

  final _AvailabilityRule _self;
  final $Res Function(_AvailabilityRule) _then;

/// Create a copy of AvailabilityRule
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? weekday = null,Object? start = null,Object? end = null,}) {
  return _then(_AvailabilityRule(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,weekday: null == weekday ? _self.weekday : weekday // ignore: cast_nullable_to_non_nullable
as int,start: null == start ? _self.start : start // ignore: cast_nullable_to_non_nullable
as String,end: null == end ? _self.end : end // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}


/// @nodoc
mixin _$HoursRange {

 String get start; String get end;
/// Create a copy of HoursRange
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$HoursRangeCopyWith<HoursRange> get copyWith => _$HoursRangeCopyWithImpl<HoursRange>(this as HoursRange, _$identity);

  /// Serializes this HoursRange to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is HoursRange&&(identical(other.start, start) || other.start == start)&&(identical(other.end, end) || other.end == end));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,start,end);

@override
String toString() {
  return 'HoursRange(start: $start, end: $end)';
}


}

/// @nodoc
abstract mixin class $HoursRangeCopyWith<$Res>  {
  factory $HoursRangeCopyWith(HoursRange value, $Res Function(HoursRange) _then) = _$HoursRangeCopyWithImpl;
@useResult
$Res call({
 String start, String end
});




}
/// @nodoc
class _$HoursRangeCopyWithImpl<$Res>
    implements $HoursRangeCopyWith<$Res> {
  _$HoursRangeCopyWithImpl(this._self, this._then);

  final HoursRange _self;
  final $Res Function(HoursRange) _then;

/// Create a copy of HoursRange
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? start = null,Object? end = null,}) {
  return _then(_self.copyWith(
start: null == start ? _self.start : start // ignore: cast_nullable_to_non_nullable
as String,end: null == end ? _self.end : end // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [HoursRange].
extension HoursRangePatterns on HoursRange {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _HoursRange value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _HoursRange() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _HoursRange value)  $default,){
final _that = this;
switch (_that) {
case _HoursRange():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _HoursRange value)?  $default,){
final _that = this;
switch (_that) {
case _HoursRange() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String start,  String end)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _HoursRange() when $default != null:
return $default(_that.start,_that.end);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String start,  String end)  $default,) {final _that = this;
switch (_that) {
case _HoursRange():
return $default(_that.start,_that.end);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String start,  String end)?  $default,) {final _that = this;
switch (_that) {
case _HoursRange() when $default != null:
return $default(_that.start,_that.end);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _HoursRange implements HoursRange {
  const _HoursRange({required this.start, required this.end});
  factory _HoursRange.fromJson(Map<String, dynamic> json) => _$HoursRangeFromJson(json);

@override final  String start;
@override final  String end;

/// Create a copy of HoursRange
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$HoursRangeCopyWith<_HoursRange> get copyWith => __$HoursRangeCopyWithImpl<_HoursRange>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$HoursRangeToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _HoursRange&&(identical(other.start, start) || other.start == start)&&(identical(other.end, end) || other.end == end));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,start,end);

@override
String toString() {
  return 'HoursRange(start: $start, end: $end)';
}


}

/// @nodoc
abstract mixin class _$HoursRangeCopyWith<$Res> implements $HoursRangeCopyWith<$Res> {
  factory _$HoursRangeCopyWith(_HoursRange value, $Res Function(_HoursRange) _then) = __$HoursRangeCopyWithImpl;
@override @useResult
$Res call({
 String start, String end
});




}
/// @nodoc
class __$HoursRangeCopyWithImpl<$Res>
    implements _$HoursRangeCopyWith<$Res> {
  __$HoursRangeCopyWithImpl(this._self, this._then);

  final _HoursRange _self;
  final $Res Function(_HoursRange) _then;

/// Create a copy of HoursRange
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? start = null,Object? end = null,}) {
  return _then(_HoursRange(
start: null == start ? _self.start : start // ignore: cast_nullable_to_non_nullable
as String,end: null == end ? _self.end : end // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}


/// @nodoc
mixin _$AvailabilityDateEntry {

 String get date; String get kind; List<HoursRange> get hours; String? get reason;
/// Create a copy of AvailabilityDateEntry
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AvailabilityDateEntryCopyWith<AvailabilityDateEntry> get copyWith => _$AvailabilityDateEntryCopyWithImpl<AvailabilityDateEntry>(this as AvailabilityDateEntry, _$identity);

  /// Serializes this AvailabilityDateEntry to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AvailabilityDateEntry&&(identical(other.date, date) || other.date == date)&&(identical(other.kind, kind) || other.kind == kind)&&const DeepCollectionEquality().equals(other.hours, hours)&&(identical(other.reason, reason) || other.reason == reason));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,date,kind,const DeepCollectionEquality().hash(hours),reason);

@override
String toString() {
  return 'AvailabilityDateEntry(date: $date, kind: $kind, hours: $hours, reason: $reason)';
}


}

/// @nodoc
abstract mixin class $AvailabilityDateEntryCopyWith<$Res>  {
  factory $AvailabilityDateEntryCopyWith(AvailabilityDateEntry value, $Res Function(AvailabilityDateEntry) _then) = _$AvailabilityDateEntryCopyWithImpl;
@useResult
$Res call({
 String date, String kind, List<HoursRange> hours, String? reason
});




}
/// @nodoc
class _$AvailabilityDateEntryCopyWithImpl<$Res>
    implements $AvailabilityDateEntryCopyWith<$Res> {
  _$AvailabilityDateEntryCopyWithImpl(this._self, this._then);

  final AvailabilityDateEntry _self;
  final $Res Function(AvailabilityDateEntry) _then;

/// Create a copy of AvailabilityDateEntry
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? date = null,Object? kind = null,Object? hours = null,Object? reason = freezed,}) {
  return _then(_self.copyWith(
date: null == date ? _self.date : date // ignore: cast_nullable_to_non_nullable
as String,kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as String,hours: null == hours ? _self.hours : hours // ignore: cast_nullable_to_non_nullable
as List<HoursRange>,reason: freezed == reason ? _self.reason : reason // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [AvailabilityDateEntry].
extension AvailabilityDateEntryPatterns on AvailabilityDateEntry {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _AvailabilityDateEntry value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _AvailabilityDateEntry() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _AvailabilityDateEntry value)  $default,){
final _that = this;
switch (_that) {
case _AvailabilityDateEntry():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _AvailabilityDateEntry value)?  $default,){
final _that = this;
switch (_that) {
case _AvailabilityDateEntry() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String date,  String kind,  List<HoursRange> hours,  String? reason)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _AvailabilityDateEntry() when $default != null:
return $default(_that.date,_that.kind,_that.hours,_that.reason);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String date,  String kind,  List<HoursRange> hours,  String? reason)  $default,) {final _that = this;
switch (_that) {
case _AvailabilityDateEntry():
return $default(_that.date,_that.kind,_that.hours,_that.reason);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String date,  String kind,  List<HoursRange> hours,  String? reason)?  $default,) {final _that = this;
switch (_that) {
case _AvailabilityDateEntry() when $default != null:
return $default(_that.date,_that.kind,_that.hours,_that.reason);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _AvailabilityDateEntry extends AvailabilityDateEntry {
  const _AvailabilityDateEntry({required this.date, required this.kind, final  List<HoursRange> hours = const <HoursRange>[], this.reason}): _hours = hours,super._();
  factory _AvailabilityDateEntry.fromJson(Map<String, dynamic> json) => _$AvailabilityDateEntryFromJson(json);

@override final  String date;
@override final  String kind;
 final  List<HoursRange> _hours;
@override@JsonKey() List<HoursRange> get hours {
  if (_hours is EqualUnmodifiableListView) return _hours;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_hours);
}

@override final  String? reason;

/// Create a copy of AvailabilityDateEntry
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$AvailabilityDateEntryCopyWith<_AvailabilityDateEntry> get copyWith => __$AvailabilityDateEntryCopyWithImpl<_AvailabilityDateEntry>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$AvailabilityDateEntryToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _AvailabilityDateEntry&&(identical(other.date, date) || other.date == date)&&(identical(other.kind, kind) || other.kind == kind)&&const DeepCollectionEquality().equals(other._hours, _hours)&&(identical(other.reason, reason) || other.reason == reason));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,date,kind,const DeepCollectionEquality().hash(_hours),reason);

@override
String toString() {
  return 'AvailabilityDateEntry(date: $date, kind: $kind, hours: $hours, reason: $reason)';
}


}

/// @nodoc
abstract mixin class _$AvailabilityDateEntryCopyWith<$Res> implements $AvailabilityDateEntryCopyWith<$Res> {
  factory _$AvailabilityDateEntryCopyWith(_AvailabilityDateEntry value, $Res Function(_AvailabilityDateEntry) _then) = __$AvailabilityDateEntryCopyWithImpl;
@override @useResult
$Res call({
 String date, String kind, List<HoursRange> hours, String? reason
});




}
/// @nodoc
class __$AvailabilityDateEntryCopyWithImpl<$Res>
    implements _$AvailabilityDateEntryCopyWith<$Res> {
  __$AvailabilityDateEntryCopyWithImpl(this._self, this._then);

  final _AvailabilityDateEntry _self;
  final $Res Function(_AvailabilityDateEntry) _then;

/// Create a copy of AvailabilityDateEntry
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? date = null,Object? kind = null,Object? hours = null,Object? reason = freezed,}) {
  return _then(_AvailabilityDateEntry(
date: null == date ? _self.date : date // ignore: cast_nullable_to_non_nullable
as String,kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as String,hours: null == hours ? _self._hours : hours // ignore: cast_nullable_to_non_nullable
as List<HoursRange>,reason: freezed == reason ? _self.reason : reason // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}


/// @nodoc
mixin _$AvailabilityBlock {

 String get id; DateTime get startAt; DateTime get endAt; String? get reason;
/// Create a copy of AvailabilityBlock
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AvailabilityBlockCopyWith<AvailabilityBlock> get copyWith => _$AvailabilityBlockCopyWithImpl<AvailabilityBlock>(this as AvailabilityBlock, _$identity);

  /// Serializes this AvailabilityBlock to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AvailabilityBlock&&(identical(other.id, id) || other.id == id)&&(identical(other.startAt, startAt) || other.startAt == startAt)&&(identical(other.endAt, endAt) || other.endAt == endAt)&&(identical(other.reason, reason) || other.reason == reason));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,startAt,endAt,reason);

@override
String toString() {
  return 'AvailabilityBlock(id: $id, startAt: $startAt, endAt: $endAt, reason: $reason)';
}


}

/// @nodoc
abstract mixin class $AvailabilityBlockCopyWith<$Res>  {
  factory $AvailabilityBlockCopyWith(AvailabilityBlock value, $Res Function(AvailabilityBlock) _then) = _$AvailabilityBlockCopyWithImpl;
@useResult
$Res call({
 String id, DateTime startAt, DateTime endAt, String? reason
});




}
/// @nodoc
class _$AvailabilityBlockCopyWithImpl<$Res>
    implements $AvailabilityBlockCopyWith<$Res> {
  _$AvailabilityBlockCopyWithImpl(this._self, this._then);

  final AvailabilityBlock _self;
  final $Res Function(AvailabilityBlock) _then;

/// Create a copy of AvailabilityBlock
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? startAt = null,Object? endAt = null,Object? reason = freezed,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,startAt: null == startAt ? _self.startAt : startAt // ignore: cast_nullable_to_non_nullable
as DateTime,endAt: null == endAt ? _self.endAt : endAt // ignore: cast_nullable_to_non_nullable
as DateTime,reason: freezed == reason ? _self.reason : reason // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [AvailabilityBlock].
extension AvailabilityBlockPatterns on AvailabilityBlock {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _AvailabilityBlock value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _AvailabilityBlock() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _AvailabilityBlock value)  $default,){
final _that = this;
switch (_that) {
case _AvailabilityBlock():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _AvailabilityBlock value)?  $default,){
final _that = this;
switch (_that) {
case _AvailabilityBlock() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  DateTime startAt,  DateTime endAt,  String? reason)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _AvailabilityBlock() when $default != null:
return $default(_that.id,_that.startAt,_that.endAt,_that.reason);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  DateTime startAt,  DateTime endAt,  String? reason)  $default,) {final _that = this;
switch (_that) {
case _AvailabilityBlock():
return $default(_that.id,_that.startAt,_that.endAt,_that.reason);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  DateTime startAt,  DateTime endAt,  String? reason)?  $default,) {final _that = this;
switch (_that) {
case _AvailabilityBlock() when $default != null:
return $default(_that.id,_that.startAt,_that.endAt,_that.reason);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _AvailabilityBlock implements AvailabilityBlock {
  const _AvailabilityBlock({required this.id, required this.startAt, required this.endAt, this.reason});
  factory _AvailabilityBlock.fromJson(Map<String, dynamic> json) => _$AvailabilityBlockFromJson(json);

@override final  String id;
@override final  DateTime startAt;
@override final  DateTime endAt;
@override final  String? reason;

/// Create a copy of AvailabilityBlock
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$AvailabilityBlockCopyWith<_AvailabilityBlock> get copyWith => __$AvailabilityBlockCopyWithImpl<_AvailabilityBlock>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$AvailabilityBlockToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _AvailabilityBlock&&(identical(other.id, id) || other.id == id)&&(identical(other.startAt, startAt) || other.startAt == startAt)&&(identical(other.endAt, endAt) || other.endAt == endAt)&&(identical(other.reason, reason) || other.reason == reason));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,startAt,endAt,reason);

@override
String toString() {
  return 'AvailabilityBlock(id: $id, startAt: $startAt, endAt: $endAt, reason: $reason)';
}


}

/// @nodoc
abstract mixin class _$AvailabilityBlockCopyWith<$Res> implements $AvailabilityBlockCopyWith<$Res> {
  factory _$AvailabilityBlockCopyWith(_AvailabilityBlock value, $Res Function(_AvailabilityBlock) _then) = __$AvailabilityBlockCopyWithImpl;
@override @useResult
$Res call({
 String id, DateTime startAt, DateTime endAt, String? reason
});




}
/// @nodoc
class __$AvailabilityBlockCopyWithImpl<$Res>
    implements _$AvailabilityBlockCopyWith<$Res> {
  __$AvailabilityBlockCopyWithImpl(this._self, this._then);

  final _AvailabilityBlock _self;
  final $Res Function(_AvailabilityBlock) _then;

/// Create a copy of AvailabilityBlock
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? startAt = null,Object? endAt = null,Object? reason = freezed,}) {
  return _then(_AvailabilityBlock(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,startAt: null == startAt ? _self.startAt : startAt // ignore: cast_nullable_to_non_nullable
as DateTime,endAt: null == endAt ? _self.endAt : endAt // ignore: cast_nullable_to_non_nullable
as DateTime,reason: freezed == reason ? _self.reason : reason // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}


/// @nodoc
mixin _$PublicHoliday {

 String get id; String get date; String get name; String? get stateCode;
/// Create a copy of PublicHoliday
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PublicHolidayCopyWith<PublicHoliday> get copyWith => _$PublicHolidayCopyWithImpl<PublicHoliday>(this as PublicHoliday, _$identity);

  /// Serializes this PublicHoliday to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is PublicHoliday&&(identical(other.id, id) || other.id == id)&&(identical(other.date, date) || other.date == date)&&(identical(other.name, name) || other.name == name)&&(identical(other.stateCode, stateCode) || other.stateCode == stateCode));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,date,name,stateCode);

@override
String toString() {
  return 'PublicHoliday(id: $id, date: $date, name: $name, stateCode: $stateCode)';
}


}

/// @nodoc
abstract mixin class $PublicHolidayCopyWith<$Res>  {
  factory $PublicHolidayCopyWith(PublicHoliday value, $Res Function(PublicHoliday) _then) = _$PublicHolidayCopyWithImpl;
@useResult
$Res call({
 String id, String date, String name, String? stateCode
});




}
/// @nodoc
class _$PublicHolidayCopyWithImpl<$Res>
    implements $PublicHolidayCopyWith<$Res> {
  _$PublicHolidayCopyWithImpl(this._self, this._then);

  final PublicHoliday _self;
  final $Res Function(PublicHoliday) _then;

/// Create a copy of PublicHoliday
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? date = null,Object? name = null,Object? stateCode = freezed,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,date: null == date ? _self.date : date // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,stateCode: freezed == stateCode ? _self.stateCode : stateCode // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [PublicHoliday].
extension PublicHolidayPatterns on PublicHoliday {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _PublicHoliday value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _PublicHoliday() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _PublicHoliday value)  $default,){
final _that = this;
switch (_that) {
case _PublicHoliday():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _PublicHoliday value)?  $default,){
final _that = this;
switch (_that) {
case _PublicHoliday() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String date,  String name,  String? stateCode)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _PublicHoliday() when $default != null:
return $default(_that.id,_that.date,_that.name,_that.stateCode);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String date,  String name,  String? stateCode)  $default,) {final _that = this;
switch (_that) {
case _PublicHoliday():
return $default(_that.id,_that.date,_that.name,_that.stateCode);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String date,  String name,  String? stateCode)?  $default,) {final _that = this;
switch (_that) {
case _PublicHoliday() when $default != null:
return $default(_that.id,_that.date,_that.name,_that.stateCode);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _PublicHoliday implements PublicHoliday {
  const _PublicHoliday({required this.id, required this.date, required this.name, this.stateCode});
  factory _PublicHoliday.fromJson(Map<String, dynamic> json) => _$PublicHolidayFromJson(json);

@override final  String id;
@override final  String date;
@override final  String name;
@override final  String? stateCode;

/// Create a copy of PublicHoliday
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$PublicHolidayCopyWith<_PublicHoliday> get copyWith => __$PublicHolidayCopyWithImpl<_PublicHoliday>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$PublicHolidayToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _PublicHoliday&&(identical(other.id, id) || other.id == id)&&(identical(other.date, date) || other.date == date)&&(identical(other.name, name) || other.name == name)&&(identical(other.stateCode, stateCode) || other.stateCode == stateCode));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,date,name,stateCode);

@override
String toString() {
  return 'PublicHoliday(id: $id, date: $date, name: $name, stateCode: $stateCode)';
}


}

/// @nodoc
abstract mixin class _$PublicHolidayCopyWith<$Res> implements $PublicHolidayCopyWith<$Res> {
  factory _$PublicHolidayCopyWith(_PublicHoliday value, $Res Function(_PublicHoliday) _then) = __$PublicHolidayCopyWithImpl;
@override @useResult
$Res call({
 String id, String date, String name, String? stateCode
});




}
/// @nodoc
class __$PublicHolidayCopyWithImpl<$Res>
    implements _$PublicHolidayCopyWith<$Res> {
  __$PublicHolidayCopyWithImpl(this._self, this._then);

  final _PublicHoliday _self;
  final $Res Function(_PublicHoliday) _then;

/// Create a copy of PublicHoliday
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? date = null,Object? name = null,Object? stateCode = freezed,}) {
  return _then(_PublicHoliday(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,date: null == date ? _self.date : date // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,stateCode: freezed == stateCode ? _self.stateCode : stateCode // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}


/// @nodoc
mixin _$AvailabilityConfig {

 String get timezone; List<AvailabilityRule> get rules; int get minNoticeMinutes; int get bookingHorizonDays; int get bufferMinutes; int get slotIntervalMinutes; bool get observePublicHolidays; List<AvailabilityDateEntry> get dates; List<AvailabilityBlock> get blocks; List<PublicHoliday> get holidays;
/// Create a copy of AvailabilityConfig
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AvailabilityConfigCopyWith<AvailabilityConfig> get copyWith => _$AvailabilityConfigCopyWithImpl<AvailabilityConfig>(this as AvailabilityConfig, _$identity);

  /// Serializes this AvailabilityConfig to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AvailabilityConfig&&(identical(other.timezone, timezone) || other.timezone == timezone)&&const DeepCollectionEquality().equals(other.rules, rules)&&(identical(other.minNoticeMinutes, minNoticeMinutes) || other.minNoticeMinutes == minNoticeMinutes)&&(identical(other.bookingHorizonDays, bookingHorizonDays) || other.bookingHorizonDays == bookingHorizonDays)&&(identical(other.bufferMinutes, bufferMinutes) || other.bufferMinutes == bufferMinutes)&&(identical(other.slotIntervalMinutes, slotIntervalMinutes) || other.slotIntervalMinutes == slotIntervalMinutes)&&(identical(other.observePublicHolidays, observePublicHolidays) || other.observePublicHolidays == observePublicHolidays)&&const DeepCollectionEquality().equals(other.dates, dates)&&const DeepCollectionEquality().equals(other.blocks, blocks)&&const DeepCollectionEquality().equals(other.holidays, holidays));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,timezone,const DeepCollectionEquality().hash(rules),minNoticeMinutes,bookingHorizonDays,bufferMinutes,slotIntervalMinutes,observePublicHolidays,const DeepCollectionEquality().hash(dates),const DeepCollectionEquality().hash(blocks),const DeepCollectionEquality().hash(holidays));

@override
String toString() {
  return 'AvailabilityConfig(timezone: $timezone, rules: $rules, minNoticeMinutes: $minNoticeMinutes, bookingHorizonDays: $bookingHorizonDays, bufferMinutes: $bufferMinutes, slotIntervalMinutes: $slotIntervalMinutes, observePublicHolidays: $observePublicHolidays, dates: $dates, blocks: $blocks, holidays: $holidays)';
}


}

/// @nodoc
abstract mixin class $AvailabilityConfigCopyWith<$Res>  {
  factory $AvailabilityConfigCopyWith(AvailabilityConfig value, $Res Function(AvailabilityConfig) _then) = _$AvailabilityConfigCopyWithImpl;
@useResult
$Res call({
 String timezone, List<AvailabilityRule> rules, int minNoticeMinutes, int bookingHorizonDays, int bufferMinutes, int slotIntervalMinutes, bool observePublicHolidays, List<AvailabilityDateEntry> dates, List<AvailabilityBlock> blocks, List<PublicHoliday> holidays
});




}
/// @nodoc
class _$AvailabilityConfigCopyWithImpl<$Res>
    implements $AvailabilityConfigCopyWith<$Res> {
  _$AvailabilityConfigCopyWithImpl(this._self, this._then);

  final AvailabilityConfig _self;
  final $Res Function(AvailabilityConfig) _then;

/// Create a copy of AvailabilityConfig
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? timezone = null,Object? rules = null,Object? minNoticeMinutes = null,Object? bookingHorizonDays = null,Object? bufferMinutes = null,Object? slotIntervalMinutes = null,Object? observePublicHolidays = null,Object? dates = null,Object? blocks = null,Object? holidays = null,}) {
  return _then(_self.copyWith(
timezone: null == timezone ? _self.timezone : timezone // ignore: cast_nullable_to_non_nullable
as String,rules: null == rules ? _self.rules : rules // ignore: cast_nullable_to_non_nullable
as List<AvailabilityRule>,minNoticeMinutes: null == minNoticeMinutes ? _self.minNoticeMinutes : minNoticeMinutes // ignore: cast_nullable_to_non_nullable
as int,bookingHorizonDays: null == bookingHorizonDays ? _self.bookingHorizonDays : bookingHorizonDays // ignore: cast_nullable_to_non_nullable
as int,bufferMinutes: null == bufferMinutes ? _self.bufferMinutes : bufferMinutes // ignore: cast_nullable_to_non_nullable
as int,slotIntervalMinutes: null == slotIntervalMinutes ? _self.slotIntervalMinutes : slotIntervalMinutes // ignore: cast_nullable_to_non_nullable
as int,observePublicHolidays: null == observePublicHolidays ? _self.observePublicHolidays : observePublicHolidays // ignore: cast_nullable_to_non_nullable
as bool,dates: null == dates ? _self.dates : dates // ignore: cast_nullable_to_non_nullable
as List<AvailabilityDateEntry>,blocks: null == blocks ? _self.blocks : blocks // ignore: cast_nullable_to_non_nullable
as List<AvailabilityBlock>,holidays: null == holidays ? _self.holidays : holidays // ignore: cast_nullable_to_non_nullable
as List<PublicHoliday>,
  ));
}

}


/// Adds pattern-matching-related methods to [AvailabilityConfig].
extension AvailabilityConfigPatterns on AvailabilityConfig {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _AvailabilityConfig value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _AvailabilityConfig() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _AvailabilityConfig value)  $default,){
final _that = this;
switch (_that) {
case _AvailabilityConfig():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _AvailabilityConfig value)?  $default,){
final _that = this;
switch (_that) {
case _AvailabilityConfig() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String timezone,  List<AvailabilityRule> rules,  int minNoticeMinutes,  int bookingHorizonDays,  int bufferMinutes,  int slotIntervalMinutes,  bool observePublicHolidays,  List<AvailabilityDateEntry> dates,  List<AvailabilityBlock> blocks,  List<PublicHoliday> holidays)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _AvailabilityConfig() when $default != null:
return $default(_that.timezone,_that.rules,_that.minNoticeMinutes,_that.bookingHorizonDays,_that.bufferMinutes,_that.slotIntervalMinutes,_that.observePublicHolidays,_that.dates,_that.blocks,_that.holidays);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String timezone,  List<AvailabilityRule> rules,  int minNoticeMinutes,  int bookingHorizonDays,  int bufferMinutes,  int slotIntervalMinutes,  bool observePublicHolidays,  List<AvailabilityDateEntry> dates,  List<AvailabilityBlock> blocks,  List<PublicHoliday> holidays)  $default,) {final _that = this;
switch (_that) {
case _AvailabilityConfig():
return $default(_that.timezone,_that.rules,_that.minNoticeMinutes,_that.bookingHorizonDays,_that.bufferMinutes,_that.slotIntervalMinutes,_that.observePublicHolidays,_that.dates,_that.blocks,_that.holidays);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String timezone,  List<AvailabilityRule> rules,  int minNoticeMinutes,  int bookingHorizonDays,  int bufferMinutes,  int slotIntervalMinutes,  bool observePublicHolidays,  List<AvailabilityDateEntry> dates,  List<AvailabilityBlock> blocks,  List<PublicHoliday> holidays)?  $default,) {final _that = this;
switch (_that) {
case _AvailabilityConfig() when $default != null:
return $default(_that.timezone,_that.rules,_that.minNoticeMinutes,_that.bookingHorizonDays,_that.bufferMinutes,_that.slotIntervalMinutes,_that.observePublicHolidays,_that.dates,_that.blocks,_that.holidays);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _AvailabilityConfig extends AvailabilityConfig {
  const _AvailabilityConfig({this.timezone = 'Asia/Kolkata', final  List<AvailabilityRule> rules = const <AvailabilityRule>[], this.minNoticeMinutes = 0, this.bookingHorizonDays = 30, this.bufferMinutes = 0, this.slotIntervalMinutes = 30, this.observePublicHolidays = true, final  List<AvailabilityDateEntry> dates = const <AvailabilityDateEntry>[], final  List<AvailabilityBlock> blocks = const <AvailabilityBlock>[], final  List<PublicHoliday> holidays = const <PublicHoliday>[]}): _rules = rules,_dates = dates,_blocks = blocks,_holidays = holidays,super._();
  factory _AvailabilityConfig.fromJson(Map<String, dynamic> json) => _$AvailabilityConfigFromJson(json);

@override@JsonKey() final  String timezone;
 final  List<AvailabilityRule> _rules;
@override@JsonKey() List<AvailabilityRule> get rules {
  if (_rules is EqualUnmodifiableListView) return _rules;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_rules);
}

@override@JsonKey() final  int minNoticeMinutes;
@override@JsonKey() final  int bookingHorizonDays;
@override@JsonKey() final  int bufferMinutes;
@override@JsonKey() final  int slotIntervalMinutes;
@override@JsonKey() final  bool observePublicHolidays;
 final  List<AvailabilityDateEntry> _dates;
@override@JsonKey() List<AvailabilityDateEntry> get dates {
  if (_dates is EqualUnmodifiableListView) return _dates;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_dates);
}

 final  List<AvailabilityBlock> _blocks;
@override@JsonKey() List<AvailabilityBlock> get blocks {
  if (_blocks is EqualUnmodifiableListView) return _blocks;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_blocks);
}

 final  List<PublicHoliday> _holidays;
@override@JsonKey() List<PublicHoliday> get holidays {
  if (_holidays is EqualUnmodifiableListView) return _holidays;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_holidays);
}


/// Create a copy of AvailabilityConfig
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$AvailabilityConfigCopyWith<_AvailabilityConfig> get copyWith => __$AvailabilityConfigCopyWithImpl<_AvailabilityConfig>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$AvailabilityConfigToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _AvailabilityConfig&&(identical(other.timezone, timezone) || other.timezone == timezone)&&const DeepCollectionEquality().equals(other._rules, _rules)&&(identical(other.minNoticeMinutes, minNoticeMinutes) || other.minNoticeMinutes == minNoticeMinutes)&&(identical(other.bookingHorizonDays, bookingHorizonDays) || other.bookingHorizonDays == bookingHorizonDays)&&(identical(other.bufferMinutes, bufferMinutes) || other.bufferMinutes == bufferMinutes)&&(identical(other.slotIntervalMinutes, slotIntervalMinutes) || other.slotIntervalMinutes == slotIntervalMinutes)&&(identical(other.observePublicHolidays, observePublicHolidays) || other.observePublicHolidays == observePublicHolidays)&&const DeepCollectionEquality().equals(other._dates, _dates)&&const DeepCollectionEquality().equals(other._blocks, _blocks)&&const DeepCollectionEquality().equals(other._holidays, _holidays));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,timezone,const DeepCollectionEquality().hash(_rules),minNoticeMinutes,bookingHorizonDays,bufferMinutes,slotIntervalMinutes,observePublicHolidays,const DeepCollectionEquality().hash(_dates),const DeepCollectionEquality().hash(_blocks),const DeepCollectionEquality().hash(_holidays));

@override
String toString() {
  return 'AvailabilityConfig(timezone: $timezone, rules: $rules, minNoticeMinutes: $minNoticeMinutes, bookingHorizonDays: $bookingHorizonDays, bufferMinutes: $bufferMinutes, slotIntervalMinutes: $slotIntervalMinutes, observePublicHolidays: $observePublicHolidays, dates: $dates, blocks: $blocks, holidays: $holidays)';
}


}

/// @nodoc
abstract mixin class _$AvailabilityConfigCopyWith<$Res> implements $AvailabilityConfigCopyWith<$Res> {
  factory _$AvailabilityConfigCopyWith(_AvailabilityConfig value, $Res Function(_AvailabilityConfig) _then) = __$AvailabilityConfigCopyWithImpl;
@override @useResult
$Res call({
 String timezone, List<AvailabilityRule> rules, int minNoticeMinutes, int bookingHorizonDays, int bufferMinutes, int slotIntervalMinutes, bool observePublicHolidays, List<AvailabilityDateEntry> dates, List<AvailabilityBlock> blocks, List<PublicHoliday> holidays
});




}
/// @nodoc
class __$AvailabilityConfigCopyWithImpl<$Res>
    implements _$AvailabilityConfigCopyWith<$Res> {
  __$AvailabilityConfigCopyWithImpl(this._self, this._then);

  final _AvailabilityConfig _self;
  final $Res Function(_AvailabilityConfig) _then;

/// Create a copy of AvailabilityConfig
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? timezone = null,Object? rules = null,Object? minNoticeMinutes = null,Object? bookingHorizonDays = null,Object? bufferMinutes = null,Object? slotIntervalMinutes = null,Object? observePublicHolidays = null,Object? dates = null,Object? blocks = null,Object? holidays = null,}) {
  return _then(_AvailabilityConfig(
timezone: null == timezone ? _self.timezone : timezone // ignore: cast_nullable_to_non_nullable
as String,rules: null == rules ? _self._rules : rules // ignore: cast_nullable_to_non_nullable
as List<AvailabilityRule>,minNoticeMinutes: null == minNoticeMinutes ? _self.minNoticeMinutes : minNoticeMinutes // ignore: cast_nullable_to_non_nullable
as int,bookingHorizonDays: null == bookingHorizonDays ? _self.bookingHorizonDays : bookingHorizonDays // ignore: cast_nullable_to_non_nullable
as int,bufferMinutes: null == bufferMinutes ? _self.bufferMinutes : bufferMinutes // ignore: cast_nullable_to_non_nullable
as int,slotIntervalMinutes: null == slotIntervalMinutes ? _self.slotIntervalMinutes : slotIntervalMinutes // ignore: cast_nullable_to_non_nullable
as int,observePublicHolidays: null == observePublicHolidays ? _self.observePublicHolidays : observePublicHolidays // ignore: cast_nullable_to_non_nullable
as bool,dates: null == dates ? _self._dates : dates // ignore: cast_nullable_to_non_nullable
as List<AvailabilityDateEntry>,blocks: null == blocks ? _self._blocks : blocks // ignore: cast_nullable_to_non_nullable
as List<AvailabilityBlock>,holidays: null == holidays ? _self._holidays : holidays // ignore: cast_nullable_to_non_nullable
as List<PublicHoliday>,
  ));
}


}


/// @nodoc
mixin _$VerificationAttempt {

 String get id; int get attemptNo; String get status; DateTime get submittedAt; DateTime? get decidedAt; String? get reason;
/// Create a copy of VerificationAttempt
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$VerificationAttemptCopyWith<VerificationAttempt> get copyWith => _$VerificationAttemptCopyWithImpl<VerificationAttempt>(this as VerificationAttempt, _$identity);

  /// Serializes this VerificationAttempt to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is VerificationAttempt&&(identical(other.id, id) || other.id == id)&&(identical(other.attemptNo, attemptNo) || other.attemptNo == attemptNo)&&(identical(other.status, status) || other.status == status)&&(identical(other.submittedAt, submittedAt) || other.submittedAt == submittedAt)&&(identical(other.decidedAt, decidedAt) || other.decidedAt == decidedAt)&&(identical(other.reason, reason) || other.reason == reason));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,attemptNo,status,submittedAt,decidedAt,reason);

@override
String toString() {
  return 'VerificationAttempt(id: $id, attemptNo: $attemptNo, status: $status, submittedAt: $submittedAt, decidedAt: $decidedAt, reason: $reason)';
}


}

/// @nodoc
abstract mixin class $VerificationAttemptCopyWith<$Res>  {
  factory $VerificationAttemptCopyWith(VerificationAttempt value, $Res Function(VerificationAttempt) _then) = _$VerificationAttemptCopyWithImpl;
@useResult
$Res call({
 String id, int attemptNo, String status, DateTime submittedAt, DateTime? decidedAt, String? reason
});




}
/// @nodoc
class _$VerificationAttemptCopyWithImpl<$Res>
    implements $VerificationAttemptCopyWith<$Res> {
  _$VerificationAttemptCopyWithImpl(this._self, this._then);

  final VerificationAttempt _self;
  final $Res Function(VerificationAttempt) _then;

/// Create a copy of VerificationAttempt
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? attemptNo = null,Object? status = null,Object? submittedAt = null,Object? decidedAt = freezed,Object? reason = freezed,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,attemptNo: null == attemptNo ? _self.attemptNo : attemptNo // ignore: cast_nullable_to_non_nullable
as int,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as String,submittedAt: null == submittedAt ? _self.submittedAt : submittedAt // ignore: cast_nullable_to_non_nullable
as DateTime,decidedAt: freezed == decidedAt ? _self.decidedAt : decidedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,reason: freezed == reason ? _self.reason : reason // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [VerificationAttempt].
extension VerificationAttemptPatterns on VerificationAttempt {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _VerificationAttempt value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _VerificationAttempt() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _VerificationAttempt value)  $default,){
final _that = this;
switch (_that) {
case _VerificationAttempt():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _VerificationAttempt value)?  $default,){
final _that = this;
switch (_that) {
case _VerificationAttempt() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  int attemptNo,  String status,  DateTime submittedAt,  DateTime? decidedAt,  String? reason)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _VerificationAttempt() when $default != null:
return $default(_that.id,_that.attemptNo,_that.status,_that.submittedAt,_that.decidedAt,_that.reason);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  int attemptNo,  String status,  DateTime submittedAt,  DateTime? decidedAt,  String? reason)  $default,) {final _that = this;
switch (_that) {
case _VerificationAttempt():
return $default(_that.id,_that.attemptNo,_that.status,_that.submittedAt,_that.decidedAt,_that.reason);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  int attemptNo,  String status,  DateTime submittedAt,  DateTime? decidedAt,  String? reason)?  $default,) {final _that = this;
switch (_that) {
case _VerificationAttempt() when $default != null:
return $default(_that.id,_that.attemptNo,_that.status,_that.submittedAt,_that.decidedAt,_that.reason);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _VerificationAttempt implements VerificationAttempt {
  const _VerificationAttempt({required this.id, required this.attemptNo, required this.status, required this.submittedAt, this.decidedAt, this.reason});
  factory _VerificationAttempt.fromJson(Map<String, dynamic> json) => _$VerificationAttemptFromJson(json);

@override final  String id;
@override final  int attemptNo;
@override final  String status;
@override final  DateTime submittedAt;
@override final  DateTime? decidedAt;
@override final  String? reason;

/// Create a copy of VerificationAttempt
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$VerificationAttemptCopyWith<_VerificationAttempt> get copyWith => __$VerificationAttemptCopyWithImpl<_VerificationAttempt>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$VerificationAttemptToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _VerificationAttempt&&(identical(other.id, id) || other.id == id)&&(identical(other.attemptNo, attemptNo) || other.attemptNo == attemptNo)&&(identical(other.status, status) || other.status == status)&&(identical(other.submittedAt, submittedAt) || other.submittedAt == submittedAt)&&(identical(other.decidedAt, decidedAt) || other.decidedAt == decidedAt)&&(identical(other.reason, reason) || other.reason == reason));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,attemptNo,status,submittedAt,decidedAt,reason);

@override
String toString() {
  return 'VerificationAttempt(id: $id, attemptNo: $attemptNo, status: $status, submittedAt: $submittedAt, decidedAt: $decidedAt, reason: $reason)';
}


}

/// @nodoc
abstract mixin class _$VerificationAttemptCopyWith<$Res> implements $VerificationAttemptCopyWith<$Res> {
  factory _$VerificationAttemptCopyWith(_VerificationAttempt value, $Res Function(_VerificationAttempt) _then) = __$VerificationAttemptCopyWithImpl;
@override @useResult
$Res call({
 String id, int attemptNo, String status, DateTime submittedAt, DateTime? decidedAt, String? reason
});




}
/// @nodoc
class __$VerificationAttemptCopyWithImpl<$Res>
    implements _$VerificationAttemptCopyWith<$Res> {
  __$VerificationAttemptCopyWithImpl(this._self, this._then);

  final _VerificationAttempt _self;
  final $Res Function(_VerificationAttempt) _then;

/// Create a copy of VerificationAttempt
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? attemptNo = null,Object? status = null,Object? submittedAt = null,Object? decidedAt = freezed,Object? reason = freezed,}) {
  return _then(_VerificationAttempt(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,attemptNo: null == attemptNo ? _self.attemptNo : attemptNo // ignore: cast_nullable_to_non_nullable
as int,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as String,submittedAt: null == submittedAt ? _self.submittedAt : submittedAt // ignore: cast_nullable_to_non_nullable
as DateTime,decidedAt: freezed == decidedAt ? _self.decidedAt : decidedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,reason: freezed == reason ? _self.reason : reason // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}


/// @nodoc
mixin _$VerificationInfo {

@JsonKey(fromJson: _statusFromJson, toJson: _statusToJson) VerificationStatus get verificationStatus; List<VerificationAttempt> get attempts;
/// Create a copy of VerificationInfo
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$VerificationInfoCopyWith<VerificationInfo> get copyWith => _$VerificationInfoCopyWithImpl<VerificationInfo>(this as VerificationInfo, _$identity);

  /// Serializes this VerificationInfo to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is VerificationInfo&&(identical(other.verificationStatus, verificationStatus) || other.verificationStatus == verificationStatus)&&const DeepCollectionEquality().equals(other.attempts, attempts));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,verificationStatus,const DeepCollectionEquality().hash(attempts));

@override
String toString() {
  return 'VerificationInfo(verificationStatus: $verificationStatus, attempts: $attempts)';
}


}

/// @nodoc
abstract mixin class $VerificationInfoCopyWith<$Res>  {
  factory $VerificationInfoCopyWith(VerificationInfo value, $Res Function(VerificationInfo) _then) = _$VerificationInfoCopyWithImpl;
@useResult
$Res call({
@JsonKey(fromJson: _statusFromJson, toJson: _statusToJson) VerificationStatus verificationStatus, List<VerificationAttempt> attempts
});




}
/// @nodoc
class _$VerificationInfoCopyWithImpl<$Res>
    implements $VerificationInfoCopyWith<$Res> {
  _$VerificationInfoCopyWithImpl(this._self, this._then);

  final VerificationInfo _self;
  final $Res Function(VerificationInfo) _then;

/// Create a copy of VerificationInfo
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? verificationStatus = null,Object? attempts = null,}) {
  return _then(_self.copyWith(
verificationStatus: null == verificationStatus ? _self.verificationStatus : verificationStatus // ignore: cast_nullable_to_non_nullable
as VerificationStatus,attempts: null == attempts ? _self.attempts : attempts // ignore: cast_nullable_to_non_nullable
as List<VerificationAttempt>,
  ));
}

}


/// Adds pattern-matching-related methods to [VerificationInfo].
extension VerificationInfoPatterns on VerificationInfo {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _VerificationInfo value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _VerificationInfo() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _VerificationInfo value)  $default,){
final _that = this;
switch (_that) {
case _VerificationInfo():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _VerificationInfo value)?  $default,){
final _that = this;
switch (_that) {
case _VerificationInfo() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function(@JsonKey(fromJson: _statusFromJson, toJson: _statusToJson)  VerificationStatus verificationStatus,  List<VerificationAttempt> attempts)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _VerificationInfo() when $default != null:
return $default(_that.verificationStatus,_that.attempts);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function(@JsonKey(fromJson: _statusFromJson, toJson: _statusToJson)  VerificationStatus verificationStatus,  List<VerificationAttempt> attempts)  $default,) {final _that = this;
switch (_that) {
case _VerificationInfo():
return $default(_that.verificationStatus,_that.attempts);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function(@JsonKey(fromJson: _statusFromJson, toJson: _statusToJson)  VerificationStatus verificationStatus,  List<VerificationAttempt> attempts)?  $default,) {final _that = this;
switch (_that) {
case _VerificationInfo() when $default != null:
return $default(_that.verificationStatus,_that.attempts);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _VerificationInfo implements VerificationInfo {
  const _VerificationInfo({@JsonKey(fromJson: _statusFromJson, toJson: _statusToJson) required this.verificationStatus, final  List<VerificationAttempt> attempts = const <VerificationAttempt>[]}): _attempts = attempts;
  factory _VerificationInfo.fromJson(Map<String, dynamic> json) => _$VerificationInfoFromJson(json);

@override@JsonKey(fromJson: _statusFromJson, toJson: _statusToJson) final  VerificationStatus verificationStatus;
 final  List<VerificationAttempt> _attempts;
@override@JsonKey() List<VerificationAttempt> get attempts {
  if (_attempts is EqualUnmodifiableListView) return _attempts;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_attempts);
}


/// Create a copy of VerificationInfo
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$VerificationInfoCopyWith<_VerificationInfo> get copyWith => __$VerificationInfoCopyWithImpl<_VerificationInfo>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$VerificationInfoToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _VerificationInfo&&(identical(other.verificationStatus, verificationStatus) || other.verificationStatus == verificationStatus)&&const DeepCollectionEquality().equals(other._attempts, _attempts));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,verificationStatus,const DeepCollectionEquality().hash(_attempts));

@override
String toString() {
  return 'VerificationInfo(verificationStatus: $verificationStatus, attempts: $attempts)';
}


}

/// @nodoc
abstract mixin class _$VerificationInfoCopyWith<$Res> implements $VerificationInfoCopyWith<$Res> {
  factory _$VerificationInfoCopyWith(_VerificationInfo value, $Res Function(_VerificationInfo) _then) = __$VerificationInfoCopyWithImpl;
@override @useResult
$Res call({
@JsonKey(fromJson: _statusFromJson, toJson: _statusToJson) VerificationStatus verificationStatus, List<VerificationAttempt> attempts
});




}
/// @nodoc
class __$VerificationInfoCopyWithImpl<$Res>
    implements _$VerificationInfoCopyWith<$Res> {
  __$VerificationInfoCopyWithImpl(this._self, this._then);

  final _VerificationInfo _self;
  final $Res Function(_VerificationInfo) _then;

/// Create a copy of VerificationInfo
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? verificationStatus = null,Object? attempts = null,}) {
  return _then(_VerificationInfo(
verificationStatus: null == verificationStatus ? _self.verificationStatus : verificationStatus // ignore: cast_nullable_to_non_nullable
as VerificationStatus,attempts: null == attempts ? _self._attempts : attempts // ignore: cast_nullable_to_non_nullable
as List<VerificationAttempt>,
  ));
}


}


/// @nodoc
mixin _$LawyerDocument {

 String get id;@JsonKey(fromJson: _docTypeFromJson, toJson: _docTypeToJson) DocumentType get docType; String get status; String get mimeType; int get sizeBytes; String? get originalFilename; String? get verificationId; DateTime get createdAt;
/// Create a copy of LawyerDocument
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LawyerDocumentCopyWith<LawyerDocument> get copyWith => _$LawyerDocumentCopyWithImpl<LawyerDocument>(this as LawyerDocument, _$identity);

  /// Serializes this LawyerDocument to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is LawyerDocument&&(identical(other.id, id) || other.id == id)&&(identical(other.docType, docType) || other.docType == docType)&&(identical(other.status, status) || other.status == status)&&(identical(other.mimeType, mimeType) || other.mimeType == mimeType)&&(identical(other.sizeBytes, sizeBytes) || other.sizeBytes == sizeBytes)&&(identical(other.originalFilename, originalFilename) || other.originalFilename == originalFilename)&&(identical(other.verificationId, verificationId) || other.verificationId == verificationId)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,docType,status,mimeType,sizeBytes,originalFilename,verificationId,createdAt);

@override
String toString() {
  return 'LawyerDocument(id: $id, docType: $docType, status: $status, mimeType: $mimeType, sizeBytes: $sizeBytes, originalFilename: $originalFilename, verificationId: $verificationId, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class $LawyerDocumentCopyWith<$Res>  {
  factory $LawyerDocumentCopyWith(LawyerDocument value, $Res Function(LawyerDocument) _then) = _$LawyerDocumentCopyWithImpl;
@useResult
$Res call({
 String id,@JsonKey(fromJson: _docTypeFromJson, toJson: _docTypeToJson) DocumentType docType, String status, String mimeType, int sizeBytes, String? originalFilename, String? verificationId, DateTime createdAt
});




}
/// @nodoc
class _$LawyerDocumentCopyWithImpl<$Res>
    implements $LawyerDocumentCopyWith<$Res> {
  _$LawyerDocumentCopyWithImpl(this._self, this._then);

  final LawyerDocument _self;
  final $Res Function(LawyerDocument) _then;

/// Create a copy of LawyerDocument
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? docType = null,Object? status = null,Object? mimeType = null,Object? sizeBytes = null,Object? originalFilename = freezed,Object? verificationId = freezed,Object? createdAt = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,docType: null == docType ? _self.docType : docType // ignore: cast_nullable_to_non_nullable
as DocumentType,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as String,mimeType: null == mimeType ? _self.mimeType : mimeType // ignore: cast_nullable_to_non_nullable
as String,sizeBytes: null == sizeBytes ? _self.sizeBytes : sizeBytes // ignore: cast_nullable_to_non_nullable
as int,originalFilename: freezed == originalFilename ? _self.originalFilename : originalFilename // ignore: cast_nullable_to_non_nullable
as String?,verificationId: freezed == verificationId ? _self.verificationId : verificationId // ignore: cast_nullable_to_non_nullable
as String?,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}

}


/// Adds pattern-matching-related methods to [LawyerDocument].
extension LawyerDocumentPatterns on LawyerDocument {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _LawyerDocument value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _LawyerDocument() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _LawyerDocument value)  $default,){
final _that = this;
switch (_that) {
case _LawyerDocument():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _LawyerDocument value)?  $default,){
final _that = this;
switch (_that) {
case _LawyerDocument() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id, @JsonKey(fromJson: _docTypeFromJson, toJson: _docTypeToJson)  DocumentType docType,  String status,  String mimeType,  int sizeBytes,  String? originalFilename,  String? verificationId,  DateTime createdAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _LawyerDocument() when $default != null:
return $default(_that.id,_that.docType,_that.status,_that.mimeType,_that.sizeBytes,_that.originalFilename,_that.verificationId,_that.createdAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id, @JsonKey(fromJson: _docTypeFromJson, toJson: _docTypeToJson)  DocumentType docType,  String status,  String mimeType,  int sizeBytes,  String? originalFilename,  String? verificationId,  DateTime createdAt)  $default,) {final _that = this;
switch (_that) {
case _LawyerDocument():
return $default(_that.id,_that.docType,_that.status,_that.mimeType,_that.sizeBytes,_that.originalFilename,_that.verificationId,_that.createdAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id, @JsonKey(fromJson: _docTypeFromJson, toJson: _docTypeToJson)  DocumentType docType,  String status,  String mimeType,  int sizeBytes,  String? originalFilename,  String? verificationId,  DateTime createdAt)?  $default,) {final _that = this;
switch (_that) {
case _LawyerDocument() when $default != null:
return $default(_that.id,_that.docType,_that.status,_that.mimeType,_that.sizeBytes,_that.originalFilename,_that.verificationId,_that.createdAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _LawyerDocument implements LawyerDocument {
  const _LawyerDocument({required this.id, @JsonKey(fromJson: _docTypeFromJson, toJson: _docTypeToJson) required this.docType, required this.status, required this.mimeType, required this.sizeBytes, this.originalFilename, this.verificationId, required this.createdAt});
  factory _LawyerDocument.fromJson(Map<String, dynamic> json) => _$LawyerDocumentFromJson(json);

@override final  String id;
@override@JsonKey(fromJson: _docTypeFromJson, toJson: _docTypeToJson) final  DocumentType docType;
@override final  String status;
@override final  String mimeType;
@override final  int sizeBytes;
@override final  String? originalFilename;
@override final  String? verificationId;
@override final  DateTime createdAt;

/// Create a copy of LawyerDocument
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$LawyerDocumentCopyWith<_LawyerDocument> get copyWith => __$LawyerDocumentCopyWithImpl<_LawyerDocument>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$LawyerDocumentToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _LawyerDocument&&(identical(other.id, id) || other.id == id)&&(identical(other.docType, docType) || other.docType == docType)&&(identical(other.status, status) || other.status == status)&&(identical(other.mimeType, mimeType) || other.mimeType == mimeType)&&(identical(other.sizeBytes, sizeBytes) || other.sizeBytes == sizeBytes)&&(identical(other.originalFilename, originalFilename) || other.originalFilename == originalFilename)&&(identical(other.verificationId, verificationId) || other.verificationId == verificationId)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,docType,status,mimeType,sizeBytes,originalFilename,verificationId,createdAt);

@override
String toString() {
  return 'LawyerDocument(id: $id, docType: $docType, status: $status, mimeType: $mimeType, sizeBytes: $sizeBytes, originalFilename: $originalFilename, verificationId: $verificationId, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class _$LawyerDocumentCopyWith<$Res> implements $LawyerDocumentCopyWith<$Res> {
  factory _$LawyerDocumentCopyWith(_LawyerDocument value, $Res Function(_LawyerDocument) _then) = __$LawyerDocumentCopyWithImpl;
@override @useResult
$Res call({
 String id,@JsonKey(fromJson: _docTypeFromJson, toJson: _docTypeToJson) DocumentType docType, String status, String mimeType, int sizeBytes, String? originalFilename, String? verificationId, DateTime createdAt
});




}
/// @nodoc
class __$LawyerDocumentCopyWithImpl<$Res>
    implements _$LawyerDocumentCopyWith<$Res> {
  __$LawyerDocumentCopyWithImpl(this._self, this._then);

  final _LawyerDocument _self;
  final $Res Function(_LawyerDocument) _then;

/// Create a copy of LawyerDocument
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? docType = null,Object? status = null,Object? mimeType = null,Object? sizeBytes = null,Object? originalFilename = freezed,Object? verificationId = freezed,Object? createdAt = null,}) {
  return _then(_LawyerDocument(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,docType: null == docType ? _self.docType : docType // ignore: cast_nullable_to_non_nullable
as DocumentType,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as String,mimeType: null == mimeType ? _self.mimeType : mimeType // ignore: cast_nullable_to_non_nullable
as String,sizeBytes: null == sizeBytes ? _self.sizeBytes : sizeBytes // ignore: cast_nullable_to_non_nullable
as int,originalFilename: freezed == originalFilename ? _self.originalFilename : originalFilename // ignore: cast_nullable_to_non_nullable
as String?,verificationId: freezed == verificationId ? _self.verificationId : verificationId // ignore: cast_nullable_to_non_nullable
as String?,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}


}

// dart format on

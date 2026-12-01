// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'payments_repository.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$CheckoutOptions {

 String get provider; String get orderId; String get paymentSessionId;/// SANDBOX or PRODUCTION, chosen by the server.
 String get environment; int get amount; String get currency;
/// Create a copy of CheckoutOptions
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CheckoutOptionsCopyWith<CheckoutOptions> get copyWith => _$CheckoutOptionsCopyWithImpl<CheckoutOptions>(this as CheckoutOptions, _$identity);

  /// Serializes this CheckoutOptions to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CheckoutOptions&&(identical(other.provider, provider) || other.provider == provider)&&(identical(other.orderId, orderId) || other.orderId == orderId)&&(identical(other.paymentSessionId, paymentSessionId) || other.paymentSessionId == paymentSessionId)&&(identical(other.environment, environment) || other.environment == environment)&&(identical(other.amount, amount) || other.amount == amount)&&(identical(other.currency, currency) || other.currency == currency));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,provider,orderId,paymentSessionId,environment,amount,currency);

@override
String toString() {
  return 'CheckoutOptions(provider: $provider, orderId: $orderId, paymentSessionId: $paymentSessionId, environment: $environment, amount: $amount, currency: $currency)';
}


}

/// @nodoc
abstract mixin class $CheckoutOptionsCopyWith<$Res>  {
  factory $CheckoutOptionsCopyWith(CheckoutOptions value, $Res Function(CheckoutOptions) _then) = _$CheckoutOptionsCopyWithImpl;
@useResult
$Res call({
 String provider, String orderId, String paymentSessionId, String environment, int amount, String currency
});




}
/// @nodoc
class _$CheckoutOptionsCopyWithImpl<$Res>
    implements $CheckoutOptionsCopyWith<$Res> {
  _$CheckoutOptionsCopyWithImpl(this._self, this._then);

  final CheckoutOptions _self;
  final $Res Function(CheckoutOptions) _then;

/// Create a copy of CheckoutOptions
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? provider = null,Object? orderId = null,Object? paymentSessionId = null,Object? environment = null,Object? amount = null,Object? currency = null,}) {
  return _then(_self.copyWith(
provider: null == provider ? _self.provider : provider // ignore: cast_nullable_to_non_nullable
as String,orderId: null == orderId ? _self.orderId : orderId // ignore: cast_nullable_to_non_nullable
as String,paymentSessionId: null == paymentSessionId ? _self.paymentSessionId : paymentSessionId // ignore: cast_nullable_to_non_nullable
as String,environment: null == environment ? _self.environment : environment // ignore: cast_nullable_to_non_nullable
as String,amount: null == amount ? _self.amount : amount // ignore: cast_nullable_to_non_nullable
as int,currency: null == currency ? _self.currency : currency // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [CheckoutOptions].
extension CheckoutOptionsPatterns on CheckoutOptions {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _CheckoutOptions value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _CheckoutOptions() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _CheckoutOptions value)  $default,){
final _that = this;
switch (_that) {
case _CheckoutOptions():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _CheckoutOptions value)?  $default,){
final _that = this;
switch (_that) {
case _CheckoutOptions() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String provider,  String orderId,  String paymentSessionId,  String environment,  int amount,  String currency)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _CheckoutOptions() when $default != null:
return $default(_that.provider,_that.orderId,_that.paymentSessionId,_that.environment,_that.amount,_that.currency);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String provider,  String orderId,  String paymentSessionId,  String environment,  int amount,  String currency)  $default,) {final _that = this;
switch (_that) {
case _CheckoutOptions():
return $default(_that.provider,_that.orderId,_that.paymentSessionId,_that.environment,_that.amount,_that.currency);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String provider,  String orderId,  String paymentSessionId,  String environment,  int amount,  String currency)?  $default,) {final _that = this;
switch (_that) {
case _CheckoutOptions() when $default != null:
return $default(_that.provider,_that.orderId,_that.paymentSessionId,_that.environment,_that.amount,_that.currency);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _CheckoutOptions implements CheckoutOptions {
  const _CheckoutOptions({this.provider = 'CASHFREE', required this.orderId, required this.paymentSessionId, required this.environment, required this.amount, required this.currency});
  factory _CheckoutOptions.fromJson(Map<String, dynamic> json) => _$CheckoutOptionsFromJson(json);

@override@JsonKey() final  String provider;
@override final  String orderId;
@override final  String paymentSessionId;
/// SANDBOX or PRODUCTION, chosen by the server.
@override final  String environment;
@override final  int amount;
@override final  String currency;

/// Create a copy of CheckoutOptions
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CheckoutOptionsCopyWith<_CheckoutOptions> get copyWith => __$CheckoutOptionsCopyWithImpl<_CheckoutOptions>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$CheckoutOptionsToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _CheckoutOptions&&(identical(other.provider, provider) || other.provider == provider)&&(identical(other.orderId, orderId) || other.orderId == orderId)&&(identical(other.paymentSessionId, paymentSessionId) || other.paymentSessionId == paymentSessionId)&&(identical(other.environment, environment) || other.environment == environment)&&(identical(other.amount, amount) || other.amount == amount)&&(identical(other.currency, currency) || other.currency == currency));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,provider,orderId,paymentSessionId,environment,amount,currency);

@override
String toString() {
  return 'CheckoutOptions(provider: $provider, orderId: $orderId, paymentSessionId: $paymentSessionId, environment: $environment, amount: $amount, currency: $currency)';
}


}

/// @nodoc
abstract mixin class _$CheckoutOptionsCopyWith<$Res> implements $CheckoutOptionsCopyWith<$Res> {
  factory _$CheckoutOptionsCopyWith(_CheckoutOptions value, $Res Function(_CheckoutOptions) _then) = __$CheckoutOptionsCopyWithImpl;
@override @useResult
$Res call({
 String provider, String orderId, String paymentSessionId, String environment, int amount, String currency
});




}
/// @nodoc
class __$CheckoutOptionsCopyWithImpl<$Res>
    implements _$CheckoutOptionsCopyWith<$Res> {
  __$CheckoutOptionsCopyWithImpl(this._self, this._then);

  final _CheckoutOptions _self;
  final $Res Function(_CheckoutOptions) _then;

/// Create a copy of CheckoutOptions
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? provider = null,Object? orderId = null,Object? paymentSessionId = null,Object? environment = null,Object? amount = null,Object? currency = null,}) {
  return _then(_CheckoutOptions(
provider: null == provider ? _self.provider : provider // ignore: cast_nullable_to_non_nullable
as String,orderId: null == orderId ? _self.orderId : orderId // ignore: cast_nullable_to_non_nullable
as String,paymentSessionId: null == paymentSessionId ? _self.paymentSessionId : paymentSessionId // ignore: cast_nullable_to_non_nullable
as String,environment: null == environment ? _self.environment : environment // ignore: cast_nullable_to_non_nullable
as String,amount: null == amount ? _self.amount : amount // ignore: cast_nullable_to_non_nullable
as int,currency: null == currency ? _self.currency : currency // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}


/// @nodoc
mixin _$Payment {

 String get id; String get bookingId;@JsonKey(unknownEnumValue: PaymentStatus.unknown) PaymentStatus get status; int get amount; int get refundedAmount; String get currency; String? get method; int get failedAttempts; CheckoutOptions? get checkout;
/// Create a copy of Payment
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PaymentCopyWith<Payment> get copyWith => _$PaymentCopyWithImpl<Payment>(this as Payment, _$identity);

  /// Serializes this Payment to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Payment&&(identical(other.id, id) || other.id == id)&&(identical(other.bookingId, bookingId) || other.bookingId == bookingId)&&(identical(other.status, status) || other.status == status)&&(identical(other.amount, amount) || other.amount == amount)&&(identical(other.refundedAmount, refundedAmount) || other.refundedAmount == refundedAmount)&&(identical(other.currency, currency) || other.currency == currency)&&(identical(other.method, method) || other.method == method)&&(identical(other.failedAttempts, failedAttempts) || other.failedAttempts == failedAttempts)&&(identical(other.checkout, checkout) || other.checkout == checkout));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,bookingId,status,amount,refundedAmount,currency,method,failedAttempts,checkout);

@override
String toString() {
  return 'Payment(id: $id, bookingId: $bookingId, status: $status, amount: $amount, refundedAmount: $refundedAmount, currency: $currency, method: $method, failedAttempts: $failedAttempts, checkout: $checkout)';
}


}

/// @nodoc
abstract mixin class $PaymentCopyWith<$Res>  {
  factory $PaymentCopyWith(Payment value, $Res Function(Payment) _then) = _$PaymentCopyWithImpl;
@useResult
$Res call({
 String id, String bookingId,@JsonKey(unknownEnumValue: PaymentStatus.unknown) PaymentStatus status, int amount, int refundedAmount, String currency, String? method, int failedAttempts, CheckoutOptions? checkout
});


$CheckoutOptionsCopyWith<$Res>? get checkout;

}
/// @nodoc
class _$PaymentCopyWithImpl<$Res>
    implements $PaymentCopyWith<$Res> {
  _$PaymentCopyWithImpl(this._self, this._then);

  final Payment _self;
  final $Res Function(Payment) _then;

/// Create a copy of Payment
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? bookingId = null,Object? status = null,Object? amount = null,Object? refundedAmount = null,Object? currency = null,Object? method = freezed,Object? failedAttempts = null,Object? checkout = freezed,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,bookingId: null == bookingId ? _self.bookingId : bookingId // ignore: cast_nullable_to_non_nullable
as String,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as PaymentStatus,amount: null == amount ? _self.amount : amount // ignore: cast_nullable_to_non_nullable
as int,refundedAmount: null == refundedAmount ? _self.refundedAmount : refundedAmount // ignore: cast_nullable_to_non_nullable
as int,currency: null == currency ? _self.currency : currency // ignore: cast_nullable_to_non_nullable
as String,method: freezed == method ? _self.method : method // ignore: cast_nullable_to_non_nullable
as String?,failedAttempts: null == failedAttempts ? _self.failedAttempts : failedAttempts // ignore: cast_nullable_to_non_nullable
as int,checkout: freezed == checkout ? _self.checkout : checkout // ignore: cast_nullable_to_non_nullable
as CheckoutOptions?,
  ));
}
/// Create a copy of Payment
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$CheckoutOptionsCopyWith<$Res>? get checkout {
    if (_self.checkout == null) {
    return null;
  }

  return $CheckoutOptionsCopyWith<$Res>(_self.checkout!, (value) {
    return _then(_self.copyWith(checkout: value));
  });
}
}


/// Adds pattern-matching-related methods to [Payment].
extension PaymentPatterns on Payment {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Payment value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Payment() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Payment value)  $default,){
final _that = this;
switch (_that) {
case _Payment():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Payment value)?  $default,){
final _that = this;
switch (_that) {
case _Payment() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String bookingId, @JsonKey(unknownEnumValue: PaymentStatus.unknown)  PaymentStatus status,  int amount,  int refundedAmount,  String currency,  String? method,  int failedAttempts,  CheckoutOptions? checkout)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Payment() when $default != null:
return $default(_that.id,_that.bookingId,_that.status,_that.amount,_that.refundedAmount,_that.currency,_that.method,_that.failedAttempts,_that.checkout);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String bookingId, @JsonKey(unknownEnumValue: PaymentStatus.unknown)  PaymentStatus status,  int amount,  int refundedAmount,  String currency,  String? method,  int failedAttempts,  CheckoutOptions? checkout)  $default,) {final _that = this;
switch (_that) {
case _Payment():
return $default(_that.id,_that.bookingId,_that.status,_that.amount,_that.refundedAmount,_that.currency,_that.method,_that.failedAttempts,_that.checkout);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String bookingId, @JsonKey(unknownEnumValue: PaymentStatus.unknown)  PaymentStatus status,  int amount,  int refundedAmount,  String currency,  String? method,  int failedAttempts,  CheckoutOptions? checkout)?  $default,) {final _that = this;
switch (_that) {
case _Payment() when $default != null:
return $default(_that.id,_that.bookingId,_that.status,_that.amount,_that.refundedAmount,_that.currency,_that.method,_that.failedAttempts,_that.checkout);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _Payment implements Payment {
  const _Payment({required this.id, required this.bookingId, @JsonKey(unknownEnumValue: PaymentStatus.unknown) required this.status, required this.amount, this.refundedAmount = 0, required this.currency, this.method, this.failedAttempts = 0, this.checkout});
  factory _Payment.fromJson(Map<String, dynamic> json) => _$PaymentFromJson(json);

@override final  String id;
@override final  String bookingId;
@override@JsonKey(unknownEnumValue: PaymentStatus.unknown) final  PaymentStatus status;
@override final  int amount;
@override@JsonKey() final  int refundedAmount;
@override final  String currency;
@override final  String? method;
@override@JsonKey() final  int failedAttempts;
@override final  CheckoutOptions? checkout;

/// Create a copy of Payment
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$PaymentCopyWith<_Payment> get copyWith => __$PaymentCopyWithImpl<_Payment>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$PaymentToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _Payment&&(identical(other.id, id) || other.id == id)&&(identical(other.bookingId, bookingId) || other.bookingId == bookingId)&&(identical(other.status, status) || other.status == status)&&(identical(other.amount, amount) || other.amount == amount)&&(identical(other.refundedAmount, refundedAmount) || other.refundedAmount == refundedAmount)&&(identical(other.currency, currency) || other.currency == currency)&&(identical(other.method, method) || other.method == method)&&(identical(other.failedAttempts, failedAttempts) || other.failedAttempts == failedAttempts)&&(identical(other.checkout, checkout) || other.checkout == checkout));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,bookingId,status,amount,refundedAmount,currency,method,failedAttempts,checkout);

@override
String toString() {
  return 'Payment(id: $id, bookingId: $bookingId, status: $status, amount: $amount, refundedAmount: $refundedAmount, currency: $currency, method: $method, failedAttempts: $failedAttempts, checkout: $checkout)';
}


}

/// @nodoc
abstract mixin class _$PaymentCopyWith<$Res> implements $PaymentCopyWith<$Res> {
  factory _$PaymentCopyWith(_Payment value, $Res Function(_Payment) _then) = __$PaymentCopyWithImpl;
@override @useResult
$Res call({
 String id, String bookingId,@JsonKey(unknownEnumValue: PaymentStatus.unknown) PaymentStatus status, int amount, int refundedAmount, String currency, String? method, int failedAttempts, CheckoutOptions? checkout
});


@override $CheckoutOptionsCopyWith<$Res>? get checkout;

}
/// @nodoc
class __$PaymentCopyWithImpl<$Res>
    implements _$PaymentCopyWith<$Res> {
  __$PaymentCopyWithImpl(this._self, this._then);

  final _Payment _self;
  final $Res Function(_Payment) _then;

/// Create a copy of Payment
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? bookingId = null,Object? status = null,Object? amount = null,Object? refundedAmount = null,Object? currency = null,Object? method = freezed,Object? failedAttempts = null,Object? checkout = freezed,}) {
  return _then(_Payment(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,bookingId: null == bookingId ? _self.bookingId : bookingId // ignore: cast_nullable_to_non_nullable
as String,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as PaymentStatus,amount: null == amount ? _self.amount : amount // ignore: cast_nullable_to_non_nullable
as int,refundedAmount: null == refundedAmount ? _self.refundedAmount : refundedAmount // ignore: cast_nullable_to_non_nullable
as int,currency: null == currency ? _self.currency : currency // ignore: cast_nullable_to_non_nullable
as String,method: freezed == method ? _self.method : method // ignore: cast_nullable_to_non_nullable
as String?,failedAttempts: null == failedAttempts ? _self.failedAttempts : failedAttempts // ignore: cast_nullable_to_non_nullable
as int,checkout: freezed == checkout ? _self.checkout : checkout // ignore: cast_nullable_to_non_nullable
as CheckoutOptions?,
  ));
}

/// Create a copy of Payment
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$CheckoutOptionsCopyWith<$Res>? get checkout {
    if (_self.checkout == null) {
    return null;
  }

  return $CheckoutOptionsCopyWith<$Res>(_self.checkout!, (value) {
    return _then(_self.copyWith(checkout: value));
  });
}
}

// dart format on

// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'earnings_models.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$LedgerBalances {

 int get pending; int get available; int get inPayout; int get total;
/// Create a copy of LedgerBalances
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LedgerBalancesCopyWith<LedgerBalances> get copyWith => _$LedgerBalancesCopyWithImpl<LedgerBalances>(this as LedgerBalances, _$identity);

  /// Serializes this LedgerBalances to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is LedgerBalances&&(identical(other.pending, pending) || other.pending == pending)&&(identical(other.available, available) || other.available == available)&&(identical(other.inPayout, inPayout) || other.inPayout == inPayout)&&(identical(other.total, total) || other.total == total));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,pending,available,inPayout,total);

@override
String toString() {
  return 'LedgerBalances(pending: $pending, available: $available, inPayout: $inPayout, total: $total)';
}


}

/// @nodoc
abstract mixin class $LedgerBalancesCopyWith<$Res>  {
  factory $LedgerBalancesCopyWith(LedgerBalances value, $Res Function(LedgerBalances) _then) = _$LedgerBalancesCopyWithImpl;
@useResult
$Res call({
 int pending, int available, int inPayout, int total
});




}
/// @nodoc
class _$LedgerBalancesCopyWithImpl<$Res>
    implements $LedgerBalancesCopyWith<$Res> {
  _$LedgerBalancesCopyWithImpl(this._self, this._then);

  final LedgerBalances _self;
  final $Res Function(LedgerBalances) _then;

/// Create a copy of LedgerBalances
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? pending = null,Object? available = null,Object? inPayout = null,Object? total = null,}) {
  return _then(_self.copyWith(
pending: null == pending ? _self.pending : pending // ignore: cast_nullable_to_non_nullable
as int,available: null == available ? _self.available : available // ignore: cast_nullable_to_non_nullable
as int,inPayout: null == inPayout ? _self.inPayout : inPayout // ignore: cast_nullable_to_non_nullable
as int,total: null == total ? _self.total : total // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}


/// Adds pattern-matching-related methods to [LedgerBalances].
extension LedgerBalancesPatterns on LedgerBalances {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _LedgerBalances value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _LedgerBalances() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _LedgerBalances value)  $default,){
final _that = this;
switch (_that) {
case _LedgerBalances():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _LedgerBalances value)?  $default,){
final _that = this;
switch (_that) {
case _LedgerBalances() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int pending,  int available,  int inPayout,  int total)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _LedgerBalances() when $default != null:
return $default(_that.pending,_that.available,_that.inPayout,_that.total);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int pending,  int available,  int inPayout,  int total)  $default,) {final _that = this;
switch (_that) {
case _LedgerBalances():
return $default(_that.pending,_that.available,_that.inPayout,_that.total);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int pending,  int available,  int inPayout,  int total)?  $default,) {final _that = this;
switch (_that) {
case _LedgerBalances() when $default != null:
return $default(_that.pending,_that.available,_that.inPayout,_that.total);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _LedgerBalances implements LedgerBalances {
  const _LedgerBalances({this.pending = 0, this.available = 0, this.inPayout = 0, this.total = 0});
  factory _LedgerBalances.fromJson(Map<String, dynamic> json) => _$LedgerBalancesFromJson(json);

@override@JsonKey() final  int pending;
@override@JsonKey() final  int available;
@override@JsonKey() final  int inPayout;
@override@JsonKey() final  int total;

/// Create a copy of LedgerBalances
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$LedgerBalancesCopyWith<_LedgerBalances> get copyWith => __$LedgerBalancesCopyWithImpl<_LedgerBalances>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$LedgerBalancesToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _LedgerBalances&&(identical(other.pending, pending) || other.pending == pending)&&(identical(other.available, available) || other.available == available)&&(identical(other.inPayout, inPayout) || other.inPayout == inPayout)&&(identical(other.total, total) || other.total == total));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,pending,available,inPayout,total);

@override
String toString() {
  return 'LedgerBalances(pending: $pending, available: $available, inPayout: $inPayout, total: $total)';
}


}

/// @nodoc
abstract mixin class _$LedgerBalancesCopyWith<$Res> implements $LedgerBalancesCopyWith<$Res> {
  factory _$LedgerBalancesCopyWith(_LedgerBalances value, $Res Function(_LedgerBalances) _then) = __$LedgerBalancesCopyWithImpl;
@override @useResult
$Res call({
 int pending, int available, int inPayout, int total
});




}
/// @nodoc
class __$LedgerBalancesCopyWithImpl<$Res>
    implements _$LedgerBalancesCopyWith<$Res> {
  __$LedgerBalancesCopyWithImpl(this._self, this._then);

  final _LedgerBalances _self;
  final $Res Function(_LedgerBalances) _then;

/// Create a copy of LedgerBalances
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? pending = null,Object? available = null,Object? inPayout = null,Object? total = null,}) {
  return _then(_LedgerBalances(
pending: null == pending ? _self.pending : pending // ignore: cast_nullable_to_non_nullable
as int,available: null == available ? _self.available : available // ignore: cast_nullable_to_non_nullable
as int,inPayout: null == inPayout ? _self.inPayout : inPayout // ignore: cast_nullable_to_non_nullable
as int,total: null == total ? _self.total : total // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}


/// @nodoc
mixin _$LedgerTotals {

 int get bookingAmount; int get platformFees; int get refunds; int get adjustments; int get net; String? get from; String? get to;
/// Create a copy of LedgerTotals
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LedgerTotalsCopyWith<LedgerTotals> get copyWith => _$LedgerTotalsCopyWithImpl<LedgerTotals>(this as LedgerTotals, _$identity);

  /// Serializes this LedgerTotals to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is LedgerTotals&&(identical(other.bookingAmount, bookingAmount) || other.bookingAmount == bookingAmount)&&(identical(other.platformFees, platformFees) || other.platformFees == platformFees)&&(identical(other.refunds, refunds) || other.refunds == refunds)&&(identical(other.adjustments, adjustments) || other.adjustments == adjustments)&&(identical(other.net, net) || other.net == net)&&(identical(other.from, from) || other.from == from)&&(identical(other.to, to) || other.to == to));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,bookingAmount,platformFees,refunds,adjustments,net,from,to);

@override
String toString() {
  return 'LedgerTotals(bookingAmount: $bookingAmount, platformFees: $platformFees, refunds: $refunds, adjustments: $adjustments, net: $net, from: $from, to: $to)';
}


}

/// @nodoc
abstract mixin class $LedgerTotalsCopyWith<$Res>  {
  factory $LedgerTotalsCopyWith(LedgerTotals value, $Res Function(LedgerTotals) _then) = _$LedgerTotalsCopyWithImpl;
@useResult
$Res call({
 int bookingAmount, int platformFees, int refunds, int adjustments, int net, String? from, String? to
});




}
/// @nodoc
class _$LedgerTotalsCopyWithImpl<$Res>
    implements $LedgerTotalsCopyWith<$Res> {
  _$LedgerTotalsCopyWithImpl(this._self, this._then);

  final LedgerTotals _self;
  final $Res Function(LedgerTotals) _then;

/// Create a copy of LedgerTotals
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? bookingAmount = null,Object? platformFees = null,Object? refunds = null,Object? adjustments = null,Object? net = null,Object? from = freezed,Object? to = freezed,}) {
  return _then(_self.copyWith(
bookingAmount: null == bookingAmount ? _self.bookingAmount : bookingAmount // ignore: cast_nullable_to_non_nullable
as int,platformFees: null == platformFees ? _self.platformFees : platformFees // ignore: cast_nullable_to_non_nullable
as int,refunds: null == refunds ? _self.refunds : refunds // ignore: cast_nullable_to_non_nullable
as int,adjustments: null == adjustments ? _self.adjustments : adjustments // ignore: cast_nullable_to_non_nullable
as int,net: null == net ? _self.net : net // ignore: cast_nullable_to_non_nullable
as int,from: freezed == from ? _self.from : from // ignore: cast_nullable_to_non_nullable
as String?,to: freezed == to ? _self.to : to // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [LedgerTotals].
extension LedgerTotalsPatterns on LedgerTotals {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _LedgerTotals value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _LedgerTotals() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _LedgerTotals value)  $default,){
final _that = this;
switch (_that) {
case _LedgerTotals():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _LedgerTotals value)?  $default,){
final _that = this;
switch (_that) {
case _LedgerTotals() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int bookingAmount,  int platformFees,  int refunds,  int adjustments,  int net,  String? from,  String? to)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _LedgerTotals() when $default != null:
return $default(_that.bookingAmount,_that.platformFees,_that.refunds,_that.adjustments,_that.net,_that.from,_that.to);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int bookingAmount,  int platformFees,  int refunds,  int adjustments,  int net,  String? from,  String? to)  $default,) {final _that = this;
switch (_that) {
case _LedgerTotals():
return $default(_that.bookingAmount,_that.platformFees,_that.refunds,_that.adjustments,_that.net,_that.from,_that.to);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int bookingAmount,  int platformFees,  int refunds,  int adjustments,  int net,  String? from,  String? to)?  $default,) {final _that = this;
switch (_that) {
case _LedgerTotals() when $default != null:
return $default(_that.bookingAmount,_that.platformFees,_that.refunds,_that.adjustments,_that.net,_that.from,_that.to);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _LedgerTotals implements LedgerTotals {
  const _LedgerTotals({this.bookingAmount = 0, this.platformFees = 0, this.refunds = 0, this.adjustments = 0, this.net = 0, this.from, this.to});
  factory _LedgerTotals.fromJson(Map<String, dynamic> json) => _$LedgerTotalsFromJson(json);

@override@JsonKey() final  int bookingAmount;
@override@JsonKey() final  int platformFees;
@override@JsonKey() final  int refunds;
@override@JsonKey() final  int adjustments;
@override@JsonKey() final  int net;
@override final  String? from;
@override final  String? to;

/// Create a copy of LedgerTotals
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$LedgerTotalsCopyWith<_LedgerTotals> get copyWith => __$LedgerTotalsCopyWithImpl<_LedgerTotals>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$LedgerTotalsToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _LedgerTotals&&(identical(other.bookingAmount, bookingAmount) || other.bookingAmount == bookingAmount)&&(identical(other.platformFees, platformFees) || other.platformFees == platformFees)&&(identical(other.refunds, refunds) || other.refunds == refunds)&&(identical(other.adjustments, adjustments) || other.adjustments == adjustments)&&(identical(other.net, net) || other.net == net)&&(identical(other.from, from) || other.from == from)&&(identical(other.to, to) || other.to == to));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,bookingAmount,platformFees,refunds,adjustments,net,from,to);

@override
String toString() {
  return 'LedgerTotals(bookingAmount: $bookingAmount, platformFees: $platformFees, refunds: $refunds, adjustments: $adjustments, net: $net, from: $from, to: $to)';
}


}

/// @nodoc
abstract mixin class _$LedgerTotalsCopyWith<$Res> implements $LedgerTotalsCopyWith<$Res> {
  factory _$LedgerTotalsCopyWith(_LedgerTotals value, $Res Function(_LedgerTotals) _then) = __$LedgerTotalsCopyWithImpl;
@override @useResult
$Res call({
 int bookingAmount, int platformFees, int refunds, int adjustments, int net, String? from, String? to
});




}
/// @nodoc
class __$LedgerTotalsCopyWithImpl<$Res>
    implements _$LedgerTotalsCopyWith<$Res> {
  __$LedgerTotalsCopyWithImpl(this._self, this._then);

  final _LedgerTotals _self;
  final $Res Function(_LedgerTotals) _then;

/// Create a copy of LedgerTotals
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? bookingAmount = null,Object? platformFees = null,Object? refunds = null,Object? adjustments = null,Object? net = null,Object? from = freezed,Object? to = freezed,}) {
  return _then(_LedgerTotals(
bookingAmount: null == bookingAmount ? _self.bookingAmount : bookingAmount // ignore: cast_nullable_to_non_nullable
as int,platformFees: null == platformFees ? _self.platformFees : platformFees // ignore: cast_nullable_to_non_nullable
as int,refunds: null == refunds ? _self.refunds : refunds // ignore: cast_nullable_to_non_nullable
as int,adjustments: null == adjustments ? _self.adjustments : adjustments // ignore: cast_nullable_to_non_nullable
as int,net: null == net ? _self.net : net // ignore: cast_nullable_to_non_nullable
as int,from: freezed == from ? _self.from : from // ignore: cast_nullable_to_non_nullable
as String?,to: freezed == to ? _self.to : to // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}


/// @nodoc
mixin _$EarningsDashboard {

 String get currency; LedgerBalances get balances; int get paidOut; LedgerTotals get period; LedgerTotals get lifetime; int get releaseAfterDays;
/// Create a copy of EarningsDashboard
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$EarningsDashboardCopyWith<EarningsDashboard> get copyWith => _$EarningsDashboardCopyWithImpl<EarningsDashboard>(this as EarningsDashboard, _$identity);

  /// Serializes this EarningsDashboard to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is EarningsDashboard&&(identical(other.currency, currency) || other.currency == currency)&&(identical(other.balances, balances) || other.balances == balances)&&(identical(other.paidOut, paidOut) || other.paidOut == paidOut)&&(identical(other.period, period) || other.period == period)&&(identical(other.lifetime, lifetime) || other.lifetime == lifetime)&&(identical(other.releaseAfterDays, releaseAfterDays) || other.releaseAfterDays == releaseAfterDays));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,currency,balances,paidOut,period,lifetime,releaseAfterDays);

@override
String toString() {
  return 'EarningsDashboard(currency: $currency, balances: $balances, paidOut: $paidOut, period: $period, lifetime: $lifetime, releaseAfterDays: $releaseAfterDays)';
}


}

/// @nodoc
abstract mixin class $EarningsDashboardCopyWith<$Res>  {
  factory $EarningsDashboardCopyWith(EarningsDashboard value, $Res Function(EarningsDashboard) _then) = _$EarningsDashboardCopyWithImpl;
@useResult
$Res call({
 String currency, LedgerBalances balances, int paidOut, LedgerTotals period, LedgerTotals lifetime, int releaseAfterDays
});


$LedgerBalancesCopyWith<$Res> get balances;$LedgerTotalsCopyWith<$Res> get period;$LedgerTotalsCopyWith<$Res> get lifetime;

}
/// @nodoc
class _$EarningsDashboardCopyWithImpl<$Res>
    implements $EarningsDashboardCopyWith<$Res> {
  _$EarningsDashboardCopyWithImpl(this._self, this._then);

  final EarningsDashboard _self;
  final $Res Function(EarningsDashboard) _then;

/// Create a copy of EarningsDashboard
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? currency = null,Object? balances = null,Object? paidOut = null,Object? period = null,Object? lifetime = null,Object? releaseAfterDays = null,}) {
  return _then(_self.copyWith(
currency: null == currency ? _self.currency : currency // ignore: cast_nullable_to_non_nullable
as String,balances: null == balances ? _self.balances : balances // ignore: cast_nullable_to_non_nullable
as LedgerBalances,paidOut: null == paidOut ? _self.paidOut : paidOut // ignore: cast_nullable_to_non_nullable
as int,period: null == period ? _self.period : period // ignore: cast_nullable_to_non_nullable
as LedgerTotals,lifetime: null == lifetime ? _self.lifetime : lifetime // ignore: cast_nullable_to_non_nullable
as LedgerTotals,releaseAfterDays: null == releaseAfterDays ? _self.releaseAfterDays : releaseAfterDays // ignore: cast_nullable_to_non_nullable
as int,
  ));
}
/// Create a copy of EarningsDashboard
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$LedgerBalancesCopyWith<$Res> get balances {
  
  return $LedgerBalancesCopyWith<$Res>(_self.balances, (value) {
    return _then(_self.copyWith(balances: value));
  });
}/// Create a copy of EarningsDashboard
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$LedgerTotalsCopyWith<$Res> get period {
  
  return $LedgerTotalsCopyWith<$Res>(_self.period, (value) {
    return _then(_self.copyWith(period: value));
  });
}/// Create a copy of EarningsDashboard
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$LedgerTotalsCopyWith<$Res> get lifetime {
  
  return $LedgerTotalsCopyWith<$Res>(_self.lifetime, (value) {
    return _then(_self.copyWith(lifetime: value));
  });
}
}


/// Adds pattern-matching-related methods to [EarningsDashboard].
extension EarningsDashboardPatterns on EarningsDashboard {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _EarningsDashboard value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _EarningsDashboard() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _EarningsDashboard value)  $default,){
final _that = this;
switch (_that) {
case _EarningsDashboard():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _EarningsDashboard value)?  $default,){
final _that = this;
switch (_that) {
case _EarningsDashboard() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String currency,  LedgerBalances balances,  int paidOut,  LedgerTotals period,  LedgerTotals lifetime,  int releaseAfterDays)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _EarningsDashboard() when $default != null:
return $default(_that.currency,_that.balances,_that.paidOut,_that.period,_that.lifetime,_that.releaseAfterDays);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String currency,  LedgerBalances balances,  int paidOut,  LedgerTotals period,  LedgerTotals lifetime,  int releaseAfterDays)  $default,) {final _that = this;
switch (_that) {
case _EarningsDashboard():
return $default(_that.currency,_that.balances,_that.paidOut,_that.period,_that.lifetime,_that.releaseAfterDays);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String currency,  LedgerBalances balances,  int paidOut,  LedgerTotals period,  LedgerTotals lifetime,  int releaseAfterDays)?  $default,) {final _that = this;
switch (_that) {
case _EarningsDashboard() when $default != null:
return $default(_that.currency,_that.balances,_that.paidOut,_that.period,_that.lifetime,_that.releaseAfterDays);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _EarningsDashboard implements EarningsDashboard {
  const _EarningsDashboard({this.currency = 'INR', this.balances = const LedgerBalances(), this.paidOut = 0, this.period = const LedgerTotals(), this.lifetime = const LedgerTotals(), this.releaseAfterDays = 7});
  factory _EarningsDashboard.fromJson(Map<String, dynamic> json) => _$EarningsDashboardFromJson(json);

@override@JsonKey() final  String currency;
@override@JsonKey() final  LedgerBalances balances;
@override@JsonKey() final  int paidOut;
@override@JsonKey() final  LedgerTotals period;
@override@JsonKey() final  LedgerTotals lifetime;
@override@JsonKey() final  int releaseAfterDays;

/// Create a copy of EarningsDashboard
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$EarningsDashboardCopyWith<_EarningsDashboard> get copyWith => __$EarningsDashboardCopyWithImpl<_EarningsDashboard>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$EarningsDashboardToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _EarningsDashboard&&(identical(other.currency, currency) || other.currency == currency)&&(identical(other.balances, balances) || other.balances == balances)&&(identical(other.paidOut, paidOut) || other.paidOut == paidOut)&&(identical(other.period, period) || other.period == period)&&(identical(other.lifetime, lifetime) || other.lifetime == lifetime)&&(identical(other.releaseAfterDays, releaseAfterDays) || other.releaseAfterDays == releaseAfterDays));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,currency,balances,paidOut,period,lifetime,releaseAfterDays);

@override
String toString() {
  return 'EarningsDashboard(currency: $currency, balances: $balances, paidOut: $paidOut, period: $period, lifetime: $lifetime, releaseAfterDays: $releaseAfterDays)';
}


}

/// @nodoc
abstract mixin class _$EarningsDashboardCopyWith<$Res> implements $EarningsDashboardCopyWith<$Res> {
  factory _$EarningsDashboardCopyWith(_EarningsDashboard value, $Res Function(_EarningsDashboard) _then) = __$EarningsDashboardCopyWithImpl;
@override @useResult
$Res call({
 String currency, LedgerBalances balances, int paidOut, LedgerTotals period, LedgerTotals lifetime, int releaseAfterDays
});


@override $LedgerBalancesCopyWith<$Res> get balances;@override $LedgerTotalsCopyWith<$Res> get period;@override $LedgerTotalsCopyWith<$Res> get lifetime;

}
/// @nodoc
class __$EarningsDashboardCopyWithImpl<$Res>
    implements _$EarningsDashboardCopyWith<$Res> {
  __$EarningsDashboardCopyWithImpl(this._self, this._then);

  final _EarningsDashboard _self;
  final $Res Function(_EarningsDashboard) _then;

/// Create a copy of EarningsDashboard
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? currency = null,Object? balances = null,Object? paidOut = null,Object? period = null,Object? lifetime = null,Object? releaseAfterDays = null,}) {
  return _then(_EarningsDashboard(
currency: null == currency ? _self.currency : currency // ignore: cast_nullable_to_non_nullable
as String,balances: null == balances ? _self.balances : balances // ignore: cast_nullable_to_non_nullable
as LedgerBalances,paidOut: null == paidOut ? _self.paidOut : paidOut // ignore: cast_nullable_to_non_nullable
as int,period: null == period ? _self.period : period // ignore: cast_nullable_to_non_nullable
as LedgerTotals,lifetime: null == lifetime ? _self.lifetime : lifetime // ignore: cast_nullable_to_non_nullable
as LedgerTotals,releaseAfterDays: null == releaseAfterDays ? _self.releaseAfterDays : releaseAfterDays // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

/// Create a copy of EarningsDashboard
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$LedgerBalancesCopyWith<$Res> get balances {
  
  return $LedgerBalancesCopyWith<$Res>(_self.balances, (value) {
    return _then(_self.copyWith(balances: value));
  });
}/// Create a copy of EarningsDashboard
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$LedgerTotalsCopyWith<$Res> get period {
  
  return $LedgerTotalsCopyWith<$Res>(_self.period, (value) {
    return _then(_self.copyWith(period: value));
  });
}/// Create a copy of EarningsDashboard
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$LedgerTotalsCopyWith<$Res> get lifetime {
  
  return $LedgerTotalsCopyWith<$Res>(_self.lifetime, (value) {
    return _then(_self.copyWith(lifetime: value));
  });
}
}


/// @nodoc
mixin _$LedgerTransaction {

 String get id;@JsonKey(unknownEnumValue: TransactionType.unknown) TransactionType get type; int get amount; String? get bookingId; String? get bookingReference; String? get payoutId; String? get description; DateTime get createdAt;
/// Create a copy of LedgerTransaction
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LedgerTransactionCopyWith<LedgerTransaction> get copyWith => _$LedgerTransactionCopyWithImpl<LedgerTransaction>(this as LedgerTransaction, _$identity);

  /// Serializes this LedgerTransaction to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is LedgerTransaction&&(identical(other.id, id) || other.id == id)&&(identical(other.type, type) || other.type == type)&&(identical(other.amount, amount) || other.amount == amount)&&(identical(other.bookingId, bookingId) || other.bookingId == bookingId)&&(identical(other.bookingReference, bookingReference) || other.bookingReference == bookingReference)&&(identical(other.payoutId, payoutId) || other.payoutId == payoutId)&&(identical(other.description, description) || other.description == description)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,type,amount,bookingId,bookingReference,payoutId,description,createdAt);

@override
String toString() {
  return 'LedgerTransaction(id: $id, type: $type, amount: $amount, bookingId: $bookingId, bookingReference: $bookingReference, payoutId: $payoutId, description: $description, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class $LedgerTransactionCopyWith<$Res>  {
  factory $LedgerTransactionCopyWith(LedgerTransaction value, $Res Function(LedgerTransaction) _then) = _$LedgerTransactionCopyWithImpl;
@useResult
$Res call({
 String id,@JsonKey(unknownEnumValue: TransactionType.unknown) TransactionType type, int amount, String? bookingId, String? bookingReference, String? payoutId, String? description, DateTime createdAt
});




}
/// @nodoc
class _$LedgerTransactionCopyWithImpl<$Res>
    implements $LedgerTransactionCopyWith<$Res> {
  _$LedgerTransactionCopyWithImpl(this._self, this._then);

  final LedgerTransaction _self;
  final $Res Function(LedgerTransaction) _then;

/// Create a copy of LedgerTransaction
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? type = null,Object? amount = null,Object? bookingId = freezed,Object? bookingReference = freezed,Object? payoutId = freezed,Object? description = freezed,Object? createdAt = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,type: null == type ? _self.type : type // ignore: cast_nullable_to_non_nullable
as TransactionType,amount: null == amount ? _self.amount : amount // ignore: cast_nullable_to_non_nullable
as int,bookingId: freezed == bookingId ? _self.bookingId : bookingId // ignore: cast_nullable_to_non_nullable
as String?,bookingReference: freezed == bookingReference ? _self.bookingReference : bookingReference // ignore: cast_nullable_to_non_nullable
as String?,payoutId: freezed == payoutId ? _self.payoutId : payoutId // ignore: cast_nullable_to_non_nullable
as String?,description: freezed == description ? _self.description : description // ignore: cast_nullable_to_non_nullable
as String?,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}

}


/// Adds pattern-matching-related methods to [LedgerTransaction].
extension LedgerTransactionPatterns on LedgerTransaction {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _LedgerTransaction value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _LedgerTransaction() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _LedgerTransaction value)  $default,){
final _that = this;
switch (_that) {
case _LedgerTransaction():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _LedgerTransaction value)?  $default,){
final _that = this;
switch (_that) {
case _LedgerTransaction() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id, @JsonKey(unknownEnumValue: TransactionType.unknown)  TransactionType type,  int amount,  String? bookingId,  String? bookingReference,  String? payoutId,  String? description,  DateTime createdAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _LedgerTransaction() when $default != null:
return $default(_that.id,_that.type,_that.amount,_that.bookingId,_that.bookingReference,_that.payoutId,_that.description,_that.createdAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id, @JsonKey(unknownEnumValue: TransactionType.unknown)  TransactionType type,  int amount,  String? bookingId,  String? bookingReference,  String? payoutId,  String? description,  DateTime createdAt)  $default,) {final _that = this;
switch (_that) {
case _LedgerTransaction():
return $default(_that.id,_that.type,_that.amount,_that.bookingId,_that.bookingReference,_that.payoutId,_that.description,_that.createdAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id, @JsonKey(unknownEnumValue: TransactionType.unknown)  TransactionType type,  int amount,  String? bookingId,  String? bookingReference,  String? payoutId,  String? description,  DateTime createdAt)?  $default,) {final _that = this;
switch (_that) {
case _LedgerTransaction() when $default != null:
return $default(_that.id,_that.type,_that.amount,_that.bookingId,_that.bookingReference,_that.payoutId,_that.description,_that.createdAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _LedgerTransaction implements LedgerTransaction {
  const _LedgerTransaction({required this.id, @JsonKey(unknownEnumValue: TransactionType.unknown) required this.type, required this.amount, this.bookingId, this.bookingReference, this.payoutId, this.description, required this.createdAt});
  factory _LedgerTransaction.fromJson(Map<String, dynamic> json) => _$LedgerTransactionFromJson(json);

@override final  String id;
@override@JsonKey(unknownEnumValue: TransactionType.unknown) final  TransactionType type;
@override final  int amount;
@override final  String? bookingId;
@override final  String? bookingReference;
@override final  String? payoutId;
@override final  String? description;
@override final  DateTime createdAt;

/// Create a copy of LedgerTransaction
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$LedgerTransactionCopyWith<_LedgerTransaction> get copyWith => __$LedgerTransactionCopyWithImpl<_LedgerTransaction>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$LedgerTransactionToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _LedgerTransaction&&(identical(other.id, id) || other.id == id)&&(identical(other.type, type) || other.type == type)&&(identical(other.amount, amount) || other.amount == amount)&&(identical(other.bookingId, bookingId) || other.bookingId == bookingId)&&(identical(other.bookingReference, bookingReference) || other.bookingReference == bookingReference)&&(identical(other.payoutId, payoutId) || other.payoutId == payoutId)&&(identical(other.description, description) || other.description == description)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,type,amount,bookingId,bookingReference,payoutId,description,createdAt);

@override
String toString() {
  return 'LedgerTransaction(id: $id, type: $type, amount: $amount, bookingId: $bookingId, bookingReference: $bookingReference, payoutId: $payoutId, description: $description, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class _$LedgerTransactionCopyWith<$Res> implements $LedgerTransactionCopyWith<$Res> {
  factory _$LedgerTransactionCopyWith(_LedgerTransaction value, $Res Function(_LedgerTransaction) _then) = __$LedgerTransactionCopyWithImpl;
@override @useResult
$Res call({
 String id,@JsonKey(unknownEnumValue: TransactionType.unknown) TransactionType type, int amount, String? bookingId, String? bookingReference, String? payoutId, String? description, DateTime createdAt
});




}
/// @nodoc
class __$LedgerTransactionCopyWithImpl<$Res>
    implements _$LedgerTransactionCopyWith<$Res> {
  __$LedgerTransactionCopyWithImpl(this._self, this._then);

  final _LedgerTransaction _self;
  final $Res Function(_LedgerTransaction) _then;

/// Create a copy of LedgerTransaction
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? type = null,Object? amount = null,Object? bookingId = freezed,Object? bookingReference = freezed,Object? payoutId = freezed,Object? description = freezed,Object? createdAt = null,}) {
  return _then(_LedgerTransaction(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,type: null == type ? _self.type : type // ignore: cast_nullable_to_non_nullable
as TransactionType,amount: null == amount ? _self.amount : amount // ignore: cast_nullable_to_non_nullable
as int,bookingId: freezed == bookingId ? _self.bookingId : bookingId // ignore: cast_nullable_to_non_nullable
as String?,bookingReference: freezed == bookingReference ? _self.bookingReference : bookingReference // ignore: cast_nullable_to_non_nullable
as String?,payoutId: freezed == payoutId ? _self.payoutId : payoutId // ignore: cast_nullable_to_non_nullable
as String?,description: freezed == description ? _self.description : description // ignore: cast_nullable_to_non_nullable
as String?,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}


}


/// @nodoc
mixin _$LawyerPayout {

 String get id; int get amount; String get currency;@JsonKey(unknownEnumValue: PayoutStatus.unknown) PayoutStatus get status; String? get utr; String? get failureReason; DateTime get createdAt; DateTime? get processingAt; DateTime? get paidAt; DateTime? get failedAt; DateTime? get reversedAt;
/// Create a copy of LawyerPayout
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LawyerPayoutCopyWith<LawyerPayout> get copyWith => _$LawyerPayoutCopyWithImpl<LawyerPayout>(this as LawyerPayout, _$identity);

  /// Serializes this LawyerPayout to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is LawyerPayout&&(identical(other.id, id) || other.id == id)&&(identical(other.amount, amount) || other.amount == amount)&&(identical(other.currency, currency) || other.currency == currency)&&(identical(other.status, status) || other.status == status)&&(identical(other.utr, utr) || other.utr == utr)&&(identical(other.failureReason, failureReason) || other.failureReason == failureReason)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.processingAt, processingAt) || other.processingAt == processingAt)&&(identical(other.paidAt, paidAt) || other.paidAt == paidAt)&&(identical(other.failedAt, failedAt) || other.failedAt == failedAt)&&(identical(other.reversedAt, reversedAt) || other.reversedAt == reversedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,amount,currency,status,utr,failureReason,createdAt,processingAt,paidAt,failedAt,reversedAt);

@override
String toString() {
  return 'LawyerPayout(id: $id, amount: $amount, currency: $currency, status: $status, utr: $utr, failureReason: $failureReason, createdAt: $createdAt, processingAt: $processingAt, paidAt: $paidAt, failedAt: $failedAt, reversedAt: $reversedAt)';
}


}

/// @nodoc
abstract mixin class $LawyerPayoutCopyWith<$Res>  {
  factory $LawyerPayoutCopyWith(LawyerPayout value, $Res Function(LawyerPayout) _then) = _$LawyerPayoutCopyWithImpl;
@useResult
$Res call({
 String id, int amount, String currency,@JsonKey(unknownEnumValue: PayoutStatus.unknown) PayoutStatus status, String? utr, String? failureReason, DateTime createdAt, DateTime? processingAt, DateTime? paidAt, DateTime? failedAt, DateTime? reversedAt
});




}
/// @nodoc
class _$LawyerPayoutCopyWithImpl<$Res>
    implements $LawyerPayoutCopyWith<$Res> {
  _$LawyerPayoutCopyWithImpl(this._self, this._then);

  final LawyerPayout _self;
  final $Res Function(LawyerPayout) _then;

/// Create a copy of LawyerPayout
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? amount = null,Object? currency = null,Object? status = null,Object? utr = freezed,Object? failureReason = freezed,Object? createdAt = null,Object? processingAt = freezed,Object? paidAt = freezed,Object? failedAt = freezed,Object? reversedAt = freezed,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,amount: null == amount ? _self.amount : amount // ignore: cast_nullable_to_non_nullable
as int,currency: null == currency ? _self.currency : currency // ignore: cast_nullable_to_non_nullable
as String,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as PayoutStatus,utr: freezed == utr ? _self.utr : utr // ignore: cast_nullable_to_non_nullable
as String?,failureReason: freezed == failureReason ? _self.failureReason : failureReason // ignore: cast_nullable_to_non_nullable
as String?,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,processingAt: freezed == processingAt ? _self.processingAt : processingAt // ignore: cast_nullable_to_non_nullable
as DateTime?,paidAt: freezed == paidAt ? _self.paidAt : paidAt // ignore: cast_nullable_to_non_nullable
as DateTime?,failedAt: freezed == failedAt ? _self.failedAt : failedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,reversedAt: freezed == reversedAt ? _self.reversedAt : reversedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}

}


/// Adds pattern-matching-related methods to [LawyerPayout].
extension LawyerPayoutPatterns on LawyerPayout {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _LawyerPayout value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _LawyerPayout() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _LawyerPayout value)  $default,){
final _that = this;
switch (_that) {
case _LawyerPayout():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _LawyerPayout value)?  $default,){
final _that = this;
switch (_that) {
case _LawyerPayout() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  int amount,  String currency, @JsonKey(unknownEnumValue: PayoutStatus.unknown)  PayoutStatus status,  String? utr,  String? failureReason,  DateTime createdAt,  DateTime? processingAt,  DateTime? paidAt,  DateTime? failedAt,  DateTime? reversedAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _LawyerPayout() when $default != null:
return $default(_that.id,_that.amount,_that.currency,_that.status,_that.utr,_that.failureReason,_that.createdAt,_that.processingAt,_that.paidAt,_that.failedAt,_that.reversedAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  int amount,  String currency, @JsonKey(unknownEnumValue: PayoutStatus.unknown)  PayoutStatus status,  String? utr,  String? failureReason,  DateTime createdAt,  DateTime? processingAt,  DateTime? paidAt,  DateTime? failedAt,  DateTime? reversedAt)  $default,) {final _that = this;
switch (_that) {
case _LawyerPayout():
return $default(_that.id,_that.amount,_that.currency,_that.status,_that.utr,_that.failureReason,_that.createdAt,_that.processingAt,_that.paidAt,_that.failedAt,_that.reversedAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  int amount,  String currency, @JsonKey(unknownEnumValue: PayoutStatus.unknown)  PayoutStatus status,  String? utr,  String? failureReason,  DateTime createdAt,  DateTime? processingAt,  DateTime? paidAt,  DateTime? failedAt,  DateTime? reversedAt)?  $default,) {final _that = this;
switch (_that) {
case _LawyerPayout() when $default != null:
return $default(_that.id,_that.amount,_that.currency,_that.status,_that.utr,_that.failureReason,_that.createdAt,_that.processingAt,_that.paidAt,_that.failedAt,_that.reversedAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _LawyerPayout implements LawyerPayout {
  const _LawyerPayout({required this.id, required this.amount, this.currency = 'INR', @JsonKey(unknownEnumValue: PayoutStatus.unknown) required this.status, this.utr, this.failureReason, required this.createdAt, this.processingAt, this.paidAt, this.failedAt, this.reversedAt});
  factory _LawyerPayout.fromJson(Map<String, dynamic> json) => _$LawyerPayoutFromJson(json);

@override final  String id;
@override final  int amount;
@override@JsonKey() final  String currency;
@override@JsonKey(unknownEnumValue: PayoutStatus.unknown) final  PayoutStatus status;
@override final  String? utr;
@override final  String? failureReason;
@override final  DateTime createdAt;
@override final  DateTime? processingAt;
@override final  DateTime? paidAt;
@override final  DateTime? failedAt;
@override final  DateTime? reversedAt;

/// Create a copy of LawyerPayout
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$LawyerPayoutCopyWith<_LawyerPayout> get copyWith => __$LawyerPayoutCopyWithImpl<_LawyerPayout>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$LawyerPayoutToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _LawyerPayout&&(identical(other.id, id) || other.id == id)&&(identical(other.amount, amount) || other.amount == amount)&&(identical(other.currency, currency) || other.currency == currency)&&(identical(other.status, status) || other.status == status)&&(identical(other.utr, utr) || other.utr == utr)&&(identical(other.failureReason, failureReason) || other.failureReason == failureReason)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.processingAt, processingAt) || other.processingAt == processingAt)&&(identical(other.paidAt, paidAt) || other.paidAt == paidAt)&&(identical(other.failedAt, failedAt) || other.failedAt == failedAt)&&(identical(other.reversedAt, reversedAt) || other.reversedAt == reversedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,amount,currency,status,utr,failureReason,createdAt,processingAt,paidAt,failedAt,reversedAt);

@override
String toString() {
  return 'LawyerPayout(id: $id, amount: $amount, currency: $currency, status: $status, utr: $utr, failureReason: $failureReason, createdAt: $createdAt, processingAt: $processingAt, paidAt: $paidAt, failedAt: $failedAt, reversedAt: $reversedAt)';
}


}

/// @nodoc
abstract mixin class _$LawyerPayoutCopyWith<$Res> implements $LawyerPayoutCopyWith<$Res> {
  factory _$LawyerPayoutCopyWith(_LawyerPayout value, $Res Function(_LawyerPayout) _then) = __$LawyerPayoutCopyWithImpl;
@override @useResult
$Res call({
 String id, int amount, String currency,@JsonKey(unknownEnumValue: PayoutStatus.unknown) PayoutStatus status, String? utr, String? failureReason, DateTime createdAt, DateTime? processingAt, DateTime? paidAt, DateTime? failedAt, DateTime? reversedAt
});




}
/// @nodoc
class __$LawyerPayoutCopyWithImpl<$Res>
    implements _$LawyerPayoutCopyWith<$Res> {
  __$LawyerPayoutCopyWithImpl(this._self, this._then);

  final _LawyerPayout _self;
  final $Res Function(_LawyerPayout) _then;

/// Create a copy of LawyerPayout
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? amount = null,Object? currency = null,Object? status = null,Object? utr = freezed,Object? failureReason = freezed,Object? createdAt = null,Object? processingAt = freezed,Object? paidAt = freezed,Object? failedAt = freezed,Object? reversedAt = freezed,}) {
  return _then(_LawyerPayout(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,amount: null == amount ? _self.amount : amount // ignore: cast_nullable_to_non_nullable
as int,currency: null == currency ? _self.currency : currency // ignore: cast_nullable_to_non_nullable
as String,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as PayoutStatus,utr: freezed == utr ? _self.utr : utr // ignore: cast_nullable_to_non_nullable
as String?,failureReason: freezed == failureReason ? _self.failureReason : failureReason // ignore: cast_nullable_to_non_nullable
as String?,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,processingAt: freezed == processingAt ? _self.processingAt : processingAt // ignore: cast_nullable_to_non_nullable
as DateTime?,paidAt: freezed == paidAt ? _self.paidAt : paidAt // ignore: cast_nullable_to_non_nullable
as DateTime?,failedAt: freezed == failedAt ? _self.failedAt : failedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,reversedAt: freezed == reversedAt ? _self.reversedAt : reversedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}

// dart format on

// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'lawyer_models.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$ClientPrice {

 int get consultationFee; int get platformFee; int get tax; int get total; String get currency;
/// Create a copy of ClientPrice
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ClientPriceCopyWith<ClientPrice> get copyWith => _$ClientPriceCopyWithImpl<ClientPrice>(this as ClientPrice, _$identity);

  /// Serializes this ClientPrice to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ClientPrice&&(identical(other.consultationFee, consultationFee) || other.consultationFee == consultationFee)&&(identical(other.platformFee, platformFee) || other.platformFee == platformFee)&&(identical(other.tax, tax) || other.tax == tax)&&(identical(other.total, total) || other.total == total)&&(identical(other.currency, currency) || other.currency == currency));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,consultationFee,platformFee,tax,total,currency);

@override
String toString() {
  return 'ClientPrice(consultationFee: $consultationFee, platformFee: $platformFee, tax: $tax, total: $total, currency: $currency)';
}


}

/// @nodoc
abstract mixin class $ClientPriceCopyWith<$Res>  {
  factory $ClientPriceCopyWith(ClientPrice value, $Res Function(ClientPrice) _then) = _$ClientPriceCopyWithImpl;
@useResult
$Res call({
 int consultationFee, int platformFee, int tax, int total, String currency
});




}
/// @nodoc
class _$ClientPriceCopyWithImpl<$Res>
    implements $ClientPriceCopyWith<$Res> {
  _$ClientPriceCopyWithImpl(this._self, this._then);

  final ClientPrice _self;
  final $Res Function(ClientPrice) _then;

/// Create a copy of ClientPrice
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? consultationFee = null,Object? platformFee = null,Object? tax = null,Object? total = null,Object? currency = null,}) {
  return _then(_self.copyWith(
consultationFee: null == consultationFee ? _self.consultationFee : consultationFee // ignore: cast_nullable_to_non_nullable
as int,platformFee: null == platformFee ? _self.platformFee : platformFee // ignore: cast_nullable_to_non_nullable
as int,tax: null == tax ? _self.tax : tax // ignore: cast_nullable_to_non_nullable
as int,total: null == total ? _self.total : total // ignore: cast_nullable_to_non_nullable
as int,currency: null == currency ? _self.currency : currency // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [ClientPrice].
extension ClientPricePatterns on ClientPrice {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ClientPrice value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ClientPrice() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ClientPrice value)  $default,){
final _that = this;
switch (_that) {
case _ClientPrice():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ClientPrice value)?  $default,){
final _that = this;
switch (_that) {
case _ClientPrice() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int consultationFee,  int platformFee,  int tax,  int total,  String currency)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ClientPrice() when $default != null:
return $default(_that.consultationFee,_that.platformFee,_that.tax,_that.total,_that.currency);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int consultationFee,  int platformFee,  int tax,  int total,  String currency)  $default,) {final _that = this;
switch (_that) {
case _ClientPrice():
return $default(_that.consultationFee,_that.platformFee,_that.tax,_that.total,_that.currency);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int consultationFee,  int platformFee,  int tax,  int total,  String currency)?  $default,) {final _that = this;
switch (_that) {
case _ClientPrice() when $default != null:
return $default(_that.consultationFee,_that.platformFee,_that.tax,_that.total,_that.currency);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _ClientPrice extends ClientPrice {
  const _ClientPrice({required this.consultationFee, required this.platformFee, required this.tax, required this.total, required this.currency}): super._();
  factory _ClientPrice.fromJson(Map<String, dynamic> json) => _$ClientPriceFromJson(json);

@override final  int consultationFee;
@override final  int platformFee;
@override final  int tax;
@override final  int total;
@override final  String currency;

/// Create a copy of ClientPrice
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ClientPriceCopyWith<_ClientPrice> get copyWith => __$ClientPriceCopyWithImpl<_ClientPrice>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ClientPriceToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _ClientPrice&&(identical(other.consultationFee, consultationFee) || other.consultationFee == consultationFee)&&(identical(other.platformFee, platformFee) || other.platformFee == platformFee)&&(identical(other.tax, tax) || other.tax == tax)&&(identical(other.total, total) || other.total == total)&&(identical(other.currency, currency) || other.currency == currency));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,consultationFee,platformFee,tax,total,currency);

@override
String toString() {
  return 'ClientPrice(consultationFee: $consultationFee, platformFee: $platformFee, tax: $tax, total: $total, currency: $currency)';
}


}

/// @nodoc
abstract mixin class _$ClientPriceCopyWith<$Res> implements $ClientPriceCopyWith<$Res> {
  factory _$ClientPriceCopyWith(_ClientPrice value, $Res Function(_ClientPrice) _then) = __$ClientPriceCopyWithImpl;
@override @useResult
$Res call({
 int consultationFee, int platformFee, int tax, int total, String currency
});




}
/// @nodoc
class __$ClientPriceCopyWithImpl<$Res>
    implements _$ClientPriceCopyWith<$Res> {
  __$ClientPriceCopyWithImpl(this._self, this._then);

  final _ClientPrice _self;
  final $Res Function(_ClientPrice) _then;

/// Create a copy of ClientPrice
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? consultationFee = null,Object? platformFee = null,Object? tax = null,Object? total = null,Object? currency = null,}) {
  return _then(_ClientPrice(
consultationFee: null == consultationFee ? _self.consultationFee : consultationFee // ignore: cast_nullable_to_non_nullable
as int,platformFee: null == platformFee ? _self.platformFee : platformFee // ignore: cast_nullable_to_non_nullable
as int,tax: null == tax ? _self.tax : tax // ignore: cast_nullable_to_non_nullable
as int,total: null == total ? _self.total : total // ignore: cast_nullable_to_non_nullable
as int,currency: null == currency ? _self.currency : currency // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}


/// @nodoc
mixin _$CategoryRef {

 String get id; String get slug; String get name;
/// Create a copy of CategoryRef
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CategoryRefCopyWith<CategoryRef> get copyWith => _$CategoryRefCopyWithImpl<CategoryRef>(this as CategoryRef, _$identity);

  /// Serializes this CategoryRef to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CategoryRef&&(identical(other.id, id) || other.id == id)&&(identical(other.slug, slug) || other.slug == slug)&&(identical(other.name, name) || other.name == name));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,slug,name);

@override
String toString() {
  return 'CategoryRef(id: $id, slug: $slug, name: $name)';
}


}

/// @nodoc
abstract mixin class $CategoryRefCopyWith<$Res>  {
  factory $CategoryRefCopyWith(CategoryRef value, $Res Function(CategoryRef) _then) = _$CategoryRefCopyWithImpl;
@useResult
$Res call({
 String id, String slug, String name
});




}
/// @nodoc
class _$CategoryRefCopyWithImpl<$Res>
    implements $CategoryRefCopyWith<$Res> {
  _$CategoryRefCopyWithImpl(this._self, this._then);

  final CategoryRef _self;
  final $Res Function(CategoryRef) _then;

/// Create a copy of CategoryRef
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? slug = null,Object? name = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,slug: null == slug ? _self.slug : slug // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [CategoryRef].
extension CategoryRefPatterns on CategoryRef {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _CategoryRef value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _CategoryRef() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _CategoryRef value)  $default,){
final _that = this;
switch (_that) {
case _CategoryRef():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _CategoryRef value)?  $default,){
final _that = this;
switch (_that) {
case _CategoryRef() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String slug,  String name)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _CategoryRef() when $default != null:
return $default(_that.id,_that.slug,_that.name);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String slug,  String name)  $default,) {final _that = this;
switch (_that) {
case _CategoryRef():
return $default(_that.id,_that.slug,_that.name);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String slug,  String name)?  $default,) {final _that = this;
switch (_that) {
case _CategoryRef() when $default != null:
return $default(_that.id,_that.slug,_that.name);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _CategoryRef implements CategoryRef {
  const _CategoryRef({required this.id, required this.slug, required this.name});
  factory _CategoryRef.fromJson(Map<String, dynamic> json) => _$CategoryRefFromJson(json);

@override final  String id;
@override final  String slug;
@override final  String name;

/// Create a copy of CategoryRef
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CategoryRefCopyWith<_CategoryRef> get copyWith => __$CategoryRefCopyWithImpl<_CategoryRef>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$CategoryRefToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _CategoryRef&&(identical(other.id, id) || other.id == id)&&(identical(other.slug, slug) || other.slug == slug)&&(identical(other.name, name) || other.name == name));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,slug,name);

@override
String toString() {
  return 'CategoryRef(id: $id, slug: $slug, name: $name)';
}


}

/// @nodoc
abstract mixin class _$CategoryRefCopyWith<$Res> implements $CategoryRefCopyWith<$Res> {
  factory _$CategoryRefCopyWith(_CategoryRef value, $Res Function(_CategoryRef) _then) = __$CategoryRefCopyWithImpl;
@override @useResult
$Res call({
 String id, String slug, String name
});




}
/// @nodoc
class __$CategoryRefCopyWithImpl<$Res>
    implements _$CategoryRefCopyWith<$Res> {
  __$CategoryRefCopyWithImpl(this._self, this._then);

  final _CategoryRef _self;
  final $Res Function(_CategoryRef) _then;

/// Create a copy of CategoryRef
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? slug = null,Object? name = null,}) {
  return _then(_CategoryRef(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,slug: null == slug ? _self.slug : slug // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}


/// @nodoc
mixin _$PracticeArea {

 CategoryRef get category; bool get isPrimary; int? get yearsExperience;
/// Create a copy of PracticeArea
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PracticeAreaCopyWith<PracticeArea> get copyWith => _$PracticeAreaCopyWithImpl<PracticeArea>(this as PracticeArea, _$identity);

  /// Serializes this PracticeArea to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is PracticeArea&&(identical(other.category, category) || other.category == category)&&(identical(other.isPrimary, isPrimary) || other.isPrimary == isPrimary)&&(identical(other.yearsExperience, yearsExperience) || other.yearsExperience == yearsExperience));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,category,isPrimary,yearsExperience);

@override
String toString() {
  return 'PracticeArea(category: $category, isPrimary: $isPrimary, yearsExperience: $yearsExperience)';
}


}

/// @nodoc
abstract mixin class $PracticeAreaCopyWith<$Res>  {
  factory $PracticeAreaCopyWith(PracticeArea value, $Res Function(PracticeArea) _then) = _$PracticeAreaCopyWithImpl;
@useResult
$Res call({
 CategoryRef category, bool isPrimary, int? yearsExperience
});


$CategoryRefCopyWith<$Res> get category;

}
/// @nodoc
class _$PracticeAreaCopyWithImpl<$Res>
    implements $PracticeAreaCopyWith<$Res> {
  _$PracticeAreaCopyWithImpl(this._self, this._then);

  final PracticeArea _self;
  final $Res Function(PracticeArea) _then;

/// Create a copy of PracticeArea
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? category = null,Object? isPrimary = null,Object? yearsExperience = freezed,}) {
  return _then(_self.copyWith(
category: null == category ? _self.category : category // ignore: cast_nullable_to_non_nullable
as CategoryRef,isPrimary: null == isPrimary ? _self.isPrimary : isPrimary // ignore: cast_nullable_to_non_nullable
as bool,yearsExperience: freezed == yearsExperience ? _self.yearsExperience : yearsExperience // ignore: cast_nullable_to_non_nullable
as int?,
  ));
}
/// Create a copy of PracticeArea
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$CategoryRefCopyWith<$Res> get category {
  
  return $CategoryRefCopyWith<$Res>(_self.category, (value) {
    return _then(_self.copyWith(category: value));
  });
}
}


/// Adds pattern-matching-related methods to [PracticeArea].
extension PracticeAreaPatterns on PracticeArea {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _PracticeArea value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _PracticeArea() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _PracticeArea value)  $default,){
final _that = this;
switch (_that) {
case _PracticeArea():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _PracticeArea value)?  $default,){
final _that = this;
switch (_that) {
case _PracticeArea() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( CategoryRef category,  bool isPrimary,  int? yearsExperience)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _PracticeArea() when $default != null:
return $default(_that.category,_that.isPrimary,_that.yearsExperience);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( CategoryRef category,  bool isPrimary,  int? yearsExperience)  $default,) {final _that = this;
switch (_that) {
case _PracticeArea():
return $default(_that.category,_that.isPrimary,_that.yearsExperience);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( CategoryRef category,  bool isPrimary,  int? yearsExperience)?  $default,) {final _that = this;
switch (_that) {
case _PracticeArea() when $default != null:
return $default(_that.category,_that.isPrimary,_that.yearsExperience);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _PracticeArea implements PracticeArea {
  const _PracticeArea({required this.category, this.isPrimary = false, this.yearsExperience});
  factory _PracticeArea.fromJson(Map<String, dynamic> json) => _$PracticeAreaFromJson(json);

@override final  CategoryRef category;
@override@JsonKey() final  bool isPrimary;
@override final  int? yearsExperience;

/// Create a copy of PracticeArea
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$PracticeAreaCopyWith<_PracticeArea> get copyWith => __$PracticeAreaCopyWithImpl<_PracticeArea>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$PracticeAreaToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _PracticeArea&&(identical(other.category, category) || other.category == category)&&(identical(other.isPrimary, isPrimary) || other.isPrimary == isPrimary)&&(identical(other.yearsExperience, yearsExperience) || other.yearsExperience == yearsExperience));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,category,isPrimary,yearsExperience);

@override
String toString() {
  return 'PracticeArea(category: $category, isPrimary: $isPrimary, yearsExperience: $yearsExperience)';
}


}

/// @nodoc
abstract mixin class _$PracticeAreaCopyWith<$Res> implements $PracticeAreaCopyWith<$Res> {
  factory _$PracticeAreaCopyWith(_PracticeArea value, $Res Function(_PracticeArea) _then) = __$PracticeAreaCopyWithImpl;
@override @useResult
$Res call({
 CategoryRef category, bool isPrimary, int? yearsExperience
});


@override $CategoryRefCopyWith<$Res> get category;

}
/// @nodoc
class __$PracticeAreaCopyWithImpl<$Res>
    implements _$PracticeAreaCopyWith<$Res> {
  __$PracticeAreaCopyWithImpl(this._self, this._then);

  final _PracticeArea _self;
  final $Res Function(_PracticeArea) _then;

/// Create a copy of PracticeArea
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? category = null,Object? isPrimary = null,Object? yearsExperience = freezed,}) {
  return _then(_PracticeArea(
category: null == category ? _self.category : category // ignore: cast_nullable_to_non_nullable
as CategoryRef,isPrimary: null == isPrimary ? _self.isPrimary : isPrimary // ignore: cast_nullable_to_non_nullable
as bool,yearsExperience: freezed == yearsExperience ? _self.yearsExperience : yearsExperience // ignore: cast_nullable_to_non_nullable
as int?,
  ));
}

/// Create a copy of PracticeArea
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$CategoryRefCopyWith<$Res> get category {
  
  return $CategoryRefCopyWith<$Res>(_self.category, (value) {
    return _then(_self.copyWith(category: value));
  });
}
}


/// @nodoc
mixin _$LawyerLanguage {

 String get code; String? get proficiency;
/// Create a copy of LawyerLanguage
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LawyerLanguageCopyWith<LawyerLanguage> get copyWith => _$LawyerLanguageCopyWithImpl<LawyerLanguage>(this as LawyerLanguage, _$identity);

  /// Serializes this LawyerLanguage to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is LawyerLanguage&&(identical(other.code, code) || other.code == code)&&(identical(other.proficiency, proficiency) || other.proficiency == proficiency));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,code,proficiency);

@override
String toString() {
  return 'LawyerLanguage(code: $code, proficiency: $proficiency)';
}


}

/// @nodoc
abstract mixin class $LawyerLanguageCopyWith<$Res>  {
  factory $LawyerLanguageCopyWith(LawyerLanguage value, $Res Function(LawyerLanguage) _then) = _$LawyerLanguageCopyWithImpl;
@useResult
$Res call({
 String code, String? proficiency
});




}
/// @nodoc
class _$LawyerLanguageCopyWithImpl<$Res>
    implements $LawyerLanguageCopyWith<$Res> {
  _$LawyerLanguageCopyWithImpl(this._self, this._then);

  final LawyerLanguage _self;
  final $Res Function(LawyerLanguage) _then;

/// Create a copy of LawyerLanguage
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? code = null,Object? proficiency = freezed,}) {
  return _then(_self.copyWith(
code: null == code ? _self.code : code // ignore: cast_nullable_to_non_nullable
as String,proficiency: freezed == proficiency ? _self.proficiency : proficiency // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [LawyerLanguage].
extension LawyerLanguagePatterns on LawyerLanguage {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _LawyerLanguage value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _LawyerLanguage() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _LawyerLanguage value)  $default,){
final _that = this;
switch (_that) {
case _LawyerLanguage():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _LawyerLanguage value)?  $default,){
final _that = this;
switch (_that) {
case _LawyerLanguage() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String code,  String? proficiency)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _LawyerLanguage() when $default != null:
return $default(_that.code,_that.proficiency);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String code,  String? proficiency)  $default,) {final _that = this;
switch (_that) {
case _LawyerLanguage():
return $default(_that.code,_that.proficiency);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String code,  String? proficiency)?  $default,) {final _that = this;
switch (_that) {
case _LawyerLanguage() when $default != null:
return $default(_that.code,_that.proficiency);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _LawyerLanguage implements LawyerLanguage {
  const _LawyerLanguage({required this.code, this.proficiency});
  factory _LawyerLanguage.fromJson(Map<String, dynamic> json) => _$LawyerLanguageFromJson(json);

@override final  String code;
@override final  String? proficiency;

/// Create a copy of LawyerLanguage
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$LawyerLanguageCopyWith<_LawyerLanguage> get copyWith => __$LawyerLanguageCopyWithImpl<_LawyerLanguage>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$LawyerLanguageToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _LawyerLanguage&&(identical(other.code, code) || other.code == code)&&(identical(other.proficiency, proficiency) || other.proficiency == proficiency));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,code,proficiency);

@override
String toString() {
  return 'LawyerLanguage(code: $code, proficiency: $proficiency)';
}


}

/// @nodoc
abstract mixin class _$LawyerLanguageCopyWith<$Res> implements $LawyerLanguageCopyWith<$Res> {
  factory _$LawyerLanguageCopyWith(_LawyerLanguage value, $Res Function(_LawyerLanguage) _then) = __$LawyerLanguageCopyWithImpl;
@override @useResult
$Res call({
 String code, String? proficiency
});




}
/// @nodoc
class __$LawyerLanguageCopyWithImpl<$Res>
    implements _$LawyerLanguageCopyWith<$Res> {
  __$LawyerLanguageCopyWithImpl(this._self, this._then);

  final _LawyerLanguage _self;
  final $Res Function(_LawyerLanguage) _then;

/// Create a copy of LawyerLanguage
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? code = null,Object? proficiency = freezed,}) {
  return _then(_LawyerLanguage(
code: null == code ? _self.code : code // ignore: cast_nullable_to_non_nullable
as String,proficiency: freezed == proficiency ? _self.proficiency : proficiency // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}


/// @nodoc
mixin _$LawyerRating {

 double get average; int get count;
/// Create a copy of LawyerRating
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LawyerRatingCopyWith<LawyerRating> get copyWith => _$LawyerRatingCopyWithImpl<LawyerRating>(this as LawyerRating, _$identity);

  /// Serializes this LawyerRating to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is LawyerRating&&(identical(other.average, average) || other.average == average)&&(identical(other.count, count) || other.count == count));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,average,count);

@override
String toString() {
  return 'LawyerRating(average: $average, count: $count)';
}


}

/// @nodoc
abstract mixin class $LawyerRatingCopyWith<$Res>  {
  factory $LawyerRatingCopyWith(LawyerRating value, $Res Function(LawyerRating) _then) = _$LawyerRatingCopyWithImpl;
@useResult
$Res call({
 double average, int count
});




}
/// @nodoc
class _$LawyerRatingCopyWithImpl<$Res>
    implements $LawyerRatingCopyWith<$Res> {
  _$LawyerRatingCopyWithImpl(this._self, this._then);

  final LawyerRating _self;
  final $Res Function(LawyerRating) _then;

/// Create a copy of LawyerRating
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? average = null,Object? count = null,}) {
  return _then(_self.copyWith(
average: null == average ? _self.average : average // ignore: cast_nullable_to_non_nullable
as double,count: null == count ? _self.count : count // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}


/// Adds pattern-matching-related methods to [LawyerRating].
extension LawyerRatingPatterns on LawyerRating {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _LawyerRating value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _LawyerRating() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _LawyerRating value)  $default,){
final _that = this;
switch (_that) {
case _LawyerRating():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _LawyerRating value)?  $default,){
final _that = this;
switch (_that) {
case _LawyerRating() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( double average,  int count)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _LawyerRating() when $default != null:
return $default(_that.average,_that.count);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( double average,  int count)  $default,) {final _that = this;
switch (_that) {
case _LawyerRating():
return $default(_that.average,_that.count);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( double average,  int count)?  $default,) {final _that = this;
switch (_that) {
case _LawyerRating() when $default != null:
return $default(_that.average,_that.count);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _LawyerRating implements LawyerRating {
  const _LawyerRating({required this.average, required this.count});
  factory _LawyerRating.fromJson(Map<String, dynamic> json) => _$LawyerRatingFromJson(json);

@override final  double average;
@override final  int count;

/// Create a copy of LawyerRating
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$LawyerRatingCopyWith<_LawyerRating> get copyWith => __$LawyerRatingCopyWithImpl<_LawyerRating>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$LawyerRatingToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _LawyerRating&&(identical(other.average, average) || other.average == average)&&(identical(other.count, count) || other.count == count));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,average,count);

@override
String toString() {
  return 'LawyerRating(average: $average, count: $count)';
}


}

/// @nodoc
abstract mixin class _$LawyerRatingCopyWith<$Res> implements $LawyerRatingCopyWith<$Res> {
  factory _$LawyerRatingCopyWith(_LawyerRating value, $Res Function(_LawyerRating) _then) = __$LawyerRatingCopyWithImpl;
@override @useResult
$Res call({
 double average, int count
});




}
/// @nodoc
class __$LawyerRatingCopyWithImpl<$Res>
    implements _$LawyerRatingCopyWith<$Res> {
  __$LawyerRatingCopyWithImpl(this._self, this._then);

  final _LawyerRating _self;
  final $Res Function(_LawyerRating) _then;

/// Create a copy of LawyerRating
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? average = null,Object? count = null,}) {
  return _then(_LawyerRating(
average: null == average ? _self.average : average // ignore: cast_nullable_to_non_nullable
as double,count: null == count ? _self.count : count // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}


/// @nodoc
mixin _$PublicLawyer {

 String get id; String get slug; String get displayName; String? get headline; String? get city; String? get state; int get experienceYears;@JsonKey(fromJson: modesFromJson, toJson: modesToJson) List<ConsultationMode> get consultationModes; List<PracticeArea> get practiceAreas; List<LawyerLanguage> get languages; LawyerRating? get rating; ClientPrice? get priceFrom; double? get distanceKm; bool get verified;
/// Create a copy of PublicLawyer
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PublicLawyerCopyWith<PublicLawyer> get copyWith => _$PublicLawyerCopyWithImpl<PublicLawyer>(this as PublicLawyer, _$identity);

  /// Serializes this PublicLawyer to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is PublicLawyer&&(identical(other.id, id) || other.id == id)&&(identical(other.slug, slug) || other.slug == slug)&&(identical(other.displayName, displayName) || other.displayName == displayName)&&(identical(other.headline, headline) || other.headline == headline)&&(identical(other.city, city) || other.city == city)&&(identical(other.state, state) || other.state == state)&&(identical(other.experienceYears, experienceYears) || other.experienceYears == experienceYears)&&const DeepCollectionEquality().equals(other.consultationModes, consultationModes)&&const DeepCollectionEquality().equals(other.practiceAreas, practiceAreas)&&const DeepCollectionEquality().equals(other.languages, languages)&&(identical(other.rating, rating) || other.rating == rating)&&(identical(other.priceFrom, priceFrom) || other.priceFrom == priceFrom)&&(identical(other.distanceKm, distanceKm) || other.distanceKm == distanceKm)&&(identical(other.verified, verified) || other.verified == verified));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,slug,displayName,headline,city,state,experienceYears,const DeepCollectionEquality().hash(consultationModes),const DeepCollectionEquality().hash(practiceAreas),const DeepCollectionEquality().hash(languages),rating,priceFrom,distanceKm,verified);

@override
String toString() {
  return 'PublicLawyer(id: $id, slug: $slug, displayName: $displayName, headline: $headline, city: $city, state: $state, experienceYears: $experienceYears, consultationModes: $consultationModes, practiceAreas: $practiceAreas, languages: $languages, rating: $rating, priceFrom: $priceFrom, distanceKm: $distanceKm, verified: $verified)';
}


}

/// @nodoc
abstract mixin class $PublicLawyerCopyWith<$Res>  {
  factory $PublicLawyerCopyWith(PublicLawyer value, $Res Function(PublicLawyer) _then) = _$PublicLawyerCopyWithImpl;
@useResult
$Res call({
 String id, String slug, String displayName, String? headline, String? city, String? state, int experienceYears,@JsonKey(fromJson: modesFromJson, toJson: modesToJson) List<ConsultationMode> consultationModes, List<PracticeArea> practiceAreas, List<LawyerLanguage> languages, LawyerRating? rating, ClientPrice? priceFrom, double? distanceKm, bool verified
});


$LawyerRatingCopyWith<$Res>? get rating;$ClientPriceCopyWith<$Res>? get priceFrom;

}
/// @nodoc
class _$PublicLawyerCopyWithImpl<$Res>
    implements $PublicLawyerCopyWith<$Res> {
  _$PublicLawyerCopyWithImpl(this._self, this._then);

  final PublicLawyer _self;
  final $Res Function(PublicLawyer) _then;

/// Create a copy of PublicLawyer
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? slug = null,Object? displayName = null,Object? headline = freezed,Object? city = freezed,Object? state = freezed,Object? experienceYears = null,Object? consultationModes = null,Object? practiceAreas = null,Object? languages = null,Object? rating = freezed,Object? priceFrom = freezed,Object? distanceKm = freezed,Object? verified = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,slug: null == slug ? _self.slug : slug // ignore: cast_nullable_to_non_nullable
as String,displayName: null == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String,headline: freezed == headline ? _self.headline : headline // ignore: cast_nullable_to_non_nullable
as String?,city: freezed == city ? _self.city : city // ignore: cast_nullable_to_non_nullable
as String?,state: freezed == state ? _self.state : state // ignore: cast_nullable_to_non_nullable
as String?,experienceYears: null == experienceYears ? _self.experienceYears : experienceYears // ignore: cast_nullable_to_non_nullable
as int,consultationModes: null == consultationModes ? _self.consultationModes : consultationModes // ignore: cast_nullable_to_non_nullable
as List<ConsultationMode>,practiceAreas: null == practiceAreas ? _self.practiceAreas : practiceAreas // ignore: cast_nullable_to_non_nullable
as List<PracticeArea>,languages: null == languages ? _self.languages : languages // ignore: cast_nullable_to_non_nullable
as List<LawyerLanguage>,rating: freezed == rating ? _self.rating : rating // ignore: cast_nullable_to_non_nullable
as LawyerRating?,priceFrom: freezed == priceFrom ? _self.priceFrom : priceFrom // ignore: cast_nullable_to_non_nullable
as ClientPrice?,distanceKm: freezed == distanceKm ? _self.distanceKm : distanceKm // ignore: cast_nullable_to_non_nullable
as double?,verified: null == verified ? _self.verified : verified // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}
/// Create a copy of PublicLawyer
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$LawyerRatingCopyWith<$Res>? get rating {
    if (_self.rating == null) {
    return null;
  }

  return $LawyerRatingCopyWith<$Res>(_self.rating!, (value) {
    return _then(_self.copyWith(rating: value));
  });
}/// Create a copy of PublicLawyer
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ClientPriceCopyWith<$Res>? get priceFrom {
    if (_self.priceFrom == null) {
    return null;
  }

  return $ClientPriceCopyWith<$Res>(_self.priceFrom!, (value) {
    return _then(_self.copyWith(priceFrom: value));
  });
}
}


/// Adds pattern-matching-related methods to [PublicLawyer].
extension PublicLawyerPatterns on PublicLawyer {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _PublicLawyer value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _PublicLawyer() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _PublicLawyer value)  $default,){
final _that = this;
switch (_that) {
case _PublicLawyer():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _PublicLawyer value)?  $default,){
final _that = this;
switch (_that) {
case _PublicLawyer() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String slug,  String displayName,  String? headline,  String? city,  String? state,  int experienceYears, @JsonKey(fromJson: modesFromJson, toJson: modesToJson)  List<ConsultationMode> consultationModes,  List<PracticeArea> practiceAreas,  List<LawyerLanguage> languages,  LawyerRating? rating,  ClientPrice? priceFrom,  double? distanceKm,  bool verified)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _PublicLawyer() when $default != null:
return $default(_that.id,_that.slug,_that.displayName,_that.headline,_that.city,_that.state,_that.experienceYears,_that.consultationModes,_that.practiceAreas,_that.languages,_that.rating,_that.priceFrom,_that.distanceKm,_that.verified);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String slug,  String displayName,  String? headline,  String? city,  String? state,  int experienceYears, @JsonKey(fromJson: modesFromJson, toJson: modesToJson)  List<ConsultationMode> consultationModes,  List<PracticeArea> practiceAreas,  List<LawyerLanguage> languages,  LawyerRating? rating,  ClientPrice? priceFrom,  double? distanceKm,  bool verified)  $default,) {final _that = this;
switch (_that) {
case _PublicLawyer():
return $default(_that.id,_that.slug,_that.displayName,_that.headline,_that.city,_that.state,_that.experienceYears,_that.consultationModes,_that.practiceAreas,_that.languages,_that.rating,_that.priceFrom,_that.distanceKm,_that.verified);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String slug,  String displayName,  String? headline,  String? city,  String? state,  int experienceYears, @JsonKey(fromJson: modesFromJson, toJson: modesToJson)  List<ConsultationMode> consultationModes,  List<PracticeArea> practiceAreas,  List<LawyerLanguage> languages,  LawyerRating? rating,  ClientPrice? priceFrom,  double? distanceKm,  bool verified)?  $default,) {final _that = this;
switch (_that) {
case _PublicLawyer() when $default != null:
return $default(_that.id,_that.slug,_that.displayName,_that.headline,_that.city,_that.state,_that.experienceYears,_that.consultationModes,_that.practiceAreas,_that.languages,_that.rating,_that.priceFrom,_that.distanceKm,_that.verified);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _PublicLawyer extends PublicLawyer {
  const _PublicLawyer({required this.id, required this.slug, required this.displayName, this.headline, this.city, this.state, this.experienceYears = 0, @JsonKey(fromJson: modesFromJson, toJson: modesToJson) final  List<ConsultationMode> consultationModes = const <ConsultationMode>[], final  List<PracticeArea> practiceAreas = const <PracticeArea>[], final  List<LawyerLanguage> languages = const <LawyerLanguage>[], this.rating, this.priceFrom, this.distanceKm, this.verified = false}): _consultationModes = consultationModes,_practiceAreas = practiceAreas,_languages = languages,super._();
  factory _PublicLawyer.fromJson(Map<String, dynamic> json) => _$PublicLawyerFromJson(json);

@override final  String id;
@override final  String slug;
@override final  String displayName;
@override final  String? headline;
@override final  String? city;
@override final  String? state;
@override@JsonKey() final  int experienceYears;
 final  List<ConsultationMode> _consultationModes;
@override@JsonKey(fromJson: modesFromJson, toJson: modesToJson) List<ConsultationMode> get consultationModes {
  if (_consultationModes is EqualUnmodifiableListView) return _consultationModes;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_consultationModes);
}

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

@override final  LawyerRating? rating;
@override final  ClientPrice? priceFrom;
@override final  double? distanceKm;
@override@JsonKey() final  bool verified;

/// Create a copy of PublicLawyer
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$PublicLawyerCopyWith<_PublicLawyer> get copyWith => __$PublicLawyerCopyWithImpl<_PublicLawyer>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$PublicLawyerToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _PublicLawyer&&(identical(other.id, id) || other.id == id)&&(identical(other.slug, slug) || other.slug == slug)&&(identical(other.displayName, displayName) || other.displayName == displayName)&&(identical(other.headline, headline) || other.headline == headline)&&(identical(other.city, city) || other.city == city)&&(identical(other.state, state) || other.state == state)&&(identical(other.experienceYears, experienceYears) || other.experienceYears == experienceYears)&&const DeepCollectionEquality().equals(other._consultationModes, _consultationModes)&&const DeepCollectionEquality().equals(other._practiceAreas, _practiceAreas)&&const DeepCollectionEquality().equals(other._languages, _languages)&&(identical(other.rating, rating) || other.rating == rating)&&(identical(other.priceFrom, priceFrom) || other.priceFrom == priceFrom)&&(identical(other.distanceKm, distanceKm) || other.distanceKm == distanceKm)&&(identical(other.verified, verified) || other.verified == verified));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,slug,displayName,headline,city,state,experienceYears,const DeepCollectionEquality().hash(_consultationModes),const DeepCollectionEquality().hash(_practiceAreas),const DeepCollectionEquality().hash(_languages),rating,priceFrom,distanceKm,verified);

@override
String toString() {
  return 'PublicLawyer(id: $id, slug: $slug, displayName: $displayName, headline: $headline, city: $city, state: $state, experienceYears: $experienceYears, consultationModes: $consultationModes, practiceAreas: $practiceAreas, languages: $languages, rating: $rating, priceFrom: $priceFrom, distanceKm: $distanceKm, verified: $verified)';
}


}

/// @nodoc
abstract mixin class _$PublicLawyerCopyWith<$Res> implements $PublicLawyerCopyWith<$Res> {
  factory _$PublicLawyerCopyWith(_PublicLawyer value, $Res Function(_PublicLawyer) _then) = __$PublicLawyerCopyWithImpl;
@override @useResult
$Res call({
 String id, String slug, String displayName, String? headline, String? city, String? state, int experienceYears,@JsonKey(fromJson: modesFromJson, toJson: modesToJson) List<ConsultationMode> consultationModes, List<PracticeArea> practiceAreas, List<LawyerLanguage> languages, LawyerRating? rating, ClientPrice? priceFrom, double? distanceKm, bool verified
});


@override $LawyerRatingCopyWith<$Res>? get rating;@override $ClientPriceCopyWith<$Res>? get priceFrom;

}
/// @nodoc
class __$PublicLawyerCopyWithImpl<$Res>
    implements _$PublicLawyerCopyWith<$Res> {
  __$PublicLawyerCopyWithImpl(this._self, this._then);

  final _PublicLawyer _self;
  final $Res Function(_PublicLawyer) _then;

/// Create a copy of PublicLawyer
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? slug = null,Object? displayName = null,Object? headline = freezed,Object? city = freezed,Object? state = freezed,Object? experienceYears = null,Object? consultationModes = null,Object? practiceAreas = null,Object? languages = null,Object? rating = freezed,Object? priceFrom = freezed,Object? distanceKm = freezed,Object? verified = null,}) {
  return _then(_PublicLawyer(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,slug: null == slug ? _self.slug : slug // ignore: cast_nullable_to_non_nullable
as String,displayName: null == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String,headline: freezed == headline ? _self.headline : headline // ignore: cast_nullable_to_non_nullable
as String?,city: freezed == city ? _self.city : city // ignore: cast_nullable_to_non_nullable
as String?,state: freezed == state ? _self.state : state // ignore: cast_nullable_to_non_nullable
as String?,experienceYears: null == experienceYears ? _self.experienceYears : experienceYears // ignore: cast_nullable_to_non_nullable
as int,consultationModes: null == consultationModes ? _self._consultationModes : consultationModes // ignore: cast_nullable_to_non_nullable
as List<ConsultationMode>,practiceAreas: null == practiceAreas ? _self._practiceAreas : practiceAreas // ignore: cast_nullable_to_non_nullable
as List<PracticeArea>,languages: null == languages ? _self._languages : languages // ignore: cast_nullable_to_non_nullable
as List<LawyerLanguage>,rating: freezed == rating ? _self.rating : rating // ignore: cast_nullable_to_non_nullable
as LawyerRating?,priceFrom: freezed == priceFrom ? _self.priceFrom : priceFrom // ignore: cast_nullable_to_non_nullable
as ClientPrice?,distanceKm: freezed == distanceKm ? _self.distanceKm : distanceKm // ignore: cast_nullable_to_non_nullable
as double?,verified: null == verified ? _self.verified : verified // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

/// Create a copy of PublicLawyer
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$LawyerRatingCopyWith<$Res>? get rating {
    if (_self.rating == null) {
    return null;
  }

  return $LawyerRatingCopyWith<$Res>(_self.rating!, (value) {
    return _then(_self.copyWith(rating: value));
  });
}/// Create a copy of PublicLawyer
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ClientPriceCopyWith<$Res>? get priceFrom {
    if (_self.priceFrom == null) {
    return null;
  }

  return $ClientPriceCopyWith<$Res>(_self.priceFrom!, (value) {
    return _then(_self.copyWith(priceFrom: value));
  });
}
}


/// @nodoc
mixin _$PublicService {

 String get id; String get legalServiceId; String get title; String? get description;@JsonKey(fromJson: modeFromJson, toJson: modeToJson) ConsultationMode get mode; int get durationMinutes; ClientPrice get pricing;
/// Create a copy of PublicService
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PublicServiceCopyWith<PublicService> get copyWith => _$PublicServiceCopyWithImpl<PublicService>(this as PublicService, _$identity);

  /// Serializes this PublicService to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is PublicService&&(identical(other.id, id) || other.id == id)&&(identical(other.legalServiceId, legalServiceId) || other.legalServiceId == legalServiceId)&&(identical(other.title, title) || other.title == title)&&(identical(other.description, description) || other.description == description)&&(identical(other.mode, mode) || other.mode == mode)&&(identical(other.durationMinutes, durationMinutes) || other.durationMinutes == durationMinutes)&&(identical(other.pricing, pricing) || other.pricing == pricing));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,legalServiceId,title,description,mode,durationMinutes,pricing);

@override
String toString() {
  return 'PublicService(id: $id, legalServiceId: $legalServiceId, title: $title, description: $description, mode: $mode, durationMinutes: $durationMinutes, pricing: $pricing)';
}


}

/// @nodoc
abstract mixin class $PublicServiceCopyWith<$Res>  {
  factory $PublicServiceCopyWith(PublicService value, $Res Function(PublicService) _then) = _$PublicServiceCopyWithImpl;
@useResult
$Res call({
 String id, String legalServiceId, String title, String? description,@JsonKey(fromJson: modeFromJson, toJson: modeToJson) ConsultationMode mode, int durationMinutes, ClientPrice pricing
});


$ClientPriceCopyWith<$Res> get pricing;

}
/// @nodoc
class _$PublicServiceCopyWithImpl<$Res>
    implements $PublicServiceCopyWith<$Res> {
  _$PublicServiceCopyWithImpl(this._self, this._then);

  final PublicService _self;
  final $Res Function(PublicService) _then;

/// Create a copy of PublicService
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? legalServiceId = null,Object? title = null,Object? description = freezed,Object? mode = null,Object? durationMinutes = null,Object? pricing = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,legalServiceId: null == legalServiceId ? _self.legalServiceId : legalServiceId // ignore: cast_nullable_to_non_nullable
as String,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,description: freezed == description ? _self.description : description // ignore: cast_nullable_to_non_nullable
as String?,mode: null == mode ? _self.mode : mode // ignore: cast_nullable_to_non_nullable
as ConsultationMode,durationMinutes: null == durationMinutes ? _self.durationMinutes : durationMinutes // ignore: cast_nullable_to_non_nullable
as int,pricing: null == pricing ? _self.pricing : pricing // ignore: cast_nullable_to_non_nullable
as ClientPrice,
  ));
}
/// Create a copy of PublicService
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ClientPriceCopyWith<$Res> get pricing {
  
  return $ClientPriceCopyWith<$Res>(_self.pricing, (value) {
    return _then(_self.copyWith(pricing: value));
  });
}
}


/// Adds pattern-matching-related methods to [PublicService].
extension PublicServicePatterns on PublicService {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _PublicService value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _PublicService() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _PublicService value)  $default,){
final _that = this;
switch (_that) {
case _PublicService():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _PublicService value)?  $default,){
final _that = this;
switch (_that) {
case _PublicService() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String legalServiceId,  String title,  String? description, @JsonKey(fromJson: modeFromJson, toJson: modeToJson)  ConsultationMode mode,  int durationMinutes,  ClientPrice pricing)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _PublicService() when $default != null:
return $default(_that.id,_that.legalServiceId,_that.title,_that.description,_that.mode,_that.durationMinutes,_that.pricing);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String legalServiceId,  String title,  String? description, @JsonKey(fromJson: modeFromJson, toJson: modeToJson)  ConsultationMode mode,  int durationMinutes,  ClientPrice pricing)  $default,) {final _that = this;
switch (_that) {
case _PublicService():
return $default(_that.id,_that.legalServiceId,_that.title,_that.description,_that.mode,_that.durationMinutes,_that.pricing);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String legalServiceId,  String title,  String? description, @JsonKey(fromJson: modeFromJson, toJson: modeToJson)  ConsultationMode mode,  int durationMinutes,  ClientPrice pricing)?  $default,) {final _that = this;
switch (_that) {
case _PublicService() when $default != null:
return $default(_that.id,_that.legalServiceId,_that.title,_that.description,_that.mode,_that.durationMinutes,_that.pricing);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _PublicService implements PublicService {
  const _PublicService({required this.id, required this.legalServiceId, required this.title, this.description, @JsonKey(fromJson: modeFromJson, toJson: modeToJson) required this.mode, required this.durationMinutes, required this.pricing});
  factory _PublicService.fromJson(Map<String, dynamic> json) => _$PublicServiceFromJson(json);

@override final  String id;
@override final  String legalServiceId;
@override final  String title;
@override final  String? description;
@override@JsonKey(fromJson: modeFromJson, toJson: modeToJson) final  ConsultationMode mode;
@override final  int durationMinutes;
@override final  ClientPrice pricing;

/// Create a copy of PublicService
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$PublicServiceCopyWith<_PublicService> get copyWith => __$PublicServiceCopyWithImpl<_PublicService>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$PublicServiceToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _PublicService&&(identical(other.id, id) || other.id == id)&&(identical(other.legalServiceId, legalServiceId) || other.legalServiceId == legalServiceId)&&(identical(other.title, title) || other.title == title)&&(identical(other.description, description) || other.description == description)&&(identical(other.mode, mode) || other.mode == mode)&&(identical(other.durationMinutes, durationMinutes) || other.durationMinutes == durationMinutes)&&(identical(other.pricing, pricing) || other.pricing == pricing));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,legalServiceId,title,description,mode,durationMinutes,pricing);

@override
String toString() {
  return 'PublicService(id: $id, legalServiceId: $legalServiceId, title: $title, description: $description, mode: $mode, durationMinutes: $durationMinutes, pricing: $pricing)';
}


}

/// @nodoc
abstract mixin class _$PublicServiceCopyWith<$Res> implements $PublicServiceCopyWith<$Res> {
  factory _$PublicServiceCopyWith(_PublicService value, $Res Function(_PublicService) _then) = __$PublicServiceCopyWithImpl;
@override @useResult
$Res call({
 String id, String legalServiceId, String title, String? description,@JsonKey(fromJson: modeFromJson, toJson: modeToJson) ConsultationMode mode, int durationMinutes, ClientPrice pricing
});


@override $ClientPriceCopyWith<$Res> get pricing;

}
/// @nodoc
class __$PublicServiceCopyWithImpl<$Res>
    implements _$PublicServiceCopyWith<$Res> {
  __$PublicServiceCopyWithImpl(this._self, this._then);

  final _PublicService _self;
  final $Res Function(_PublicService) _then;

/// Create a copy of PublicService
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? legalServiceId = null,Object? title = null,Object? description = freezed,Object? mode = null,Object? durationMinutes = null,Object? pricing = null,}) {
  return _then(_PublicService(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,legalServiceId: null == legalServiceId ? _self.legalServiceId : legalServiceId // ignore: cast_nullable_to_non_nullable
as String,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,description: freezed == description ? _self.description : description // ignore: cast_nullable_to_non_nullable
as String?,mode: null == mode ? _self.mode : mode // ignore: cast_nullable_to_non_nullable
as ConsultationMode,durationMinutes: null == durationMinutes ? _self.durationMinutes : durationMinutes // ignore: cast_nullable_to_non_nullable
as int,pricing: null == pricing ? _self.pricing : pricing // ignore: cast_nullable_to_non_nullable
as ClientPrice,
  ));
}

/// Create a copy of PublicService
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ClientPriceCopyWith<$Res> get pricing {
  
  return $ClientPriceCopyWith<$Res>(_self.pricing, (value) {
    return _then(_self.copyWith(pricing: value));
  });
}
}


/// @nodoc
mixin _$ReviewSummary {

 double? get average; int get count; Map<String, int> get distribution; ReviewAspects get aspects;
/// Create a copy of ReviewSummary
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ReviewSummaryCopyWith<ReviewSummary> get copyWith => _$ReviewSummaryCopyWithImpl<ReviewSummary>(this as ReviewSummary, _$identity);

  /// Serializes this ReviewSummary to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ReviewSummary&&(identical(other.average, average) || other.average == average)&&(identical(other.count, count) || other.count == count)&&const DeepCollectionEquality().equals(other.distribution, distribution)&&(identical(other.aspects, aspects) || other.aspects == aspects));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,average,count,const DeepCollectionEquality().hash(distribution),aspects);

@override
String toString() {
  return 'ReviewSummary(average: $average, count: $count, distribution: $distribution, aspects: $aspects)';
}


}

/// @nodoc
abstract mixin class $ReviewSummaryCopyWith<$Res>  {
  factory $ReviewSummaryCopyWith(ReviewSummary value, $Res Function(ReviewSummary) _then) = _$ReviewSummaryCopyWithImpl;
@useResult
$Res call({
 double? average, int count, Map<String, int> distribution, ReviewAspects aspects
});


$ReviewAspectsCopyWith<$Res> get aspects;

}
/// @nodoc
class _$ReviewSummaryCopyWithImpl<$Res>
    implements $ReviewSummaryCopyWith<$Res> {
  _$ReviewSummaryCopyWithImpl(this._self, this._then);

  final ReviewSummary _self;
  final $Res Function(ReviewSummary) _then;

/// Create a copy of ReviewSummary
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? average = freezed,Object? count = null,Object? distribution = null,Object? aspects = null,}) {
  return _then(_self.copyWith(
average: freezed == average ? _self.average : average // ignore: cast_nullable_to_non_nullable
as double?,count: null == count ? _self.count : count // ignore: cast_nullable_to_non_nullable
as int,distribution: null == distribution ? _self.distribution : distribution // ignore: cast_nullable_to_non_nullable
as Map<String, int>,aspects: null == aspects ? _self.aspects : aspects // ignore: cast_nullable_to_non_nullable
as ReviewAspects,
  ));
}
/// Create a copy of ReviewSummary
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ReviewAspectsCopyWith<$Res> get aspects {
  
  return $ReviewAspectsCopyWith<$Res>(_self.aspects, (value) {
    return _then(_self.copyWith(aspects: value));
  });
}
}


/// Adds pattern-matching-related methods to [ReviewSummary].
extension ReviewSummaryPatterns on ReviewSummary {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ReviewSummary value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ReviewSummary() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ReviewSummary value)  $default,){
final _that = this;
switch (_that) {
case _ReviewSummary():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ReviewSummary value)?  $default,){
final _that = this;
switch (_that) {
case _ReviewSummary() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( double? average,  int count,  Map<String, int> distribution,  ReviewAspects aspects)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ReviewSummary() when $default != null:
return $default(_that.average,_that.count,_that.distribution,_that.aspects);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( double? average,  int count,  Map<String, int> distribution,  ReviewAspects aspects)  $default,) {final _that = this;
switch (_that) {
case _ReviewSummary():
return $default(_that.average,_that.count,_that.distribution,_that.aspects);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( double? average,  int count,  Map<String, int> distribution,  ReviewAspects aspects)?  $default,) {final _that = this;
switch (_that) {
case _ReviewSummary() when $default != null:
return $default(_that.average,_that.count,_that.distribution,_that.aspects);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _ReviewSummary extends ReviewSummary {
  const _ReviewSummary({this.average, this.count = 0, final  Map<String, int> distribution = const <String, int>{}, this.aspects = const ReviewAspects()}): _distribution = distribution,super._();
  factory _ReviewSummary.fromJson(Map<String, dynamic> json) => _$ReviewSummaryFromJson(json);

@override final  double? average;
@override@JsonKey() final  int count;
 final  Map<String, int> _distribution;
@override@JsonKey() Map<String, int> get distribution {
  if (_distribution is EqualUnmodifiableMapView) return _distribution;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_distribution);
}

@override@JsonKey() final  ReviewAspects aspects;

/// Create a copy of ReviewSummary
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ReviewSummaryCopyWith<_ReviewSummary> get copyWith => __$ReviewSummaryCopyWithImpl<_ReviewSummary>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ReviewSummaryToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _ReviewSummary&&(identical(other.average, average) || other.average == average)&&(identical(other.count, count) || other.count == count)&&const DeepCollectionEquality().equals(other._distribution, _distribution)&&(identical(other.aspects, aspects) || other.aspects == aspects));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,average,count,const DeepCollectionEquality().hash(_distribution),aspects);

@override
String toString() {
  return 'ReviewSummary(average: $average, count: $count, distribution: $distribution, aspects: $aspects)';
}


}

/// @nodoc
abstract mixin class _$ReviewSummaryCopyWith<$Res> implements $ReviewSummaryCopyWith<$Res> {
  factory _$ReviewSummaryCopyWith(_ReviewSummary value, $Res Function(_ReviewSummary) _then) = __$ReviewSummaryCopyWithImpl;
@override @useResult
$Res call({
 double? average, int count, Map<String, int> distribution, ReviewAspects aspects
});


@override $ReviewAspectsCopyWith<$Res> get aspects;

}
/// @nodoc
class __$ReviewSummaryCopyWithImpl<$Res>
    implements _$ReviewSummaryCopyWith<$Res> {
  __$ReviewSummaryCopyWithImpl(this._self, this._then);

  final _ReviewSummary _self;
  final $Res Function(_ReviewSummary) _then;

/// Create a copy of ReviewSummary
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? average = freezed,Object? count = null,Object? distribution = null,Object? aspects = null,}) {
  return _then(_ReviewSummary(
average: freezed == average ? _self.average : average // ignore: cast_nullable_to_non_nullable
as double?,count: null == count ? _self.count : count // ignore: cast_nullable_to_non_nullable
as int,distribution: null == distribution ? _self._distribution : distribution // ignore: cast_nullable_to_non_nullable
as Map<String, int>,aspects: null == aspects ? _self.aspects : aspects // ignore: cast_nullable_to_non_nullable
as ReviewAspects,
  ));
}

/// Create a copy of ReviewSummary
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ReviewAspectsCopyWith<$Res> get aspects {
  
  return $ReviewAspectsCopyWith<$Res>(_self.aspects, (value) {
    return _then(_self.copyWith(aspects: value));
  });
}
}


/// @nodoc
mixin _$ReviewAspects {

 double? get professionalism; double? get communication; double? get timeliness;
/// Create a copy of ReviewAspects
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ReviewAspectsCopyWith<ReviewAspects> get copyWith => _$ReviewAspectsCopyWithImpl<ReviewAspects>(this as ReviewAspects, _$identity);

  /// Serializes this ReviewAspects to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ReviewAspects&&(identical(other.professionalism, professionalism) || other.professionalism == professionalism)&&(identical(other.communication, communication) || other.communication == communication)&&(identical(other.timeliness, timeliness) || other.timeliness == timeliness));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,professionalism,communication,timeliness);

@override
String toString() {
  return 'ReviewAspects(professionalism: $professionalism, communication: $communication, timeliness: $timeliness)';
}


}

/// @nodoc
abstract mixin class $ReviewAspectsCopyWith<$Res>  {
  factory $ReviewAspectsCopyWith(ReviewAspects value, $Res Function(ReviewAspects) _then) = _$ReviewAspectsCopyWithImpl;
@useResult
$Res call({
 double? professionalism, double? communication, double? timeliness
});




}
/// @nodoc
class _$ReviewAspectsCopyWithImpl<$Res>
    implements $ReviewAspectsCopyWith<$Res> {
  _$ReviewAspectsCopyWithImpl(this._self, this._then);

  final ReviewAspects _self;
  final $Res Function(ReviewAspects) _then;

/// Create a copy of ReviewAspects
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? professionalism = freezed,Object? communication = freezed,Object? timeliness = freezed,}) {
  return _then(_self.copyWith(
professionalism: freezed == professionalism ? _self.professionalism : professionalism // ignore: cast_nullable_to_non_nullable
as double?,communication: freezed == communication ? _self.communication : communication // ignore: cast_nullable_to_non_nullable
as double?,timeliness: freezed == timeliness ? _self.timeliness : timeliness // ignore: cast_nullable_to_non_nullable
as double?,
  ));
}

}


/// Adds pattern-matching-related methods to [ReviewAspects].
extension ReviewAspectsPatterns on ReviewAspects {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ReviewAspects value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ReviewAspects() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ReviewAspects value)  $default,){
final _that = this;
switch (_that) {
case _ReviewAspects():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ReviewAspects value)?  $default,){
final _that = this;
switch (_that) {
case _ReviewAspects() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( double? professionalism,  double? communication,  double? timeliness)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ReviewAspects() when $default != null:
return $default(_that.professionalism,_that.communication,_that.timeliness);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( double? professionalism,  double? communication,  double? timeliness)  $default,) {final _that = this;
switch (_that) {
case _ReviewAspects():
return $default(_that.professionalism,_that.communication,_that.timeliness);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( double? professionalism,  double? communication,  double? timeliness)?  $default,) {final _that = this;
switch (_that) {
case _ReviewAspects() when $default != null:
return $default(_that.professionalism,_that.communication,_that.timeliness);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _ReviewAspects implements ReviewAspects {
  const _ReviewAspects({this.professionalism, this.communication, this.timeliness});
  factory _ReviewAspects.fromJson(Map<String, dynamic> json) => _$ReviewAspectsFromJson(json);

@override final  double? professionalism;
@override final  double? communication;
@override final  double? timeliness;

/// Create a copy of ReviewAspects
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ReviewAspectsCopyWith<_ReviewAspects> get copyWith => __$ReviewAspectsCopyWithImpl<_ReviewAspects>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ReviewAspectsToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _ReviewAspects&&(identical(other.professionalism, professionalism) || other.professionalism == professionalism)&&(identical(other.communication, communication) || other.communication == communication)&&(identical(other.timeliness, timeliness) || other.timeliness == timeliness));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,professionalism,communication,timeliness);

@override
String toString() {
  return 'ReviewAspects(professionalism: $professionalism, communication: $communication, timeliness: $timeliness)';
}


}

/// @nodoc
abstract mixin class _$ReviewAspectsCopyWith<$Res> implements $ReviewAspectsCopyWith<$Res> {
  factory _$ReviewAspectsCopyWith(_ReviewAspects value, $Res Function(_ReviewAspects) _then) = __$ReviewAspectsCopyWithImpl;
@override @useResult
$Res call({
 double? professionalism, double? communication, double? timeliness
});




}
/// @nodoc
class __$ReviewAspectsCopyWithImpl<$Res>
    implements _$ReviewAspectsCopyWith<$Res> {
  __$ReviewAspectsCopyWithImpl(this._self, this._then);

  final _ReviewAspects _self;
  final $Res Function(_ReviewAspects) _then;

/// Create a copy of ReviewAspects
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? professionalism = freezed,Object? communication = freezed,Object? timeliness = freezed,}) {
  return _then(_ReviewAspects(
professionalism: freezed == professionalism ? _self.professionalism : professionalism // ignore: cast_nullable_to_non_nullable
as double?,communication: freezed == communication ? _self.communication : communication // ignore: cast_nullable_to_non_nullable
as double?,timeliness: freezed == timeliness ? _self.timeliness : timeliness // ignore: cast_nullable_to_non_nullable
as double?,
  ));
}


}


/// @nodoc
mixin _$PublicReview {

 String get id; int get rating; int? get professionalism; int? get communication; int? get timeliness; String? get comment; String get author; bool get edited; String? get lawyerResponse; DateTime? get lawyerRespondedAt; DateTime get createdAt;
/// Create a copy of PublicReview
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PublicReviewCopyWith<PublicReview> get copyWith => _$PublicReviewCopyWithImpl<PublicReview>(this as PublicReview, _$identity);

  /// Serializes this PublicReview to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is PublicReview&&(identical(other.id, id) || other.id == id)&&(identical(other.rating, rating) || other.rating == rating)&&(identical(other.professionalism, professionalism) || other.professionalism == professionalism)&&(identical(other.communication, communication) || other.communication == communication)&&(identical(other.timeliness, timeliness) || other.timeliness == timeliness)&&(identical(other.comment, comment) || other.comment == comment)&&(identical(other.author, author) || other.author == author)&&(identical(other.edited, edited) || other.edited == edited)&&(identical(other.lawyerResponse, lawyerResponse) || other.lawyerResponse == lawyerResponse)&&(identical(other.lawyerRespondedAt, lawyerRespondedAt) || other.lawyerRespondedAt == lawyerRespondedAt)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,rating,professionalism,communication,timeliness,comment,author,edited,lawyerResponse,lawyerRespondedAt,createdAt);

@override
String toString() {
  return 'PublicReview(id: $id, rating: $rating, professionalism: $professionalism, communication: $communication, timeliness: $timeliness, comment: $comment, author: $author, edited: $edited, lawyerResponse: $lawyerResponse, lawyerRespondedAt: $lawyerRespondedAt, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class $PublicReviewCopyWith<$Res>  {
  factory $PublicReviewCopyWith(PublicReview value, $Res Function(PublicReview) _then) = _$PublicReviewCopyWithImpl;
@useResult
$Res call({
 String id, int rating, int? professionalism, int? communication, int? timeliness, String? comment, String author, bool edited, String? lawyerResponse, DateTime? lawyerRespondedAt, DateTime createdAt
});




}
/// @nodoc
class _$PublicReviewCopyWithImpl<$Res>
    implements $PublicReviewCopyWith<$Res> {
  _$PublicReviewCopyWithImpl(this._self, this._then);

  final PublicReview _self;
  final $Res Function(PublicReview) _then;

/// Create a copy of PublicReview
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? rating = null,Object? professionalism = freezed,Object? communication = freezed,Object? timeliness = freezed,Object? comment = freezed,Object? author = null,Object? edited = null,Object? lawyerResponse = freezed,Object? lawyerRespondedAt = freezed,Object? createdAt = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,rating: null == rating ? _self.rating : rating // ignore: cast_nullable_to_non_nullable
as int,professionalism: freezed == professionalism ? _self.professionalism : professionalism // ignore: cast_nullable_to_non_nullable
as int?,communication: freezed == communication ? _self.communication : communication // ignore: cast_nullable_to_non_nullable
as int?,timeliness: freezed == timeliness ? _self.timeliness : timeliness // ignore: cast_nullable_to_non_nullable
as int?,comment: freezed == comment ? _self.comment : comment // ignore: cast_nullable_to_non_nullable
as String?,author: null == author ? _self.author : author // ignore: cast_nullable_to_non_nullable
as String,edited: null == edited ? _self.edited : edited // ignore: cast_nullable_to_non_nullable
as bool,lawyerResponse: freezed == lawyerResponse ? _self.lawyerResponse : lawyerResponse // ignore: cast_nullable_to_non_nullable
as String?,lawyerRespondedAt: freezed == lawyerRespondedAt ? _self.lawyerRespondedAt : lawyerRespondedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}

}


/// Adds pattern-matching-related methods to [PublicReview].
extension PublicReviewPatterns on PublicReview {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _PublicReview value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _PublicReview() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _PublicReview value)  $default,){
final _that = this;
switch (_that) {
case _PublicReview():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _PublicReview value)?  $default,){
final _that = this;
switch (_that) {
case _PublicReview() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  int rating,  int? professionalism,  int? communication,  int? timeliness,  String? comment,  String author,  bool edited,  String? lawyerResponse,  DateTime? lawyerRespondedAt,  DateTime createdAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _PublicReview() when $default != null:
return $default(_that.id,_that.rating,_that.professionalism,_that.communication,_that.timeliness,_that.comment,_that.author,_that.edited,_that.lawyerResponse,_that.lawyerRespondedAt,_that.createdAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  int rating,  int? professionalism,  int? communication,  int? timeliness,  String? comment,  String author,  bool edited,  String? lawyerResponse,  DateTime? lawyerRespondedAt,  DateTime createdAt)  $default,) {final _that = this;
switch (_that) {
case _PublicReview():
return $default(_that.id,_that.rating,_that.professionalism,_that.communication,_that.timeliness,_that.comment,_that.author,_that.edited,_that.lawyerResponse,_that.lawyerRespondedAt,_that.createdAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  int rating,  int? professionalism,  int? communication,  int? timeliness,  String? comment,  String author,  bool edited,  String? lawyerResponse,  DateTime? lawyerRespondedAt,  DateTime createdAt)?  $default,) {final _that = this;
switch (_that) {
case _PublicReview() when $default != null:
return $default(_that.id,_that.rating,_that.professionalism,_that.communication,_that.timeliness,_that.comment,_that.author,_that.edited,_that.lawyerResponse,_that.lawyerRespondedAt,_that.createdAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _PublicReview implements PublicReview {
  const _PublicReview({required this.id, required this.rating, this.professionalism, this.communication, this.timeliness, this.comment, this.author = 'Verified client', this.edited = false, this.lawyerResponse, this.lawyerRespondedAt, required this.createdAt});
  factory _PublicReview.fromJson(Map<String, dynamic> json) => _$PublicReviewFromJson(json);

@override final  String id;
@override final  int rating;
@override final  int? professionalism;
@override final  int? communication;
@override final  int? timeliness;
@override final  String? comment;
@override@JsonKey() final  String author;
@override@JsonKey() final  bool edited;
@override final  String? lawyerResponse;
@override final  DateTime? lawyerRespondedAt;
@override final  DateTime createdAt;

/// Create a copy of PublicReview
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$PublicReviewCopyWith<_PublicReview> get copyWith => __$PublicReviewCopyWithImpl<_PublicReview>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$PublicReviewToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _PublicReview&&(identical(other.id, id) || other.id == id)&&(identical(other.rating, rating) || other.rating == rating)&&(identical(other.professionalism, professionalism) || other.professionalism == professionalism)&&(identical(other.communication, communication) || other.communication == communication)&&(identical(other.timeliness, timeliness) || other.timeliness == timeliness)&&(identical(other.comment, comment) || other.comment == comment)&&(identical(other.author, author) || other.author == author)&&(identical(other.edited, edited) || other.edited == edited)&&(identical(other.lawyerResponse, lawyerResponse) || other.lawyerResponse == lawyerResponse)&&(identical(other.lawyerRespondedAt, lawyerRespondedAt) || other.lawyerRespondedAt == lawyerRespondedAt)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,rating,professionalism,communication,timeliness,comment,author,edited,lawyerResponse,lawyerRespondedAt,createdAt);

@override
String toString() {
  return 'PublicReview(id: $id, rating: $rating, professionalism: $professionalism, communication: $communication, timeliness: $timeliness, comment: $comment, author: $author, edited: $edited, lawyerResponse: $lawyerResponse, lawyerRespondedAt: $lawyerRespondedAt, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class _$PublicReviewCopyWith<$Res> implements $PublicReviewCopyWith<$Res> {
  factory _$PublicReviewCopyWith(_PublicReview value, $Res Function(_PublicReview) _then) = __$PublicReviewCopyWithImpl;
@override @useResult
$Res call({
 String id, int rating, int? professionalism, int? communication, int? timeliness, String? comment, String author, bool edited, String? lawyerResponse, DateTime? lawyerRespondedAt, DateTime createdAt
});




}
/// @nodoc
class __$PublicReviewCopyWithImpl<$Res>
    implements _$PublicReviewCopyWith<$Res> {
  __$PublicReviewCopyWithImpl(this._self, this._then);

  final _PublicReview _self;
  final $Res Function(_PublicReview) _then;

/// Create a copy of PublicReview
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? rating = null,Object? professionalism = freezed,Object? communication = freezed,Object? timeliness = freezed,Object? comment = freezed,Object? author = null,Object? edited = null,Object? lawyerResponse = freezed,Object? lawyerRespondedAt = freezed,Object? createdAt = null,}) {
  return _then(_PublicReview(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,rating: null == rating ? _self.rating : rating // ignore: cast_nullable_to_non_nullable
as int,professionalism: freezed == professionalism ? _self.professionalism : professionalism // ignore: cast_nullable_to_non_nullable
as int?,communication: freezed == communication ? _self.communication : communication // ignore: cast_nullable_to_non_nullable
as int?,timeliness: freezed == timeliness ? _self.timeliness : timeliness // ignore: cast_nullable_to_non_nullable
as int?,comment: freezed == comment ? _self.comment : comment // ignore: cast_nullable_to_non_nullable
as String?,author: null == author ? _self.author : author // ignore: cast_nullable_to_non_nullable
as String,edited: null == edited ? _self.edited : edited // ignore: cast_nullable_to_non_nullable
as bool,lawyerResponse: freezed == lawyerResponse ? _self.lawyerResponse : lawyerResponse // ignore: cast_nullable_to_non_nullable
as String?,lawyerRespondedAt: freezed == lawyerRespondedAt ? _self.lawyerRespondedAt : lawyerRespondedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}


}


/// @nodoc
mixin _$LawyerProfile {

 String get id; String get slug; String get displayName; String? get headline; String? get city; String? get state; int get experienceYears;@JsonKey(fromJson: modesFromJson, toJson: modesToJson) List<ConsultationMode> get consultationModes; List<PracticeArea> get practiceAreas; List<LawyerLanguage> get languages; LawyerRating? get rating; ClientPrice? get priceFrom; bool get verified; String? get bio; String? get barCouncilState; List<String> get courts; DateTime? get verifiedSince; List<PublicService> get services; ReviewSummary get reviews;
/// Create a copy of LawyerProfile
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LawyerProfileCopyWith<LawyerProfile> get copyWith => _$LawyerProfileCopyWithImpl<LawyerProfile>(this as LawyerProfile, _$identity);

  /// Serializes this LawyerProfile to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is LawyerProfile&&(identical(other.id, id) || other.id == id)&&(identical(other.slug, slug) || other.slug == slug)&&(identical(other.displayName, displayName) || other.displayName == displayName)&&(identical(other.headline, headline) || other.headline == headline)&&(identical(other.city, city) || other.city == city)&&(identical(other.state, state) || other.state == state)&&(identical(other.experienceYears, experienceYears) || other.experienceYears == experienceYears)&&const DeepCollectionEquality().equals(other.consultationModes, consultationModes)&&const DeepCollectionEquality().equals(other.practiceAreas, practiceAreas)&&const DeepCollectionEquality().equals(other.languages, languages)&&(identical(other.rating, rating) || other.rating == rating)&&(identical(other.priceFrom, priceFrom) || other.priceFrom == priceFrom)&&(identical(other.verified, verified) || other.verified == verified)&&(identical(other.bio, bio) || other.bio == bio)&&(identical(other.barCouncilState, barCouncilState) || other.barCouncilState == barCouncilState)&&const DeepCollectionEquality().equals(other.courts, courts)&&(identical(other.verifiedSince, verifiedSince) || other.verifiedSince == verifiedSince)&&const DeepCollectionEquality().equals(other.services, services)&&(identical(other.reviews, reviews) || other.reviews == reviews));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hashAll([runtimeType,id,slug,displayName,headline,city,state,experienceYears,const DeepCollectionEquality().hash(consultationModes),const DeepCollectionEquality().hash(practiceAreas),const DeepCollectionEquality().hash(languages),rating,priceFrom,verified,bio,barCouncilState,const DeepCollectionEquality().hash(courts),verifiedSince,const DeepCollectionEquality().hash(services),reviews]);

@override
String toString() {
  return 'LawyerProfile(id: $id, slug: $slug, displayName: $displayName, headline: $headline, city: $city, state: $state, experienceYears: $experienceYears, consultationModes: $consultationModes, practiceAreas: $practiceAreas, languages: $languages, rating: $rating, priceFrom: $priceFrom, verified: $verified, bio: $bio, barCouncilState: $barCouncilState, courts: $courts, verifiedSince: $verifiedSince, services: $services, reviews: $reviews)';
}


}

/// @nodoc
abstract mixin class $LawyerProfileCopyWith<$Res>  {
  factory $LawyerProfileCopyWith(LawyerProfile value, $Res Function(LawyerProfile) _then) = _$LawyerProfileCopyWithImpl;
@useResult
$Res call({
 String id, String slug, String displayName, String? headline, String? city, String? state, int experienceYears,@JsonKey(fromJson: modesFromJson, toJson: modesToJson) List<ConsultationMode> consultationModes, List<PracticeArea> practiceAreas, List<LawyerLanguage> languages, LawyerRating? rating, ClientPrice? priceFrom, bool verified, String? bio, String? barCouncilState, List<String> courts, DateTime? verifiedSince, List<PublicService> services, ReviewSummary reviews
});


$LawyerRatingCopyWith<$Res>? get rating;$ClientPriceCopyWith<$Res>? get priceFrom;$ReviewSummaryCopyWith<$Res> get reviews;

}
/// @nodoc
class _$LawyerProfileCopyWithImpl<$Res>
    implements $LawyerProfileCopyWith<$Res> {
  _$LawyerProfileCopyWithImpl(this._self, this._then);

  final LawyerProfile _self;
  final $Res Function(LawyerProfile) _then;

/// Create a copy of LawyerProfile
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? slug = null,Object? displayName = null,Object? headline = freezed,Object? city = freezed,Object? state = freezed,Object? experienceYears = null,Object? consultationModes = null,Object? practiceAreas = null,Object? languages = null,Object? rating = freezed,Object? priceFrom = freezed,Object? verified = null,Object? bio = freezed,Object? barCouncilState = freezed,Object? courts = null,Object? verifiedSince = freezed,Object? services = null,Object? reviews = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,slug: null == slug ? _self.slug : slug // ignore: cast_nullable_to_non_nullable
as String,displayName: null == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String,headline: freezed == headline ? _self.headline : headline // ignore: cast_nullable_to_non_nullable
as String?,city: freezed == city ? _self.city : city // ignore: cast_nullable_to_non_nullable
as String?,state: freezed == state ? _self.state : state // ignore: cast_nullable_to_non_nullable
as String?,experienceYears: null == experienceYears ? _self.experienceYears : experienceYears // ignore: cast_nullable_to_non_nullable
as int,consultationModes: null == consultationModes ? _self.consultationModes : consultationModes // ignore: cast_nullable_to_non_nullable
as List<ConsultationMode>,practiceAreas: null == practiceAreas ? _self.practiceAreas : practiceAreas // ignore: cast_nullable_to_non_nullable
as List<PracticeArea>,languages: null == languages ? _self.languages : languages // ignore: cast_nullable_to_non_nullable
as List<LawyerLanguage>,rating: freezed == rating ? _self.rating : rating // ignore: cast_nullable_to_non_nullable
as LawyerRating?,priceFrom: freezed == priceFrom ? _self.priceFrom : priceFrom // ignore: cast_nullable_to_non_nullable
as ClientPrice?,verified: null == verified ? _self.verified : verified // ignore: cast_nullable_to_non_nullable
as bool,bio: freezed == bio ? _self.bio : bio // ignore: cast_nullable_to_non_nullable
as String?,barCouncilState: freezed == barCouncilState ? _self.barCouncilState : barCouncilState // ignore: cast_nullable_to_non_nullable
as String?,courts: null == courts ? _self.courts : courts // ignore: cast_nullable_to_non_nullable
as List<String>,verifiedSince: freezed == verifiedSince ? _self.verifiedSince : verifiedSince // ignore: cast_nullable_to_non_nullable
as DateTime?,services: null == services ? _self.services : services // ignore: cast_nullable_to_non_nullable
as List<PublicService>,reviews: null == reviews ? _self.reviews : reviews // ignore: cast_nullable_to_non_nullable
as ReviewSummary,
  ));
}
/// Create a copy of LawyerProfile
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$LawyerRatingCopyWith<$Res>? get rating {
    if (_self.rating == null) {
    return null;
  }

  return $LawyerRatingCopyWith<$Res>(_self.rating!, (value) {
    return _then(_self.copyWith(rating: value));
  });
}/// Create a copy of LawyerProfile
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ClientPriceCopyWith<$Res>? get priceFrom {
    if (_self.priceFrom == null) {
    return null;
  }

  return $ClientPriceCopyWith<$Res>(_self.priceFrom!, (value) {
    return _then(_self.copyWith(priceFrom: value));
  });
}/// Create a copy of LawyerProfile
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ReviewSummaryCopyWith<$Res> get reviews {
  
  return $ReviewSummaryCopyWith<$Res>(_self.reviews, (value) {
    return _then(_self.copyWith(reviews: value));
  });
}
}


/// Adds pattern-matching-related methods to [LawyerProfile].
extension LawyerProfilePatterns on LawyerProfile {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _LawyerProfile value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _LawyerProfile() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _LawyerProfile value)  $default,){
final _that = this;
switch (_that) {
case _LawyerProfile():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _LawyerProfile value)?  $default,){
final _that = this;
switch (_that) {
case _LawyerProfile() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String slug,  String displayName,  String? headline,  String? city,  String? state,  int experienceYears, @JsonKey(fromJson: modesFromJson, toJson: modesToJson)  List<ConsultationMode> consultationModes,  List<PracticeArea> practiceAreas,  List<LawyerLanguage> languages,  LawyerRating? rating,  ClientPrice? priceFrom,  bool verified,  String? bio,  String? barCouncilState,  List<String> courts,  DateTime? verifiedSince,  List<PublicService> services,  ReviewSummary reviews)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _LawyerProfile() when $default != null:
return $default(_that.id,_that.slug,_that.displayName,_that.headline,_that.city,_that.state,_that.experienceYears,_that.consultationModes,_that.practiceAreas,_that.languages,_that.rating,_that.priceFrom,_that.verified,_that.bio,_that.barCouncilState,_that.courts,_that.verifiedSince,_that.services,_that.reviews);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String slug,  String displayName,  String? headline,  String? city,  String? state,  int experienceYears, @JsonKey(fromJson: modesFromJson, toJson: modesToJson)  List<ConsultationMode> consultationModes,  List<PracticeArea> practiceAreas,  List<LawyerLanguage> languages,  LawyerRating? rating,  ClientPrice? priceFrom,  bool verified,  String? bio,  String? barCouncilState,  List<String> courts,  DateTime? verifiedSince,  List<PublicService> services,  ReviewSummary reviews)  $default,) {final _that = this;
switch (_that) {
case _LawyerProfile():
return $default(_that.id,_that.slug,_that.displayName,_that.headline,_that.city,_that.state,_that.experienceYears,_that.consultationModes,_that.practiceAreas,_that.languages,_that.rating,_that.priceFrom,_that.verified,_that.bio,_that.barCouncilState,_that.courts,_that.verifiedSince,_that.services,_that.reviews);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String slug,  String displayName,  String? headline,  String? city,  String? state,  int experienceYears, @JsonKey(fromJson: modesFromJson, toJson: modesToJson)  List<ConsultationMode> consultationModes,  List<PracticeArea> practiceAreas,  List<LawyerLanguage> languages,  LawyerRating? rating,  ClientPrice? priceFrom,  bool verified,  String? bio,  String? barCouncilState,  List<String> courts,  DateTime? verifiedSince,  List<PublicService> services,  ReviewSummary reviews)?  $default,) {final _that = this;
switch (_that) {
case _LawyerProfile() when $default != null:
return $default(_that.id,_that.slug,_that.displayName,_that.headline,_that.city,_that.state,_that.experienceYears,_that.consultationModes,_that.practiceAreas,_that.languages,_that.rating,_that.priceFrom,_that.verified,_that.bio,_that.barCouncilState,_that.courts,_that.verifiedSince,_that.services,_that.reviews);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _LawyerProfile extends LawyerProfile {
  const _LawyerProfile({required this.id, required this.slug, required this.displayName, this.headline, this.city, this.state, this.experienceYears = 0, @JsonKey(fromJson: modesFromJson, toJson: modesToJson) final  List<ConsultationMode> consultationModes = const <ConsultationMode>[], final  List<PracticeArea> practiceAreas = const <PracticeArea>[], final  List<LawyerLanguage> languages = const <LawyerLanguage>[], this.rating, this.priceFrom, this.verified = false, this.bio, this.barCouncilState, final  List<String> courts = const <String>[], this.verifiedSince, final  List<PublicService> services = const <PublicService>[], this.reviews = const ReviewSummary()}): _consultationModes = consultationModes,_practiceAreas = practiceAreas,_languages = languages,_courts = courts,_services = services,super._();
  factory _LawyerProfile.fromJson(Map<String, dynamic> json) => _$LawyerProfileFromJson(json);

@override final  String id;
@override final  String slug;
@override final  String displayName;
@override final  String? headline;
@override final  String? city;
@override final  String? state;
@override@JsonKey() final  int experienceYears;
 final  List<ConsultationMode> _consultationModes;
@override@JsonKey(fromJson: modesFromJson, toJson: modesToJson) List<ConsultationMode> get consultationModes {
  if (_consultationModes is EqualUnmodifiableListView) return _consultationModes;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_consultationModes);
}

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

@override final  LawyerRating? rating;
@override final  ClientPrice? priceFrom;
@override@JsonKey() final  bool verified;
@override final  String? bio;
@override final  String? barCouncilState;
 final  List<String> _courts;
@override@JsonKey() List<String> get courts {
  if (_courts is EqualUnmodifiableListView) return _courts;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_courts);
}

@override final  DateTime? verifiedSince;
 final  List<PublicService> _services;
@override@JsonKey() List<PublicService> get services {
  if (_services is EqualUnmodifiableListView) return _services;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_services);
}

@override@JsonKey() final  ReviewSummary reviews;

/// Create a copy of LawyerProfile
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$LawyerProfileCopyWith<_LawyerProfile> get copyWith => __$LawyerProfileCopyWithImpl<_LawyerProfile>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$LawyerProfileToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _LawyerProfile&&(identical(other.id, id) || other.id == id)&&(identical(other.slug, slug) || other.slug == slug)&&(identical(other.displayName, displayName) || other.displayName == displayName)&&(identical(other.headline, headline) || other.headline == headline)&&(identical(other.city, city) || other.city == city)&&(identical(other.state, state) || other.state == state)&&(identical(other.experienceYears, experienceYears) || other.experienceYears == experienceYears)&&const DeepCollectionEquality().equals(other._consultationModes, _consultationModes)&&const DeepCollectionEquality().equals(other._practiceAreas, _practiceAreas)&&const DeepCollectionEquality().equals(other._languages, _languages)&&(identical(other.rating, rating) || other.rating == rating)&&(identical(other.priceFrom, priceFrom) || other.priceFrom == priceFrom)&&(identical(other.verified, verified) || other.verified == verified)&&(identical(other.bio, bio) || other.bio == bio)&&(identical(other.barCouncilState, barCouncilState) || other.barCouncilState == barCouncilState)&&const DeepCollectionEquality().equals(other._courts, _courts)&&(identical(other.verifiedSince, verifiedSince) || other.verifiedSince == verifiedSince)&&const DeepCollectionEquality().equals(other._services, _services)&&(identical(other.reviews, reviews) || other.reviews == reviews));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hashAll([runtimeType,id,slug,displayName,headline,city,state,experienceYears,const DeepCollectionEquality().hash(_consultationModes),const DeepCollectionEquality().hash(_practiceAreas),const DeepCollectionEquality().hash(_languages),rating,priceFrom,verified,bio,barCouncilState,const DeepCollectionEquality().hash(_courts),verifiedSince,const DeepCollectionEquality().hash(_services),reviews]);

@override
String toString() {
  return 'LawyerProfile(id: $id, slug: $slug, displayName: $displayName, headline: $headline, city: $city, state: $state, experienceYears: $experienceYears, consultationModes: $consultationModes, practiceAreas: $practiceAreas, languages: $languages, rating: $rating, priceFrom: $priceFrom, verified: $verified, bio: $bio, barCouncilState: $barCouncilState, courts: $courts, verifiedSince: $verifiedSince, services: $services, reviews: $reviews)';
}


}

/// @nodoc
abstract mixin class _$LawyerProfileCopyWith<$Res> implements $LawyerProfileCopyWith<$Res> {
  factory _$LawyerProfileCopyWith(_LawyerProfile value, $Res Function(_LawyerProfile) _then) = __$LawyerProfileCopyWithImpl;
@override @useResult
$Res call({
 String id, String slug, String displayName, String? headline, String? city, String? state, int experienceYears,@JsonKey(fromJson: modesFromJson, toJson: modesToJson) List<ConsultationMode> consultationModes, List<PracticeArea> practiceAreas, List<LawyerLanguage> languages, LawyerRating? rating, ClientPrice? priceFrom, bool verified, String? bio, String? barCouncilState, List<String> courts, DateTime? verifiedSince, List<PublicService> services, ReviewSummary reviews
});


@override $LawyerRatingCopyWith<$Res>? get rating;@override $ClientPriceCopyWith<$Res>? get priceFrom;@override $ReviewSummaryCopyWith<$Res> get reviews;

}
/// @nodoc
class __$LawyerProfileCopyWithImpl<$Res>
    implements _$LawyerProfileCopyWith<$Res> {
  __$LawyerProfileCopyWithImpl(this._self, this._then);

  final _LawyerProfile _self;
  final $Res Function(_LawyerProfile) _then;

/// Create a copy of LawyerProfile
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? slug = null,Object? displayName = null,Object? headline = freezed,Object? city = freezed,Object? state = freezed,Object? experienceYears = null,Object? consultationModes = null,Object? practiceAreas = null,Object? languages = null,Object? rating = freezed,Object? priceFrom = freezed,Object? verified = null,Object? bio = freezed,Object? barCouncilState = freezed,Object? courts = null,Object? verifiedSince = freezed,Object? services = null,Object? reviews = null,}) {
  return _then(_LawyerProfile(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,slug: null == slug ? _self.slug : slug // ignore: cast_nullable_to_non_nullable
as String,displayName: null == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String,headline: freezed == headline ? _self.headline : headline // ignore: cast_nullable_to_non_nullable
as String?,city: freezed == city ? _self.city : city // ignore: cast_nullable_to_non_nullable
as String?,state: freezed == state ? _self.state : state // ignore: cast_nullable_to_non_nullable
as String?,experienceYears: null == experienceYears ? _self.experienceYears : experienceYears // ignore: cast_nullable_to_non_nullable
as int,consultationModes: null == consultationModes ? _self._consultationModes : consultationModes // ignore: cast_nullable_to_non_nullable
as List<ConsultationMode>,practiceAreas: null == practiceAreas ? _self._practiceAreas : practiceAreas // ignore: cast_nullable_to_non_nullable
as List<PracticeArea>,languages: null == languages ? _self._languages : languages // ignore: cast_nullable_to_non_nullable
as List<LawyerLanguage>,rating: freezed == rating ? _self.rating : rating // ignore: cast_nullable_to_non_nullable
as LawyerRating?,priceFrom: freezed == priceFrom ? _self.priceFrom : priceFrom // ignore: cast_nullable_to_non_nullable
as ClientPrice?,verified: null == verified ? _self.verified : verified // ignore: cast_nullable_to_non_nullable
as bool,bio: freezed == bio ? _self.bio : bio // ignore: cast_nullable_to_non_nullable
as String?,barCouncilState: freezed == barCouncilState ? _self.barCouncilState : barCouncilState // ignore: cast_nullable_to_non_nullable
as String?,courts: null == courts ? _self._courts : courts // ignore: cast_nullable_to_non_nullable
as List<String>,verifiedSince: freezed == verifiedSince ? _self.verifiedSince : verifiedSince // ignore: cast_nullable_to_non_nullable
as DateTime?,services: null == services ? _self._services : services // ignore: cast_nullable_to_non_nullable
as List<PublicService>,reviews: null == reviews ? _self.reviews : reviews // ignore: cast_nullable_to_non_nullable
as ReviewSummary,
  ));
}

/// Create a copy of LawyerProfile
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$LawyerRatingCopyWith<$Res>? get rating {
    if (_self.rating == null) {
    return null;
  }

  return $LawyerRatingCopyWith<$Res>(_self.rating!, (value) {
    return _then(_self.copyWith(rating: value));
  });
}/// Create a copy of LawyerProfile
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ClientPriceCopyWith<$Res>? get priceFrom {
    if (_self.priceFrom == null) {
    return null;
  }

  return $ClientPriceCopyWith<$Res>(_self.priceFrom!, (value) {
    return _then(_self.copyWith(priceFrom: value));
  });
}/// Create a copy of LawyerProfile
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ReviewSummaryCopyWith<$Res> get reviews {
  
  return $ReviewSummaryCopyWith<$Res>(_self.reviews, (value) {
    return _then(_self.copyWith(reviews: value));
  });
}
}


/// @nodoc
mixin _$Slot {

 DateTime get startAt; DateTime get endAt;
/// Create a copy of Slot
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$SlotCopyWith<Slot> get copyWith => _$SlotCopyWithImpl<Slot>(this as Slot, _$identity);

  /// Serializes this Slot to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Slot&&(identical(other.startAt, startAt) || other.startAt == startAt)&&(identical(other.endAt, endAt) || other.endAt == endAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,startAt,endAt);

@override
String toString() {
  return 'Slot(startAt: $startAt, endAt: $endAt)';
}


}

/// @nodoc
abstract mixin class $SlotCopyWith<$Res>  {
  factory $SlotCopyWith(Slot value, $Res Function(Slot) _then) = _$SlotCopyWithImpl;
@useResult
$Res call({
 DateTime startAt, DateTime endAt
});




}
/// @nodoc
class _$SlotCopyWithImpl<$Res>
    implements $SlotCopyWith<$Res> {
  _$SlotCopyWithImpl(this._self, this._then);

  final Slot _self;
  final $Res Function(Slot) _then;

/// Create a copy of Slot
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? startAt = null,Object? endAt = null,}) {
  return _then(_self.copyWith(
startAt: null == startAt ? _self.startAt : startAt // ignore: cast_nullable_to_non_nullable
as DateTime,endAt: null == endAt ? _self.endAt : endAt // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}

}


/// Adds pattern-matching-related methods to [Slot].
extension SlotPatterns on Slot {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Slot value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Slot() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Slot value)  $default,){
final _that = this;
switch (_that) {
case _Slot():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Slot value)?  $default,){
final _that = this;
switch (_that) {
case _Slot() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( DateTime startAt,  DateTime endAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Slot() when $default != null:
return $default(_that.startAt,_that.endAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( DateTime startAt,  DateTime endAt)  $default,) {final _that = this;
switch (_that) {
case _Slot():
return $default(_that.startAt,_that.endAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( DateTime startAt,  DateTime endAt)?  $default,) {final _that = this;
switch (_that) {
case _Slot() when $default != null:
return $default(_that.startAt,_that.endAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _Slot implements Slot {
  const _Slot({required this.startAt, required this.endAt});
  factory _Slot.fromJson(Map<String, dynamic> json) => _$SlotFromJson(json);

@override final  DateTime startAt;
@override final  DateTime endAt;

/// Create a copy of Slot
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$SlotCopyWith<_Slot> get copyWith => __$SlotCopyWithImpl<_Slot>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$SlotToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _Slot&&(identical(other.startAt, startAt) || other.startAt == startAt)&&(identical(other.endAt, endAt) || other.endAt == endAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,startAt,endAt);

@override
String toString() {
  return 'Slot(startAt: $startAt, endAt: $endAt)';
}


}

/// @nodoc
abstract mixin class _$SlotCopyWith<$Res> implements $SlotCopyWith<$Res> {
  factory _$SlotCopyWith(_Slot value, $Res Function(_Slot) _then) = __$SlotCopyWithImpl;
@override @useResult
$Res call({
 DateTime startAt, DateTime endAt
});




}
/// @nodoc
class __$SlotCopyWithImpl<$Res>
    implements _$SlotCopyWith<$Res> {
  __$SlotCopyWithImpl(this._self, this._then);

  final _Slot _self;
  final $Res Function(_Slot) _then;

/// Create a copy of Slot
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? startAt = null,Object? endAt = null,}) {
  return _then(_Slot(
startAt: null == startAt ? _self.startAt : startAt // ignore: cast_nullable_to_non_nullable
as DateTime,endAt: null == endAt ? _self.endAt : endAt // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}


}


/// @nodoc
mixin _$SlotDay {

 String get date; List<Slot> get slots;
/// Create a copy of SlotDay
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$SlotDayCopyWith<SlotDay> get copyWith => _$SlotDayCopyWithImpl<SlotDay>(this as SlotDay, _$identity);

  /// Serializes this SlotDay to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is SlotDay&&(identical(other.date, date) || other.date == date)&&const DeepCollectionEquality().equals(other.slots, slots));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,date,const DeepCollectionEquality().hash(slots));

@override
String toString() {
  return 'SlotDay(date: $date, slots: $slots)';
}


}

/// @nodoc
abstract mixin class $SlotDayCopyWith<$Res>  {
  factory $SlotDayCopyWith(SlotDay value, $Res Function(SlotDay) _then) = _$SlotDayCopyWithImpl;
@useResult
$Res call({
 String date, List<Slot> slots
});




}
/// @nodoc
class _$SlotDayCopyWithImpl<$Res>
    implements $SlotDayCopyWith<$Res> {
  _$SlotDayCopyWithImpl(this._self, this._then);

  final SlotDay _self;
  final $Res Function(SlotDay) _then;

/// Create a copy of SlotDay
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? date = null,Object? slots = null,}) {
  return _then(_self.copyWith(
date: null == date ? _self.date : date // ignore: cast_nullable_to_non_nullable
as String,slots: null == slots ? _self.slots : slots // ignore: cast_nullable_to_non_nullable
as List<Slot>,
  ));
}

}


/// Adds pattern-matching-related methods to [SlotDay].
extension SlotDayPatterns on SlotDay {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _SlotDay value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _SlotDay() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _SlotDay value)  $default,){
final _that = this;
switch (_that) {
case _SlotDay():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _SlotDay value)?  $default,){
final _that = this;
switch (_that) {
case _SlotDay() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String date,  List<Slot> slots)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _SlotDay() when $default != null:
return $default(_that.date,_that.slots);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String date,  List<Slot> slots)  $default,) {final _that = this;
switch (_that) {
case _SlotDay():
return $default(_that.date,_that.slots);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String date,  List<Slot> slots)?  $default,) {final _that = this;
switch (_that) {
case _SlotDay() when $default != null:
return $default(_that.date,_that.slots);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _SlotDay implements SlotDay {
  const _SlotDay({required this.date, final  List<Slot> slots = const <Slot>[]}): _slots = slots;
  factory _SlotDay.fromJson(Map<String, dynamic> json) => _$SlotDayFromJson(json);

@override final  String date;
 final  List<Slot> _slots;
@override@JsonKey() List<Slot> get slots {
  if (_slots is EqualUnmodifiableListView) return _slots;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_slots);
}


/// Create a copy of SlotDay
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$SlotDayCopyWith<_SlotDay> get copyWith => __$SlotDayCopyWithImpl<_SlotDay>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$SlotDayToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _SlotDay&&(identical(other.date, date) || other.date == date)&&const DeepCollectionEquality().equals(other._slots, _slots));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,date,const DeepCollectionEquality().hash(_slots));

@override
String toString() {
  return 'SlotDay(date: $date, slots: $slots)';
}


}

/// @nodoc
abstract mixin class _$SlotDayCopyWith<$Res> implements $SlotDayCopyWith<$Res> {
  factory _$SlotDayCopyWith(_SlotDay value, $Res Function(_SlotDay) _then) = __$SlotDayCopyWithImpl;
@override @useResult
$Res call({
 String date, List<Slot> slots
});




}
/// @nodoc
class __$SlotDayCopyWithImpl<$Res>
    implements _$SlotDayCopyWith<$Res> {
  __$SlotDayCopyWithImpl(this._self, this._then);

  final _SlotDay _self;
  final $Res Function(_SlotDay) _then;

/// Create a copy of SlotDay
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? date = null,Object? slots = null,}) {
  return _then(_SlotDay(
date: null == date ? _self.date : date // ignore: cast_nullable_to_non_nullable
as String,slots: null == slots ? _self._slots : slots // ignore: cast_nullable_to_non_nullable
as List<Slot>,
  ));
}


}


/// @nodoc
mixin _$LawyerAvailability {

 String get timezone; int get durationMinutes; List<SlotDay> get days;
/// Create a copy of LawyerAvailability
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LawyerAvailabilityCopyWith<LawyerAvailability> get copyWith => _$LawyerAvailabilityCopyWithImpl<LawyerAvailability>(this as LawyerAvailability, _$identity);

  /// Serializes this LawyerAvailability to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is LawyerAvailability&&(identical(other.timezone, timezone) || other.timezone == timezone)&&(identical(other.durationMinutes, durationMinutes) || other.durationMinutes == durationMinutes)&&const DeepCollectionEquality().equals(other.days, days));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,timezone,durationMinutes,const DeepCollectionEquality().hash(days));

@override
String toString() {
  return 'LawyerAvailability(timezone: $timezone, durationMinutes: $durationMinutes, days: $days)';
}


}

/// @nodoc
abstract mixin class $LawyerAvailabilityCopyWith<$Res>  {
  factory $LawyerAvailabilityCopyWith(LawyerAvailability value, $Res Function(LawyerAvailability) _then) = _$LawyerAvailabilityCopyWithImpl;
@useResult
$Res call({
 String timezone, int durationMinutes, List<SlotDay> days
});




}
/// @nodoc
class _$LawyerAvailabilityCopyWithImpl<$Res>
    implements $LawyerAvailabilityCopyWith<$Res> {
  _$LawyerAvailabilityCopyWithImpl(this._self, this._then);

  final LawyerAvailability _self;
  final $Res Function(LawyerAvailability) _then;

/// Create a copy of LawyerAvailability
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? timezone = null,Object? durationMinutes = null,Object? days = null,}) {
  return _then(_self.copyWith(
timezone: null == timezone ? _self.timezone : timezone // ignore: cast_nullable_to_non_nullable
as String,durationMinutes: null == durationMinutes ? _self.durationMinutes : durationMinutes // ignore: cast_nullable_to_non_nullable
as int,days: null == days ? _self.days : days // ignore: cast_nullable_to_non_nullable
as List<SlotDay>,
  ));
}

}


/// Adds pattern-matching-related methods to [LawyerAvailability].
extension LawyerAvailabilityPatterns on LawyerAvailability {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _LawyerAvailability value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _LawyerAvailability() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _LawyerAvailability value)  $default,){
final _that = this;
switch (_that) {
case _LawyerAvailability():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _LawyerAvailability value)?  $default,){
final _that = this;
switch (_that) {
case _LawyerAvailability() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String timezone,  int durationMinutes,  List<SlotDay> days)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _LawyerAvailability() when $default != null:
return $default(_that.timezone,_that.durationMinutes,_that.days);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String timezone,  int durationMinutes,  List<SlotDay> days)  $default,) {final _that = this;
switch (_that) {
case _LawyerAvailability():
return $default(_that.timezone,_that.durationMinutes,_that.days);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String timezone,  int durationMinutes,  List<SlotDay> days)?  $default,) {final _that = this;
switch (_that) {
case _LawyerAvailability() when $default != null:
return $default(_that.timezone,_that.durationMinutes,_that.days);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _LawyerAvailability extends LawyerAvailability {
  const _LawyerAvailability({required this.timezone, required this.durationMinutes, final  List<SlotDay> days = const <SlotDay>[]}): _days = days,super._();
  factory _LawyerAvailability.fromJson(Map<String, dynamic> json) => _$LawyerAvailabilityFromJson(json);

@override final  String timezone;
@override final  int durationMinutes;
 final  List<SlotDay> _days;
@override@JsonKey() List<SlotDay> get days {
  if (_days is EqualUnmodifiableListView) return _days;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_days);
}


/// Create a copy of LawyerAvailability
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$LawyerAvailabilityCopyWith<_LawyerAvailability> get copyWith => __$LawyerAvailabilityCopyWithImpl<_LawyerAvailability>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$LawyerAvailabilityToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _LawyerAvailability&&(identical(other.timezone, timezone) || other.timezone == timezone)&&(identical(other.durationMinutes, durationMinutes) || other.durationMinutes == durationMinutes)&&const DeepCollectionEquality().equals(other._days, _days));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,timezone,durationMinutes,const DeepCollectionEquality().hash(_days));

@override
String toString() {
  return 'LawyerAvailability(timezone: $timezone, durationMinutes: $durationMinutes, days: $days)';
}


}

/// @nodoc
abstract mixin class _$LawyerAvailabilityCopyWith<$Res> implements $LawyerAvailabilityCopyWith<$Res> {
  factory _$LawyerAvailabilityCopyWith(_LawyerAvailability value, $Res Function(_LawyerAvailability) _then) = __$LawyerAvailabilityCopyWithImpl;
@override @useResult
$Res call({
 String timezone, int durationMinutes, List<SlotDay> days
});




}
/// @nodoc
class __$LawyerAvailabilityCopyWithImpl<$Res>
    implements _$LawyerAvailabilityCopyWith<$Res> {
  __$LawyerAvailabilityCopyWithImpl(this._self, this._then);

  final _LawyerAvailability _self;
  final $Res Function(_LawyerAvailability) _then;

/// Create a copy of LawyerAvailability
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? timezone = null,Object? durationMinutes = null,Object? days = null,}) {
  return _then(_LawyerAvailability(
timezone: null == timezone ? _self.timezone : timezone // ignore: cast_nullable_to_non_nullable
as String,durationMinutes: null == durationMinutes ? _self.durationMinutes : durationMinutes // ignore: cast_nullable_to_non_nullable
as int,days: null == days ? _self._days : days // ignore: cast_nullable_to_non_nullable
as List<SlotDay>,
  ));
}


}

// dart format on

// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'lawyer_filters.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$LawyerFilters {

/// Free text (at least 2 characters).
 String? get query;/// Category slug, with its display name for chips.
 String? get categorySlug; String? get categoryName;/// Service slug from `GET /services`, with its display name.
 String? get serviceSlug; String? get serviceName; String? get city;/// ISO 3166-2:IN code.
 String? get state;/// ISO 639 code.
 String? get language; int? get minExperience; ConsultationMode? get mode;/// Fees in paise.
 int? get minFee; int? get maxFee; double? get minRating;/// Only lawyers with a free slot within this many days (1–14).
 int? get availableWithinDays;/// Only lawyers with a free slot on this date.
 DateTime? get availableOn; LawyerSort? get sort;
/// Create a copy of LawyerFilters
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LawyerFiltersCopyWith<LawyerFilters> get copyWith => _$LawyerFiltersCopyWithImpl<LawyerFilters>(this as LawyerFilters, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is LawyerFilters&&(identical(other.query, query) || other.query == query)&&(identical(other.categorySlug, categorySlug) || other.categorySlug == categorySlug)&&(identical(other.categoryName, categoryName) || other.categoryName == categoryName)&&(identical(other.serviceSlug, serviceSlug) || other.serviceSlug == serviceSlug)&&(identical(other.serviceName, serviceName) || other.serviceName == serviceName)&&(identical(other.city, city) || other.city == city)&&(identical(other.state, state) || other.state == state)&&(identical(other.language, language) || other.language == language)&&(identical(other.minExperience, minExperience) || other.minExperience == minExperience)&&(identical(other.mode, mode) || other.mode == mode)&&(identical(other.minFee, minFee) || other.minFee == minFee)&&(identical(other.maxFee, maxFee) || other.maxFee == maxFee)&&(identical(other.minRating, minRating) || other.minRating == minRating)&&(identical(other.availableWithinDays, availableWithinDays) || other.availableWithinDays == availableWithinDays)&&(identical(other.availableOn, availableOn) || other.availableOn == availableOn)&&(identical(other.sort, sort) || other.sort == sort));
}


@override
int get hashCode => Object.hash(runtimeType,query,categorySlug,categoryName,serviceSlug,serviceName,city,state,language,minExperience,mode,minFee,maxFee,minRating,availableWithinDays,availableOn,sort);

@override
String toString() {
  return 'LawyerFilters(query: $query, categorySlug: $categorySlug, categoryName: $categoryName, serviceSlug: $serviceSlug, serviceName: $serviceName, city: $city, state: $state, language: $language, minExperience: $minExperience, mode: $mode, minFee: $minFee, maxFee: $maxFee, minRating: $minRating, availableWithinDays: $availableWithinDays, availableOn: $availableOn, sort: $sort)';
}


}

/// @nodoc
abstract mixin class $LawyerFiltersCopyWith<$Res>  {
  factory $LawyerFiltersCopyWith(LawyerFilters value, $Res Function(LawyerFilters) _then) = _$LawyerFiltersCopyWithImpl;
@useResult
$Res call({
 String? query, String? categorySlug, String? categoryName, String? serviceSlug, String? serviceName, String? city, String? state, String? language, int? minExperience, ConsultationMode? mode, int? minFee, int? maxFee, double? minRating, int? availableWithinDays, DateTime? availableOn, LawyerSort? sort
});




}
/// @nodoc
class _$LawyerFiltersCopyWithImpl<$Res>
    implements $LawyerFiltersCopyWith<$Res> {
  _$LawyerFiltersCopyWithImpl(this._self, this._then);

  final LawyerFilters _self;
  final $Res Function(LawyerFilters) _then;

/// Create a copy of LawyerFilters
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? query = freezed,Object? categorySlug = freezed,Object? categoryName = freezed,Object? serviceSlug = freezed,Object? serviceName = freezed,Object? city = freezed,Object? state = freezed,Object? language = freezed,Object? minExperience = freezed,Object? mode = freezed,Object? minFee = freezed,Object? maxFee = freezed,Object? minRating = freezed,Object? availableWithinDays = freezed,Object? availableOn = freezed,Object? sort = freezed,}) {
  return _then(_self.copyWith(
query: freezed == query ? _self.query : query // ignore: cast_nullable_to_non_nullable
as String?,categorySlug: freezed == categorySlug ? _self.categorySlug : categorySlug // ignore: cast_nullable_to_non_nullable
as String?,categoryName: freezed == categoryName ? _self.categoryName : categoryName // ignore: cast_nullable_to_non_nullable
as String?,serviceSlug: freezed == serviceSlug ? _self.serviceSlug : serviceSlug // ignore: cast_nullable_to_non_nullable
as String?,serviceName: freezed == serviceName ? _self.serviceName : serviceName // ignore: cast_nullable_to_non_nullable
as String?,city: freezed == city ? _self.city : city // ignore: cast_nullable_to_non_nullable
as String?,state: freezed == state ? _self.state : state // ignore: cast_nullable_to_non_nullable
as String?,language: freezed == language ? _self.language : language // ignore: cast_nullable_to_non_nullable
as String?,minExperience: freezed == minExperience ? _self.minExperience : minExperience // ignore: cast_nullable_to_non_nullable
as int?,mode: freezed == mode ? _self.mode : mode // ignore: cast_nullable_to_non_nullable
as ConsultationMode?,minFee: freezed == minFee ? _self.minFee : minFee // ignore: cast_nullable_to_non_nullable
as int?,maxFee: freezed == maxFee ? _self.maxFee : maxFee // ignore: cast_nullable_to_non_nullable
as int?,minRating: freezed == minRating ? _self.minRating : minRating // ignore: cast_nullable_to_non_nullable
as double?,availableWithinDays: freezed == availableWithinDays ? _self.availableWithinDays : availableWithinDays // ignore: cast_nullable_to_non_nullable
as int?,availableOn: freezed == availableOn ? _self.availableOn : availableOn // ignore: cast_nullable_to_non_nullable
as DateTime?,sort: freezed == sort ? _self.sort : sort // ignore: cast_nullable_to_non_nullable
as LawyerSort?,
  ));
}

}


/// Adds pattern-matching-related methods to [LawyerFilters].
extension LawyerFiltersPatterns on LawyerFilters {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _LawyerFilters value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _LawyerFilters() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _LawyerFilters value)  $default,){
final _that = this;
switch (_that) {
case _LawyerFilters():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _LawyerFilters value)?  $default,){
final _that = this;
switch (_that) {
case _LawyerFilters() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String? query,  String? categorySlug,  String? categoryName,  String? serviceSlug,  String? serviceName,  String? city,  String? state,  String? language,  int? minExperience,  ConsultationMode? mode,  int? minFee,  int? maxFee,  double? minRating,  int? availableWithinDays,  DateTime? availableOn,  LawyerSort? sort)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _LawyerFilters() when $default != null:
return $default(_that.query,_that.categorySlug,_that.categoryName,_that.serviceSlug,_that.serviceName,_that.city,_that.state,_that.language,_that.minExperience,_that.mode,_that.minFee,_that.maxFee,_that.minRating,_that.availableWithinDays,_that.availableOn,_that.sort);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String? query,  String? categorySlug,  String? categoryName,  String? serviceSlug,  String? serviceName,  String? city,  String? state,  String? language,  int? minExperience,  ConsultationMode? mode,  int? minFee,  int? maxFee,  double? minRating,  int? availableWithinDays,  DateTime? availableOn,  LawyerSort? sort)  $default,) {final _that = this;
switch (_that) {
case _LawyerFilters():
return $default(_that.query,_that.categorySlug,_that.categoryName,_that.serviceSlug,_that.serviceName,_that.city,_that.state,_that.language,_that.minExperience,_that.mode,_that.minFee,_that.maxFee,_that.minRating,_that.availableWithinDays,_that.availableOn,_that.sort);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String? query,  String? categorySlug,  String? categoryName,  String? serviceSlug,  String? serviceName,  String? city,  String? state,  String? language,  int? minExperience,  ConsultationMode? mode,  int? minFee,  int? maxFee,  double? minRating,  int? availableWithinDays,  DateTime? availableOn,  LawyerSort? sort)?  $default,) {final _that = this;
switch (_that) {
case _LawyerFilters() when $default != null:
return $default(_that.query,_that.categorySlug,_that.categoryName,_that.serviceSlug,_that.serviceName,_that.city,_that.state,_that.language,_that.minExperience,_that.mode,_that.minFee,_that.maxFee,_that.minRating,_that.availableWithinDays,_that.availableOn,_that.sort);case _:
  return null;

}
}

}

/// @nodoc


class _LawyerFilters extends LawyerFilters {
  const _LawyerFilters({this.query, this.categorySlug, this.categoryName, this.serviceSlug, this.serviceName, this.city, this.state, this.language, this.minExperience, this.mode, this.minFee, this.maxFee, this.minRating, this.availableWithinDays, this.availableOn, this.sort}): super._();
  

/// Free text (at least 2 characters).
@override final  String? query;
/// Category slug, with its display name for chips.
@override final  String? categorySlug;
@override final  String? categoryName;
/// Service slug from `GET /services`, with its display name.
@override final  String? serviceSlug;
@override final  String? serviceName;
@override final  String? city;
/// ISO 3166-2:IN code.
@override final  String? state;
/// ISO 639 code.
@override final  String? language;
@override final  int? minExperience;
@override final  ConsultationMode? mode;
/// Fees in paise.
@override final  int? minFee;
@override final  int? maxFee;
@override final  double? minRating;
/// Only lawyers with a free slot within this many days (1–14).
@override final  int? availableWithinDays;
/// Only lawyers with a free slot on this date.
@override final  DateTime? availableOn;
@override final  LawyerSort? sort;

/// Create a copy of LawyerFilters
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$LawyerFiltersCopyWith<_LawyerFilters> get copyWith => __$LawyerFiltersCopyWithImpl<_LawyerFilters>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _LawyerFilters&&(identical(other.query, query) || other.query == query)&&(identical(other.categorySlug, categorySlug) || other.categorySlug == categorySlug)&&(identical(other.categoryName, categoryName) || other.categoryName == categoryName)&&(identical(other.serviceSlug, serviceSlug) || other.serviceSlug == serviceSlug)&&(identical(other.serviceName, serviceName) || other.serviceName == serviceName)&&(identical(other.city, city) || other.city == city)&&(identical(other.state, state) || other.state == state)&&(identical(other.language, language) || other.language == language)&&(identical(other.minExperience, minExperience) || other.minExperience == minExperience)&&(identical(other.mode, mode) || other.mode == mode)&&(identical(other.minFee, minFee) || other.minFee == minFee)&&(identical(other.maxFee, maxFee) || other.maxFee == maxFee)&&(identical(other.minRating, minRating) || other.minRating == minRating)&&(identical(other.availableWithinDays, availableWithinDays) || other.availableWithinDays == availableWithinDays)&&(identical(other.availableOn, availableOn) || other.availableOn == availableOn)&&(identical(other.sort, sort) || other.sort == sort));
}


@override
int get hashCode => Object.hash(runtimeType,query,categorySlug,categoryName,serviceSlug,serviceName,city,state,language,minExperience,mode,minFee,maxFee,minRating,availableWithinDays,availableOn,sort);

@override
String toString() {
  return 'LawyerFilters(query: $query, categorySlug: $categorySlug, categoryName: $categoryName, serviceSlug: $serviceSlug, serviceName: $serviceName, city: $city, state: $state, language: $language, minExperience: $minExperience, mode: $mode, minFee: $minFee, maxFee: $maxFee, minRating: $minRating, availableWithinDays: $availableWithinDays, availableOn: $availableOn, sort: $sort)';
}


}

/// @nodoc
abstract mixin class _$LawyerFiltersCopyWith<$Res> implements $LawyerFiltersCopyWith<$Res> {
  factory _$LawyerFiltersCopyWith(_LawyerFilters value, $Res Function(_LawyerFilters) _then) = __$LawyerFiltersCopyWithImpl;
@override @useResult
$Res call({
 String? query, String? categorySlug, String? categoryName, String? serviceSlug, String? serviceName, String? city, String? state, String? language, int? minExperience, ConsultationMode? mode, int? minFee, int? maxFee, double? minRating, int? availableWithinDays, DateTime? availableOn, LawyerSort? sort
});




}
/// @nodoc
class __$LawyerFiltersCopyWithImpl<$Res>
    implements _$LawyerFiltersCopyWith<$Res> {
  __$LawyerFiltersCopyWithImpl(this._self, this._then);

  final _LawyerFilters _self;
  final $Res Function(_LawyerFilters) _then;

/// Create a copy of LawyerFilters
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? query = freezed,Object? categorySlug = freezed,Object? categoryName = freezed,Object? serviceSlug = freezed,Object? serviceName = freezed,Object? city = freezed,Object? state = freezed,Object? language = freezed,Object? minExperience = freezed,Object? mode = freezed,Object? minFee = freezed,Object? maxFee = freezed,Object? minRating = freezed,Object? availableWithinDays = freezed,Object? availableOn = freezed,Object? sort = freezed,}) {
  return _then(_LawyerFilters(
query: freezed == query ? _self.query : query // ignore: cast_nullable_to_non_nullable
as String?,categorySlug: freezed == categorySlug ? _self.categorySlug : categorySlug // ignore: cast_nullable_to_non_nullable
as String?,categoryName: freezed == categoryName ? _self.categoryName : categoryName // ignore: cast_nullable_to_non_nullable
as String?,serviceSlug: freezed == serviceSlug ? _self.serviceSlug : serviceSlug // ignore: cast_nullable_to_non_nullable
as String?,serviceName: freezed == serviceName ? _self.serviceName : serviceName // ignore: cast_nullable_to_non_nullable
as String?,city: freezed == city ? _self.city : city // ignore: cast_nullable_to_non_nullable
as String?,state: freezed == state ? _self.state : state // ignore: cast_nullable_to_non_nullable
as String?,language: freezed == language ? _self.language : language // ignore: cast_nullable_to_non_nullable
as String?,minExperience: freezed == minExperience ? _self.minExperience : minExperience // ignore: cast_nullable_to_non_nullable
as int?,mode: freezed == mode ? _self.mode : mode // ignore: cast_nullable_to_non_nullable
as ConsultationMode?,minFee: freezed == minFee ? _self.minFee : minFee // ignore: cast_nullable_to_non_nullable
as int?,maxFee: freezed == maxFee ? _self.maxFee : maxFee // ignore: cast_nullable_to_non_nullable
as int?,minRating: freezed == minRating ? _self.minRating : minRating // ignore: cast_nullable_to_non_nullable
as double?,availableWithinDays: freezed == availableWithinDays ? _self.availableWithinDays : availableWithinDays // ignore: cast_nullable_to_non_nullable
as int?,availableOn: freezed == availableOn ? _self.availableOn : availableOn // ignore: cast_nullable_to_non_nullable
as DateTime?,sort: freezed == sort ? _self.sort : sort // ignore: cast_nullable_to_non_nullable
as LawyerSort?,
  ));
}


}

// dart format on

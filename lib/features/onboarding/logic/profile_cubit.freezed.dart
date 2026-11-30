// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'profile_cubit.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$ProfileState {

 ProfileStatus get status; String get weightText; String get heightText; String get ageText; ProfileSex? get sex; ActivityLevel? get activity; BodyGoal? get bodyGoal; Set<RestrictionCategory> get restrictions; String get preferenceText; GoalValue get goal; AppError? get error;
/// Create a copy of ProfileState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ProfileStateCopyWith<ProfileState> get copyWith => _$ProfileStateCopyWithImpl<ProfileState>(this as ProfileState, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as ProfileState;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ProfileState&&(identical(other.status, _this.status) || other.status == _this.status)&&(identical(other.weightText, _this.weightText) || other.weightText == _this.weightText)&&(identical(other.heightText, _this.heightText) || other.heightText == _this.heightText)&&(identical(other.ageText, _this.ageText) || other.ageText == _this.ageText)&&(identical(other.sex, _this.sex) || other.sex == _this.sex)&&(identical(other.activity, _this.activity) || other.activity == _this.activity)&&(identical(other.bodyGoal, _this.bodyGoal) || other.bodyGoal == _this.bodyGoal)&&const DeepCollectionEquality().equals(other.restrictions, _this.restrictions)&&(identical(other.preferenceText, _this.preferenceText) || other.preferenceText == _this.preferenceText)&&(identical(other.goal, _this.goal) || other.goal == _this.goal)&&(identical(other.error, _this.error) || other.error == _this.error));
}


@override
int get hashCode {
  final _this = this as ProfileState;
  return Object.hash(runtimeType,_this.status,_this.weightText,_this.heightText,_this.ageText,_this.sex,_this.activity,_this.bodyGoal,const DeepCollectionEquality().hash(_this.restrictions),_this.preferenceText,_this.goal,_this.error);
}

@override
String toString() {
  final _this = this as ProfileState;
  return 'ProfileState(status: ${_this.status}, weightText: ${_this.weightText}, heightText: ${_this.heightText}, ageText: ${_this.ageText}, sex: ${_this.sex}, activity: ${_this.activity}, bodyGoal: ${_this.bodyGoal}, restrictions: ${_this.restrictions}, preferenceText: ${_this.preferenceText}, goal: ${_this.goal}, error: ${_this.error})';
}


}

/// @nodoc
abstract mixin class $ProfileStateCopyWith<$Res>  {
  factory $ProfileStateCopyWith(ProfileState value, $Res Function(ProfileState) _then) = _$ProfileStateCopyWithImpl;
@useResult
$Res call({
 ProfileStatus status, String weightText, String heightText, String ageText, ProfileSex? sex, ActivityLevel? activity, BodyGoal? bodyGoal, Set<RestrictionCategory> restrictions, String preferenceText, GoalValue goal, AppError? error
});




}
/// @nodoc
class _$ProfileStateCopyWithImpl<$Res>
    implements $ProfileStateCopyWith<$Res> {
  _$ProfileStateCopyWithImpl(this._self, this._then);

  final ProfileState _self;
  final $Res Function(ProfileState) _then;

/// Create a copy of ProfileState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? status = null,Object? weightText = null,Object? heightText = null,Object? ageText = null,Object? sex = freezed,Object? activity = freezed,Object? bodyGoal = freezed,Object? restrictions = null,Object? preferenceText = null,Object? goal = null,Object? error = freezed,}) {
  return _then(ProfileState(
status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as ProfileStatus,weightText: null == weightText ? _self.weightText : weightText // ignore: cast_nullable_to_non_nullable
as String,heightText: null == heightText ? _self.heightText : heightText // ignore: cast_nullable_to_non_nullable
as String,ageText: null == ageText ? _self.ageText : ageText // ignore: cast_nullable_to_non_nullable
as String,sex: freezed == sex ? _self.sex : sex // ignore: cast_nullable_to_non_nullable
as ProfileSex?,activity: freezed == activity ? _self.activity : activity // ignore: cast_nullable_to_non_nullable
as ActivityLevel?,bodyGoal: freezed == bodyGoal ? _self.bodyGoal : bodyGoal // ignore: cast_nullable_to_non_nullable
as BodyGoal?,restrictions: null == restrictions ? _self.restrictions : restrictions // ignore: cast_nullable_to_non_nullable
as Set<RestrictionCategory>,preferenceText: null == preferenceText ? _self.preferenceText : preferenceText // ignore: cast_nullable_to_non_nullable
as String,goal: null == goal ? _self.goal : goal // ignore: cast_nullable_to_non_nullable
as GoalValue,error: freezed == error ? _self.error : error // ignore: cast_nullable_to_non_nullable
as AppError?,
  ));
}

}


/// Adds pattern-matching-related methods to [ProfileState].
extension ProfileStatePatterns on ProfileState {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ProfileState value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ProfileState() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ProfileState value)  $default,){
final _that = this;
switch (_that) {
case _ProfileState():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ProfileState value)?  $default,){
final _that = this;
switch (_that) {
case _ProfileState() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( ProfileStatus status,  String weightText,  String heightText,  String ageText,  ProfileSex? sex,  ActivityLevel? activity,  BodyGoal? bodyGoal,  Set<RestrictionCategory> restrictions,  String preferenceText,  GoalValue goal,  AppError? error)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ProfileState() when $default != null:
return $default(_that.status,_that.weightText,_that.heightText,_that.ageText,_that.sex,_that.activity,_that.bodyGoal,_that.restrictions,_that.preferenceText,_that.goal,_that.error);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( ProfileStatus status,  String weightText,  String heightText,  String ageText,  ProfileSex? sex,  ActivityLevel? activity,  BodyGoal? bodyGoal,  Set<RestrictionCategory> restrictions,  String preferenceText,  GoalValue goal,  AppError? error)  $default,) {final _that = this;
switch (_that) {
case _ProfileState():
return $default(_that.status,_that.weightText,_that.heightText,_that.ageText,_that.sex,_that.activity,_that.bodyGoal,_that.restrictions,_that.preferenceText,_that.goal,_that.error);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( ProfileStatus status,  String weightText,  String heightText,  String ageText,  ProfileSex? sex,  ActivityLevel? activity,  BodyGoal? bodyGoal,  Set<RestrictionCategory> restrictions,  String preferenceText,  GoalValue goal,  AppError? error)?  $default,) {final _that = this;
switch (_that) {
case _ProfileState() when $default != null:
return $default(_that.status,_that.weightText,_that.heightText,_that.ageText,_that.sex,_that.activity,_that.bodyGoal,_that.restrictions,_that.preferenceText,_that.goal,_that.error);case _:
  return null;

}
}

}

/// @nodoc


class _ProfileState extends ProfileState {
  const _ProfileState({this.status = ProfileStatus.idle, this.weightText = '', this.heightText = '', this.ageText = '', this.sex, this.activity, this.bodyGoal,  Set<RestrictionCategory> restrictions = const <RestrictionCategory>{}, this.preferenceText = '', this.goal = const GoalValue(), this.error}): _restrictions = restrictions,super._();
  

@override@JsonKey() final  ProfileStatus status;
@override@JsonKey() final  String weightText;
@override@JsonKey() final  String heightText;
@override@JsonKey() final  String ageText;
@override final  ProfileSex? sex;
@override final  ActivityLevel? activity;
@override final  BodyGoal? bodyGoal;
 final  Set<RestrictionCategory> _restrictions;
@override@JsonKey() Set<RestrictionCategory> get restrictions {
  if (_restrictions is EqualUnmodifiableSetView) return _restrictions;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableSetView(_restrictions);
}

@override@JsonKey() final  String preferenceText;
@override@JsonKey() final  GoalValue goal;
@override final  AppError? error;

/// Create a copy of ProfileState
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ProfileStateCopyWith<_ProfileState> get copyWith => __$ProfileStateCopyWithImpl<_ProfileState>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ProfileState&&(identical(other.status, status) || other.status == status)&&(identical(other.weightText, weightText) || other.weightText == weightText)&&(identical(other.heightText, heightText) || other.heightText == heightText)&&(identical(other.ageText, ageText) || other.ageText == ageText)&&(identical(other.sex, sex) || other.sex == sex)&&(identical(other.activity, activity) || other.activity == activity)&&(identical(other.bodyGoal, bodyGoal) || other.bodyGoal == bodyGoal)&&const DeepCollectionEquality().equals(other.restrictions, _restrictions)&&(identical(other.preferenceText, preferenceText) || other.preferenceText == preferenceText)&&(identical(other.goal, goal) || other.goal == goal)&&(identical(other.error, error) || other.error == error));
}


@override
int get hashCode {
    return Object.hash(runtimeType,status,weightText,heightText,ageText,sex,activity,bodyGoal,const DeepCollectionEquality().hash(_restrictions),preferenceText,goal,error);
}

@override
String toString() {
    return 'ProfileState(status: $status, weightText: $weightText, heightText: $heightText, ageText: $ageText, sex: $sex, activity: $activity, bodyGoal: $bodyGoal, restrictions: $restrictions, preferenceText: $preferenceText, goal: $goal, error: $error)';
}


}

/// @nodoc
abstract mixin class _$ProfileStateCopyWith<$Res> implements $ProfileStateCopyWith<$Res> {
  factory _$ProfileStateCopyWith(_ProfileState value, $Res Function(_ProfileState) _then) = __$ProfileStateCopyWithImpl;
@override @useResult
$Res call({
 ProfileStatus status, String weightText, String heightText, String ageText, ProfileSex? sex, ActivityLevel? activity, BodyGoal? bodyGoal, Set<RestrictionCategory> restrictions, String preferenceText, GoalValue goal, AppError? error
});




}
/// @nodoc
class __$ProfileStateCopyWithImpl<$Res>
    implements _$ProfileStateCopyWith<$Res> {
  __$ProfileStateCopyWithImpl(this._self, this._then);

  final _ProfileState _self;
  final $Res Function(_ProfileState) _then;

/// Create a copy of ProfileState
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? status = null,Object? weightText = null,Object? heightText = null,Object? ageText = null,Object? sex = freezed,Object? activity = freezed,Object? bodyGoal = freezed,Object? restrictions = null,Object? preferenceText = null,Object? goal = null,Object? error = freezed,}) {
  return _then(_ProfileState(
status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as ProfileStatus,weightText: null == weightText ? _self.weightText : weightText // ignore: cast_nullable_to_non_nullable
as String,heightText: null == heightText ? _self.heightText : heightText // ignore: cast_nullable_to_non_nullable
as String,ageText: null == ageText ? _self.ageText : ageText // ignore: cast_nullable_to_non_nullable
as String,sex: freezed == sex ? _self.sex : sex // ignore: cast_nullable_to_non_nullable
as ProfileSex?,activity: freezed == activity ? _self.activity : activity // ignore: cast_nullable_to_non_nullable
as ActivityLevel?,bodyGoal: freezed == bodyGoal ? _self.bodyGoal : bodyGoal // ignore: cast_nullable_to_non_nullable
as BodyGoal?,restrictions: null == restrictions ? _self._restrictions : restrictions // ignore: cast_nullable_to_non_nullable
as Set<RestrictionCategory>,preferenceText: null == preferenceText ? _self.preferenceText : preferenceText // ignore: cast_nullable_to_non_nullable
as String,goal: null == goal ? _self.goal : goal // ignore: cast_nullable_to_non_nullable
as GoalValue,error: freezed == error ? _self.error : error // ignore: cast_nullable_to_non_nullable
as AppError?,
  ));
}


}

// dart format on

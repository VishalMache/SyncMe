// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'sos_event_model.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

T _$identity<T>(T value) => value;

final _privateConstructorUsedError = UnsupportedError(
  'It seems like you constructed your class using `MyClass._()`. This constructor is only meant to be used by freezed and you are not supposed to need it nor use it.\nPlease check the documentation here for more information: https://github.com/rrousselGit/freezed#adding-getters-and-methods-to-our-models',
);

SosEventModel _$SosEventModelFromJson(Map<String, dynamic> json) {
  return _SosEventModel.fromJson(json);
}

/// @nodoc
mixin _$SosEventModel {
  String get id => throw _privateConstructorUsedError;
  String get roomId => throw _privateConstructorUsedError;
  String get triggeredBy => throw _privateConstructorUsedError;
  double get latitude => throw _privateConstructorUsedError;
  double get longitude => throw _privateConstructorUsedError;
  DateTime get triggeredAt => throw _privateConstructorUsedError;
  DateTime? get cancelledAt => throw _privateConstructorUsedError;
  bool get isCancelled => throw _privateConstructorUsedError;
  int get notifiedCount =>
      throw _privateConstructorUsedError; // Joined from users table
  String? get triggeredByName => throw _privateConstructorUsedError;
  String? get triggeredByAvatarUrl => throw _privateConstructorUsedError;

  /// Serializes this SosEventModel to a JSON map.
  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;

  /// Create a copy of SosEventModel
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  $SosEventModelCopyWith<SosEventModel> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $SosEventModelCopyWith<$Res> {
  factory $SosEventModelCopyWith(
    SosEventModel value,
    $Res Function(SosEventModel) then,
  ) = _$SosEventModelCopyWithImpl<$Res, SosEventModel>;
  @useResult
  $Res call({
    String id,
    String roomId,
    String triggeredBy,
    double latitude,
    double longitude,
    DateTime triggeredAt,
    DateTime? cancelledAt,
    bool isCancelled,
    int notifiedCount,
    String? triggeredByName,
    String? triggeredByAvatarUrl,
  });
}

/// @nodoc
class _$SosEventModelCopyWithImpl<$Res, $Val extends SosEventModel>
    implements $SosEventModelCopyWith<$Res> {
  _$SosEventModelCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of SosEventModel
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? id = null,
    Object? roomId = null,
    Object? triggeredBy = null,
    Object? latitude = null,
    Object? longitude = null,
    Object? triggeredAt = null,
    Object? cancelledAt = freezed,
    Object? isCancelled = null,
    Object? notifiedCount = null,
    Object? triggeredByName = freezed,
    Object? triggeredByAvatarUrl = freezed,
  }) {
    return _then(
      _value.copyWith(
            id: null == id
                ? _value.id
                : id // ignore: cast_nullable_to_non_nullable
                      as String,
            roomId: null == roomId
                ? _value.roomId
                : roomId // ignore: cast_nullable_to_non_nullable
                      as String,
            triggeredBy: null == triggeredBy
                ? _value.triggeredBy
                : triggeredBy // ignore: cast_nullable_to_non_nullable
                      as String,
            latitude: null == latitude
                ? _value.latitude
                : latitude // ignore: cast_nullable_to_non_nullable
                      as double,
            longitude: null == longitude
                ? _value.longitude
                : longitude // ignore: cast_nullable_to_non_nullable
                      as double,
            triggeredAt: null == triggeredAt
                ? _value.triggeredAt
                : triggeredAt // ignore: cast_nullable_to_non_nullable
                      as DateTime,
            cancelledAt: freezed == cancelledAt
                ? _value.cancelledAt
                : cancelledAt // ignore: cast_nullable_to_non_nullable
                      as DateTime?,
            isCancelled: null == isCancelled
                ? _value.isCancelled
                : isCancelled // ignore: cast_nullable_to_non_nullable
                      as bool,
            notifiedCount: null == notifiedCount
                ? _value.notifiedCount
                : notifiedCount // ignore: cast_nullable_to_non_nullable
                      as int,
            triggeredByName: freezed == triggeredByName
                ? _value.triggeredByName
                : triggeredByName // ignore: cast_nullable_to_non_nullable
                      as String?,
            triggeredByAvatarUrl: freezed == triggeredByAvatarUrl
                ? _value.triggeredByAvatarUrl
                : triggeredByAvatarUrl // ignore: cast_nullable_to_non_nullable
                      as String?,
          )
          as $Val,
    );
  }
}

/// @nodoc
abstract class _$$SosEventModelImplCopyWith<$Res>
    implements $SosEventModelCopyWith<$Res> {
  factory _$$SosEventModelImplCopyWith(
    _$SosEventModelImpl value,
    $Res Function(_$SosEventModelImpl) then,
  ) = __$$SosEventModelImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call({
    String id,
    String roomId,
    String triggeredBy,
    double latitude,
    double longitude,
    DateTime triggeredAt,
    DateTime? cancelledAt,
    bool isCancelled,
    int notifiedCount,
    String? triggeredByName,
    String? triggeredByAvatarUrl,
  });
}

/// @nodoc
class __$$SosEventModelImplCopyWithImpl<$Res>
    extends _$SosEventModelCopyWithImpl<$Res, _$SosEventModelImpl>
    implements _$$SosEventModelImplCopyWith<$Res> {
  __$$SosEventModelImplCopyWithImpl(
    _$SosEventModelImpl _value,
    $Res Function(_$SosEventModelImpl) _then,
  ) : super(_value, _then);

  /// Create a copy of SosEventModel
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? id = null,
    Object? roomId = null,
    Object? triggeredBy = null,
    Object? latitude = null,
    Object? longitude = null,
    Object? triggeredAt = null,
    Object? cancelledAt = freezed,
    Object? isCancelled = null,
    Object? notifiedCount = null,
    Object? triggeredByName = freezed,
    Object? triggeredByAvatarUrl = freezed,
  }) {
    return _then(
      _$SosEventModelImpl(
        id: null == id
            ? _value.id
            : id // ignore: cast_nullable_to_non_nullable
                  as String,
        roomId: null == roomId
            ? _value.roomId
            : roomId // ignore: cast_nullable_to_non_nullable
                  as String,
        triggeredBy: null == triggeredBy
            ? _value.triggeredBy
            : triggeredBy // ignore: cast_nullable_to_non_nullable
                  as String,
        latitude: null == latitude
            ? _value.latitude
            : latitude // ignore: cast_nullable_to_non_nullable
                  as double,
        longitude: null == longitude
            ? _value.longitude
            : longitude // ignore: cast_nullable_to_non_nullable
                  as double,
        triggeredAt: null == triggeredAt
            ? _value.triggeredAt
            : triggeredAt // ignore: cast_nullable_to_non_nullable
                  as DateTime,
        cancelledAt: freezed == cancelledAt
            ? _value.cancelledAt
            : cancelledAt // ignore: cast_nullable_to_non_nullable
                  as DateTime?,
        isCancelled: null == isCancelled
            ? _value.isCancelled
            : isCancelled // ignore: cast_nullable_to_non_nullable
                  as bool,
        notifiedCount: null == notifiedCount
            ? _value.notifiedCount
            : notifiedCount // ignore: cast_nullable_to_non_nullable
                  as int,
        triggeredByName: freezed == triggeredByName
            ? _value.triggeredByName
            : triggeredByName // ignore: cast_nullable_to_non_nullable
                  as String?,
        triggeredByAvatarUrl: freezed == triggeredByAvatarUrl
            ? _value.triggeredByAvatarUrl
            : triggeredByAvatarUrl // ignore: cast_nullable_to_non_nullable
                  as String?,
      ),
    );
  }
}

/// @nodoc
@JsonSerializable()
class _$SosEventModelImpl implements _SosEventModel {
  const _$SosEventModelImpl({
    required this.id,
    required this.roomId,
    required this.triggeredBy,
    required this.latitude,
    required this.longitude,
    required this.triggeredAt,
    this.cancelledAt,
    this.isCancelled = false,
    this.notifiedCount = 0,
    this.triggeredByName,
    this.triggeredByAvatarUrl,
  });

  factory _$SosEventModelImpl.fromJson(Map<String, dynamic> json) =>
      _$$SosEventModelImplFromJson(json);

  @override
  final String id;
  @override
  final String roomId;
  @override
  final String triggeredBy;
  @override
  final double latitude;
  @override
  final double longitude;
  @override
  final DateTime triggeredAt;
  @override
  final DateTime? cancelledAt;
  @override
  @JsonKey()
  final bool isCancelled;
  @override
  @JsonKey()
  final int notifiedCount;
  // Joined from users table
  @override
  final String? triggeredByName;
  @override
  final String? triggeredByAvatarUrl;

  @override
  String toString() {
    return 'SosEventModel(id: $id, roomId: $roomId, triggeredBy: $triggeredBy, latitude: $latitude, longitude: $longitude, triggeredAt: $triggeredAt, cancelledAt: $cancelledAt, isCancelled: $isCancelled, notifiedCount: $notifiedCount, triggeredByName: $triggeredByName, triggeredByAvatarUrl: $triggeredByAvatarUrl)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$SosEventModelImpl &&
            (identical(other.id, id) || other.id == id) &&
            (identical(other.roomId, roomId) || other.roomId == roomId) &&
            (identical(other.triggeredBy, triggeredBy) ||
                other.triggeredBy == triggeredBy) &&
            (identical(other.latitude, latitude) ||
                other.latitude == latitude) &&
            (identical(other.longitude, longitude) ||
                other.longitude == longitude) &&
            (identical(other.triggeredAt, triggeredAt) ||
                other.triggeredAt == triggeredAt) &&
            (identical(other.cancelledAt, cancelledAt) ||
                other.cancelledAt == cancelledAt) &&
            (identical(other.isCancelled, isCancelled) ||
                other.isCancelled == isCancelled) &&
            (identical(other.notifiedCount, notifiedCount) ||
                other.notifiedCount == notifiedCount) &&
            (identical(other.triggeredByName, triggeredByName) ||
                other.triggeredByName == triggeredByName) &&
            (identical(other.triggeredByAvatarUrl, triggeredByAvatarUrl) ||
                other.triggeredByAvatarUrl == triggeredByAvatarUrl));
  }

  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  int get hashCode => Object.hash(
    runtimeType,
    id,
    roomId,
    triggeredBy,
    latitude,
    longitude,
    triggeredAt,
    cancelledAt,
    isCancelled,
    notifiedCount,
    triggeredByName,
    triggeredByAvatarUrl,
  );

  /// Create a copy of SosEventModel
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$SosEventModelImplCopyWith<_$SosEventModelImpl> get copyWith =>
      __$$SosEventModelImplCopyWithImpl<_$SosEventModelImpl>(this, _$identity);

  @override
  Map<String, dynamic> toJson() {
    return _$$SosEventModelImplToJson(this);
  }
}

abstract class _SosEventModel implements SosEventModel {
  const factory _SosEventModel({
    required final String id,
    required final String roomId,
    required final String triggeredBy,
    required final double latitude,
    required final double longitude,
    required final DateTime triggeredAt,
    final DateTime? cancelledAt,
    final bool isCancelled,
    final int notifiedCount,
    final String? triggeredByName,
    final String? triggeredByAvatarUrl,
  }) = _$SosEventModelImpl;

  factory _SosEventModel.fromJson(Map<String, dynamic> json) =
      _$SosEventModelImpl.fromJson;

  @override
  String get id;
  @override
  String get roomId;
  @override
  String get triggeredBy;
  @override
  double get latitude;
  @override
  double get longitude;
  @override
  DateTime get triggeredAt;
  @override
  DateTime? get cancelledAt;
  @override
  bool get isCancelled;
  @override
  int get notifiedCount; // Joined from users table
  @override
  String? get triggeredByName;
  @override
  String? get triggeredByAvatarUrl;

  /// Create a copy of SosEventModel
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$SosEventModelImplCopyWith<_$SosEventModelImpl> get copyWith =>
      throw _privateConstructorUsedError;
}

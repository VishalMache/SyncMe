// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'route_log_model.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

T _$identity<T>(T value) => value;

final _privateConstructorUsedError = UnsupportedError(
  'It seems like you constructed your class using `MyClass._()`. This constructor is only meant to be used by freezed and you are not supposed to need it nor use it.\nPlease check the documentation here for more information: https://github.com/rrousselGit/freezed#adding-getters-and-methods-to-our-models',
);

RouteLogModel _$RouteLogModelFromJson(Map<String, dynamic> json) {
  return _RouteLogModel.fromJson(json);
}

/// @nodoc
mixin _$RouteLogModel {
  String get id => throw _privateConstructorUsedError;
  String get roomId => throw _privateConstructorUsedError;
  String get userId => throw _privateConstructorUsedError;
  List<Map<String, dynamic>> get path => throw _privateConstructorUsedError;
  double? get totalDistanceMeters => throw _privateConstructorUsedError;
  int get pointCount => throw _privateConstructorUsedError;
  DateTime get createdAt => throw _privateConstructorUsedError;
  DateTime get updatedAt => throw _privateConstructorUsedError;
  DateTime get expiresAt => throw _privateConstructorUsedError;

  /// Serializes this RouteLogModel to a JSON map.
  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;

  /// Create a copy of RouteLogModel
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  $RouteLogModelCopyWith<RouteLogModel> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $RouteLogModelCopyWith<$Res> {
  factory $RouteLogModelCopyWith(
    RouteLogModel value,
    $Res Function(RouteLogModel) then,
  ) = _$RouteLogModelCopyWithImpl<$Res, RouteLogModel>;
  @useResult
  $Res call({
    String id,
    String roomId,
    String userId,
    List<Map<String, dynamic>> path,
    double? totalDistanceMeters,
    int pointCount,
    DateTime createdAt,
    DateTime updatedAt,
    DateTime expiresAt,
  });
}

/// @nodoc
class _$RouteLogModelCopyWithImpl<$Res, $Val extends RouteLogModel>
    implements $RouteLogModelCopyWith<$Res> {
  _$RouteLogModelCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of RouteLogModel
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? id = null,
    Object? roomId = null,
    Object? userId = null,
    Object? path = null,
    Object? totalDistanceMeters = freezed,
    Object? pointCount = null,
    Object? createdAt = null,
    Object? updatedAt = null,
    Object? expiresAt = null,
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
            userId: null == userId
                ? _value.userId
                : userId // ignore: cast_nullable_to_non_nullable
                      as String,
            path: null == path
                ? _value.path
                : path // ignore: cast_nullable_to_non_nullable
                      as List<Map<String, dynamic>>,
            totalDistanceMeters: freezed == totalDistanceMeters
                ? _value.totalDistanceMeters
                : totalDistanceMeters // ignore: cast_nullable_to_non_nullable
                      as double?,
            pointCount: null == pointCount
                ? _value.pointCount
                : pointCount // ignore: cast_nullable_to_non_nullable
                      as int,
            createdAt: null == createdAt
                ? _value.createdAt
                : createdAt // ignore: cast_nullable_to_non_nullable
                      as DateTime,
            updatedAt: null == updatedAt
                ? _value.updatedAt
                : updatedAt // ignore: cast_nullable_to_non_nullable
                      as DateTime,
            expiresAt: null == expiresAt
                ? _value.expiresAt
                : expiresAt // ignore: cast_nullable_to_non_nullable
                      as DateTime,
          )
          as $Val,
    );
  }
}

/// @nodoc
abstract class _$$RouteLogModelImplCopyWith<$Res>
    implements $RouteLogModelCopyWith<$Res> {
  factory _$$RouteLogModelImplCopyWith(
    _$RouteLogModelImpl value,
    $Res Function(_$RouteLogModelImpl) then,
  ) = __$$RouteLogModelImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call({
    String id,
    String roomId,
    String userId,
    List<Map<String, dynamic>> path,
    double? totalDistanceMeters,
    int pointCount,
    DateTime createdAt,
    DateTime updatedAt,
    DateTime expiresAt,
  });
}

/// @nodoc
class __$$RouteLogModelImplCopyWithImpl<$Res>
    extends _$RouteLogModelCopyWithImpl<$Res, _$RouteLogModelImpl>
    implements _$$RouteLogModelImplCopyWith<$Res> {
  __$$RouteLogModelImplCopyWithImpl(
    _$RouteLogModelImpl _value,
    $Res Function(_$RouteLogModelImpl) _then,
  ) : super(_value, _then);

  /// Create a copy of RouteLogModel
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? id = null,
    Object? roomId = null,
    Object? userId = null,
    Object? path = null,
    Object? totalDistanceMeters = freezed,
    Object? pointCount = null,
    Object? createdAt = null,
    Object? updatedAt = null,
    Object? expiresAt = null,
  }) {
    return _then(
      _$RouteLogModelImpl(
        id: null == id
            ? _value.id
            : id // ignore: cast_nullable_to_non_nullable
                  as String,
        roomId: null == roomId
            ? _value.roomId
            : roomId // ignore: cast_nullable_to_non_nullable
                  as String,
        userId: null == userId
            ? _value.userId
            : userId // ignore: cast_nullable_to_non_nullable
                  as String,
        path: null == path
            ? _value._path
            : path // ignore: cast_nullable_to_non_nullable
                  as List<Map<String, dynamic>>,
        totalDistanceMeters: freezed == totalDistanceMeters
            ? _value.totalDistanceMeters
            : totalDistanceMeters // ignore: cast_nullable_to_non_nullable
                  as double?,
        pointCount: null == pointCount
            ? _value.pointCount
            : pointCount // ignore: cast_nullable_to_non_nullable
                  as int,
        createdAt: null == createdAt
            ? _value.createdAt
            : createdAt // ignore: cast_nullable_to_non_nullable
                  as DateTime,
        updatedAt: null == updatedAt
            ? _value.updatedAt
            : updatedAt // ignore: cast_nullable_to_non_nullable
                  as DateTime,
        expiresAt: null == expiresAt
            ? _value.expiresAt
            : expiresAt // ignore: cast_nullable_to_non_nullable
                  as DateTime,
      ),
    );
  }
}

/// @nodoc
@JsonSerializable()
class _$RouteLogModelImpl implements _RouteLogModel {
  const _$RouteLogModelImpl({
    required this.id,
    required this.roomId,
    required this.userId,
    final List<Map<String, dynamic>> path = const [],
    this.totalDistanceMeters,
    this.pointCount = 0,
    required this.createdAt,
    required this.updatedAt,
    required this.expiresAt,
  }) : _path = path;

  factory _$RouteLogModelImpl.fromJson(Map<String, dynamic> json) =>
      _$$RouteLogModelImplFromJson(json);

  @override
  final String id;
  @override
  final String roomId;
  @override
  final String userId;
  final List<Map<String, dynamic>> _path;
  @override
  @JsonKey()
  List<Map<String, dynamic>> get path {
    if (_path is EqualUnmodifiableListView) return _path;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableListView(_path);
  }

  @override
  final double? totalDistanceMeters;
  @override
  @JsonKey()
  final int pointCount;
  @override
  final DateTime createdAt;
  @override
  final DateTime updatedAt;
  @override
  final DateTime expiresAt;

  @override
  String toString() {
    return 'RouteLogModel(id: $id, roomId: $roomId, userId: $userId, path: $path, totalDistanceMeters: $totalDistanceMeters, pointCount: $pointCount, createdAt: $createdAt, updatedAt: $updatedAt, expiresAt: $expiresAt)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$RouteLogModelImpl &&
            (identical(other.id, id) || other.id == id) &&
            (identical(other.roomId, roomId) || other.roomId == roomId) &&
            (identical(other.userId, userId) || other.userId == userId) &&
            const DeepCollectionEquality().equals(other._path, _path) &&
            (identical(other.totalDistanceMeters, totalDistanceMeters) ||
                other.totalDistanceMeters == totalDistanceMeters) &&
            (identical(other.pointCount, pointCount) ||
                other.pointCount == pointCount) &&
            (identical(other.createdAt, createdAt) ||
                other.createdAt == createdAt) &&
            (identical(other.updatedAt, updatedAt) ||
                other.updatedAt == updatedAt) &&
            (identical(other.expiresAt, expiresAt) ||
                other.expiresAt == expiresAt));
  }

  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  int get hashCode => Object.hash(
    runtimeType,
    id,
    roomId,
    userId,
    const DeepCollectionEquality().hash(_path),
    totalDistanceMeters,
    pointCount,
    createdAt,
    updatedAt,
    expiresAt,
  );

  /// Create a copy of RouteLogModel
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$RouteLogModelImplCopyWith<_$RouteLogModelImpl> get copyWith =>
      __$$RouteLogModelImplCopyWithImpl<_$RouteLogModelImpl>(this, _$identity);

  @override
  Map<String, dynamic> toJson() {
    return _$$RouteLogModelImplToJson(this);
  }
}

abstract class _RouteLogModel implements RouteLogModel {
  const factory _RouteLogModel({
    required final String id,
    required final String roomId,
    required final String userId,
    final List<Map<String, dynamic>> path,
    final double? totalDistanceMeters,
    final int pointCount,
    required final DateTime createdAt,
    required final DateTime updatedAt,
    required final DateTime expiresAt,
  }) = _$RouteLogModelImpl;

  factory _RouteLogModel.fromJson(Map<String, dynamic> json) =
      _$RouteLogModelImpl.fromJson;

  @override
  String get id;
  @override
  String get roomId;
  @override
  String get userId;
  @override
  List<Map<String, dynamic>> get path;
  @override
  double? get totalDistanceMeters;
  @override
  int get pointCount;
  @override
  DateTime get createdAt;
  @override
  DateTime get updatedAt;
  @override
  DateTime get expiresAt;

  /// Create a copy of RouteLogModel
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$RouteLogModelImplCopyWith<_$RouteLogModelImpl> get copyWith =>
      throw _privateConstructorUsedError;
}

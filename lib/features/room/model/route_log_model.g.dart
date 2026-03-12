// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'route_log_model.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_$RouteLogModelImpl _$$RouteLogModelImplFromJson(Map<String, dynamic> json) =>
    _$RouteLogModelImpl(
      id: json['id'] as String,
      roomId: json['room_id'] as String,
      userId: json['user_id'] as String,
      path:
          (json['path'] as List<dynamic>?)
              ?.map((e) => e as Map<String, dynamic>)
              .toList() ??
          const [],
      totalDistanceMeters: (json['total_distance_meters'] as num?)?.toDouble(),
      pointCount: (json['point_count'] as num?)?.toInt() ?? 0,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
      expiresAt: DateTime.parse(json['expires_at'] as String),
    );

Map<String, dynamic> _$$RouteLogModelImplToJson(_$RouteLogModelImpl instance) =>
    <String, dynamic>{
      'id': instance.id,
      'room_id': instance.roomId,
      'user_id': instance.userId,
      'path': instance.path,
      'total_distance_meters': instance.totalDistanceMeters,
      'point_count': instance.pointCount,
      'created_at': instance.createdAt.toIso8601String(),
      'updated_at': instance.updatedAt.toIso8601String(),
      'expires_at': instance.expiresAt.toIso8601String(),
    };

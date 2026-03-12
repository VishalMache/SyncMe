// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'sos_event_model.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_$SosEventModelImpl _$$SosEventModelImplFromJson(Map<String, dynamic> json) =>
    _$SosEventModelImpl(
      id: json['id'] as String,
      roomId: json['room_id'] as String,
      triggeredBy: json['triggered_by'] as String,
      latitude: (json['latitude'] as num).toDouble(),
      longitude: (json['longitude'] as num).toDouble(),
      triggeredAt: DateTime.parse(json['triggered_at'] as String),
      cancelledAt: json['cancelled_at'] == null
          ? null
          : DateTime.parse(json['cancelled_at'] as String),
      isCancelled: json['is_cancelled'] as bool? ?? false,
      notifiedCount: (json['notified_count'] as num?)?.toInt() ?? 0,
      triggeredByName: json['triggered_by_name'] as String?,
      triggeredByAvatarUrl: json['triggered_by_avatar_url'] as String?,
    );

Map<String, dynamic> _$$SosEventModelImplToJson(_$SosEventModelImpl instance) =>
    <String, dynamic>{
      'id': instance.id,
      'room_id': instance.roomId,
      'triggered_by': instance.triggeredBy,
      'latitude': instance.latitude,
      'longitude': instance.longitude,
      'triggered_at': instance.triggeredAt.toIso8601String(),
      'cancelled_at': instance.cancelledAt?.toIso8601String(),
      'is_cancelled': instance.isCancelled,
      'notified_count': instance.notifiedCount,
      'triggered_by_name': instance.triggeredByName,
      'triggered_by_avatar_url': instance.triggeredByAvatarUrl,
    };

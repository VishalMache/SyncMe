// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'shared_pin_model.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_$SharedPinModelImpl _$$SharedPinModelImplFromJson(Map<String, dynamic> json) =>
    _$SharedPinModelImpl(
      id: json['id'] as String,
      roomId: json['room_id'] as String,
      creatorId: json['creator_id'] as String,
      type: json['type'] as String,
      label: json['label'] as String,
      note: json['note'] as String?,
      latitude: (json['latitude'] as num).toDouble(),
      longitude: (json['longitude'] as num).toDouble(),
      isActive: json['is_active'] as bool? ?? true,
      createdAt: DateTime.parse(json['created_at'] as String),
    );

Map<String, dynamic> _$$SharedPinModelImplToJson(
  _$SharedPinModelImpl instance,
) => <String, dynamic>{
  'id': instance.id,
  'room_id': instance.roomId,
  'creator_id': instance.creatorId,
  'type': instance.type,
  'label': instance.label,
  'note': instance.note,
  'latitude': instance.latitude,
  'longitude': instance.longitude,
  'is_active': instance.isActive,
  'created_at': instance.createdAt.toIso8601String(),
};

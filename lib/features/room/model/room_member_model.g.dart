// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'room_member_model.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_$RoomMemberModelImpl _$$RoomMemberModelImplFromJson(
  Map<String, dynamic> json,
) => _$RoomMemberModelImpl(
  id: json['id'] as String,
  roomId: json['room_id'] as String,
  userId: json['user_id'] as String,
  joinedAt: DateTime.parse(json['joined_at'] as String),
  leftAt: json['left_at'] == null
      ? null
      : DateTime.parse(json['left_at'] as String),
  displayName: json['display_name'] as String?,
  avatarUrl: json['avatar_url'] as String?,
  phone: json['phone'] as String?,
);

Map<String, dynamic> _$$RoomMemberModelImplToJson(
  _$RoomMemberModelImpl instance,
) => <String, dynamic>{
  'id': instance.id,
  'room_id': instance.roomId,
  'user_id': instance.userId,
  'joined_at': instance.joinedAt.toIso8601String(),
  'left_at': instance.leftAt?.toIso8601String(),
  'display_name': instance.displayName,
  'avatar_url': instance.avatarUrl,
  'phone': instance.phone,
};

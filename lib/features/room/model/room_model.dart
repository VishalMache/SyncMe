// ignore_for_file: invalid_annotation_target
import 'package:freezed_annotation/freezed_annotation.dart';

part 'room_model.freezed.dart';
part 'room_model.g.dart';

class RoomStatus {
  static const pending = 'pending';
  static const active = 'active';
  static const ended = 'ended';
}

@freezed
class RoomModel with _$RoomModel {
  const factory RoomModel({
    required String id,
    @JsonKey(name: 'group_id') required String groupId,
    @JsonKey(name: 'created_by') required String createdBy,
    required String name,
    String? description,
    @JsonKey(name: 'room_code') String? roomCode,
    @Default('pending') String status,
    @JsonKey(name: 'start_immediately') @Default(false) bool startImmediately,
    @JsonKey(name: 'started_at') DateTime? startedAt,
    @JsonKey(name: 'ended_at') DateTime? endedAt,
    @JsonKey(name: 'max_members') @Default(50) int maxMembers,
    @JsonKey(name: 'created_at') required DateTime createdAt,
    @JsonKey(name: 'updated_at') required DateTime updatedAt,
  }) = _RoomModel;

  factory RoomModel.fromJson(Map<String, dynamic> json) =>
      _$RoomModelFromJson(json);
}

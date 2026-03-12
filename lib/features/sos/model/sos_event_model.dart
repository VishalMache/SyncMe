import 'package:freezed_annotation/freezed_annotation.dart';

part 'sos_event_model.freezed.dart';
part 'sos_event_model.g.dart';

@freezed
class SosEventModel with _$SosEventModel {
  const factory SosEventModel({
    required String id,
    required String roomId,
    required String triggeredBy,
    required double latitude,
    required double longitude,
    required DateTime triggeredAt,
    DateTime? cancelledAt,
    @Default(false) bool isCancelled,
    @Default(0) int notifiedCount,
    // Joined from users table
    String? triggeredByName,
    String? triggeredByAvatarUrl,
  }) = _SosEventModel;

  factory SosEventModel.fromJson(Map<String, dynamic> json) =>
      _$SosEventModelFromJson(json);
}
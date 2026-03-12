import 'package:freezed_annotation/freezed_annotation.dart';

part 'route_log_model.freezed.dart';
part 'route_log_model.g.dart';

@freezed
class RouteLogModel with _$RouteLogModel {
  const factory RouteLogModel({
    required String id,
    required String roomId,
    required String userId,
    @Default([]) List<Map<String, dynamic>> path,
    double? totalDistanceMeters,
    @Default(0) int pointCount,
    required DateTime createdAt,
    required DateTime updatedAt,
    required DateTime expiresAt,
  }) = _RouteLogModel;

  factory RouteLogModel.fromJson(Map<String, dynamic> json) =>
      _$RouteLogModelFromJson(json);
}
import 'package:freezed_annotation/freezed_annotation.dart';

part 'shared_pin_model.freezed.dart';
part 'shared_pin_model.g.dart';

@freezed
class SharedPinModel with _$SharedPinModel {
  const factory SharedPinModel({
    required String id,
    required String roomId,
    required String creatorId,
    required String type,
    required String label,
    String? note,
    required double latitude,
    required double longitude,
    @Default(true) bool isActive,
    required DateTime createdAt,
  }) = _SharedPinModel;

  factory SharedPinModel.fromJson(Map<String, dynamic> json) =>
      _$SharedPinModelFromJson(json);
}
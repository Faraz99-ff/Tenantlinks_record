import 'package:json_annotation/json_annotation.dart';
part 'house_model.g.dart';
@JsonSerializable()
class HouseModel {
  String? id;
  String houseName;
  String location;
  String portionType;
  @JsonKey(defaultValue: '')
  String imageUrl;
  DateTime createdAt;
  @JsonKey(defaultValue: '')
  String localImage;

  HouseModel({
    this.id,
    required this.houseName,
    required this.location,
    required this.portionType,
    required this.imageUrl,
    required this.createdAt,
    required this.localImage,
  });
  factory HouseModel.fromJson(Map<String, dynamic> json) =>
      _$HouseModelFromJson(json);
  Map<String, dynamic> toJson() => _$HouseModelToJson(this);
 
}
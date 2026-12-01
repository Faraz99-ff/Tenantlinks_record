// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'house_model.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

HouseModel _$HouseModelFromJson(Map<String, dynamic> json) => HouseModel(
  id: json['id'] as String?,
  houseName: json['houseName'] as String,
  location: json['location'] as String,
  portionType: json['portionType'] as String,
  imageUrl: json['imageUrl'] as String? ?? '',
  createdAt: DateTime.parse(json['createdAt'] as String),
  localImage: json['localImage'] as String? ?? '',
);

Map<String, dynamic> _$HouseModelToJson(HouseModel instance) =>
    <String, dynamic>{
      'id': instance.id,
      'houseName': instance.houseName,
      'location': instance.location,
      'portionType': instance.portionType,
      'imageUrl': instance.imageUrl,
      'createdAt': instance.createdAt.toIso8601String(),
      'localImage': instance.localImage,
    };

// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'familymember.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

FamilyMember _$FamilyMemberFromJson(Map<String, dynamic> json) => FamilyMember(
  id: json['id'] as String,
  name: json['name'] as String,
  relation: json['relation'] as String,
  age: (json['age'] as num).toInt(),
);

Map<String, dynamic> _$FamilyMemberToJson(FamilyMember instance) =>
    <String, dynamic>{
      'id': instance.id,
      'name': instance.name,
      'relation': instance.relation,
      'age': instance.age,
    };

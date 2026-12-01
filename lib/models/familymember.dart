
import 'package:json_annotation/json_annotation.dart';
part 'familymember.g.dart';
@JsonSerializable()
class FamilyMember {
  String id;
  String name;
  String relation;
  int age;

  FamilyMember({required this.id, required this.name, required this.relation, required this.age});

  factory FamilyMember.fromJson(Map<String, dynamic> json) =>
      _$FamilyMemberFromJson(json);
  Map<String, dynamic> toJson() => _$FamilyMemberToJson(this);
}
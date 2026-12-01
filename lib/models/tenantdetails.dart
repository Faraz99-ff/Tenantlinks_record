import 'package:json_annotation/json_annotation.dart';
part 'tenantdetails.g.dart';

@JsonSerializable()
class PropertyFormModel {
  String? id;
  String? houseId;
  // Personal Information
  String fullName;
  String phoneNumber;
  String cnic;
  String? imageUrl;

  // Property & Portion
  String? selectedProperty;
  String? selectedPortion;

  //Rent Details
  String moveInDate;
  double monthlyAmount;
  double advanceAmount;
  double? initialAdvance;
  String status;
  String? rentmonth;
  String? rentreceivedmonth;

  PropertyFormModel({
    required this.fullName,
    required this.phoneNumber,
    required this.cnic,
    this.imageUrl,
    this.houseId,
    this.selectedProperty,
    this.selectedPortion,
    required this.moveInDate,
    required this.monthlyAmount,
    required this.advanceAmount,
    this.initialAdvance,
    required this.status,
    this.id,
    this.rentmonth,
    this.rentreceivedmonth,
  });

  factory PropertyFormModel.fromJson(Map<String, dynamic> json) =>
      _$PropertyFormModelFromJson(json);
  Map<String, dynamic> toJson() => _$PropertyFormModelToJson(this);
}

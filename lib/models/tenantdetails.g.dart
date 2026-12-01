// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'tenantdetails.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

PropertyFormModel _$PropertyFormModelFromJson(Map<String, dynamic> json) =>
    PropertyFormModel(
      fullName: json['fullName'] as String,
      phoneNumber: json['phoneNumber'] as String,
      cnic: json['cnic'] as String,
      imageUrl: json['imageUrl'] as String?,
      houseId: json['houseId'] as String?,
      selectedProperty: json['selectedProperty'] as String?,
      selectedPortion: json['selectedPortion'] as String?,
      moveInDate: json['moveInDate'] as String,
      monthlyAmount: (json['monthlyAmount'] as num).toDouble(),
      advanceAmount: (json['advanceAmount'] as num).toDouble(),
      initialAdvance: (json['initialAdvance'] as num?)?.toDouble(),
      status: json['status'] as String,
      id: json['id'] as String?,
      rentmonth: json['rentmonth'] as String?,
      rentreceivedmonth: json['rentreceivedmonth'] as String?,
    );

Map<String, dynamic> _$PropertyFormModelToJson(PropertyFormModel instance) =>
    <String, dynamic>{
      'id': instance.id,
      'houseId': instance.houseId,
      'fullName': instance.fullName,
      'phoneNumber': instance.phoneNumber,
      'cnic': instance.cnic,
      'imageUrl': instance.imageUrl,
      'selectedProperty': instance.selectedProperty,
      'selectedPortion': instance.selectedPortion,
      'moveInDate': instance.moveInDate,
      'monthlyAmount': instance.monthlyAmount,
      'advanceAmount': instance.advanceAmount,
      'initialAdvance': instance.initialAdvance,
      'status': instance.status,
      'rentmonth': instance.rentmonth,
      'rentreceivedmonth': instance.rentreceivedmonth,
    };

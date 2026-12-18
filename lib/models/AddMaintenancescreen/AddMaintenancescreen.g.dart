// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'AddMaintenancescreen.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

WorkMaintenanceModel _$WorkMaintenanceModelFromJson(
  Map<String, dynamic> json,
) => WorkMaintenanceModel(
  id: json['id'] as String?,
  tenantName: json['tenantName'] as String,
  propertyName: json['propertyName'] as String,
  workTitle: json['workTitle'] as String,
  amount: (json['amount'] as num).toDouble(),
  date: DateTime.parse(json['date'] as String),
  paidBy: json['paidBy'] as String,
  category: json['category'] as String,
  notes: json['notes'] as String?,
  attachmentName: json['attachmentName'] as String?,
  receiptUrl: json['receiptUrl'] as String?,
  deductFromRent: json['deductFromRent'] as bool? ?? false,
  deductedMonth: json['deductedMonth'] as String?,
  hissa: json['hissa'] as String?,
);

Map<String, dynamic> _$WorkMaintenanceModelToJson(
  WorkMaintenanceModel instance,
) => <String, dynamic>{
  'id': instance.id,
  'tenantName': instance.tenantName,
  'propertyName': instance.propertyName,
  'workTitle': instance.workTitle,
  'amount': instance.amount,
  'date': instance.date.toIso8601String(),
  'paidBy': instance.paidBy,
  'category': instance.category,
  'notes': instance.notes,
  'attachmentName': instance.attachmentName,
  'receiptUrl': instance.receiptUrl,
  'deductFromRent': instance.deductFromRent,
  'deductedMonth': instance.deductedMonth,
  'hissa': instance.hissa,
};

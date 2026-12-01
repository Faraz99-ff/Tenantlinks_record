// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'addrentmodel.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

PaymentModel _$PaymentModelFromJson(Map<String, dynamic> json) => PaymentModel(
  month: json['month'] as String,
  amountPaid: (json['amountPaid'] as num).toDouble(),
  date: json['date'] as String,
  method: json['method'] as String,
  notes: json['notes'] as String,
  createdAt: DateTime.parse(json['createdAt'] as String),
  id: json['id'] as String?,
  status: json['status'] as String?,
  rentStatus: json['rentStatus'] as String?,
  totalMonthlyRent: (json['totalMonthlyRent'] as num?)?.toDouble(),
  maintenanceDeduction: (json['maintenanceDeduction'] as num?)?.toDouble(),
  advanceDeduction: (json['advanceDeduction'] as num?)?.toDouble(),
  additionalAdvance: (json['additionalAdvance'] as num?)?.toDouble(),
  remainingAdvance: (json['remainingAdvance'] as num?)?.toDouble(),
  deductionReason: json['deductionReason'] as String?,
  paymentProofUrl: json['paymentProofUrl'] as String?,
  transactionId: json['transactionId'] as String?,
);

Map<String, dynamic> _$PaymentModelToJson(PaymentModel instance) =>
    <String, dynamic>{
      'id': instance.id,
      'month': instance.month,
      'amountPaid': instance.amountPaid,
      'date': instance.date,
      'method': instance.method,
      'notes': instance.notes,
      'createdAt': instance.createdAt.toIso8601String(),
      'status': instance.status,
      'totalMonthlyRent': instance.totalMonthlyRent,
      'maintenanceDeduction': instance.maintenanceDeduction,
      'advanceDeduction': instance.advanceDeduction,
      'additionalAdvance': instance.additionalAdvance,
      'remainingAdvance': instance.remainingAdvance,
      'deductionReason': instance.deductionReason,
      'paymentProofUrl': instance.paymentProofUrl,
      'transactionId': instance.transactionId,
    };

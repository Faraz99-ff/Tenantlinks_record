

import 'package:json_annotation/json_annotation.dart';
part 'addrentmodel.g.dart';
@JsonSerializable()
class PaymentModel {
  String? id;

  final String month;
  final double amountPaid;
  final String date;
  final String method;
  final String notes;
  final DateTime createdAt;

  // Extended payment & deduction fields matching live Firestore schema
  final String? status;
  @JsonKey(includeToJson: false)
  final String? rentStatus;
  final double? totalMonthlyRent;
  final double? maintenanceDeduction;
  final double? advanceDeduction;
  final double? additionalAdvance;
  final double? remainingAdvance;
  final String? deductionReason;
  final String? paymentProofUrl;
  final String? transactionId;

  PaymentModel({
    required this.month,
    required this.amountPaid,
    required this.date,
    required this.method,
    required this.notes,
    required this.createdAt,
    this.id,
    this.status,
    this.rentStatus,
    this.totalMonthlyRent,
    this.maintenanceDeduction,
    this.advanceDeduction,
    this.additionalAdvance,
    this.remainingAdvance,
    this.deductionReason,
    this.paymentProofUrl,
    this.transactionId,
  });

  /// Resolves status across both newer (`status`) and legacy (`rentStatus`) docs.
  String get displayStatus => status ?? rentStatus ?? 'Paid';

  factory PaymentModel.fromJson(Map<String, dynamic> json) => _$PaymentModelFromJson(json);
  Map<String, dynamic> toJson() => _$PaymentModelToJson(this);
}
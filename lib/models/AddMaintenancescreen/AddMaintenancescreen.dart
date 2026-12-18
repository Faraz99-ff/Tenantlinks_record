import 'package:json_annotation/json_annotation.dart';
part 'AddMaintenancescreen.g.dart';

@JsonSerializable()
class WorkMaintenanceModel {
  final String? id;
  final String tenantName;
  final String propertyName;
  final String workTitle;
  final double amount;
  final DateTime date;
  final String paidBy;
  final String category;
  final String? notes;
  final String? attachmentName;
  final String? receiptUrl;
  @JsonKey(defaultValue: false)
  final bool deductFromRent;
  final String? deductedMonth;
  final String? hissa;

  WorkMaintenanceModel({
    this.id,
    required this.tenantName,
    required this.propertyName,
    required this.workTitle,
    required this.amount,
    required this.date,
    required this.paidBy,
    required this.category,
    this.notes,
    this.attachmentName,
    this.receiptUrl,
    this.deductFromRent = false,
    this.deductedMonth,
    this.hissa,
  });

  /// Returns whether the expense falls in Owner's or Tenant's hissa (share/account).
  String get effectiveHissa =>
      (hissa != null && hissa!.trim().isNotEmpty) ? hissa!.trim() : paidBy;
  factory WorkMaintenanceModel.fromJson(Map<String, dynamic> json) =>
      _$WorkMaintenanceModelFromJson(json);
  Map<String, dynamic> toJson() => _$WorkMaintenanceModelToJson(this);
}

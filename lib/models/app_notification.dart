/// Model representing an in-app notification stored in Firestore `notifications`.
class AppNotificationModel {
  final String id;
  final String title;
  final String message;
  final String type; // 'rent', 'maintenance', 'tenant'
  final String? tenantId;
  final String? tenantName;
  final String? houseId;
  final double? amount;
  final String? month;
  final bool isRead;
  final DateTime createdAt;

  AppNotificationModel({
    required this.id,
    required this.title,
    required this.message,
    required this.type,
    this.tenantId,
    this.tenantName,
    this.houseId,
    this.amount,
    this.month,
    required this.isRead,
    required this.createdAt,
  });

  factory AppNotificationModel.fromJson(
    Map<String, dynamic> json, {
    String? docId,
  }) {
    final rawCreatedAt = json['createdAt'];
    DateTime parsedDate;
    if (rawCreatedAt is String) {
      parsedDate = DateTime.tryParse(rawCreatedAt) ?? DateTime.now();
    } else {
      parsedDate = DateTime.now();
    }

    return AppNotificationModel(
      id: (json['id'] as String?) ?? docId ?? '',
      title: (json['title'] as String?) ?? 'Notification',
      message: (json['message'] as String?) ?? '',
      type: (json['type'] as String?) ?? 'rent',
      tenantId: json['tenantId'] as String?,
      tenantName: json['tenantName'] as String?,
      houseId: json['houseId'] as String?,
      amount: (json['amount'] as num?)?.toDouble(),
      month: json['month'] as String?,
      isRead: (json['isRead'] as bool?) ?? false,
      createdAt: parsedDate,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'message': message,
    'type': type,
    'tenantId': tenantId,
    'tenantName': tenantName,
    'houseId': houseId,
    'amount': amount,
    'month': month,
    'isRead': isRead,
    'createdAt': createdAt.toIso8601String(),
  };
}

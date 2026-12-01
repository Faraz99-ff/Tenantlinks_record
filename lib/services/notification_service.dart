import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

import '../models/app_notification.dart';

/// Manages Firestore-backed in-app notifications for rent, maintenance, and tenants.
class NotificationService {
  static final CollectionReference<Map<String, dynamic>> _col =
      FirebaseFirestore.instance.collection('notifications');

  static final NumberFormat _numFmt = NumberFormat('#,##0');

  /// Streams all notifications ordered newest first.
  static Stream<List<AppNotificationModel>> notificationsStream() {
    return _col.orderBy('createdAt', descending: true).snapshots().map((snap) {
      return snap.docs
          .map((d) => AppNotificationModel.fromJson(d.data(), docId: d.id))
          .toList();
    });
  }

  /// Streams the live count of unread notifications.
  static Stream<int> unreadCountStream() {
    return _col.where('isRead', isEqualTo: false).snapshots().map((snap) {
      return snap.docs.length;
    });
  }

  /// Logs a notification whenever a rent payment is added.
  static Future<void> logRentAdded({
    required String tenantId,
    required String tenantName,
    required String houseId,
    required String month,
    required double amountPaid,
    required String method,
    required String status,
  }) async {
    final formattedAmount = _numFmt.format(amountPaid.toInt());
    await _create(
      title: 'Rent Payment Recorded',
      message:
          'Rs. $formattedAmount received from $tenantName for $month via $method ($status).',
      type: 'rent',
      tenantId: tenantId,
      tenantName: tenantName,
      houseId: houseId,
      amount: amountPaid,
      month: month,
    );
  }

  /// Logs a notification when a maintenance entry is added.
  static Future<void> logMaintenanceAdded({
    required String tenantId,
    required String tenantName,
    required String houseId,
    required String workTitle,
    required double amount,
    required String paidBy,
  }) async {
    final formattedAmount = _numFmt.format(amount.toInt());
    await _create(
      title: 'Maintenance Logged',
      message:
          '$workTitle (Rs. $formattedAmount, paid by $paidBy) added for $tenantName.',
      type: 'maintenance',
      tenantId: tenantId,
      tenantName: tenantName,
      houseId: houseId,
      amount: amount,
    );
  }

  /// Logs a notification when a new tenant is added.
  static Future<void> logTenantAdded({
    required String tenantId,
    required String tenantName,
    required String houseId,
    required String propertyName,
    required String portion,
  }) async {
    await _create(
      title: 'New Tenant Added',
      message: '$tenantName assigned to $portion at $propertyName.',
      type: 'tenant',
      tenantId: tenantId,
      tenantName: tenantName,
      houseId: houseId,
    );
  }

  static Future<void> _create({
    required String title,
    required String message,
    required String type,
    String? tenantId,
    String? tenantName,
    String? houseId,
    double? amount,
    String? month,
  }) async {
    try {
      final docRef = _col.doc();
      final model = AppNotificationModel(
        id: docRef.id,
        title: title,
        message: message,
        type: type,
        tenantId: tenantId,
        tenantName: tenantName,
        houseId: houseId,
        amount: amount,
        month: month,
        isRead: false,
        createdAt: DateTime.now(),
      );
      await docRef.set(model.toJson());
    } catch (e) {
      debugPrint('Notification log error: $e');
    }
  }

  static Future<void> markAsRead(String id) async {
    if (id.isEmpty) return;
    await _col.doc(id).update({'isRead': true});
  }

  static Future<void> markAllAsRead() async {
    final unread = await _col.where('isRead', isEqualTo: false).get();
    if (unread.docs.isEmpty) return;
    final batch = FirebaseFirestore.instance.batch();
    for (final doc in unread.docs) {
      batch.update(doc.reference, {'isRead': true});
    }
    await batch.commit();
  }

  static Future<void> deleteNotification(String id) async {
    if (id.isEmpty) return;
    await _col.doc(id).delete();
  }

  static Future<void> clearAll() async {
    final snap = await _col.get();
    if (snap.docs.isEmpty) return;
    final batch = FirebaseFirestore.instance.batch();
    for (final doc in snap.docs) {
      batch.delete(doc.reference);
    }
    await batch.commit();
  }
}

import 'package:flutter_test/flutter_test.dart';
import 'package:tenant_link/models/AddMaintenancescreen/AddMaintenancescreen.dart';
import 'package:tenant_link/models/addrentmodel/addrentmodel.dart';
import 'package:tenant_link/models/app_notification.dart';
import 'package:tenant_link/models/house_model.dart';
import 'package:tenant_link/models/tenantdetails.dart';
import 'package:tenant_link/services/firestore_helper.dart';
import 'package:tenant_link/widgets/app_ui.dart';

void main() {
  group('Firestore schema model compatibility', () {
    test('PropertyFormModel parses extended live Firestore tenant doc', () {
      final tenant = PropertyFormModel.fromJson({
        'id': 'rBldpyGHvyYP12lBeCcZ',
        'houseId': 'i5e7wNCUBnBbCKJYQ08e',
        'fullName': 'Asad Jamal',
        'phoneNumber': '03340918863',
        'cnic': '1430153762983',
        'imageUrl': 'https://res.cloudinary.com/dy98aous8/image/upload/v1/tenant.jpg',
        'selectedProperty': 'Faraz Property',
        'selectedPortion': 'Upper Portion',
        'moveInDate': '16 Aug 2026',
        'monthlyAmount': 7000.0,
        'advanceAmount': 0.0,
        'initialAdvance': 14000.0,
        'status': 'Leave',
        'rentmonth': null,
        'rentreceivedmonth': null,
      });

      expect(tenant.houseId, 'i5e7wNCUBnBbCKJYQ08e');
      expect(tenant.initialAdvance, 14000.0);
      expect(tenant.imageUrl, contains('cloudinary.com'));
      expect(tenant.toJson()['initialAdvance'], 14000.0);
    });

    test('PaymentModel parses both legacy rentStatus and new deduction fields', () {
      final legacy = PaymentModel.fromJson({
        'id': 'WJLDsDi3qjiOym8F9yrF',
        'month': 'May 2026',
        'amountPaid': 7000,
        'date': '04 Jun 2026',
        'method': 'Cash',
        'notes': '',
        'createdAt': '2026-06-04T15:39:19.511195',
        'rentStatus': 'Paid',
      });
      expect(legacy.displayStatus, 'Paid');

      final modern = PaymentModel.fromJson({
        'id': 'cvB26BEJ7odJkRHuceHD',
        'month': 'September 2026',
        'amountPaid': 7000.0,
        'date': '05 Oct 2026',
        'method': 'EasyPaisa',
        'notes': 'Rs 3500 advance mein add Kar Diya',
        'createdAt': '2026-10-05T21:41:51.679408',
        'status': 'Paid',
        'totalMonthlyRent': 7000.0,
        'maintenanceDeduction': 0.0,
        'advanceDeduction': 0.0,
        'additionalAdvance': 3500.0,
        'remainingAdvance': 14000.0,
        'deductionReason': null,
        'paymentProofUrl': 'https://res.cloudinary.com/dy98aous8/image/upload/v1/proof.jpg',
        'transactionId': '56855201840',
      });
      expect(modern.displayStatus, 'Paid');
      expect(modern.additionalAdvance, 3500.0);
      expect(modern.remainingAdvance, 14000.0);
      expect(modern.transactionId, '56855201840');
      expect(modern.toJson()['status'], 'Paid');
    });

    test('WorkMaintenanceModel parses receiptUrl field', () {
      final work = WorkMaintenanceModel.fromJson({
        'id': '34uRblkhYwjdUMa2PoFz',
        'tenantName': 'Asad Jamal',
        'propertyName': 'Faraz Property',
        'workTitle': 'Electricity work',
        'amount': 1000.0,
        'date': '2026-11-29T16:30:37.210148',
        'paidBy': 'Tenant',
        'category': 'Electrical',
        'notes': null,
        'attachmentName': null,
        'receiptUrl': 'https://res.cloudinary.com/dy98aous8/image/upload/v1/receipt.jpg',
      });
      expect(work.receiptUrl, contains('receipt.jpg'));
      expect(work.toJson()['receiptUrl'], contains('receipt.jpg'));
    });

    test('AppNotificationModel serializes and parses rent notifications', () {
      final n = AppNotificationModel.fromJson({
        'id': 'notif1',
        'title': 'Rent Payment Recorded',
        'message': 'Rs. 7,000 received from Asad Jamal for October 2026.',
        'type': 'rent',
        'tenantId': 't1',
        'tenantName': 'Asad Jamal',
        'houseId': 'h1',
        'amount': 7000,
        'month': 'October 2026',
        'isRead': false,
        'createdAt': '2026-12-01T11:00:00.000',
      });
      expect(n.title, 'Rent Payment Recorded');
      expect(n.amount, 7000.0);
      expect(n.isRead, false);
      expect(n.toJson()['type'], 'rent');
    });

    test('HouseModel safely defaults null imageUrl and localImage to empty string', () {
      final house = HouseModel.fromJson({
        'id': 'h1',
        'houseName': 'Faraz Property',
        'location': 'Lahore',
        'portionType': 'Upper & Lower',
        'imageUrl': null,
        'createdAt': '2026-12-01T11:00:00.000',
        'localImage': null,
      });
      expect(house.imageUrl, '');
      expect(house.localImage, '');
    });

    test('normalizeMediaUrl converts missing, empty, or "null" values to null', () {
      expect(normalizeMediaUrl(null), isNull);
      expect(normalizeMediaUrl(''), isNull);
      expect(normalizeMediaUrl('   '), isNull);
      expect(normalizeMediaUrl('null'), isNull);
      expect(normalizeMediaUrl('NULL'), isNull);
      expect(normalizeMediaUrl('not-a-url'), isNull);
      expect(
        normalizeMediaUrl('http://res.cloudinary.com/dy98aous8/image/upload/test.jpg'),
        'https://res.cloudinary.com/dy98aous8/image/upload/test.jpg',
      );
      expect(
        normalizeMediaUrl(' https://res.cloudinary.com/dy98aous8/image/upload/test.jpg '),
        'https://res.cloudinary.com/dy98aous8/image/upload/test.jpg',
      );
    });

    test('WorkMaintenanceModel and PaymentModel support Cut from Maintenance flow', () {
      final work = WorkMaintenanceModel.fromJson({
        'id': 'w2',
        'tenantName': 'Asad Jamal',
        'propertyName': 'Faraz Property',
        'workTitle': 'Plumbing Repair',
        'amount': 7000,
        'date': '2026-12-18T10:00:00.000',
        'paidBy': 'Owner',
        'category': 'Plumbing',
        'deductFromRent': true,
        'deductedMonth': 'December 2026',
      });
      expect(work.deductFromRent, true);
      expect(work.deductedMonth, 'December 2026');

      final rent = PaymentModel.fromJson({
        'id': 'r2',
        'month': 'December 2026',
        'amountPaid': 0,
        'date': '18 Dec 2026',
        'method': 'Maintenance Adjustment',
        'notes': 'Auto-deducted from Plumbing Repair',
        'createdAt': '2026-12-18T10:00:00.000',
        'status': 'Cut from Maintenance',
        'totalMonthlyRent': 7000,
        'maintenanceDeduction': 7000,
        'deductionReason': 'Plumbing Repair (Owner: Rs. 7000)',
      });
      expect(rent.displayStatus, 'Cut from Maintenance');
      expect(rent.amountPaid, 0.0);
      expect(rent.maintenanceDeduction, 7000.0);
    });

    test('parsePeriodDate sorts mixed rent periods in chronological ascending order', () {
      final raw = [
        'September 2026',
        'October 2026',
        'November 2026',
        'August 2026',
        '12 Jun 2026',
        '01 Jul 2026',
      ];
      final fallback = DateTime(2026, 1, 1);
      final sorted = [...raw]
        ..sort((a, b) =>
            parsePeriodDate(a, fallback).compareTo(parsePeriodDate(b, fallback)));
      expect(sorted, [
        '12 Jun 2026',
        '01 Jul 2026',
        'August 2026',
        'September 2026',
        'October 2026',
        'November 2026',
      ]);
    });
  });
}

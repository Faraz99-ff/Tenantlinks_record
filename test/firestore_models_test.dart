import 'package:flutter_test/flutter_test.dart';
import 'package:tenant_link/models/AddMaintenancescreen/AddMaintenancescreen.dart';
import 'package:tenant_link/models/addrentmodel/addrentmodel.dart';
import 'package:tenant_link/models/tenantdetails.dart';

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
  });
}

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import '../models/tenantdetails.dart';

/// Parses rent period strings like `"October 2026"`, `"12 Jun 2026"`,
/// `"01 Jul 2026"`, or `"Aug 2026"` into a sortable [DateTime].
DateTime parsePeriodDate(String raw, DateTime fallback) {
  final text = raw.trim();
  if (text.isEmpty) return fallback;
  const patterns = [
    'MMMM yyyy',
    'MMM yyyy',
    'dd MMM yyyy',
    'd MMM yyyy',
    'dd MMMM yyyy',
    'd MMMM yyyy',
    'yyyy-MM',
  ];
  for (final pattern in patterns) {
    try {
      return DateFormat(pattern, 'en_US').parseStrict(text);
    } catch (_) {}
  }
  return fallback;
}

/// Resolves the parent `houses/{houseId}` document ID for [tenant].
/// Uses [PropertyFormModel.houseId] when present, falling back to a lookup.
Future<String?> resolveTenantHouseId(PropertyFormModel tenant) async {
  if (tenant.houseId != null && tenant.houseId!.isNotEmpty) {
    return tenant.houseId;
  }
  final tenantId = tenant.id;
  if (tenantId == null || tenantId.isEmpty) return null;

  final houses = await FirebaseFirestore.instance.collection('houses').get();
  for (final doc in houses.docs) {
    final tenantDoc = await doc.reference
        .collection('tenant')
        .doc(tenantId)
        .get();
    if (tenantDoc.exists) {
      tenant.houseId = doc.id;
      return doc.id;
    }
  }
  return null;
}

import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/tenantdetails.dart';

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

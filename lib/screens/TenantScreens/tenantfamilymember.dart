import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../models/familymember.dart';
import '../../models/tenantdetails.dart';
import '../../services/firestore_helper.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_ui.dart';

class FamilyMembersTab extends StatefulWidget {
  final PropertyFormModel tenant;

  const FamilyMembersTab({super.key, required this.tenant});

  @override
  State<FamilyMembersTab> createState() => _FamilyMembersTabState();
}

class _FamilyMembersTabState extends State<FamilyMembersTab>
    with AutomaticKeepAliveClientMixin {
  final nameController = TextEditingController();
  final relationController = TextEditingController();
  final ageController = TextEditingController();

  late Future<String?> _houseIdFuture;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _houseIdFuture = resolveTenantHouseId(widget.tenant);
  }

  @override
  void dispose() {
    nameController.dispose();
    relationController.dispose();
    ageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);

    return FutureBuilder<String?>(
      future: _houseIdFuture,
      builder: (context, houseSnapshot) {
        if (houseSnapshot.connectionState == ConnectionState.waiting) {
          return const AppListSkeleton(itemCount: 4, hasAvatar: false);
        }

        final houseId = houseSnapshot.data;
        if (houseId == null) {
          return const EmptyStateView(
            icon: Icons.home_outlined,
            title: 'Property data path not found',
          );
        }

        return _buildStreamContent(houseId);
      },
    );
  }

  Widget _buildStreamContent(String houseId) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('houses')
          .doc(houseId)
          .collection('tenant')
          .doc(widget.tenant.id)
          .collection('familymember')
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const EmptyStateView(
            icon: Icons.error_outline,
            title: 'Error loading family members',
          );
        }

        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const AppListSkeleton(itemCount: 4, hasAvatar: false);
        }

        final docs = snapshot.data?.docs ?? [];

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
              child: AppCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: AppColors.primaryLight,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.family_restroom_rounded,
                            color: AppColors.primary,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Family Members',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            Text(
                              '${docs.length} registered member(s)',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    ElevatedButton.icon(
                      onPressed: () => _showAddMemberDialog(context, houseId),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('Add'),
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: docs.isEmpty
                  ? const EmptyStateView(
                      icon: Icons.people_outline_rounded,
                      title: 'No family members added',
                      subtitle: 'Tap "+ Add" above to register a family member.',
                    )
                  : _buildMemberList(docs, houseId),
            ),
          ],
        );
      },
    );
  }

  Widget _buildMemberList(List<QueryDocumentSnapshot> docs, String houseId) {
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
      itemCount: docs.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final data = docs[index].data() as Map<String, dynamic>;
        final memberId = docs[index].id;
        final name = (data['name'] ?? '').toString();
        final relation = (data['relation'] ?? 'Member').toString();
        final age = data['age']?.toString() ?? '-';

        return AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: [
              AppAvatar(name: name, radius: 21),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primaryLight,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            relation,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '$age yrs',
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Edit Member',
                    icon: const Icon(
                      Icons.edit_outlined,
                      color: AppColors.primary,
                      size: 19,
                    ),
                    onPressed: () => _showAddMemberDialog(
                      context,
                      houseId,
                      existingId: memberId,
                      existingName: name,
                      existingRelation: relation,
                      existingAge: age,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Delete Member',
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      color: AppColors.danger,
                      size: 20,
                    ),
                    onPressed: () async {
                      await FirebaseFirestore.instance
                          .collection('houses')
                          .doc(houseId)
                          .collection('tenant')
                          .doc(widget.tenant.id)
                          .collection('familymember')
                          .doc(memberId)
                          .delete();
                      if (context.mounted) {
                        AppSnackBar.showInfo(context, 'Family member removed.');
                      }
                    },
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _showAddMemberDialog(
    BuildContext context,
    String houseId, {
    String? existingId,
    String? existingName,
    String? existingRelation,
    String? existingAge,
  }) {
    final isEditing = existingId != null;
    if (isEditing) {
      nameController.text = existingName ?? '';
      relationController.text = existingRelation ?? '';
      ageController.text = (existingAge == '-' ? '' : existingAge) ?? '';
    } else {
      nameController.clear();
      relationController.clear();
      ageController.clear();
    }

    return showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(isEditing ? 'Edit Family Member' : 'Add Family Member'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              decoration: const InputDecoration(labelText: 'Full Name'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: relationController,
              decoration: const InputDecoration(labelText: 'Relation'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: ageController,
              decoration: const InputDecoration(labelText: 'Age'),
              keyboardType: TextInputType.number,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (nameController.text.trim().isEmpty) {
                AppSnackBar.showError(
                  dialogContext,
                  'Please enter the family member name.',
                );
                return;
              }
              try {
                final colRef = FirebaseFirestore.instance
                    .collection('houses')
                    .doc(houseId)
                    .collection('tenant')
                    .doc(widget.tenant.id)
                    .collection('familymember');
                final docRef = isEditing ? colRef.doc(existingId) : colRef.doc();

                final data = FamilyMember(
                  id: docRef.id,
                  name: nameController.text.trim(),
                  relation: relationController.text.trim(),
                  age: int.tryParse(ageController.text.trim()) ?? 0,
                );

                await docRef.set(data.toJson());
                nameController.clear();
                relationController.clear();
                ageController.clear();
                if (dialogContext.mounted) Navigator.pop(dialogContext);
                if (context.mounted) {
                  AppSnackBar.showSuccess(
                    context,
                    isEditing
                        ? 'Family member updated successfully.'
                        : 'Family member added successfully.',
                  );
                }
              } catch (e) {
                if (kDebugMode) print('Error: $e');
                if (context.mounted) {
                  AppSnackBar.showError(
                    context,
                    'Failed to save family member.',
                  );
                }
              }
            },
            child: Text(isEditing ? 'Update Member' : 'Add Member'),
          ),
        ],
      ),
    );
  }
}

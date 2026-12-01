import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../Customwidget/addhouse.dart';
import '../Customwidget/addportion.dart';
import '../Customwidget/addtenants.dart';
import '../models/house_model.dart';
import '../models/tenantdetails.dart';
import '../theme/app_theme.dart';
import '../widgets/app_ui.dart';
import 'TenantScreens/tenantdetails_screen.dart';

class PropertyDetailScreen extends StatefulWidget {
  const PropertyDetailScreen({super.key, required this.house});

  final HouseModel house;

  @override
  State<PropertyDetailScreen> createState() => _PropertyDetailScreenState();
}

class _PropertyDetailScreenState extends State<PropertyDetailScreen> {
  Stream<QuerySnapshot> getPortionsStream() {
    return FirebaseFirestore.instance
        .collection('houses')
        .doc(widget.house.id)
        .collection('tenant')
        .snapshots();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(widget.house.houseName.trim()),
        actions: [
          IconButton(
            tooltip: 'Edit Property',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () async {
              final updated = await showDialog<bool>(
                context: context,
                builder: (_) => AddHouseDialog(existingHouse: widget.house),
              );
              if (updated == true && context.mounted) {
                Navigator.pop(context);
              }
            },
          ),
          IconButton(
            tooltip: 'Delete Property',
            icon: const Icon(
              Icons.delete_outline_rounded,
              color: AppColors.danger,
            ),
            onPressed: _confirmDeleteProperty,
          ),
          IconButton(
            tooltip: 'Add Tenant',
            icon: const Icon(Icons.person_add_alt_1_rounded),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => Addtenant(house: widget.house)),
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Hero Image Card with Gradient Overlay
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: Stack(
                children: [
                  _buildHeroImage(),
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            Colors.black.withValues(alpha: 0.72),
                          ],
                          stops: const [0.45, 1.0],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 14,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primary,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            widget.house.portionType,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          widget.house.houseName.trim(),
                          style: const TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            const Icon(
                              Icons.location_on_outlined,
                              size: 14,
                              color: Colors.white70,
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                widget.house.location,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 12.5,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 22),
            SectionHeader(
              title: 'Portions & Tenants',
              trailing: TextButton.icon(
                onPressed: () {
                  showModalBottomSheet(
                    context: context,
                    isScrollControlled: true,
                    backgroundColor: Colors.white,
                    shape: const RoundedRectangleBorder(
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(24),
                      ),
                    ),
                    builder: (_) => const AddPortionBottomSheet(),
                  );
                },
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Add Portion'),
              ),
            ),
            const SizedBox(height: 10),

            StreamBuilder<QuerySnapshot>(
              stream: getPortionsStream(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: CircularProgressIndicator(),
                    ),
                  );
                }
                if (snapshot.hasError) {
                  return const EmptyStateView(
                    icon: Icons.error_outline,
                    title: 'Something went wrong',
                  );
                }
                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return const AppCard(
                    child: EmptyStateView(
                      icon: Icons.meeting_room_outlined,
                      title: 'No tenants or portions yet',
                      subtitle: 'Tap the person+ icon above to add a tenant.',
                    ),
                  );
                }

                final tenants = snapshot.data!.docs.map((doc) {
                  final t = PropertyFormModel.fromJson(
                    doc.data() as Map<String, dynamic>,
                  );
                  t.id ??= doc.id;
                  t.houseId ??= widget.house.id;
                  return t;
                }).toList();

                return ListView.separated(
                  itemCount: tenants.length,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final tenant = tenants[index];
                    return InkWell(
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => TenantDetailScreen(tenant: tenant),
                        ),
                      ),
                      borderRadius: BorderRadius.circular(16),
                      child: AppCard(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            AppAvatar(
                              name: tenant.fullName,
                              imageUrl: tenant.imageUrl,
                              radius: 22,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    tenant.selectedPortion ?? 'Portion',
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${tenant.fullName} • Rs. ${tenant.monthlyAmount.toInt()}/mo',
                                    style: const TextStyle(
                                      color: AppColors.textMuted,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            StatusBadge(status: tenant.status, compact: true),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),

            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => Addtenant(house: widget.house),
                  ),
                ),
                icon: const Icon(Icons.person_add_alt_1_rounded),
                label: const Text('Add New Tenant'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDeleteProperty() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('Delete Property'),
        content: Text(
          'Are you sure you want to delete "${widget.house.houseName.trim()}"?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || widget.house.id == null) return;
    try {
      await FirebaseFirestore.instance
          .collection('houses')
          .doc(widget.house.id)
          .delete();
      if (!mounted) return;
      AppSnackBar.showSuccess(context, 'Property deleted successfully.');
      Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        AppSnackBar.showError(context, 'Failed to delete property: $e');
      }
    }
  }

  Widget _buildHeroImage() {
    Widget fallback() => Container(
      height: 200,
      width: double.infinity,
      color: AppColors.primaryLight,
      child: const Icon(
        Icons.home_work_rounded,
        size: 64,
        color: AppColors.primary,
      ),
    );

    if (!kIsWeb &&
        widget.house.localImage.isNotEmpty &&
        File(widget.house.localImage).existsSync()) {
      return Image.file(
        File(widget.house.localImage),
        height: 200,
        width: double.infinity,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => fallback(),
      );
    }
    if (widget.house.imageUrl.isNotEmpty) {
      return Image.network(
        widget.house.imageUrl,
        height: 200,
        width: double.infinity,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => fallback(),
      );
    }
    return fallback();
  }
}

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:tenant_link/screens/TenantScreens/tenantdetails_screen.dart';

import '../../Customwidget/propertypicketsheet.dart';
import '../../models/addrentmodel/addrentmodel.dart';
import '../../models/house_model.dart';
import '../../models/tenantdetails.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_ui.dart';

class TenantsScreen extends StatefulWidget {
  const TenantsScreen({super.key});

  @override
  State<TenantsScreen> createState() => _TenantsScreenState();
}

class _TenantsScreenState extends State<TenantsScreen> {
  final TextEditingController searchController = TextEditingController();
  final NumberFormat _numFmt = NumberFormat('#,##0');

  String _selectedFilter = 'All'; // 'All', 'Paid', 'Unpaid', 'Partial'
  bool _showArchive = false;

  late final Stream<QuerySnapshot> _tenantStream;
  late final Stream<QuerySnapshot> _rentStream;

  @override
  void initState() {
    super.initState();
    _tenantStream = FirebaseFirestore.instance
        .collectionGroup('tenant')
        .snapshots();
    _rentStream = FirebaseFirestore.instance
        .collectionGroup('monthlyRent')
        .snapshots();
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  Future<void> _confirmDeleteTenant(PropertyFormModel person) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('Delete Resident'),
        content: Text(
          'Are you sure you want to remove ${person.fullName} from ${person.selectedProperty ?? 'this property'}?',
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
    if (confirmed != true) return;

    try {
      final houseId = person.houseId;
      if (houseId != null && houseId.isNotEmpty && person.id != null) {
        await FirebaseFirestore.instance
            .collection('houses')
            .doc(houseId)
            .collection('tenant')
            .doc(person.id)
            .delete();
        if (mounted) {
          AppSnackBar.showSuccess(
            context,
            '${person.fullName} has been removed.',
          );
        }
      }
    } catch (e) {
      if (mounted) {
        AppSnackBar.showError(context, 'Failed to delete resident: $e');
      }
    }
  }

  Future<void> _openAddTenantSheet() async {
    final snapshot = await FirebaseFirestore.instance
        .collection('houses')
        .get();
    final houses = snapshot.docs
        .map((e) => HouseModel.fromJson(e.data()))
        .toList();
    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => PropertyPickerSheet(houses: houses),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: StreamBuilder<QuerySnapshot>(
          stream: _tenantStream,
          builder: (context, snapshot) {
            return StreamBuilder<QuerySnapshot>(
              stream: _rentStream,
              builder: (context, rentSnapshot) {
                if (snapshot.connectionState == ConnectionState.waiting &&
                    !snapshot.hasData) {
                  return const AppListSkeleton(itemCount: 5);
                }
                if (snapshot.hasError) {
                  return const EmptyStateView(
                    icon: Icons.error_outline,
                    title: 'Unable to load tenants',
                  );
                }

                // Latest payment per tenant
                final Map<String, PaymentModel> latestByTenant = {};
                for (final doc in rentSnapshot.data?.docs ?? []) {
                  final tId = doc.reference.parent.parent?.id;
                  if (tId == null) continue;
                  try {
                    final p = PaymentModel.fromJson(
                      doc.data() as Map<String, dynamic>,
                    );
                    p.id ??= doc.id;
                    final prev = latestByTenant[tId];
                    if (prev == null || p.createdAt.isAfter(prev.createdAt)) {
                      latestByTenant[tId] = p;
                    }
                  } catch (_) {}
                }

                final List<PropertyFormModel> activeTenants = [];
                final List<PropertyFormModel> archivedTenants = [];

                for (final doc in snapshot.data?.docs ?? []) {
                  final t = PropertyFormModel.fromJson(
                    doc.data() as Map<String, dynamic>,
                  );
                  t.id ??= doc.id;
                  t.houseId ??= doc.reference.parent.parent?.id;
                  if (t.status.trim().toLowerCase() == 'leave') {
                    archivedTenants.add(t);
                  } else {
                    activeTenants.add(t);
                  }
                }

                final currentPool = _showArchive
                    ? archivedTenants
                    : activeTenants;

                double totalRent = 0;
                double totalReceived = 0;
                double totalSettled = 0;
                int paidCount = 0;
                int maintCutCount = 0;
                int unpaidCount = 0;
                int partialCount = 0;

                for (final t in currentPool) {
                  final p = latestByTenant[t.id];
                  final expected = p?.totalMonthlyRent ?? t.monthlyAmount;
                  totalRent += expected;

                  final paid = p != null
                      ? p.amountPaid
                      : (t.status.toLowerCase() == 'paid'
                            ? t.monthlyAmount
                            : (t.status.toLowerCase() == 'partial'
                                  ? t.monthlyAmount / 2
                                  : 0.0));
                  final maintDed = p?.maintenanceDeduction ?? 0.0;
                  final advDed = p?.advanceDeduction ?? 0.0;
                  totalReceived += paid;
                  totalSettled += paid + maintDed + advDed;

                  final effStatus = (p?.displayStatus ?? t.status)
                      .trim()
                      .toLowerCase();
                  if (effStatus == 'paid') {
                    paidCount++;
                  } else if (effStatus == 'cut from maintenance') {
                    maintCutCount++;
                  } else if (effStatus == 'partial') {
                    partialCount++;
                  } else if (effStatus == 'unpaid' || effStatus == 'pending') {
                    unpaidCount++;
                  }
                }

                final double totalPending = (totalRent - totalSettled) < 0
                    ? 0
                    : (totalRent - totalSettled);
                final double receivedPct = totalRent > 0
                    ? (totalSettled / totalRent).clamp(0.0, 1.0)
                    : 0.0;

                final q = searchController.text.trim().toLowerCase();
                final filteredTenants = currentPool.where((t) {
                  final p = latestByTenant[t.id];
                  final effStatus = (p?.displayStatus ?? t.status)
                      .trim()
                      .toLowerCase();
                  final matchesStatus =
                      _showArchive ||
                      _selectedFilter == 'All' ||
                      effStatus == _selectedFilter.toLowerCase() ||
                      (_selectedFilter == 'Cut from Maint' &&
                          effStatus == 'cut from maintenance') ||
                      (_selectedFilter == 'Unpaid' && effStatus == 'pending');

                  final matchesQuery =
                      q.isEmpty ||
                      t.fullName.toLowerCase().contains(q) ||
                      (t.selectedProperty ?? '').toLowerCase().contains(q) ||
                      t.phoneNumber.toLowerCase().contains(q) ||
                      t.cnic.toLowerCase().contains(q);

                  return matchesStatus && matchesQuery;
                }).toList();

                final Map<String, List<PropertyFormModel>> groupedData = {};
                for (final t in filteredTenants) {
                  final house = (t.selectedProperty?.trim().isNotEmpty ?? false)
                      ? t.selectedProperty!.trim()
                      : 'Other';
                  groupedData.putIfAbsent(house, () => []).add(t);
                }

                return SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header Row
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              const AppLogo(size: 40, compact: true),
                              const SizedBox(width: 10),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _showArchive
                                        ? 'Archived Residents'
                                        : 'Tenants',
                                    style: const TextStyle(
                                      fontSize: 22,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.textPrimary,
                                      letterSpacing: -0.4,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    _showArchive
                                        ? 'Past & Left Residents History'
                                        : 'Active Residents Directory',
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      color: AppColors.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          ElevatedButton.icon(
                            onPressed: _openAddTenantSheet,
                            icon: const Icon(Icons.add_rounded, size: 18),
                            label: const Text('Add Tenant'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 11,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Brand Blue Gradient Directory Card
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [AppColors.primary, AppColors.primaryDark],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.primary.withValues(alpha: 0.28),
                              blurRadius: 18,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _showArchive
                                          ? 'ARCHIVED DIRECTORY'
                                          : 'ACTIVE DIRECTORY',
                                      style: TextStyle(
                                        color: Colors.white.withValues(
                                          alpha: 0.78,
                                        ),
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 0.8,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.baseline,
                                      textBaseline: TextBaseline.alphabetic,
                                      children: [
                                        Text(
                                          '${currentPool.length}',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 28,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          'Resident${currentPool.length == 1 ? '' : 's'}',
                                          style: TextStyle(
                                            color: Colors.white.withValues(
                                              alpha: 0.9,
                                            ),
                                            fontSize: 15,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                                InkWell(
                                  onTap: () => setState(() {
                                    _showArchive = !_showArchive;
                                    _selectedFilter = 'All';
                                  }),
                                  borderRadius: BorderRadius.circular(20),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 7,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(
                                        alpha: 0.16,
                                      ),
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(
                                        color: Colors.white.withValues(
                                          alpha: 0.25,
                                        ),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          _showArchive
                                              ? Icons.people_outline_rounded
                                              : Icons.history_toggle_off,
                                          color: Colors.white,
                                          size: 14,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          _showArchive
                                              ? 'Active (${activeTenants.length}) >'
                                              : 'Archive (${archivedTenants.length}) >',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),

                            // 3-column Totals Row
                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'TOTAL RENT',
                                        style: TextStyle(
                                          color: Colors.white.withValues(
                                            alpha: 0.72,
                                          ),
                                          fontSize: 10,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      FittedBox(
                                        fit: BoxFit.scaleDown,
                                        alignment: Alignment.centerLeft,
                                        child: Text(
                                          'Rs. ${_numFmt.format(totalRent.toInt())}',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 15,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(
                                        alpha: 0.12,
                                      ),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: Colors.white.withValues(
                                          alpha: 0.16,
                                        ),
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Container(
                                              width: 6,
                                              height: 6,
                                              decoration: const BoxDecoration(
                                                color: Color(0xFF4ADE80),
                                                shape: BoxShape.circle,
                                              ),
                                            ),
                                            const SizedBox(width: 4),
                                            Expanded(
                                              child: Text(
                                                'RECEIVED (MIL GA...',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  color: Colors.white
                                                      .withValues(alpha: 0.8),
                                                  fontSize: 9.5,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 3),
                                        FittedBox(
                                          fit: BoxFit.scaleDown,
                                          alignment: Alignment.centerLeft,
                                          child: Text(
                                            'Rs. ${_numFmt.format(totalReceived.toInt())}',
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 14.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(
                                        alpha: 0.12,
                                      ),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: Colors.white.withValues(
                                          alpha: 0.16,
                                        ),
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Container(
                                              width: 6,
                                              height: 6,
                                              decoration: const BoxDecoration(
                                                color: Color(0xFFF87171),
                                                shape: BoxShape.circle,
                                              ),
                                            ),
                                            const SizedBox(width: 4),
                                            Expanded(
                                              child: Text(
                                                'PENDING (BAQI)',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  color: Colors.white
                                                      .withValues(alpha: 0.8),
                                                  fontSize: 9.5,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 3),
                                        FittedBox(
                                          fit: BoxFit.scaleDown,
                                          alignment: Alignment.centerLeft,
                                          child: Text(
                                            'Rs. ${_numFmt.format(totalPending.toInt())}',
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 14.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),

                            // Progress bar + % Received
                            Row(
                              children: [
                                Expanded(
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(6),
                                    child: LinearProgressIndicator(
                                      value: receivedPct,
                                      minHeight: 6,
                                      backgroundColor: Colors.white.withValues(
                                        alpha: 0.2,
                                      ),
                                      valueColor:
                                          const AlwaysStoppedAnimation<Color>(
                                            Color(0xFF4ADE80),
                                          ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Text(
                                  '${(receivedPct * 100).round()}% Received',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Search Bar
                      TextField(
                        controller: searchController,
                        decoration: InputDecoration(
                          hintText:
                              'Search by resident, property, phone, or CNIC...',
                          hintStyle: const TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 13.5,
                          ),
                          prefixIcon: const Icon(
                            Icons.search_rounded,
                            color: AppColors.primary,
                          ),
                          suffixIcon: searchController.text.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.close, size: 18),
                                  onPressed: () {
                                    searchController.clear();
                                    setState(() {});
                                  },
                                )
                              : null,
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                      const SizedBox(height: 12),

                      // Filter Chips with counts
                      if (!_showArchive) ...[
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              _buildFilterChip(
                                'All',
                                Icons.groups_rounded,
                                currentPool.length,
                              ),
                              _buildFilterChip(
                                'Paid',
                                Icons.check_circle_rounded,
                                paidCount,
                              ),
                              _buildFilterChip(
                                'Cut from Maint',
                                Icons.build_circle_outlined,
                                maintCutCount,
                              ),
                              _buildFilterChip(
                                'Unpaid',
                                Icons.error_outline_rounded,
                                unpaidCount,
                              ),
                              _buildFilterChip(
                                'Partial',
                                Icons.timelapse_rounded,
                                partialCount,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],

                      // Grouped Residents List
                      if (filteredTenants.isEmpty)
                        AppCard(
                          child: EmptyStateView(
                            icon: Icons.people_outline_rounded,
                            title: _showArchive
                                ? 'No archived residents'
                                : 'No matching residents',
                            subtitle:
                                'Try adjusting your search or filter selection.',
                          ),
                        )
                      else
                        ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: groupedData.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 14),
                          itemBuilder: (context, groupIndex) {
                            final entry = groupedData.entries.elementAt(
                              groupIndex,
                            );
                            return AppFadeSlideIn(
                              delayMs: (groupIndex * 60).clamp(0, 240),
                              child: AppCard(
                                padding: EdgeInsets.zero,
                                child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      14,
                                      12,
                                      14,
                                      10,
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Row(
                                          children: [
                                            Container(
                                              padding: const EdgeInsets.all(6),
                                              decoration: BoxDecoration(
                                                color: AppColors.primaryLight,
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                              ),
                                              child: const Icon(
                                                Icons.apartment_rounded,
                                                size: 16,
                                                color: AppColors.primary,
                                              ),
                                            ),
                                            const SizedBox(width: 10),
                                            Text(
                                              entry.key.toUpperCase(),
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w700,
                                                fontSize: 13,
                                                letterSpacing: 0.4,
                                                color: AppColors.textPrimary,
                                              ),
                                            ),
                                          ],
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: AppColors.neutralBg,
                                            borderRadius: BorderRadius.circular(
                                              20,
                                            ),
                                          ),
                                          child: Text(
                                            '${entry.value.length} Resident${entry.value.length == 1 ? '' : 's'}',
                                            style: const TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w600,
                                              color: AppColors.textSecondary,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const Divider(),
                                  ListView.separated(
                                    shrinkWrap: true,
                                    physics:
                                        const NeverScrollableScrollPhysics(),
                                    itemCount: entry.value.length,
                                    separatorBuilder: (_, _) =>
                                        const Divider(indent: 72),
                                    itemBuilder: (context, idx) =>
                                        _buildResidentRow(
                                          entry.value[idx],
                                          latestByTenant[entry.value[idx].id],
                                        ),
                                  ),
                                ],
                              ),
                            ),
                            );
                          },
                        ),
                    ],
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }

  Widget _buildResidentRow(
    PropertyFormModel person,
    PaymentModel? latestPayment,
  ) {
    final double expected =
        latestPayment?.totalMonthlyRent ?? person.monthlyAmount;
    final double paid = latestPayment?.amountPaid ?? person.monthlyAmount;
    final double maintDed = latestPayment?.maintenanceDeduction ?? 0.0;
    final double advDed = latestPayment?.advanceDeduction ?? 0.0;
    final double baqi = (expected - paid - maintDed - advDed) > 0
        ? (expected - paid - maintDed - advDed)
        : 0;
    final String monthText = latestPayment?.month ?? person.rentmonth ?? '';
    final String displayStatus = latestPayment?.displayStatus ?? person.status;

    return AppScaleTap(
      onTap: () => Navigator.push(
        context,
        AppPageRoute(builder: (_) => TenantDetailScreen(tenant: person)),
      ),
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: AppColors.primary.withValues(alpha: 0.45),
                  width: 1.8,
                ),
              ),
              child: AppAvatar(
                name: person.fullName,
                imageUrl: person.imageUrl,
                radius: 23,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    person.fullName,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.neutralBg,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          person.selectedPortion ?? 'Portion',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Rent: Rs. ${_numFmt.format(expected.toInt())}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                  if (monthText.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    RichText(
                      text: TextSpan(
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.textMuted,
                        ),
                        children: [
                          TextSpan(text: '$monthText: '),
                          TextSpan(
                            text: 'Mila: Rs. ${_numFmt.format(paid.toInt())}',
                            style: const TextStyle(
                              color: AppColors.success,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (maintDed > 0)
                            TextSpan(
                              text:
                                  '  •  Maint. Cut: Rs. ${_numFmt.format(maintDed.toInt())}',
                              style: const TextStyle(
                                color: Color(0xFF0F766E),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          if (baqi > 0)
                            TextSpan(
                              text:
                                  '  •  Baqi: Rs. ${_numFmt.format(baqi.toInt())}',
                              style: const TextStyle(
                                color: AppColors.danger,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                StatusBadge(status: displayStatus, compact: true),
                const SizedBox(height: 6),
                InkWell(
                  onTap: () => _confirmDeleteTenant(person),
                  borderRadius: BorderRadius.circular(8),
                  child: const Padding(
                    padding: EdgeInsets.all(4),
                    child: Icon(
                      Icons.delete_outline_rounded,
                      color: AppColors.danger,
                      size: 19,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterChip(String label, IconData icon, int count) {
    final isSelected = _selectedFilter == label;
    return GestureDetector(
      onTap: () => setState(() => _selectedFilter = label),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        margin: const EdgeInsets.only(right: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primary : AppColors.surface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: isSelected ? AppColors.primary : AppColors.border,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 15,
              color: isSelected ? Colors.white : AppColors.textSecondary,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: isSelected ? Colors.white : AppColors.textPrimary,
                fontWeight: FontWeight.w600,
                fontSize: 12.5,
              ),
            ),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: isSelected
                    ? Colors.white.withValues(alpha: 0.22)
                    : AppColors.neutralBg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '$count',
                style: TextStyle(
                  color: isSelected ? Colors.white : AppColors.textSecondary,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

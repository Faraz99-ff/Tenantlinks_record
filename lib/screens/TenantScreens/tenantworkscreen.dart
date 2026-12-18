import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models/AddMaintenancescreen/AddMaintenancescreen.dart';
import '../../models/tenantdetails.dart';
import '../../services/firestore_helper.dart';
import '../../services/maintenance_receipt_pdf.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_ui.dart';
import 'addMaintenancescreen.dart';

class WorkHistoryScreen extends StatefulWidget {
  final PropertyFormModel tenant;
  const WorkHistoryScreen({super.key, required this.tenant});

  @override
  State<WorkHistoryScreen> createState() => _WorkHistoryScreenState();
}

class _WorkHistoryScreenState extends State<WorkHistoryScreen> {
  String selectedFilter = 'All';
  String searchQuery = '';
  String? houseId;
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    _getHouseId();
  }

  Future<void> _getHouseId() async {
    try {
      final resolved = await resolveTenantHouseId(widget.tenant);
      if (mounted) {
        setState(() {
          houseId = resolved;
          isLoading = false;
        });
      }
      return;
    } catch (e) {
      debugPrint('Error fetching house ID: $e');
    }
    if (mounted) setState(() => isLoading = false);
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Scaffold(
        backgroundColor: AppColors.background,
        body: AppListSkeleton(itemCount: 4, hasAvatar: false),
      );
    }

    if (houseId == null) {
      return const Scaffold(
        body: EmptyStateView(
          icon: Icons.home_outlined,
          title: 'Property data not found',
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('houses')
            .doc(houseId)
            .collection('tenant')
            .doc(widget.tenant.id)
            .collection('maintenancework')
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const AppListSkeleton(itemCount: 4, hasAvatar: false);
          }

          final workEntries =
              snapshot.data!.docs
                  .map(
                    (doc) => (
                      docId: doc.id,
                      work: WorkMaintenanceModel.fromJson(
                        doc.data() as Map<String, dynamic>,
                      ),
                    ),
                  )
                  .toList()
                ..sort((a, b) => a.work.date.compareTo(b.work.date));

          final allWorks = workEntries.map((e) => e.work).toList();

          double ownerCost = 0;
          int ownerCount = 0;
          double tenantCost = 0;
          int tenantCount = 0;

          for (final work in allWorks) {
            if (work.effectiveHissa == 'Owner') {
              ownerCost += work.amount;
              ownerCount++;
            } else {
              tenantCost += work.amount;
              tenantCount++;
            }
          }

          final totalExpense = ownerCost + tenantCost;

          final filteredWorks = workEntries.where((entry) {
            final work = entry.work;
            final matchesFilter =
                selectedFilter == 'All' || work.paidBy == selectedFilter;
            final matchesSearch = work.workTitle.toLowerCase().contains(
              searchQuery,
            );
            return matchesFilter && matchesSearch;
          }).toList();

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Search + Add Work + Print Row (matching screenshot)
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 44,
                        child: TextField(
                          decoration: InputDecoration(
                            hintText: 'Search work...',
                            hintStyle: const TextStyle(
                              color: AppColors.textMuted,
                              fontSize: 13,
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 0,
                            ),
                            prefixIcon: const Icon(
                              Icons.search_rounded,
                              color: AppColors.textMuted,
                              size: 20,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(
                                color: AppColors.border,
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(
                                color: AppColors.border,
                              ),
                            ),
                          ),
                          onChanged: (value) => setState(
                            () => searchQuery = value.toLowerCase().trim(),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton.icon(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              AddMaintenanceScreen(tenant: widget.tenant),
                        ),
                      ),
                      icon: const Icon(Icons.add_rounded, size: 17),
                      label: const Text('Add Work'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 11,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    IconButton(
                      tooltip: 'Print Complete Report',
                      onPressed: allWorks.isEmpty
                          ? null
                          : () => MaintenanceReceiptPdf.printCompleteReport(
                              tenant: widget.tenant,
                              works: allWorks,
                              context: context,
                            ),
                      icon: const Icon(
                        Icons.print_rounded,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // 3-Column Stat Cards (Total Works | Owner | Tenant)
                Row(
                  children: [
                    Expanded(
                      child: _WorkStatCard(
                        title: 'Total Works',
                        count: '${allWorks.length}',
                        amount: 'Rs. ${totalExpense.toInt()}',
                        bgColor: AppColors.primaryLight,
                        titleColor: AppColors.primaryDark,
                        amountColor: AppColors.primary,
                        countColor: AppColors.primary,
                        isSelected: selectedFilter == 'All',
                        onTap: () => setState(() => selectedFilter = 'All'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _WorkStatCard(
                        title: 'Owner',
                        count: '$ownerCount',
                        amount: 'Rs. ${ownerCost.toInt()}',
                        bgColor: const Color(0xFFFDECEC),
                        titleColor: const Color(0xFFB91C1C),
                        amountColor: const Color(0xFFB91C1C),
                        countColor: const Color(0xFFB91C1C),
                        isSelected: selectedFilter == 'Owner',
                        onTap: () => setState(() {
                          selectedFilter = selectedFilter == 'Owner'
                              ? 'All'
                              : 'Owner';
                        }),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _WorkStatCard(
                        title: 'Tenant',
                        count: '$tenantCount',
                        amount: 'Rs. ${tenantCost.toInt()}',
                        bgColor: const Color(0xFFFFF5E6),
                        titleColor: const Color(0xFFC2410C),
                        amountColor: const Color(0xFFC2410C),
                        countColor: const Color(0xFFC2410C),
                        isSelected: selectedFilter == 'Tenant',
                        onTap: () => setState(() {
                          selectedFilter = selectedFilter == 'Tenant'
                              ? 'All'
                              : 'Tenant';
                        }),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Filter Pills Row
                Row(
                  children: [
                    _filterPill('All (${allWorks.length})', 'All'),
                    const SizedBox(width: 8),
                    _filterPill('Owner ($ownerCount)', 'Owner'),
                    const SizedBox(width: 8),
                    _filterPill('Tenant ($tenantCount)', 'Tenant'),
                  ],
                ),
                const SizedBox(height: 14),

                // Records List
                if (filteredWorks.isEmpty)
                  const AppCard(
                    child: EmptyStateView(
                      icon: Icons.build_circle_outlined,
                      title: 'No maintenance records',
                      subtitle: 'Tap "+ Add Work" above to log a repair.',
                    ),
                  )
                else
                  ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: filteredWorks.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final entry = filteredWorks[index];
                      final item = entry.work;
                      final docId = entry.docId;
                      final isOwner = item.paidBy == 'Owner';

                      return InkWell(
                        onTap: () => _showWorkDetailDialog(item, docId),
                        borderRadius: BorderRadius.circular(16),
                        child: AppCard(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: isOwner
                                      ? const Color(0xFFFDECEC)
                                      : const Color(0xFFFFF5E6),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  isOwner
                                      ? Icons.build_rounded
                                      : Icons.construction_rounded,
                                  color: isOwner
                                      ? const Color(0xFFDC2626)
                                      : const Color(0xFFD97706),
                                  size: 18,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            item.workTitle,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 14.5,
                                              color: AppColors.textPrimary,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: isOwner
                                                ? const Color(0xFFFDECEC)
                                                : const Color(0xFFFFF5E6),
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                          ),
                                          child: Text(
                                            item.paidBy,
                                            style: TextStyle(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w700,
                                              color: isOwner
                                                  ? const Color(0xFFB91C1C)
                                                  : const Color(0xFFC2410C),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${DateFormat('dd MMM yyyy').format(item.date)} • ${item.category}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppColors.textMuted,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 4,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 7,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: AppColors.primaryLight,
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                          ),
                                          child: Text(
                                            "${item.effectiveHissa}'s Hissa",
                                            style: const TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.primaryDark,
                                            ),
                                          ),
                                        ),
                                        if (item.deductFromRent)
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 7,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFCCFBF1),
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                            ),
                                            child: Text(
                                              item.deductedMonth != null
                                                  ? 'Cut from Rent (${item.deductedMonth})'
                                                  : 'Cut from Rent',
                                              style: const TextStyle(
                                                fontSize: 10,
                                                fontWeight: FontWeight.w700,
                                                color: Color(0xFF0F766E),
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    'Rs. ${item.amount.toInt()}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        tooltip: 'Print Work Voucher',
                                        icon: const Icon(
                                          Icons.print_rounded,
                                          size: 18,
                                          color: AppColors.primary,
                                        ),
                                        padding: const EdgeInsets.all(4),
                                        constraints: const BoxConstraints(),
                                        onPressed: () =>
                                            MaintenanceReceiptPdf.printSingleWork(
                                              tenant: widget.tenant,
                                              work: item,
                                              context: context,
                                            ),
                                      ),
                                      IconButton(
                                        tooltip: 'Edit Work',
                                        icon: const Icon(
                                          Icons.edit_outlined,
                                          size: 18,
                                          color: AppColors.textMuted,
                                        ),
                                        padding: const EdgeInsets.all(4),
                                        constraints: const BoxConstraints(),
                                        onPressed: () => Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (_) =>
                                                AddMaintenanceScreen(
                                                  tenant: widget.tenant,
                                                  existingWork: item,
                                                  existingDocId: docId,
                                                ),
                                          ),
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: 'Delete Work',
                                        icon: const Icon(
                                          Icons.delete_outline_rounded,
                                          size: 18,
                                          color: AppColors.danger,
                                        ),
                                        padding: const EdgeInsets.all(4),
                                        constraints: const BoxConstraints(),
                                        onPressed: () =>
                                            _confirmDeleteWork(docId, item),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                const SizedBox(height: 16),

                // TOTAL SUMMARY Card with Print Complete Report
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'TOTAL SUMMARY',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textMuted,
                          letterSpacing: 0.6,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _summaryRow('Total Works', '${allWorks.length}'),
                      const SizedBox(height: 8),
                      _summaryRow(
                        'Total Expense',
                        'Rs. ${totalExpense.toInt()}',
                        valueColor: AppColors.danger,
                      ),
                      const SizedBox(height: 8),
                      _summaryRow(
                        'Owner / Tenant Split',
                        'Rs. ${ownerCost.toInt()} / Rs. ${tenantCost.toInt()}',
                      ),
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: allWorks.isEmpty
                              ? null
                              : () => MaintenanceReceiptPdf.printCompleteReport(
                                  tenant: widget.tenant,
                                  works: allWorks,
                                  context: context,
                                ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.primary,
                            side: const BorderSide(color: AppColors.primary),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          icon: const Icon(Icons.print_rounded, size: 18),
                          label: const Text(
                            'Print Complete Report',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            AddMaintenanceScreen(tenant: widget.tenant),
                      ),
                    ),
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('Add New Maintenance Entry'),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _filterPill(String label, String value) {
    final isSelected = selectedFilter == value;
    return GestureDetector(
      onTap: () => setState(() => selectedFilter = value),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primaryLight : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected ? AppColors.primary : AppColors.border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: isSelected ? AppColors.primaryDark : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _summaryRow(String label, String value, {Color? valueColor}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 13.5,
            color: AppColors.textSecondary,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: valueColor ?? AppColors.textPrimary,
          ),
        ),
      ],
    );
  }

  void _showWorkDetailDialog(WorkMaintenanceModel item, String docId) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(item.workTitle),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Amount: Rs. ${item.amount.toInt()}'),
              Text('Paid By: ${item.paidBy}'),
              Text("Account / Hissa: ${item.effectiveHissa}'s Hissa"),
              Text('Category: ${item.category}'),
              Text('Date: ${DateFormat('dd MMM yyyy').format(item.date)}'),
              if (item.notes != null && item.notes!.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text('Notes: ${item.notes}'),
                ),
              if (normalizeMediaUrl(item.receiptUrl) != null) ...[
                const SizedBox(height: 12),
                AppNetworkImage(
                  imageUrl: item.receiptUrl,
                  fit: BoxFit.contain,
                  borderRadius: BorderRadius.circular(10),
                  errorLabel: 'Receipt image not found (404)',
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton.icon(
            onPressed: () {
              Navigator.pop(dialogContext);
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => AddMaintenanceScreen(
                    tenant: widget.tenant,
                    existingWork: item,
                    existingDocId: docId,
                  ),
                ),
              );
            },
            icon: const Icon(Icons.edit_outlined, size: 18),
            label: const Text('Edit'),
          ),
          TextButton.icon(
            onPressed: () {
              Navigator.pop(dialogContext);
              _confirmDeleteWork(docId, item);
            },
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            icon: const Icon(Icons.delete_outline_rounded, size: 18),
            label: const Text('Delete'),
          ),
          TextButton.icon(
            onPressed: () {
              Navigator.pop(dialogContext);
              MaintenanceReceiptPdf.printSingleWork(
                tenant: widget.tenant,
                work: item,
                context: context,
              );
            },
            icon: const Icon(Icons.print_rounded, size: 18),
            label: const Text('Print'),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDeleteWork(
    String docId,
    WorkMaintenanceModel item,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('Delete Maintenance Entry'),
        content: Text(
          'Are you sure you want to delete "${item.workTitle}" (Rs. ${item.amount.toInt()})?',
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
    if (confirmed != true || houseId == null) return;
    try {
      await FirebaseFirestore.instance
          .collection('houses')
          .doc(houseId)
          .collection('tenant')
          .doc(widget.tenant.id)
          .collection('maintenancework')
          .doc(docId)
          .delete();
      if (mounted) {
        AppSnackBar.showSuccess(
          context,
          'Maintenance entry "${item.workTitle}" deleted successfully.',
        );
      }
    } catch (e) {
      if (mounted) {
        AppSnackBar.showError(
          context,
          'Failed to delete maintenance entry: $e',
        );
      }
    }
  }
}

class _WorkStatCard extends StatelessWidget {
  final String title;
  final String count;
  final String amount;
  final Color bgColor;
  final Color titleColor;
  final Color amountColor;
  final Color countColor;
  final bool isSelected;
  final VoidCallback onTap;

  const _WorkStatCard({
    required this.title,
    required this.count,
    required this.amount,
    required this.bgColor,
    required this.titleColor,
    required this.amountColor,
    required this.countColor,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(11),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected ? titleColor : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: titleColor,
                    ),
                  ),
                ),
                Text(
                  count,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: countColor,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                amount,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  color: amountColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

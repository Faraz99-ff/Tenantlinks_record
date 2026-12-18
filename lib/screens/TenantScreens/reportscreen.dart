import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models/addrentmodel/addrentmodel.dart';
import '../../models/tenantdetails.dart';
import '../../services/firestore_helper.dart';
import '../../services/rent_receipt_pdf.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_ui.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  final Color customGreen = AppColors.primary;
  final TextEditingController _searchController = TextEditingController();
  final NumberFormat _numFmt = NumberFormat('#,##0');
  String _selectedFilter = 'All';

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
    _searchController.dispose();
    super.dispose();
  }

  // --- Dynamic Subcollection Receipt Printer ---
  Future<void> _printSingleReceipt(
    PropertyFormModel tenant, {
    PaymentModel? payment,
  }) async {
    await RentReceiptPdf.printReceipt(
      tenant: tenant,
      payment: payment,
      context: context,
    );
  }

  // --- Dynamic Bottom Sheet Panel for Month-by-Month Records ---
  void _showTenantHistoryHistorySheet(
    PropertyFormModel tenant,
    String houseId,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          height: MediaQuery.of(context).size.height * 0.75,
          decoration: const BoxDecoration(
            color: Color(0xFFF8FAFC),
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              Container(
                margin: const EdgeInsets.symmetric(vertical: 12),
                width: 40,
                height: 5,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: customGreen.withValues(alpha: 0.1),
                      child: Icon(Icons.person, color: customGreen),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            tenant.fullName,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                          Text(
                            "${tenant.selectedProperty ?? 'Property'} • ${tenant.selectedPortion ?? 'N/A'}",
                            style: TextStyle(
                              color: Colors.grey.shade600,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(),
              Expanded(
                child: StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection("houses")
                      .doc(houseId)
                      .collection("tenant")
                      .doc(tenant.id)
                      .collection("monthlyRent")
                      .snapshots(),
                  builder: (context, rentSnapshot) {
                    if (rentSnapshot.connectionState ==
                        ConnectionState.waiting) {
                      return const AppListSkeleton(
                        itemCount: 4,
                        hasAvatar: false,
                      );
                    }
                    if (!rentSnapshot.hasData ||
                        rentSnapshot.data!.docs.isEmpty) {
                      return Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.folder_open_outlined,
                              size: 48,
                              color: Colors.grey.shade400,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              "No month-by-month logs added yet",
                              style: TextStyle(color: Colors.grey.shade500),
                            ),
                          ],
                        ),
                      );
                    }

                    final list = rentSnapshot.data!.docs
                        .map(
                          (e) => PaymentModel.fromJson(
                            e.data() as Map<String, dynamic>,
                          ),
                        )
                        .toList()
                      ..sort((a, b) {
                        final da = parsePeriodDate(a.month, a.createdAt);
                        final db = parsePeriodDate(b.month, b.createdAt);
                        final cmp = da.compareTo(db);
                        return cmp != 0
                            ? cmp
                            : a.createdAt.compareTo(b.createdAt);
                      });

                    return ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: list.length,
                      separatorBuilder: (context, index) =>
                          const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final rent = list[index];
                        final expected =
                            rent.totalMonthlyRent ?? tenant.monthlyAmount;
                        final remBaqi =
                            (expected -
                                    rent.amountPaid -
                                    (rent.maintenanceDeduction ?? 0) -
                                    (rent.advanceDeduction ?? 0))
                                .clamp(0.0, expected);
                        return Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFEDF2F7)),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      "${rent.month} (${rent.displayStatus})",
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      "Received: ${rent.date} via ${rent.method}",
                                      style: TextStyle(
                                        color: Colors.grey.shade500,
                                        fontSize: 12,
                                      ),
                                    ),
                                    if ((rent.maintenanceDeduction ?? 0) > 0 ||
                                        (rent.advanceDeduction ?? 0) > 0 ||
                                        remBaqi > 0)
                                      Text(
                                        "Cuts — Maint: Rs.${(rent.maintenanceDeduction ?? 0).toInt()}, Adv: Rs.${(rent.advanceDeduction ?? 0).toInt()}${remBaqi > 0 ? ' • Remaining: Rs.${remBaqi.toInt()}' : ''}",
                                        style: TextStyle(
                                          color: remBaqi > 0
                                              ? AppColors.danger
                                              : Colors.orange.shade700,
                                          fontSize: 11,
                                          fontWeight: remBaqi > 0
                                              ? FontWeight.w600
                                              : FontWeight.normal,
                                        ),
                                      ),
                                    if (rent.transactionId != null &&
                                        rent.transactionId!.isNotEmpty)
                                      Text(
                                        "Txn ID: ${rent.transactionId}",
                                        style: TextStyle(
                                          color: Colors.grey.shade600,
                                          fontSize: 11,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              Row(
                                children: [
                                  Text(
                                    "Rs. ${rent.amountPaid.toInt()}",
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: customGreen,
                                      fontSize: 15,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  IconButton(
                                    icon: const Icon(
                                      Icons.print_rounded,
                                      color: Color(0xFF64748B),
                                    ),
                                    onPressed: () => _printSingleReceipt(
                                      tenant,
                                      payment: rent,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showAuditHelpDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('Financial Reports Guide'),
        content: const Text(
          '• Total Rent: Monthly billing across active residents.\n'
          '• Mila Hua: Cash/Online rent actually received.\n'
          '• Maintenance Cuts: Repair amounts deducted from rent.\n'
          '• Tap any resident card to inspect & print statements.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Got it'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: AppColors.primaryDark,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Row(
          children: [
            const AppLogo(size: 34, compact: true),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Financial Reports',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  'Ledgers, Statements & Receipts',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.78),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.help_outline_rounded, color: Colors.white),
            onPressed: _showAuditHelpDialog,
          ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot>(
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
                  title: 'Error fetching financial reports',
                );
              }

              // Latest payment per tenantId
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
              final List<PropertyFormModel> allTenants = [];

              for (final doc in snapshot.data?.docs ?? []) {
                final t = PropertyFormModel.fromJson(
                  doc.data() as Map<String, dynamic>,
                );
                t.id ??= doc.id;
                t.houseId ??= doc.reference.parent.parent?.id;
                allTenants.add(t);
                if (t.status.trim().toLowerCase() != 'leave') {
                  activeTenants.add(t);
                }
              }

              final basePool = activeTenants.isNotEmpty
                  ? activeTenants
                  : allTenants;

              double totalExpected = 0;
              double totalCollected = 0;
              double totalMaintenanceCuts = 0;
              double totalPending = 0;
              int paidCount = 0;
              int maintCutCount = 0;
              int unpaidCount = 0;
              int partialCount = 0;

              for (final t in basePool) {
                final p = latestByTenant[t.id];
                final expected = p?.totalMonthlyRent ?? t.monthlyAmount;
                final paid = p != null
                    ? p.amountPaid
                    : (t.status.toLowerCase() == 'paid'
                          ? t.monthlyAmount
                          : (t.status.toLowerCase() == 'partial'
                                ? t.monthlyAmount / 2
                                : 0.0));
                final maintCut = p?.maintenanceDeduction ?? 0.0;
                final advCut = p?.advanceDeduction ?? 0.0;
                final effStatus = (p?.displayStatus ?? t.status)
                    .trim()
                    .toLowerCase();

                totalExpected += expected;
                totalCollected += paid;
                totalMaintenanceCuts += maintCut;

                final settled =
                    effStatus == 'paid' ||
                    (paid + maintCut + advCut) >= expected;
                if (!settled) {
                  final rem = expected - paid - maintCut - advCut;
                  if (rem > 0) totalPending += rem;
                }

                if (effStatus == 'paid') {
                  paidCount++;
                } else if (effStatus == 'cut from maintenance') {
                  maintCutCount++;
                } else if (effStatus == 'partial') {
                  partialCount++;
                } else {
                  unpaidCount++;
                }
              }

              final settledFraction = totalExpected > 0
                  ? ((totalCollected + totalMaintenanceCuts) / totalExpected)
                        .clamp(0.0, 1.0)
                  : 0.0;
              final paidRatio = totalExpected > 0
                  ? (totalCollected / totalExpected).clamp(0.0, 1.0)
                  : 0.0;
              final cutRatio = totalExpected > 0
                  ? (totalMaintenanceCuts / totalExpected).clamp(
                      0.0,
                      1.0 - paidRatio,
                    )
                  : 0.0;

              final currentMonthLabel = DateFormat(
                'MMMM yyyy',
              ).format(DateTime.now());

              final q = _searchController.text.trim().toLowerCase();
              final filteredTenants = basePool.where((t) {
                final p = latestByTenant[t.id];
                final effStatus = (p?.displayStatus ?? t.status)
                    .trim()
                    .toLowerCase();
                final matchesFilter =
                    _selectedFilter == 'All' ||
                    effStatus == _selectedFilter.toLowerCase() ||
                    (_selectedFilter == 'Cut from Maint' &&
                        effStatus == 'cut from maintenance') ||
                    (_selectedFilter == 'Unpaid' && effStatus == 'pending');
                final matchesQuery =
                    q.isEmpty ||
                    t.fullName.toLowerCase().contains(q) ||
                    (t.selectedProperty ?? '').toLowerCase().contains(q) ||
                    (t.selectedPortion ?? '').toLowerCase().contains(q) ||
                    t.phoneNumber.toLowerCase().contains(q);
                return matchesFilter && matchesQuery;
              }).toList();

              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Brand Navy-Blue Financial Portfolio Audit Card
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [AppColors.primary, AppColors.primaryDark],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.primary.withValues(alpha: 0.25),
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
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.22),
                                  ),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.assessment_rounded,
                                      size: 13,
                                      color: Colors.white,
                                    ),
                                    SizedBox(width: 6),
                                    Text(
                                      'FINANCIAL PORTFOLIO AUDIT',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 0.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Text(
                                currentMonthLabel,
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.9),
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),

                          // 3 Metric Boxes
                          Row(
                            children: [
                              Expanded(
                                child: _AuditMetricBox(
                                  icon: Icons.account_balance_wallet_outlined,
                                  iconColor: Colors.white70,
                                  title: 'Total Rent',
                                  value:
                                      'Rs. ${_numFmt.format(totalExpected.toInt())}',
                                  subtitle: '${basePool.length} units billing',
                                  valueColor: Colors.white,
                                  subtitleColor: Colors.white70,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _AuditMetricBox(
                                  icon: Icons.check_circle_outline_rounded,
                                  iconColor: const Color(0xFF4ADE80),
                                  title: 'Mila Hua',
                                  value:
                                      'Rs. ${_numFmt.format(totalCollected.toInt())}',
                                  subtitle:
                                      '${(settledFraction * 100).round()}% settled',
                                  valueColor: const Color(0xFF4ADE80),
                                  subtitleColor: const Color(0xFF86EFAC),
                                  highlightBorder: const Color(
                                    0xFF4ADE80,
                                  ).withValues(alpha: 0.4),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _AuditMetricBox(
                                  icon: Icons.timelapse_rounded,
                                  iconColor: const Color(0xFFFCA5A5),
                                  title: 'Baqi Rent',
                                  value:
                                      'Rs. ${_numFmt.format(totalPending.toInt())}',
                                  subtitle: totalPending == 0
                                      ? 'Cuts accounted'
                                      : 'Pending balance',
                                  valueColor: const Color(0xFFFCA5A5),
                                  subtitleColor: Colors.white70,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),

                          // Maintenance Cuts Banner
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.14),
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(6),
                                  decoration: const BoxDecoration(
                                    color: Color(0xFFF97316),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.build_rounded,
                                    color: Colors.white,
                                    size: 13,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'Maintenance Cuts: Rs. ${_numFmt.format(totalMaintenanceCuts.toInt())} deducted & cleared from rent',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),

                          // Stacked Two-Color Progress Bar
                          ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: SizedBox(
                              height: 7,
                              child: Row(
                                children: [
                                  if (paidRatio > 0)
                                    Expanded(
                                      flex: (paidRatio * 1000).round().clamp(
                                        1,
                                        1000,
                                      ),
                                      child: Container(
                                        color: const Color(0xFF4ADE80),
                                      ),
                                    ),
                                  if (cutRatio > 0)
                                    Expanded(
                                      flex: (cutRatio * 1000).round().clamp(
                                        1,
                                        1000,
                                      ),
                                      child: Container(
                                        color: const Color(0xFFF59E0B),
                                      ),
                                    ),
                                  if ((1.0 - paidRatio - cutRatio) > 0.01)
                                    Expanded(
                                      flex:
                                          ((1.0 - paidRatio - cutRatio) * 1000)
                                              .round()
                                              .clamp(1, 1000),
                                      child: Container(
                                        color: Colors.white.withValues(
                                          alpha: 0.2,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),

                          // Bottom Status Count Pills
                          Row(
                            children: [
                              Expanded(
                                child: _AuditStatusPill(
                                  icon: Icons.check_circle_rounded,
                                  iconColor: const Color(0xFF4ADE80),
                                  label: 'Paid: $paidCount',
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _AuditStatusPill(
                                  icon: Icons.cancel_rounded,
                                  iconColor: const Color(0xFFF87171),
                                  label: 'Unpaid: $unpaidCount',
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _AuditStatusPill(
                                  icon: Icons.pie_chart_rounded,
                                  iconColor: const Color(0xFFFACC15),
                                  label: 'Partial: $partialCount',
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
                      controller: _searchController,
                      decoration: InputDecoration(
                        hintText:
                            'Search resident name, property, portion, phone...',
                        hintStyle: const TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 13.5,
                        ),
                        prefixIcon: const Icon(
                          Icons.search_rounded,
                          color: AppColors.primary,
                        ),
                        suffixIcon: _searchController.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.close, size: 18),
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() {});
                                },
                              )
                            : null,
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: 12),

                    // Filter Chips
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _buildFilterChip(
                            'All',
                            Icons.grid_view_rounded,
                            basePool.length,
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
                            Icons.cancel_rounded,
                            unpaidCount,
                          ),
                          _buildFilterChip(
                            'Partial',
                            Icons.pie_chart_rounded,
                            partialCount,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    Text(
                      'Showing ${filteredTenants.length} of ${basePool.length} accounts',
                      style: const TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Account Cards
                    if (filteredTenants.isEmpty)
                      const AppCard(
                        child: EmptyStateView(
                          icon: Icons.receipt_long_outlined,
                          title: 'No matching accounts',
                          subtitle: 'Try clearing your search or filter.',
                        ),
                      )
                    else
                      ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: filteredTenants.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final tenant = filteredTenants[index];
                          final latestPayment = latestByTenant[tenant.id];
                          final houseId = tenant.houseId ?? '';
                          return AppFadeSlideIn(
                            delayMs: (index * 45).clamp(0, 270),
                            child: _buildAccountCard(
                              tenant,
                              latestPayment,
                              houseId,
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
    );
  }

  Widget _buildAccountCard(
    PropertyFormModel tenant,
    PaymentModel? latestPayment,
    String houseId,
  ) {
    final double expected =
        latestPayment?.totalMonthlyRent ?? tenant.monthlyAmount;
    final double paid = latestPayment?.amountPaid ?? tenant.monthlyAmount;
    final double maintCut = latestPayment?.maintenanceDeduction ?? 0.0;
    final double advCut = latestPayment?.advanceDeduction ?? 0.0;
    final double remBaqi = (expected - paid - maintCut - advCut) > 0
        ? (expected - paid - maintCut - advCut)
        : 0.0;
    final String monthLabel = latestPayment?.month ?? tenant.rentmonth ?? '';
    final String status = latestPayment?.displayStatus ?? tenant.status;
    final bool isPaid = status.trim().toLowerCase() == 'paid';

    return InkWell(
      onTap: () => _showTenantHistoryHistorySheet(tenant, houseId),
      borderRadius: BorderRadius.circular(18),
      child: AppCard(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Stack(
              clipBehavior: Clip.none,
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
                    name: tenant.fullName,
                    imageUrl: tenant.imageUrl,
                    radius: 25,
                  ),
                ),
                Positioned(
                  right: -2,
                  bottom: -2,
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      isPaid ? Icons.check_circle : Icons.schedule,
                      size: 16,
                      color: isPaid ? AppColors.success : AppColors.warning,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          tenant.fullName,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 15.5,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      StatusBadge(
                        status: status.toUpperCase(),
                        compact: true,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      _InfoTagChip(
                        icon: Icons.apartment_rounded,
                        text: tenant.selectedProperty ?? 'Property',
                      ),
                      _InfoTagChip(
                        icon: Icons.door_front_door_outlined,
                        text: tenant.selectedPortion ?? 'Portion',
                      ),
                      if (monthLabel.isNotEmpty)
                        _InfoTagChip(
                          icon: Icons.calendar_today_outlined,
                          text: monthLabel,
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        'Rent: Rs. ${expected.toInt()}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primary,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.successBg,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          'Mila: Rs. ${paid.toInt()}',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.success,
                          ),
                        ),
                      ),
                      if (maintCut > 0)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.warningBg,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.build_rounded,
                                size: 11,
                                color: AppColors.warning,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Cut: Rs. ${maintCut.toInt()}',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.warning,
                                ),
                              ),
                            ],
                          ),
                        ),
                      if (remBaqi > 0)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.dangerBg,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'Remaining: Rs. ${remBaqi.toInt()}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.danger,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.all(6),
              decoration: const BoxDecoration(
                color: AppColors.primaryLight,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: AppColors.primary,
              ),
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

class _AuditMetricBox extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String value;
  final String subtitle;
  final Color valueColor;
  final Color subtitleColor;
  final Color? highlightBorder;

  const _AuditMetricBox({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.value,
    required this.subtitle,
    required this.valueColor,
    required this.subtitleColor,
    this.highlightBorder,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: highlightBorder ?? Colors.white.withValues(alpha: 0.16),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 12, color: iconColor),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.8),
                    fontSize: 10.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                color: valueColor,
                fontSize: 15.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: subtitleColor,
              fontSize: 10,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _AuditStatusPill extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;

  const _AuditStatusPill({
    required this.icon,
    required this.iconColor,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 13, color: iconColor),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoTagChip extends StatelessWidget {
  final IconData icon;
  final String text;

  const _InfoTagChip({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.neutralBg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: AppColors.textMuted),
          const SizedBox(width: 4),
          Text(
            text,
            style: const TextStyle(
              fontSize: 11,
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

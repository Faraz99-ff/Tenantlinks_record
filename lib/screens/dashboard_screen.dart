import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/addrentmodel/addrentmodel.dart';
import '../models/tenantdetails.dart';
import '../services/notification_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_ui.dart';
import 'TenantScreens/tenantdetails_screen.dart';
import 'TenantScreens/tenantscreen.dart';
import 'notifications_screen.dart';
import 'property_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  late final Stream<QuerySnapshot> _tenantStream;
  late final Stream<QuerySnapshot> _houseStream;
  late final Stream<QuerySnapshot> _rentStream;

  // 'All', 'TotalRent', 'Collected', 'Pending'
  String _activeListFilter = 'All';

  @override
  void initState() {
    super.initState();
    _tenantStream = FirebaseFirestore.instance
        .collectionGroup('tenant')
        .snapshots();
    _houseStream = FirebaseFirestore.instance.collection('houses').snapshots();
    _rentStream = FirebaseFirestore.instance
        .collectionGroup('monthlyRent')
        .snapshots();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9FAFB),
      body: SafeArea(
        child: StreamBuilder<QuerySnapshot>(
          stream: _houseStream,
          builder: (context, houseSnapshot) {
            return StreamBuilder<QuerySnapshot>(
              stream: _tenantStream,
              builder: (context, tenantSnapshot) {
                return StreamBuilder<QuerySnapshot>(
                  stream: _rentStream,
                  builder: (context, rentSnapshot) {
                    if (houseSnapshot.hasError || tenantSnapshot.hasError) {
                      return const EmptyStateView(
                        icon: Icons.cloud_off_rounded,
                        title: 'Unable to load dashboard',
                        subtitle: 'Please check your connection and try again.',
                      );
                    }

                    if ((houseSnapshot.connectionState ==
                                ConnectionState.waiting &&
                            !houseSnapshot.hasData) ||
                        (tenantSnapshot.connectionState ==
                                ConnectionState.waiting &&
                            !tenantSnapshot.hasData)) {
                      return const AppDashboardSkeleton();
                    }

                    final houseDocs = houseSnapshot.data?.docs ?? [];
                    final tenantDocs = tenantSnapshot.data?.docs ?? [];
                    final rentDocs = rentSnapshot.data?.docs ?? [];

                    // Group latest payment per tenantId
                    final Map<String, PaymentModel> latestPaymentByTenant = {};
                    for (final doc in rentDocs) {
                      final tenantId = doc.reference.parent.parent?.id;
                      if (tenantId == null) continue;
                      try {
                        final payment = PaymentModel.fromJson(
                          doc.data() as Map<String, dynamic>,
                        );
                        payment.id ??= doc.id;
                        final existing = latestPaymentByTenant[tenantId];
                        if (existing == null ||
                            payment.createdAt.isAfter(existing.createdAt)) {
                          latestPaymentByTenant[tenantId] = payment;
                        }
                      } catch (_) {
                        // Skip malformed historical entries safely
                      }
                    }

                    final List<_TenantDashboardItem> allItems = [];
                    final List<_TenantDashboardItem> activeItems = [];
                    int leftCount = 0;

                    for (final doc in tenantDocs) {
                      final data = doc.data() as Map<String, dynamic>;
                      final tenant = PropertyFormModel.fromJson(data);
                      tenant.id ??= doc.id;
                      tenant.houseId ??= doc.reference.parent.parent?.id;
                      final latestPayment = latestPaymentByTenant[tenant.id];
                      final item = _TenantDashboardItem(
                        tenant: tenant,
                        latestPayment: latestPayment,
                      );
                      allItems.add(item);

                      if (tenant.status.trim().toLowerCase() == 'leave') {
                        leftCount++;
                      } else {
                        activeItems.add(item);
                      }
                    }

                    // If all tenants have left, show all in overview; otherwise show active tenants first
                    final baseOverviewItems = activeItems.isNotEmpty
                        ? activeItems
                        : allItems;

                    double totalExpectedRent = 0;
                    double totalCollected = 0;
                    double totalPending = 0;

                    final List<_TenantDashboardItem> collectedItems = [];
                    final List<_TenantDashboardItem> pendingItems = [];

                    for (final item in baseOverviewItems) {
                      final expected =
                          item.latestPayment?.totalMonthlyRent ??
                          item.tenant.monthlyAmount;
                      totalExpectedRent += expected;

                      final paid = item.latestPayment != null
                          ? item.latestPayment!.amountPaid
                          : (item.tenant.status.toLowerCase() == 'paid'
                                ? item.tenant.monthlyAmount
                                : (item.tenant.status.toLowerCase() == 'partial'
                                      ? item.tenant.monthlyAmount / 2
                                      : 0.0));

                      final maintDed =
                          item.latestPayment?.maintenanceDeduction ?? 0.0;
                      final advDed =
                          item.latestPayment?.advanceDeduction ?? 0.0;
                      final isSettled =
                          item.effectiveStatus.toLowerCase() == 'paid' ||
                          (paid + maintDed + advDed) >= expected;

                      totalCollected += paid;
                      if (isSettled) {
                        collectedItems.add(item);
                      } else {
                        final rem = (expected - paid - maintDed - advDed);
                        totalPending += rem > 0 ? rem : 0;
                        pendingItems.add(item);
                      }
                    }

                    final int totalProperties = houseDocs.length;
                    final int activeCount = activeItems.length;
                    final double collectionRatio = totalExpectedRent > 0
                        ? (totalCollected / totalExpectedRent).clamp(0.0, 1.0)
                        : 0.0;

                    // Determine summary month label
                    String summaryMonth = DateFormat(
                      'MMMM yyyy',
                    ).format(DateTime.now());
                    for (final item in baseOverviewItems) {
                      if (item.latestPayment != null &&
                          item.latestPayment!.month.trim().isNotEmpty) {
                        summaryMonth = item.latestPayment!.month.trim();
                        break;
                      }
                    }

                    final List<_TenantDashboardItem> displayItems;
                    if (_activeListFilter == 'Collected') {
                      displayItems = collectedItems;
                    } else if (_activeListFilter == 'Pending') {
                      displayItems = pendingItems;
                    } else {
                      displayItems = baseOverviewItems;
                    }

                    return SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AppFadeSlideIn(
                            delayMs: 0,
                            child: _buildHeader(context),
                          ),
                          const SizedBox(height: 18),

                          // Row 1: Properties | Active | Left
                          AppFadeSlideIn(
                            delayMs: 60,
                            child: Row(
                              children: [
                                Expanded(
                                  child: _PastelStatCard(
                                    bgColor: AppColors.primaryLight,
                                    iconBg: const Color(0xFFD0E6FA),
                                    iconColor: AppColors.primary,
                                    icon: Icons.apartment_rounded,
                                    value: houseSnapshot.hasData
                                        ? '$totalProperties'
                                        : '...',
                                    label: 'Properties',
                                    onTap: () => Navigator.push(
                                      context,
                                      AppPageRoute(
                                        builder: (_) =>
                                            const PropertiesScreen(),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: _PastelStatCard(
                                    bgColor: const Color(0xFFF3E8FF),
                                    iconBg: const Color(0xFFE3CFFF),
                                    iconColor: const Color(0xFF8B3DFF),
                                    icon: Icons.groups_rounded,
                                    value: tenantSnapshot.hasData
                                        ? '$activeCount'
                                        : '...',
                                    label: 'Active',
                                    onTap: () => Navigator.push(
                                      context,
                                      AppPageRoute(
                                        builder: (_) => const TenantsScreen(),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: _PastelStatCard(
                                    bgColor: const Color(0xFFFFF5DC),
                                    iconBg: const Color(0xFFFFE4B5),
                                    iconColor: const Color(0xFFD97706),
                                    icon: Icons.person_off_outlined,
                                    value: tenantSnapshot.hasData
                                        ? '$leftCount'
                                        : '...',
                                    label: 'Left',
                                    onTap: () => Navigator.push(
                                      context,
                                      AppPageRoute(
                                        builder: (_) => const TenantsScreen(),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),

                          // Row 2: Total Rent | Collected | Pending
                          Row(
                            children: [
                              Expanded(
                                child: _PastelStatCard(
                                  bgColor: const Color(0xFFEDE9FE),
                                  iconBg: const Color(0xFFDDD6FE),
                                  iconColor: const Color(0xFF6D28D9),
                                  icon: Icons.account_balance_wallet_rounded,
                                  value: 'Rs. ${totalExpectedRent.toInt()}',
                                  label: 'Total Rent',
                                  isSelected: _activeListFilter == 'TotalRent',
                                  onTap: () => setState(() {
                                    _activeListFilter =
                                        _activeListFilter == 'TotalRent'
                                        ? 'All'
                                        : 'TotalRent';
                                  }),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _PastelStatCard(
                                  bgColor: const Color(0xFFE2F5E9),
                                  iconBg: const Color(0xFFC5EAD4),
                                  iconColor: const Color(0xFF157A45),
                                  icon: Icons.check_circle_rounded,
                                  value: 'Rs. ${totalCollected.toInt()}',
                                  label: 'Collected',
                                  isSelected: _activeListFilter == 'Collected',
                                  onTap: () => setState(() {
                                    _activeListFilter =
                                        _activeListFilter == 'Collected'
                                        ? 'All'
                                        : 'Collected';
                                  }),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _PastelStatCard(
                                  bgColor: const Color(0xFFFFF1E0),
                                  iconBg: const Color(0xFFFFDFBA),
                                  iconColor: const Color(0xFFEA580C),
                                  icon: Icons.assignment_outlined,
                                  value: 'Rs. ${totalPending.toInt()}',
                                  label: 'Pending',
                                  isSelected: _activeListFilter == 'Pending',
                                  onTap: () => setState(() {
                                    _activeListFilter =
                                        _activeListFilter == 'Pending'
                                        ? 'All'
                                        : 'Pending';
                                  }),
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 22),

                          const Text(
                            'Portion Overview',
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                              letterSpacing: -0.2,
                            ),
                          ),
                          const SizedBox(height: 12),

                          // Filter Chips Row
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                _OverviewFilterChip(
                                  label: 'All (${baseOverviewItems.length})',
                                  selected: _activeListFilter == 'All',
                                  selectedBg: AppColors.primary,
                                  idleBg: Colors.white,
                                  idleBorder: AppColors.border,
                                  idleText: AppColors.textSecondary,
                                  onTap: () =>
                                      setState(() => _activeListFilter = 'All'),
                                ),
                                const SizedBox(width: 8),
                                _OverviewFilterChip(
                                  label:
                                      'Total Rent (${baseOverviewItems.length})',
                                  selected: _activeListFilter == 'TotalRent',
                                  selectedBg: const Color(0xFF6D28D9),
                                  idleBg: const Color(0xFFF3EFFF),
                                  idleBorder: const Color(0xFFD8CCFA),
                                  idleText: const Color(0xFF5B21B6),
                                  onTap: () => setState(
                                    () => _activeListFilter = 'TotalRent',
                                  ),
                                ),
                                const SizedBox(width: 8),
                                _OverviewFilterChip(
                                  label: 'Collected (${collectedItems.length})',
                                  selected: _activeListFilter == 'Collected',
                                  selectedBg: AppColors.primary,
                                  idleBg: AppColors.primaryLight,
                                  idleBorder: const Color(0xFFB5D6F4),
                                  idleText: AppColors.primaryDark,
                                  onTap: () => setState(
                                    () => _activeListFilter = 'Collected',
                                  ),
                                ),
                                const SizedBox(width: 8),
                                _OverviewFilterChip(
                                  label: 'Pending (${pendingItems.length})',
                                  selected: _activeListFilter == 'Pending',
                                  selectedBg: const Color(0xFFEA580C),
                                  idleBg: const Color(0xFFFFF4E6),
                                  idleBorder: const Color(0xFFFED7AA),
                                  idleText: const Color(0xFFC2410C),
                                  onTap: () => setState(
                                    () => _activeListFilter = 'Pending',
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),

                          // Portion Overview List Card
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(20),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.04),
                                  blurRadius: 16,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: displayItems.isEmpty
                                ? const EmptyStateView(
                                    icon: Icons.person_search_rounded,
                                    title: 'No portion records found',
                                    subtitle:
                                        'Records matching this filter will appear here.',
                                  )
                                : ListView.separated(
                                    shrinkWrap: true,
                                    physics:
                                        const NeverScrollableScrollPhysics(),
                                    itemCount: displayItems.length,
                                    separatorBuilder: (_, _) =>
                                        const Divider(height: 1),
                                    itemBuilder: (context, index) =>
                                        _buildOverviewRow(
                                          context,
                                          displayItems[index],
                                        ),
                                  ),
                          ),

                          const SizedBox(height: 22),

                          // Month Summary Section
                          Text(
                            '$summaryMonth Summary',
                            style: const TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                              letterSpacing: -0.2,
                            ),
                          ),
                          const SizedBox(height: 12),

                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(20),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.04),
                                  blurRadius: 16,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Column(
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    const Text(
                                      'Collection Progress',
                                      style: TextStyle(
                                        fontSize: 14,
                                        color: AppColors.textSecondary,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                    Text(
                                      '${(collectionRatio * 100).round()}%',
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.primary,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(6),
                                  child: LinearProgressIndicator(
                                    value: collectionRatio,
                                    minHeight: 7,
                                    backgroundColor: const Color(0xFFE5E7EB),
                                    valueColor:
                                        const AlwaysStoppedAnimation<Color>(
                                          AppColors.primary,
                                        ),
                                  ),
                                ),
                                const SizedBox(height: 16),
                                const Divider(),
                                const SizedBox(height: 12),
                                MonthRow(
                                  title: 'Total Rent',
                                  amount: 'Rs. ${totalExpectedRent.toInt()}',
                                  color: AppColors.textPrimary,
                                ),
                                const SizedBox(height: 10),
                                MonthRow(
                                  title: 'Collected',
                                  amount: 'Rs. ${totalCollected.toInt()}',
                                  color: AppColors.success,
                                ),
                                const SizedBox(height: 10),
                                MonthRow(
                                  title: 'Pending',
                                  amount: 'Rs. ${totalPending.toInt()}',
                                  color: AppColors.warning,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            );
          },
        ),
      ),
    );
  }

  Widget _buildOverviewRow(BuildContext context, _TenantDashboardItem item) {
    final tenant = item.tenant;
    final payment = item.latestPayment;
    final double paid = payment?.amountPaid ?? tenant.monthlyAmount;
    final double maintDed = payment?.maintenanceDeduction ?? 0.0;
    final double advDed = payment?.advanceDeduction ?? 0.0;
    final double total = payment?.totalMonthlyRent ?? tenant.monthlyAmount;
    final double remainingDue = (total - paid - maintDed - advDed) > 0
        ? (total - paid - maintDed - advDed)
        : 0.0;
    final double remainingAdv =
        payment?.remainingAdvance ?? tenant.advanceAmount;
    final String monthText = payment?.month ?? tenant.rentmonth ?? '';
    final String status = item.effectiveStatus;

    final String paidBadgeText = paid < total
        ? 'Paid: Rs. ${paid.toInt()} (Total: Rs. ${total.toInt()})'
        : 'Paid: Rs. ${paid.toInt()}';

    return AppScaleTap(
      onTap: () => Navigator.push(
        context,
        AppPageRoute(
          builder: (_) => TenantDetailScreen(tenant: tenant),
        ),
      ),
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 2),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            AppAvatar(
              name: tenant.fullName,
              imageUrl: tenant.imageUrl,
              radius: 23,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tenant.selectedPortion ?? 'Portion',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    tenant.fullName,
                    style: const TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primaryLight,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: AppColors.primary.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Text(
                          paidBadgeText,
                          style: const TextStyle(
                            color: AppColors.primaryDark,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (maintDed > 0)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFCCFBF1),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: const Color(0xFF5EEAD4),
                            ),
                          ),
                          child: Text(
                            'Maint. Cut: Rs. ${maintDed.toInt()}',
                            style: const TextStyle(
                              color: Color(0xFF0F766E),
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      if (remainingDue > 0)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.dangerBg,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: AppColors.danger.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Text(
                            'Remaining: Rs. ${remainingDue.toInt()}',
                            style: const TextStyle(
                              color: AppColors.danger,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                    ],
                  ),
                  if (remainingAdv > 0) ...[
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        const Icon(
                          Icons.savings_outlined,
                          size: 13,
                          color: Color(0xFF0F766E),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Remaining Adv: Rs. ${remainingAdv.toInt()}',
                          style: const TextStyle(
                            color: Color(0xFF0F766E),
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Rs. ${paid.toInt()}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14.5,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(
                      Icons.chevron_right_rounded,
                      size: 16,
                      color: AppColors.textMuted,
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                StatusBadge(status: status, compact: true),
                if (monthText.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    monthText,
                    style: const TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 11,
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final String name = (user?.displayName?.trim().isNotEmpty ?? false)
        ? user!.displayName!
        : 'Owner';

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 2),
                child: AppLogo(size: 46, compact: true),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _getGreeting(),
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textMuted,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primaryLight,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: AppColors.primary.withValues(alpha: 0.2),
                        ),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.verified_user_outlined,
                            size: 13,
                            color: AppColors.primary,
                          ),
                          SizedBox(width: 5),
                          Text(
                            'TenantLink Owner',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: AppColors.primaryDark,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              StreamBuilder<int>(
                stream: NotificationService.unreadCountStream(),
                builder: (context, notifSnap) {
                  final unread = notifSnap.data ?? 0;
                  return Stack(
                    clipBehavior: Clip.none,
                    children: [
                      IconButton(
                        tooltip: 'Notifications',
                        icon: const Icon(
                          Icons.notifications_none_rounded,
                          size: 24,
                          color: AppColors.textPrimary,
                        ),
                        onPressed: () => Navigator.push(
                          context,
                          AppPageRoute(
                            builder: (_) => const NotificationsScreen(),
                          ),
                        ),
                      ),
                      if (unread > 0)
                        Positioned(
                          right: 6,
                          top: 6,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 1.5,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.danger,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: Colors.white,
                                width: 1.5,
                              ),
                            ),
                            constraints: const BoxConstraints(
                              minWidth: 17,
                              minHeight: 17,
                            ),
                            child: Text(
                              unread > 99 ? '99+' : '$unread',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
              IconButton(
                icon: const Icon(
                  Icons.logout_rounded,
                  color: AppColors.danger,
                  size: 24,
                ),
                tooltip: 'Logout',
                onPressed: () => _confirmLogout(context),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _confirmLogout(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('Logout'),
        content: const Text('Are you sure you want to logout?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text(
              'Cancel',
              style: TextStyle(color: AppColors.textMuted),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () async {
              Navigator.pop(ctx);
              await FirebaseAuth.instance.signOut();
              if (context.mounted) {
                AppSnackBar.showInfo(
                  context,
                  'You have been logged out successfully.',
                );
              }
            },
            child: const Text('Logout'),
          ),
        ],
      ),
    );
  }

  String _getGreeting() {
    final hour = DateTime.now().hour;
    if (hour >= 5 && hour < 12) return 'Good Morning ☀️';
    if (hour >= 12 && hour < 17) return 'Good Afternoon ☀️';
    if (hour >= 17 && hour < 21) return 'Good Evening 🌆';
    return 'Good Night 🌙';
  }
}

class _TenantDashboardItem {
  final PropertyFormModel tenant;
  final PaymentModel? latestPayment;

  _TenantDashboardItem({required this.tenant, required this.latestPayment});

  String get effectiveStatus =>
      latestPayment?.displayStatus ?? tenant.status;
}

class _PastelStatCard extends StatelessWidget {
  final Color bgColor;
  final Color iconBg;
  final Color iconColor;
  final IconData icon;
  final String value;
  final String label;
  final VoidCallback onTap;
  final bool isSelected;

  const _PastelStatCard({
    required this.bgColor,
    required this.iconBg,
    required this.iconColor,
    required this.icon,
    required this.value,
    required this.label,
    required this.onTap,
    this.isSelected = false,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        height: 100,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? iconColor : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      value,
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: iconBg,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, size: 15, color: iconColor),
                ),
              ],
            ),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OverviewFilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final Color selectedBg;
  final Color idleBg;
  final Color idleBorder;
  final Color idleText;
  final VoidCallback onTap;

  const _OverviewFilterChip({
    required this.label,
    required this.selected,
    required this.selectedBg,
    required this.idleBg,
    required this.idleBorder,
    required this.idleText,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? selectedBg : idleBg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: selected ? selectedBg : idleBorder),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : idleText,
            fontWeight: FontWeight.w600,
            fontSize: 12.5,
          ),
        ),
      ),
    );
  }
}

class MonthRow extends StatelessWidget {
  final String title;
  final String amount;
  final Color color;

  const MonthRow({
    super.key,
    required this.title,
    required this.amount,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 14,
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        Text(
          amount,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: color,
            fontSize: 15,
          ),
        ),
      ],
    );
  }
}

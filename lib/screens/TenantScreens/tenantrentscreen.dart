import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:tenant_link/screens/TenantScreens/addrentscreen.dart';

import '../../models/addrentmodel/addrentmodel.dart';
import '../../models/tenantdetails.dart';
import '../../services/firestore_helper.dart';
import '../../services/rent_receipt_pdf.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_ui.dart';

class RentScreen extends StatefulWidget {
  const RentScreen({super.key, required this.tenant});
  final PropertyFormModel tenant;

  @override
  State<RentScreen> createState() => _RentScreenState();
}

class _RentScreenState extends State<RentScreen> {
  final NumberFormat _numFmt = NumberFormat('#,##0');

  void _showPaymentDetailsDialog(
    PaymentModel rent,
    String houseId,
    String docId,
  ) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                rent.month,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            StatusBadge(status: rent.displayStatus, compact: true),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _detailRow('Payment Date', rent.date),
              _detailRow('Method', rent.method),
              if (rent.totalMonthlyRent != null)
                _detailRow(
                  'Agreed Rent',
                  'Rs. ${_numFmt.format(rent.totalMonthlyRent!.toInt())}',
                ),
              _detailRow(
                'Amount Paid',
                'Rs. ${_numFmt.format(rent.amountPaid.toInt())}',
              ),
              if ((rent.maintenanceDeduction ?? 0) > 0)
                _detailRow(
                  'Maintenance Cut',
                  'Rs. ${_numFmt.format(rent.maintenanceDeduction!.toInt())}',
                ),
              if (rent.deductionReason != null &&
                  rent.deductionReason!.isNotEmpty)
                _detailRow('Reason', rent.deductionReason!),
              if ((rent.advanceDeduction ?? 0) > 0)
                _detailRow(
                  'Advance Cut',
                  'Rs. ${_numFmt.format(rent.advanceDeduction!.toInt())}',
                ),
              Builder(
                builder: (_) {
                  final expectedRent =
                      rent.totalMonthlyRent ?? widget.tenant.monthlyAmount;
                  final remDue =
                      (expectedRent -
                              rent.amountPaid -
                              (rent.maintenanceDeduction ?? 0) -
                              (rent.advanceDeduction ?? 0))
                          .clamp(0.0, expectedRent);
                  if (remDue <= 0 && (rent.maintenanceDeduction ?? 0) <= 0) {
                    return const SizedBox.shrink();
                  }
                  return _detailRow(
                    'Remaining Due (Baqi)',
                    remDue > 0
                        ? 'Rs. ${_numFmt.format(remDue.toInt())}'
                        : 'Rs. 0 (Settled)',
                  );
                },
              ),
              if ((rent.additionalAdvance ?? 0) > 0)
                _detailRow(
                  'Added Advance',
                  'Rs. ${_numFmt.format(rent.additionalAdvance!.toInt())}',
                ),
              if (rent.remainingAdvance != null)
                _detailRow(
                  'Remaining Advance',
                  'Rs. ${_numFmt.format(rent.remainingAdvance!.toInt())}',
                ),
              if (rent.transactionId != null && rent.transactionId!.isNotEmpty)
                _detailRow('Transaction ID', rent.transactionId!),
              if (rent.notes.isNotEmpty) _detailRow('Notes', rent.notes),
              if (normalizeMediaUrl(rent.paymentProofUrl) != null) ...[
                const SizedBox(height: 12),
                AppNetworkImage(
                  imageUrl: rent.paymentProofUrl,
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
                  builder: (_) => AddRentPaymentScreen(
                    tenant: widget.tenant,
                    existingPayment: rent,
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
              _confirmDeleteRent(houseId, docId, rent);
            },
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            icon: const Icon(Icons.delete_outline_rounded, size: 18),
            label: const Text('Delete'),
          ),
          TextButton.icon(
            onPressed: () {
              Navigator.pop(dialogContext);
              RentReceiptPdf.printReceipt(
                tenant: widget.tenant,
                payment: rent,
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

  Future<void> _confirmDeleteRent(
    String houseId,
    String docId,
    PaymentModel rent,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('Delete Rent Entry'),
        content: Text(
          'Are you sure you want to delete the rent record for ${rent.month} (Rs. ${rent.amountPaid.toInt()})?',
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
      await FirebaseFirestore.instance
          .collection('houses')
          .doc(houseId)
          .collection('tenant')
          .doc(widget.tenant.id)
          .collection('monthlyRent')
          .doc(docId)
          .delete();
      if (mounted) {
        AppSnackBar.showSuccess(
          context,
          'Rent payment for ${rent.month} deleted successfully.',
        );
      }
    } catch (e) {
      if (mounted) {
        AppSnackBar.showError(context, 'Failed to delete rent entry: $e');
      }
    }
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _printAll(List<PaymentModel> rents) async {
    await RentReceiptPdf.printAllReceipts(
      tenant: widget.tenant,
      payments: rents,
      context: context,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: FutureBuilder<String?>(
        future: resolveTenantHouseId(widget.tenant),
        builder: (context, houseSnapshot) {
          if (houseSnapshot.connectionState == ConnectionState.waiting) {
            return const AppListSkeleton(itemCount: 4, hasAvatar: false);
          }

          final houseId = houseSnapshot.data;
          if (houseId == null) {
            return const EmptyStateView(
              icon: Icons.home_outlined,
              title: 'Tenant property not found',
            );
          }

          return StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('houses')
                .doc(houseId)
                .collection('tenant')
                .doc(widget.tenant.id)
                .collection('monthlyRent')
                .snapshots(),
            builder: (context, rentSnapshot) {
              if (rentSnapshot.connectionState == ConnectionState.waiting &&
                  !rentSnapshot.hasData) {
                return const AppListSkeleton(itemCount: 4, hasAvatar: false);
              }

              final rentEntries = (rentSnapshot.data?.docs ?? [])
                  .map(
                    (e) => (
                      docId: e.id,
                      payment: PaymentModel.fromJson(
                        e.data() as Map<String, dynamic>,
                      ),
                    ),
                  )
                  .toList()
                ..sort((a, b) {
                  final da = parsePeriodDate(
                    a.payment.month,
                    a.payment.createdAt,
                  );
                  final db = parsePeriodDate(
                    b.payment.month,
                    b.payment.createdAt,
                  );
                  final cmp = da.compareTo(db);
                  return cmp != 0
                      ? cmp
                      : a.payment.createdAt.compareTo(b.payment.createdAt);
                });
              final monthlyRent = rentEntries.map((e) => e.payment).toList();

              double totalPaidAllTime = 0;
              for (final r in monthlyRent) {
                totalPaidAllTime += r.amountPaid;
              }

              return Column(
                children: [
                  // Top Summary Strip & Actions
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [AppColors.primary, AppColors.primaryDark],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'RENT LEDGER',
                                    style: TextStyle(
                                      color: Colors.white.withValues(
                                        alpha: 0.78,
                                      ),
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.7,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Rs. ${_numFmt.format(totalPaidAllTime.toInt())}',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 22,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  Text(
                                    '${monthlyRent.length} payment record(s) • Advance: Rs. ${_numFmt.format(widget.tenant.advanceAmount.toInt())}',
                                    style: TextStyle(
                                      color: Colors.white.withValues(
                                        alpha: 0.82,
                                      ),
                                      fontSize: 11.5,
                                    ),
                                  ),
                                ],
                              ),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    tooltip: 'Print All Receipts',
                                    onPressed: () => _printAll(monthlyRent),
                                    style: IconButton.styleFrom(
                                      backgroundColor: Colors.white.withValues(
                                        alpha: 0.16,
                                      ),
                                    ),
                                    icon: const Icon(
                                      Icons.print_rounded,
                                      color: Colors.white,
                                      size: 20,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  ElevatedButton.icon(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.white,
                                      foregroundColor: AppColors.primaryDark,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 10,
                                      ),
                                    ),
                                    onPressed: () => Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => AddRentPaymentScreen(
                                          tenant: widget.tenant,
                                        ),
                                      ),
                                    ),
                                    icon: const Icon(
                                      Icons.add_rounded,
                                      size: 18,
                                    ),
                                    label: const Text('Add'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Payment Cards List
                  Expanded(
                    child: monthlyRent.isEmpty
                        ? const EmptyStateView(
                            icon: Icons.payments_outlined,
                            title: 'No rent payments recorded',
                            subtitle: 'Tap "+ Add" above to record a payment.',
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                            itemCount: monthlyRent.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              final entry = rentEntries[index];
                              final rent = entry.payment;
                              final docId = entry.docId;
                              final maintDed =
                                  rent.maintenanceDeduction?.toInt() ?? 0;
                              final advDed =
                                  rent.advanceDeduction?.toInt() ?? 0;
                              final expectedRent =
                                  rent.totalMonthlyRent ??
                                  widget.tenant.monthlyAmount;
                              final remainingDue =
                                  (expectedRent -
                                          rent.amountPaid -
                                          maintDed -
                                          advDed)
                                      .clamp(0.0, expectedRent)
                                      .toInt();
                              final hasProof =
                                  rent.paymentProofUrl != null &&
                                  rent.paymentProofUrl!.isNotEmpty;

                              return InkWell(
                                onTap: () => _showPaymentDetailsDialog(
                                  rent,
                                  houseId,
                                  docId,
                                ),
                                borderRadius: BorderRadius.circular(16),
                                child: AppCard(
                                  padding: const EdgeInsets.all(14),
                                  child: Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(10),
                                        decoration: BoxDecoration(
                                          color: AppColors.primaryLight,
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                        child: const Icon(
                                          Icons.receipt_long_rounded,
                                          color: AppColors.primary,
                                          size: 22,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    rent.month,
                                                    style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      fontSize: 15,
                                                      color:
                                                          AppColors.textPrimary,
                                                    ),
                                                  ),
                                                ),
                                                StatusBadge(
                                                  status: rent.displayStatus,
                                                  compact: true,
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              '${rent.date} • ${rent.method}${hasProof ? ' • Proof Attached' : ''}',
                                              style: const TextStyle(
                                                fontSize: 12,
                                                color: AppColors.textMuted,
                                              ),
                                            ),
                                            const SizedBox(height: 6),
                                            Wrap(
                                              spacing: 6,
                                              runSpacing: 4,
                                              children: [
                                                Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 8,
                                                        vertical: 3,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    color: AppColors.successBg,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          6,
                                                        ),
                                                  ),
                                                  child: Text(
                                                    'Paid: Rs. ${_numFmt.format(rent.amountPaid.toInt())}',
                                                    style: const TextStyle(
                                                      color: AppColors.success,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      fontSize: 11.5,
                                                    ),
                                                  ),
                                                ),
                                                if (maintDed > 0)
                                                  _miniBadge(
                                                    'Maint: -Rs. $maintDed',
                                                    AppColors.warning,
                                                    AppColors.warningBg,
                                                  ),
                                                if (advDed > 0)
                                                  _miniBadge(
                                                    'Adv Cut: -Rs. $advDed',
                                                    AppColors.info,
                                                    AppColors.infoBg,
                                                  ),
                                                if (remainingDue > 0)
                                                  _miniBadge(
                                                    'Remaining: Rs. ${_numFmt.format(remainingDue)}',
                                                    AppColors.danger,
                                                    AppColors.dangerBg,
                                                  ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          IconButton(
                                            tooltip: 'Print Official Receipt',
                                            icon: const Icon(
                                              Icons.print_rounded,
                                              color: AppColors.primary,
                                              size: 19,
                                            ),
                                            padding: const EdgeInsets.all(4),
                                            constraints: const BoxConstraints(),
                                            onPressed: () =>
                                                RentReceiptPdf.printReceipt(
                                                  tenant: widget.tenant,
                                                  payment: rent,
                                                  context: context,
                                                ),
                                          ),
                                          const SizedBox(height: 4),
                                          Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              IconButton(
                                                tooltip: 'Edit Rent',
                                                icon: const Icon(
                                                  Icons.edit_outlined,
                                                  color: AppColors.textMuted,
                                                  size: 18,
                                                ),
                                                padding: const EdgeInsets.all(
                                                  4,
                                                ),
                                                constraints:
                                                    const BoxConstraints(),
                                                onPressed: () => Navigator.push(
                                                  context,
                                                  MaterialPageRoute(
                                                    builder: (_) =>
                                                        AddRentPaymentScreen(
                                                          tenant: widget.tenant,
                                                          existingPayment: rent,
                                                          existingDocId: docId,
                                                        ),
                                                  ),
                                                ),
                                              ),
                                              IconButton(
                                                tooltip: 'Delete Rent',
                                                icon: const Icon(
                                                  Icons.delete_outline_rounded,
                                                  color: AppColors.danger,
                                                  size: 18,
                                                ),
                                                padding: const EdgeInsets.all(
                                                  4,
                                                ),
                                                constraints:
                                                    const BoxConstraints(),
                                                onPressed: () =>
                                                    _confirmDeleteRent(
                                                      houseId,
                                                      docId,
                                                      rent,
                                                    ),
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
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }

  Widget _miniBadge(String text, Color fg, Color bg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: TextStyle(color: fg, fontWeight: FontWeight.w600, fontSize: 11),
      ),
    );
  }
}

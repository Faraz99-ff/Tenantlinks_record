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

  void _showPaymentDetailsDialog(PaymentModel rent) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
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
              if (rent.paymentProofUrl != null &&
                  rent.paymentProofUrl!.isNotEmpty) ...[
                const SizedBox(height: 12),
                if (rent.paymentProofUrl!.toLowerCase().endsWith('.pdf'))
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.dangerBg,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: SelectableText(
                      'PDF Receipt: ${rent.paymentProofUrl!}',
                      style: const TextStyle(fontSize: 12),
                    ),
                  )
                else
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.network(
                      rent.paymentProofUrl!,
                      fit: BoxFit.contain,
                    ),
                  ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton.icon(
            onPressed: () {
              Navigator.pop(context);
              RentReceiptPdf.printReceipt(
                tenant: widget.tenant,
                payment: rent,
              );
            },
            icon: const Icon(Icons.print_rounded, size: 18),
            label: const Text('Print Receipt'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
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
            return const Center(child: CircularProgressIndicator());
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
                .orderBy('createdAt', descending: true)
                .snapshots(),
            builder: (context, rentSnapshot) {
              if (rentSnapshot.connectionState == ConnectionState.waiting &&
                  !rentSnapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }

              final monthlyRent = (rentSnapshot.data?.docs ?? [])
                  .map(
                    (e) =>
                        PaymentModel.fromJson(e.data() as Map<String, dynamic>),
                  )
                  .toList();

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
                                    icon: const Icon(Icons.add_rounded, size: 18),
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
                              final rent = monthlyRent[index];
                              final maintDed =
                                  rent.maintenanceDeduction?.toInt() ?? 0;
                              final advDed =
                                  rent.advanceDeduction?.toInt() ?? 0;
                              final hasProof =
                                  rent.paymentProofUrl != null &&
                                  rent.paymentProofUrl!.isNotEmpty;

                              return InkWell(
                                onTap: () => _showPaymentDetailsDialog(rent),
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
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      IconButton(
                                        tooltip: 'Print Official Receipt',
                                        icon: const Icon(
                                          Icons.print_rounded,
                                          color: AppColors.primary,
                                          size: 20,
                                        ),
                                        onPressed: () =>
                                            RentReceiptPdf.printReceipt(
                                              tenant: widget.tenant,
                                              payment: rent,
                                            ),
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
        style: TextStyle(
          color: fg,
          fontWeight: FontWeight.w600,
          fontSize: 11,
        ),
      ),
    );
  }
}

import 'dart:typed_data';

import 'package:flutter/material.dart' show BuildContext;
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../models/addrentmodel/addrentmodel.dart';
import '../models/tenantdetails.dart';
import '../widgets/app_ui.dart';

/// Generates official TenantLink Rent Payment Receipts matching the
/// standardized receipt layout across Reports and Tenant Rent screens.
class RentReceiptPdf {
  static Future<Uint8List?> _loadLogoBytes() async {
    try {
      final data = await rootBundle.load('assets/icon/splash_logo.png');
      return data.buffer.asUint8List();
    } catch (_) {
      try {
        final data = await rootBundle.load('assets/icon/icon.png');
        return data.buffer.asUint8List();
      } catch (_) {
        return null;
      }
    }
  }
  static Future<Uint8List?> _fetchImageBytes(String? url) async {
    if (url == null || url.trim().isEmpty) return null;
    if (url.toLowerCase().endsWith('.pdf')) return null;
    try {
      final resp = await http
          .get(Uri.parse(url.trim()))
          .timeout(const Duration(seconds: 6));
      if (resp.statusCode >= 200 &&
          resp.statusCode < 300 &&
          resp.bodyBytes.isNotEmpty) {
        return resp.bodyBytes;
      }
    } catch (_) {
      // Fallback gracefully if network image cannot be loaded
    }
    return null;
  }

  static String _buildReceiptNumber(PropertyFormModel tenant, PaymentModel? p) {
    final now = p?.createdAt ?? DateTime.now();
    final yyMm = DateFormat('yyMM').format(now);
    final digits = tenant.phoneNumber.replaceAll(RegExp(r'[^0-9]'), '');
    final tail = digits.length >= 4
        ? digits.substring(digits.length - 4)
        : (p?.id ?? tenant.id ?? '0001')
              .replaceAll(RegExp(r'[^A-Za-z0-9]'), '')
              .padRight(4, '0')
              .substring(0, 4)
              .toUpperCase();
    return 'RCP-$yyMm-$tail';
  }

  /// Prints a single official Rent Payment Receipt for [tenant] and optional [payment].
  static Future<void> printReceipt({
    required PropertyFormModel tenant,
    PaymentModel? payment,
    BuildContext? context,
  }) async {
    await printAllReceipts(
      tenant: tenant,
      payments: payment != null ? [payment] : [],
      context: context,
    );
  }

  /// Builds PDF bytes for [payments] (or summary receipt if empty).
  static Future<Uint8List> buildReceiptsBytes({
    required PropertyFormModel tenant,
    required List<PaymentModel> payments,
  }) async {
    final pdf = pw.Document();
    final logoBytes = await _loadLogoBytes();
    final tenantPhotoBytes = await _fetchImageBytes(tenant.imageUrl);

    final List<PaymentModel?> targets = payments.isNotEmpty ? payments : [null];
    for (final payment in targets) {
      final proofBytes = await _fetchImageBytes(payment?.paymentProofUrl);
      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(28),
          build: (_) => _buildReceiptPage(
            tenant: tenant,
            payment: payment,
            logoBytes: logoBytes,
            tenantPhotoBytes: tenantPhotoBytes,
            proofBytes: proofBytes,
          ),
        ),
      );
    }

    return pdf.save();
  }

  /// Prints one official receipt page per entry in [payments] (or a summary
  /// receipt using [tenant] fields if [payments] is empty).
  static Future<void> printAllReceipts({
    required PropertyFormModel tenant,
    required List<PaymentModel> payments,
    BuildContext? context,
  }) async {
    final Uint8List? bytes;
    if (context != null && context.mounted) {
      bytes = await runWithLoadingDialog<Uint8List>(
        context,
        title: 'Preparing Rent Receipt...',
        subtitle: 'Loading tenant photo & generating official PDF',
        task: () => buildReceiptsBytes(tenant: tenant, payments: payments),
      );
    } else {
      bytes = await buildReceiptsBytes(tenant: tenant, payments: payments);
    }
    if (bytes == null) return;
    await Printing.layoutPdf(onLayout: (_) async => bytes!);
  }

  static pw.Widget _buildReceiptPage({
    required PropertyFormModel tenant,
    required PaymentModel? payment,
    required Uint8List? logoBytes,
    required Uint8List? tenantPhotoBytes,
    required Uint8List? proofBytes,
  }) {
    final emerald = PdfColor.fromHex('#0066B2');
    final emeraldSoft = PdfColor.fromHex('#EAF3FB');
    final slateDark = PdfColor.fromHex('#1E293B');
    final slateMuted = PdfColor.fromHex('#64748B');
    final borderGrey = PdfColor.fromHex('#E2E8F0');
    final cardBg = PdfColor.fromHex('#F8FAFC');
    final redAccent = PdfColor.fromHex('#DC2626');

    final String monthName =
        (payment?.month.trim().isNotEmpty ?? false)
        ? payment!.month.trim()
        : ((tenant.rentmonth?.trim().isNotEmpty ?? false)
              ? tenant.rentmonth!.trim()
              : DateFormat('MMMM yyyy').format(DateTime.now()));
    final String method = (payment?.method ?? 'Cash').trim();
    final String rawStatus = (payment?.displayStatus ?? tenant.status).trim();
    final String lowerStatus = rawStatus.toLowerCase();
    final bool isCutFromMaint = lowerStatus == 'cut from maintenance';
    final bool isPaid = lowerStatus == 'paid' || lowerStatus == 'leave';

    final double agreedRent = payment?.totalMonthlyRent ?? tenant.monthlyAmount;
    final double amountPaid = payment?.amountPaid ?? tenant.monthlyAmount;
    final double maintCut = payment?.maintenanceDeduction ?? 0.0;
    final double advCut = payment?.advanceDeduction ?? 0.0;
    final double addAdv = payment?.additionalAdvance ?? 0.0;
    final double bakayaAdv = payment?.remainingAdvance ?? tenant.advanceAmount;
    final double prevAdv = (bakayaAdv + advCut - addAdv) < 0
        ? 0.0
        : (bakayaAdv + advCut - addAdv);
    final double remainingDue =
        (agreedRent - amountPaid - maintCut - advCut) < 0
        ? 0.0
        : (agreedRent - amountPaid - maintCut - advCut);

    final String statusPillText = isPaid && lowerStatus == 'paid'
        ? 'PAID IN FULL'
        : (isCutFromMaint
              ? (remainingDue > 0
                    ? 'PARTIAL MAINT. CUT'
                    : 'CUT FROM MAINTENANCE')
              : rawStatus.toUpperCase());
    final String stampText = isPaid && lowerStatus == 'paid'
        ? 'PAID'
        : (isCutFromMaint ? 'MAINT. CUT' : rawStatus.toUpperCase());

    final String txDate =
        payment?.date ??
        (tenant.rentreceivedmonth ??
            DateFormat('dd MMM yyyy').format(DateTime.now()));
    final DateTime issuedDt = payment?.createdAt ?? DateTime.now();
    final String issuedLabel = DateFormat(
      'dd MMM yyyy, hh:mm a',
    ).format(issuedDt);
    final String receiptNo = _buildReceiptNumber(tenant, payment);
    final String notes = (payment?.notes ?? '').trim();
    final String? deductionReason = payment?.deductionReason?.trim();
    final bool hasProof =
        payment?.paymentProofUrl != null &&
        payment!.paymentProofUrl!.trim().isNotEmpty;

    final stampColor = isPaid
        ? const PdfColor(0.08, 0.50, 0.24, 0.72)
        : (isCutFromMaint
              ? const PdfColor(0.06, 0.46, 0.43, 0.72)
              : const PdfColor(0.80, 0.35, 0.05, 0.72));

    return pw.Stack(
      children: [
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            // 1. Header Brand Row
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Row(
                  children: [
                    logoBytes != null
                        ? pw.Container(
                            width: 42,
                            height: 42,
                            padding: const pw.EdgeInsets.all(3),
                            decoration: pw.BoxDecoration(
                              color: PdfColors.white,
                              borderRadius: pw.BorderRadius.circular(8),
                              border: pw.Border.all(color: borderGrey),
                            ),
                            child: pw.Image(
                              pw.MemoryImage(logoBytes),
                              fit: pw.BoxFit.contain,
                            ),
                          )
                        : pw.Container(
                            width: 38,
                            height: 38,
                            alignment: pw.Alignment.center,
                            decoration: pw.BoxDecoration(
                              color: emerald,
                              borderRadius: pw.BorderRadius.circular(8),
                            ),
                            child: pw.Text(
                              'TL',
                              style: pw.TextStyle(
                                color: PdfColors.white,
                                fontSize: 16,
                                fontWeight: pw.FontWeight.bold,
                              ),
                            ),
                          ),
                    pw.SizedBox(width: 10),
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          'TenantLink',
                          style: pw.TextStyle(
                            fontSize: 20,
                            fontWeight: pw.FontWeight.bold,
                            color: slateDark,
                          ),
                        ),
                        pw.Text(
                          'PROPERTY MANAGEMENT & RENTALS',
                          style: pw.TextStyle(
                            fontSize: 8,
                            color: slateMuted,
                            letterSpacing: 0.6,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      'RENT PAYMENT RECEIPT',
                      style: pw.TextStyle(
                        fontSize: 14,
                        fontWeight: pw.FontWeight.bold,
                        color: emerald,
                      ),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      'Receipt No: $receiptNo',
                      style: pw.TextStyle(
                        fontSize: 9,
                        fontWeight: pw.FontWeight.bold,
                        color: slateDark,
                      ),
                    ),
                    pw.Text(
                      'Issued: $issuedLabel',
                      style: pw.TextStyle(fontSize: 8, color: slateMuted),
                    ),
                  ],
                ),
              ],
            ),

            pw.SizedBox(height: 12),

            // 2. Status Strip Bar
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 9,
              ),
              decoration: pw.BoxDecoration(
                color: cardBg,
                borderRadius: pw.BorderRadius.circular(8),
                border: pw.Border.all(color: borderGrey),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Row(
                    children: [
                      pw.Text(
                        'Payment Status: ',
                        style: pw.TextStyle(fontSize: 9, color: slateMuted),
                      ),
                      pw.Container(
                        padding: const pw.EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: pw.BoxDecoration(
                          color: isPaid ? emerald : PdfColors.orange700,
                          borderRadius: pw.BorderRadius.circular(10),
                        ),
                        child: pw.Text(
                          statusPillText,
                          style: pw.TextStyle(
                            color: PdfColors.white,
                            fontSize: 8,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  pw.RichText(
                    text: pw.TextSpan(
                      style: pw.TextStyle(fontSize: 9, color: slateMuted),
                      children: [
                        const pw.TextSpan(text: 'Rent Period: '),
                        pw.TextSpan(
                          text: monthName,
                          style: pw.TextStyle(
                            fontWeight: pw.FontWeight.bold,
                            color: slateDark,
                          ),
                        ),
                      ],
                    ),
                  ),
                  pw.RichText(
                    text: pw.TextSpan(
                      style: pw.TextStyle(fontSize: 9, color: slateMuted),
                      children: [
                        const pw.TextSpan(text: 'Payment Method: '),
                        pw.TextSpan(
                          text: method.toUpperCase(),
                          style: pw.TextStyle(
                            fontWeight: pw.FontWeight.bold,
                            color: slateDark,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            pw.SizedBox(height: 14),

            // 3. Two-Column Tenant Information & Transaction Details
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                // Left: Tenant Information
                pw.Expanded(
                  child: pw.Container(
                    padding: const pw.EdgeInsets.all(12),
                    decoration: pw.BoxDecoration(
                      color: PdfColors.white,
                      borderRadius: pw.BorderRadius.circular(8),
                      border: pw.Border.all(color: borderGrey),
                    ),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          'TENANT INFORMATION',
                          style: pw.TextStyle(
                            fontSize: 8.5,
                            fontWeight: pw.FontWeight.bold,
                            color: emerald,
                            letterSpacing: 0.4,
                          ),
                        ),
                        pw.SizedBox(height: 8),
                        pw.Row(
                          children: [
                            pw.Container(
                              width: 40,
                              height: 40,
                              alignment: pw.Alignment.center,
                              decoration: pw.BoxDecoration(
                                color: emeraldSoft,
                                borderRadius: pw.BorderRadius.circular(6),
                                border: pw.Border.all(color: borderGrey),
                              ),
                              child: tenantPhotoBytes != null
                                  ? pw.ClipRRect(
                                      horizontalRadius: 6,
                                      verticalRadius: 6,
                                      child: pw.Image(
                                        pw.MemoryImage(tenantPhotoBytes),
                                        width: 40,
                                        height: 40,
                                        fit: pw.BoxFit.cover,
                                      ),
                                    )
                                  : pw.Text(
                                      tenant.fullName.isNotEmpty
                                          ? tenant.fullName[0].toUpperCase()
                                          : 'T',
                                      style: pw.TextStyle(
                                        fontSize: 16,
                                        fontWeight: pw.FontWeight.bold,
                                        color: emerald,
                                      ),
                                    ),
                            ),
                            pw.SizedBox(width: 10),
                            pw.Expanded(
                              child: pw.Column(
                                crossAxisAlignment: pw.CrossAxisAlignment.start,
                                children: [
                                  pw.Text(
                                    tenant.fullName,
                                    style: pw.TextStyle(
                                      fontSize: 12,
                                      fontWeight: pw.FontWeight.bold,
                                      color: slateDark,
                                    ),
                                  ),
                                  pw.Text(
                                    tenant.phoneNumber,
                                    style: pw.TextStyle(
                                      fontSize: 9,
                                      color: slateMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        pw.SizedBox(height: 10),
                        _kvRow(
                          'CNIC / ID',
                          tenant.cnic.isEmpty ? 'N/A' : tenant.cnic,
                          slateMuted,
                          slateDark,
                        ),
                        _kvRow(
                          'Property',
                          tenant.selectedProperty ?? 'N/A',
                          slateMuted,
                          slateDark,
                        ),
                        _kvRow(
                          'Portion / Unit',
                          tenant.selectedPortion ?? 'N/A',
                          slateMuted,
                          slateDark,
                        ),
                        _kvRow(
                          'Move-in Date',
                          tenant.moveInDate,
                          slateMuted,
                          slateDark,
                        ),
                      ],
                    ),
                  ),
                ),
                pw.SizedBox(width: 12),
                // Right: Transaction Details
                pw.Expanded(
                  child: pw.Container(
                    padding: const pw.EdgeInsets.all(12),
                    decoration: pw.BoxDecoration(
                      color: PdfColors.white,
                      borderRadius: pw.BorderRadius.circular(8),
                      border: pw.Border.all(color: borderGrey),
                    ),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          'TRANSACTION DETAILS',
                          style: pw.TextStyle(
                            fontSize: 8.5,
                            fontWeight: pw.FontWeight.bold,
                            color: emerald,
                            letterSpacing: 0.4,
                          ),
                        ),
                        pw.SizedBox(height: 4),
                        pw.Text(
                          'Month of $monthName',
                          style: pw.TextStyle(
                            fontSize: 12,
                            fontWeight: pw.FontWeight.bold,
                            color: slateDark,
                          ),
                        ),
                        pw.SizedBox(height: 8),
                        _kvRow('Transaction Date', txDate, slateMuted, slateDark),
                        _kvRow('Payment Method', method, slateMuted, slateDark),
                        if (payment?.transactionId != null &&
                            payment!.transactionId!.trim().isNotEmpty)
                          _kvRow(
                            'Transaction ID',
                            payment.transactionId!.trim(),
                            slateMuted,
                            slateDark,
                          ),
                        _kvRow(
                          'Payment Proof',
                          hasProof ? 'Receipt Attached' : 'Not Attached',
                          slateMuted,
                          slateDark,
                        ),
                        _kvRow(
                          'Agreed Monthly Rent',
                          'Rs. ${agreedRent.toInt()}',
                          slateMuted,
                          slateDark,
                        ),
                        _kvRow(
                          'Recorded Status',
                          rawStatus,
                          slateMuted,
                          slateDark,
                        ),
                        _kvRow(
                          'Remaining Due (Baqi)',
                          remainingDue > 0
                              ? 'Rs. ${remainingDue.toInt()}'
                              : 'Rs. 0 (Settled)',
                          slateMuted,
                          remainingDue > 0 ? redAccent : emerald,
                        ),
                        _kvRow(
                          'Receipt Type',
                          'Official Customer Copy',
                          slateMuted,
                          slateDark,
                        ),
                        if (hasProof) ...[
                          pw.SizedBox(height: 6),
                          pw.Container(
                            padding: const pw.EdgeInsets.all(6),
                            decoration: pw.BoxDecoration(
                              color: cardBg,
                              borderRadius: pw.BorderRadius.circular(6),
                              border: pw.Border.all(color: borderGrey),
                            ),
                            child: pw.Row(
                              children: [
                                if (proofBytes != null)
                                  pw.Image(
                                    pw.MemoryImage(proofBytes),
                                    width: 26,
                                    height: 26,
                                    fit: pw.BoxFit.cover,
                                  )
                                else
                                  pw.Container(
                                    width: 26,
                                    height: 26,
                                    alignment: pw.Alignment.center,
                                    color: emeraldSoft,
                                    child: pw.Text(
                                      'DOC',
                                      style: pw.TextStyle(
                                        fontSize: 7,
                                        fontWeight: pw.FontWeight.bold,
                                        color: emerald,
                                      ),
                                    ),
                                  ),
                                pw.SizedBox(width: 8),
                                pw.Expanded(
                                  child: pw.Column(
                                    crossAxisAlignment:
                                        pw.CrossAxisAlignment.start,
                                    children: [
                                      pw.Text(
                                        '${method.toUpperCase()} RECEIPT ATTACHED',
                                        style: pw.TextStyle(
                                          fontSize: 7.5,
                                          fontWeight: pw.FontWeight.bold,
                                          color: emerald,
                                        ),
                                      ),
                                      pw.Text(
                                        'Verified transaction payment proof',
                                        style: pw.TextStyle(
                                          fontSize: 7,
                                          color: slateMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),

            pw.SizedBox(height: 18),

            // 4. Financial Breakdown & Adjustments
            pw.Text(
              'FINANCIAL BREAKDOWN & ADJUSTMENTS',
              style: pw.TextStyle(
                fontSize: 9.5,
                fontWeight: pw.FontWeight.bold,
                color: slateDark,
                letterSpacing: 0.4,
              ),
            ),
            pw.SizedBox(height: 6),
            pw.Table(
              border: pw.TableBorder(
                top: pw.BorderSide(color: borderGrey, width: 0.75),
                bottom: pw.BorderSide(color: borderGrey, width: 0.75),
                horizontalInside: pw.BorderSide(color: borderGrey, width: 0.5),
              ),
              columnWidths: const {
                0: pw.FlexColumnWidth(2.4),
                1: pw.FlexColumnWidth(2.2),
                2: pw.FlexColumnWidth(1.3),
                3: pw.FlexColumnWidth(1.3),
              },
              children: [
                pw.TableRow(
                  decoration: pw.BoxDecoration(color: slateDark),
                  children: [
                    _th('Item Description'),
                    _th('Particulars / Reason'),
                    _th('Rate / Value', align: pw.TextAlign.right),
                    _th('Net Amount', align: pw.TextAlign.right),
                  ],
                ),
                pw.TableRow(
                  children: [
                    _td('Monthly Rent for $monthName', bold: true),
                    _td('Standard Contract Rent', color: slateMuted),
                    _td('Rs. ${agreedRent.toInt()}', align: pw.TextAlign.right),
                    _td(
                      'Rs. ${agreedRent.toInt()}',
                      bold: true,
                      align: pw.TextAlign.right,
                    ),
                  ],
                ),
                if (maintCut > 0)
                  pw.TableRow(
                    decoration: pw.BoxDecoration(
                      color: PdfColor.fromHex('#FFF7ED'),
                    ),
                    children: [
                      _td('Maintenance Adjustment', bold: true),
                      _td(
                        (deductionReason != null && deductionReason.isNotEmpty)
                            ? deductionReason
                            : 'Deducted from monthly rent',
                        color: slateMuted,
                      ),
                      _td(
                        '- Rs. ${maintCut.toInt()}',
                        color: redAccent,
                        align: pw.TextAlign.right,
                      ),
                      _td(
                        '- Rs. ${maintCut.toInt()}',
                        bold: true,
                        color: redAccent,
                        align: pw.TextAlign.right,
                      ),
                    ],
                  ),
                if (advCut > 0)
                  pw.TableRow(
                    decoration: pw.BoxDecoration(
                      color: PdfColor.fromHex('#FEF2F2'),
                    ),
                    children: [
                      _td('Advance Deposit Adjustment', bold: true),
                      _td('Deducted from Security Deposit', color: slateMuted),
                      _td(
                        '- Rs. ${advCut.toInt()}',
                        color: redAccent,
                        align: pw.TextAlign.right,
                      ),
                      _td(
                        '- Rs. ${advCut.toInt()}',
                        bold: true,
                        color: redAccent,
                        align: pw.TextAlign.right,
                      ),
                    ],
                  ),
                if (addAdv > 0)
                  pw.TableRow(
                    decoration: pw.BoxDecoration(color: emeraldSoft),
                    children: [
                      _td('Additional Advance Added', bold: true),
                      _td('Added to Security Deposit', color: slateMuted),
                      _td(
                        '+ Rs. ${addAdv.toInt()}',
                        color: emerald,
                        align: pw.TextAlign.right,
                      ),
                      _td(
                        '+ Rs. ${addAdv.toInt()}',
                        bold: true,
                        color: emerald,
                        align: pw.TextAlign.right,
                      ),
                    ],
                  ),
                if (remainingDue > 0)
                  pw.TableRow(
                    decoration: pw.BoxDecoration(
                      color: PdfColor.fromHex('#FEF2F2'),
                    ),
                    children: [
                      _td('Remaining Rent Balance (Baqi)', bold: true),
                      _td(
                        'Unpaid portion after maintenance cut & cash paid',
                        color: slateMuted,
                      ),
                      _td(
                        'Rs. ${remainingDue.toInt()}',
                        color: redAccent,
                        align: pw.TextAlign.right,
                      ),
                      _td(
                        'Rs. ${remainingDue.toInt()}',
                        bold: true,
                        color: redAccent,
                        align: pw.TextAlign.right,
                      ),
                    ],
                  ),
              ],
            ),

            pw.SizedBox(height: 12),

            // 5. Total Amount Received Banner
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 12,
              ),
              decoration: pw.BoxDecoration(
                color: emerald,
                borderRadius: pw.BorderRadius.circular(8),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'TOTAL AMOUNT RECEIVED',
                        style: pw.TextStyle(
                          color: PdfColors.white,
                          fontSize: 11,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.SizedBox(height: 2),
                      pw.Text(
                        isCutFromMaint
                            ? 'Adjusted via Maintenance Cut (Rs. ${maintCut.toInt()} deducted) for $monthName'
                            : 'Confirmed payment credited towards $monthName rent',
                        style: pw.TextStyle(
                          color: PdfColor.fromHex('#DBEAFE'),
                          fontSize: 8.5,
                        ),
                      ),
                    ],
                  ),
                  pw.Text(
                    'Rs. ${amountPaid.toInt()}',
                    style: pw.TextStyle(
                      color: PdfColors.white,
                      fontSize: 19,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),

            if (remainingDue > 0) ...[
              pw.SizedBox(height: 8),
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                decoration: pw.BoxDecoration(
                  color: PdfColor.fromHex('#FFF7ED'),
                  borderRadius: pw.BorderRadius.circular(8),
                  border: pw.Border.all(color: PdfColor.fromHex('#FDBA74')),
                ),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          'REMAINING RENT BALANCE DUE (BAQI)',
                          style: pw.TextStyle(
                            color: PdfColor.fromHex('#C2410C'),
                            fontSize: 10,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                        pw.SizedBox(height: 2),
                        pw.Text(
                          'Pending rent after Rs. ${maintCut.toInt()} maintenance cut & Rs. ${amountPaid.toInt()} cash received',
                          style: pw.TextStyle(
                            color: slateMuted,
                            fontSize: 8,
                          ),
                        ),
                      ],
                    ),
                    pw.Text(
                      'Rs. ${remainingDue.toInt()}',
                      style: pw.TextStyle(
                        color: PdfColor.fromHex('#C2410C'),
                        fontSize: 16,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ],

            pw.SizedBox(height: 12),

            // 6. Security Deposit / Advance Ledger Account
            pw.Container(
              padding: const pw.EdgeInsets.all(12),
              decoration: pw.BoxDecoration(
                color: cardBg,
                borderRadius: pw.BorderRadius.circular(8),
                border: pw.Border.all(color: borderGrey),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'SECURITY DEPOSIT / ADVANCE LEDGER ACCOUNT',
                    style: pw.TextStyle(
                      fontSize: 8.5,
                      fontWeight: pw.FontWeight.bold,
                      color: slateDark,
                      letterSpacing: 0.4,
                    ),
                  ),
                  pw.SizedBox(height: 8),
                  pw.Row(
                    children: [
                      pw.Expanded(
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.Text(
                              'Previous Advance',
                              style: pw.TextStyle(
                                fontSize: 8,
                                color: slateMuted,
                              ),
                            ),
                            pw.SizedBox(height: 2),
                            pw.Text(
                              'Rs. ${prevAdv.toInt()}',
                              style: pw.TextStyle(
                                fontSize: 11,
                                fontWeight: pw.FontWeight.bold,
                                color: slateDark,
                              ),
                            ),
                          ],
                        ),
                      ),
                      pw.Expanded(
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.Text(
                              addAdv > 0 && advCut == 0
                                  ? 'This Month Added'
                                  : 'This Month Cut',
                              style: pw.TextStyle(
                                fontSize: 8,
                                color: slateMuted,
                              ),
                            ),
                            pw.SizedBox(height: 2),
                            pw.Text(
                              advCut > 0
                                  ? '- Rs. ${advCut.toInt()}'
                                  : (addAdv > 0
                                        ? '+ Rs. ${addAdv.toInt()}'
                                        : 'Rs. 0'),
                              style: pw.TextStyle(
                                fontSize: 11,
                                fontWeight: pw.FontWeight.bold,
                                color: advCut > 0
                                    ? redAccent
                                    : (addAdv > 0 ? emerald : slateDark),
                              ),
                            ),
                          ],
                        ),
                      ),
                      pw.Expanded(
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.Text(
                              'Bakaya Advance',
                              style: pw.TextStyle(
                                fontSize: 8,
                                color: slateMuted,
                              ),
                            ),
                            pw.SizedBox(height: 2),
                            pw.Text(
                              'Rs. ${bakayaAdv.toInt()}',
                              style: pw.TextStyle(
                                fontSize: 11,
                                fontWeight: pw.FontWeight.bold,
                                color: emerald,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            if (notes.isNotEmpty) ...[
              pw.SizedBox(height: 10),
              pw.Container(
                width: double.infinity,
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                decoration: pw.BoxDecoration(
                  color: PdfColors.white,
                  borderRadius: pw.BorderRadius.circular(8),
                  border: pw.Border.all(color: borderGrey),
                ),
                child: pw.RichText(
                  text: pw.TextSpan(
                    style: pw.TextStyle(fontSize: 9, color: slateDark),
                    children: [
                      pw.TextSpan(
                        text: 'Notes / Remarks: ',
                        style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                      ),
                      pw.TextSpan(text: notes),
                    ],
                  ),
                ),
              ),
            ],

            pw.Spacer(),

            // 7. Signatures & Footer
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  children: [
                    pw.Container(
                      width: 140,
                      decoration: pw.BoxDecoration(
                        border: pw.Border(
                          bottom: pw.BorderSide(color: borderGrey, width: 1),
                        ),
                      ),
                    ),
                    pw.SizedBox(height: 5),
                    pw.Text(
                      'Tenant Signature',
                      style: pw.TextStyle(
                        fontSize: 9,
                        fontWeight: pw.FontWeight.bold,
                        color: slateDark,
                      ),
                    ),
                    pw.Text(
                      'Acknowledged Payment Copy',
                      style: pw.TextStyle(fontSize: 7.5, color: slateMuted),
                    ),
                  ],
                ),
                pw.Column(
                  children: [
                    pw.Container(
                      width: 160,
                      decoration: pw.BoxDecoration(
                        border: pw.Border(
                          bottom: pw.BorderSide(color: emerald, width: 1),
                        ),
                      ),
                    ),
                    pw.SizedBox(height: 5),
                    pw.Text(
                      'Landlord / Authorized Signature',
                      style: pw.TextStyle(
                        fontSize: 9,
                        fontWeight: pw.FontWeight.bold,
                        color: emerald,
                      ),
                    ),
                    pw.Text(
                      'Official TenantLink Certified Seal',
                      style: pw.TextStyle(fontSize: 7.5, color: slateMuted),
                    ),
                  ],
                ),
              ],
            ),

            pw.SizedBox(height: 14),
            pw.Container(height: 0.75, color: borderGrey),
            pw.SizedBox(height: 6),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'This is a system generated official receipt powered by TenantLink.',
                  style: pw.TextStyle(fontSize: 7.5, color: slateMuted),
                ),
                pw.Text(
                  'Thank you for your business!',
                  style: pw.TextStyle(
                    fontSize: 8,
                    fontWeight: pw.FontWeight.bold,
                    color: emerald,
                  ),
                ),
              ],
            ),
          ],
        ),

        // Diagonal Stamp Overlay (matching PAID stamp in screenshot)
        pw.Positioned(
          left: 115,
          top: 310,
          child: pw.Transform.rotate(
            angle: -0.34,
            child: pw.Container(
              padding: const pw.EdgeInsets.symmetric(
                horizontal: 26,
                vertical: 10,
              ),
              decoration: pw.BoxDecoration(
                borderRadius: pw.BorderRadius.circular(14),
                border: pw.Border.all(color: stampColor, width: 3.5),
              ),
              child: pw.Text(
                stampText,
                style: pw.TextStyle(
                  fontSize: 48,
                  fontWeight: pw.FontWeight.bold,
                  color: stampColor,
                  letterSpacing: 3,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  static pw.Widget _kvRow(
    String label,
    String value,
    PdfColor labelColor,
    PdfColor valueColor,
  ) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 3),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(label, style: pw.TextStyle(fontSize: 8.5, color: labelColor)),
          pw.SizedBox(width: 8),
          pw.Expanded(
            child: pw.Text(
              value,
              textAlign: pw.TextAlign.right,
              style: pw.TextStyle(
                fontSize: 8.5,
                fontWeight: pw.FontWeight.bold,
                color: valueColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _th(
    String text, {
    pw.TextAlign align = pw.TextAlign.left,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      child: pw.Text(
        text,
        textAlign: align,
        style: pw.TextStyle(
          color: PdfColors.white,
          fontSize: 8.5,
          fontWeight: pw.FontWeight.bold,
        ),
      ),
    );
  }

  static pw.Widget _td(
    String text, {
    bool bold = false,
    PdfColor? color,
    pw.TextAlign align = pw.TextAlign.left,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: pw.Text(
        text,
        textAlign: align,
        style: pw.TextStyle(
          fontSize: 8.5,
          fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
          color: color ?? PdfColor.fromHex('#1E293B'),
        ),
      ),
    );
  }
}

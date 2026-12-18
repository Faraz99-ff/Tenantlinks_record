import 'dart:typed_data';

import 'package:flutter/material.dart' show BuildContext;
import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../models/AddMaintenancescreen/AddMaintenancescreen.dart';
import '../models/tenantdetails.dart';
import '../widgets/app_ui.dart';

/// Generates official TenantLink Maintenance Work vouchers & complete reports.
class MaintenanceReceiptPdf {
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

  static Future<void> printSingleWork({
    required PropertyFormModel tenant,
    required WorkMaintenanceModel work,
    BuildContext? context,
  }) async {
    await printCompleteReport(
      tenant: tenant,
      works: [work],
      singleMode: true,
      context: context,
    );
  }

  static Future<void> printCompleteReport({
    required PropertyFormModel tenant,
    required List<WorkMaintenanceModel> works,
    bool singleMode = false,
    BuildContext? context,
  }) async {
    final Uint8List? bytes;
    if (context != null && context.mounted) {
      bytes = await runWithLoadingDialog<Uint8List>(
        context,
        title: 'Preparing Work Report...',
        subtitle: 'Formatting vouchers & generating official PDF',
        task: () => buildCompleteReportBytes(
          tenant: tenant,
          works: works,
          singleMode: singleMode,
        ),
      );
    } else {
      bytes = await buildCompleteReportBytes(
        tenant: tenant,
        works: works,
        singleMode: singleMode,
      );
    }
    if (bytes == null) return;
    await Printing.layoutPdf(onLayout: (_) async => bytes!);
  }

  static Future<Uint8List> buildCompleteReportBytes({
    required PropertyFormModel tenant,
    required List<WorkMaintenanceModel> works,
    bool singleMode = false,
  }) async {
    final pdf = pw.Document();
    final logoBytes = await _loadLogoBytes();
    final emerald = PdfColor.fromHex('#0066B2');
    final slateDark = PdfColor.fromHex('#1E293B');
    final slateMuted = PdfColor.fromHex('#64748B');
    final borderGrey = PdfColor.fromHex('#E2E8F0');
    final cardBg = PdfColor.fromHex('#F8FAFC');

    double ownerTotal = 0;
    double tenantTotal = 0;
    for (final w in works) {
      if (w.effectiveHissa == 'Owner') {
        ownerTotal += w.amount;
      } else {
        tenantTotal += w.amount;
      }
    }
    final grandTotal = ownerTotal + tenantTotal;

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (_) => [
          // Brand Header
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Row(
                children: [
                  logoBytes != null
                      ? pw.Container(
                          width: 40,
                          height: 40,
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
                          width: 36,
                          height: 36,
                          alignment: pw.Alignment.center,
                          decoration: pw.BoxDecoration(
                            color: emerald,
                            borderRadius: pw.BorderRadius.circular(8),
                          ),
                          child: pw.Text(
                            'TL',
                            style: pw.TextStyle(
                              color: PdfColors.white,
                              fontSize: 15,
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
                          fontSize: 18,
                          fontWeight: pw.FontWeight.bold,
                          color: slateDark,
                        ),
                      ),
                      pw.Text(
                        'MAINTENANCE & REPAIR LEDGER',
                        style: pw.TextStyle(fontSize: 8, color: slateMuted),
                      ),
                    ],
                  ),
                ],
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text(
                    singleMode
                        ? 'MAINTENANCE VOUCHER'
                        : 'COMPLETE MAINTENANCE REPORT',
                    style: pw.TextStyle(
                      fontSize: 13,
                      fontWeight: pw.FontWeight.bold,
                      color: emerald,
                    ),
                  ),
                  pw.Text(
                    'Issued: ${DateFormat('dd MMM yyyy, hh:mm a').format(DateTime.now())}',
                    style: pw.TextStyle(fontSize: 8, color: slateMuted),
                  ),
                ],
              ),
            ],
          ),
          pw.SizedBox(height: 14),

          // Tenant & Property Info Strip
          pw.Container(
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              color: cardBg,
              borderRadius: pw.BorderRadius.circular(8),
              border: pw.Border.all(color: borderGrey),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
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
                      '${tenant.selectedPortion ?? 'Portion'} • ${tenant.selectedProperty ?? 'Property'}',
                      style: pw.TextStyle(fontSize: 9, color: slateMuted),
                    ),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      'Total Expense: Rs. ${grandTotal.toInt()}',
                      style: pw.TextStyle(
                        fontSize: 11,
                        fontWeight: pw.FontWeight.bold,
                        color: emerald,
                      ),
                    ),
                    pw.Text(
                      'Owner Hissa: Rs. ${ownerTotal.toInt()}  |  Tenant Hissa: Rs. ${tenantTotal.toInt()}',
                      style: pw.TextStyle(fontSize: 8.5, color: slateMuted),
                    ),
                  ],
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 16),

          // Table
          pw.Table(
            border: pw.TableBorder(
              top: pw.BorderSide(color: borderGrey, width: 0.75),
              bottom: pw.BorderSide(color: borderGrey, width: 0.75),
              horizontalInside: pw.BorderSide(color: borderGrey, width: 0.5),
            ),
            columnWidths: const {
              0: pw.FlexColumnWidth(2.2),
              1: pw.FlexColumnWidth(1.3),
              2: pw.FlexColumnWidth(1.2),
              3: pw.FlexColumnWidth(1.0),
              4: pw.FlexColumnWidth(1.1),
            },
            children: [
              pw.TableRow(
                decoration: pw.BoxDecoration(color: slateDark),
                children: [
                  _th('Work / Notes'),
                  _th('Category'),
                  _th('Date'),
                  _th('Paid By / Hissa'),
                  _th('Amount', align: pw.TextAlign.right),
                ],
              ),
              ...works.map(
                (w) => pw.TableRow(
                  children: [
                    pw.Padding(
                      padding: const pw.EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(
                            w.workTitle,
                            style: pw.TextStyle(
                              fontSize: 9,
                              fontWeight: pw.FontWeight.bold,
                              color: slateDark,
                            ),
                          ),
                          if (w.notes != null && w.notes!.trim().isNotEmpty)
                            pw.Text(
                              w.notes!.trim(),
                              style: pw.TextStyle(
                                fontSize: 7.5,
                                color: slateMuted,
                              ),
                            ),
                        ],
                      ),
                    ),
                    _td(w.category, color: slateMuted),
                    _td(DateFormat('dd MMM yyyy').format(w.date)),
                    _td("${w.paidBy} (${w.effectiveHissa}'s)", bold: true),
                    _td(
                      'Rs. ${w.amount.toInt()}',
                      bold: true,
                      align: pw.TextAlign.right,
                    ),
                  ],
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 16),
          pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.Text(
              'Powered by TenantLink',
              style: pw.TextStyle(fontSize: 8, color: slateMuted),
            ),
          ),
        ],
      ),
    );

    return pdf.save();
  }

  static pw.Widget _th(String text, {pw.TextAlign align = pw.TextAlign.left}) {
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

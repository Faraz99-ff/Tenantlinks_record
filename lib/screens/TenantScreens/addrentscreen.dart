import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../../models/AddMaintenancescreen/AddMaintenancescreen.dart';
import '../../models/addrentmodel/addrentmodel.dart';
import '../../models/tenantdetails.dart';
import '../../services/cloudinary_service.dart';
import '../../services/firestore_helper.dart';
import '../../services/notification_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_ui.dart';

class AddRentPaymentScreen extends StatefulWidget {
  const AddRentPaymentScreen({
    super.key,
    required this.tenant,
    this.existingPayment,
    this.existingDocId,
  });
  final PropertyFormModel tenant;
  final PaymentModel? existingPayment;
  final String? existingDocId;

  @override
  State<AddRentPaymentScreen> createState() => _AddRentPaymentScreenState();
}

class _AddRentPaymentScreenState extends State<AddRentPaymentScreen> {
  final _formKey = GlobalKey<FormState>();

  // Controllers
  final TextEditingController _paidAmountController = TextEditingController();
  final TextEditingController _dateController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();
  final TextEditingController _monthController = TextEditingController();
  final TextEditingController _maintenanceDeductionController =
      TextEditingController(text: '0');
  final TextEditingController _deductionReasonController =
      TextEditingController();
  final TextEditingController _advanceDeductionController =
      TextEditingController(text: '0');
  final TextEditingController _additionalAdvanceController =
      TextEditingController(text: '0');
  final TextEditingController _transactionIdController =
      TextEditingController();

  String _paymentMethod = "Cash";
  String _rentStatus = "Paid";
  late double _rentAmount;
  String? _proofFileName;
  Uint8List? _proofBytes;
  String? _existingProofUrl;
  bool _removeExistingProof = false;
  bool _isSaving = false;
  List<WorkMaintenanceModel> _tenantWorks = [];
  bool _loadingWorks = true;

  bool get _isEditing =>
      widget.existingPayment != null && widget.existingDocId != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingPayment;
    _rentAmount = existing?.totalMonthlyRent ?? widget.tenant.monthlyAmount;
    if (existing != null) {
      _paidAmountController.text = existing.amountPaid.toInt().toString();
      _dateController.text = existing.date;
      _monthController.text = existing.month;
      _notesController.text = existing.notes;
      _maintenanceDeductionController.text =
          (existing.maintenanceDeduction ?? 0).toInt().toString();
      _deductionReasonController.text = existing.deductionReason ?? '';
      _advanceDeductionController.text = (existing.advanceDeduction ?? 0)
          .toInt()
          .toString();
      _additionalAdvanceController.text = (existing.additionalAdvance ?? 0)
          .toInt()
          .toString();
      _transactionIdController.text = existing.transactionId ?? '';
      const methods = [
        'Cash',
        'EasyPaisa',
        'Advance',
        'Bank Transfer',
        'Cheque',
        'Maintenance Adjustment',
      ];
      _paymentMethod = methods.contains(existing.method)
          ? existing.method
          : 'Cash';
      const statuses = [
        'Paid',
        'Cut from Maintenance',
        'Partial',
        'Unpaid',
        'Leave',
      ];
      _rentStatus = statuses.contains(existing.displayStatus)
          ? existing.displayStatus
          : 'Paid';
      _existingProofUrl = existing.paymentProofUrl;
    } else {
      _paidAmountController.text = _rentAmount.toStringAsFixed(0);
      _dateController.text = DateFormat('dd MMM yyyy').format(DateTime.now());
      _monthController.text = DateFormat('MMMM yyyy').format(DateTime.now());
    }
    _loadTenantWorks();
  }

  Future<void> _loadTenantWorks() async {
    try {
      final houseId = await resolveTenantHouseId(widget.tenant);
      if (houseId == null || widget.tenant.id == null) {
        if (mounted) setState(() => _loadingWorks = false);
        return;
      }
      final snap = await FirebaseFirestore.instance
          .collection('houses')
          .doc(houseId)
          .collection('tenant')
          .doc(widget.tenant.id)
          .collection('maintenancework')
          .get();
      final list =
          snap.docs.map((d) => WorkMaintenanceModel.fromJson(d.data())).toList()
            ..sort((a, b) => b.date.compareTo(a.date));
      if (mounted) {
        setState(() {
          _tenantWorks = list;
          _loadingWorks = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingWorks = false);
    }
  }

  void _applyWorkCut(double cutAmount, String reason, {bool zeroCash = false}) {
    final net = zeroCash
        ? 0.0
        : (_rentAmount - cutAmount - _advanceDeduction).clamp(0.0, _rentAmount);
    setState(() {
      _maintenanceDeductionController.text = cutAmount.toInt().toString();
      _deductionReasonController.text = reason;
      _paidAmountController.text = net.toInt().toString();
      if (cutAmount > 0 && (net == 0 || zeroCash)) {
        _rentStatus = 'Cut from Maintenance';
      }
    });
  }

  @override
  void dispose() {
    _paidAmountController.dispose();
    _dateController.dispose();
    _notesController.dispose();
    _monthController.dispose();
    _maintenanceDeductionController.dispose();
    _deductionReasonController.dispose();
    _advanceDeductionController.dispose();
    _additionalAdvanceController.dispose();
    _transactionIdController.dispose();
    super.dispose();
  }

  double get _maintenanceDeduction =>
      double.tryParse(_maintenanceDeductionController.text.trim()) ?? 0.0;
  double get _advanceDeduction =>
      double.tryParse(_advanceDeductionController.text.trim()) ?? 0.0;
  double get _additionalAdvance =>
      double.tryParse(_additionalAdvanceController.text.trim()) ?? 0.0;

  double get _computedRemainingAdvance {
    final val =
        widget.tenant.advanceAmount - _advanceDeduction + _additionalAdvance;
    return val < 0 ? 0.0 : val;
  }

  Future<void> _pickPaymentProof() async {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(
                Icons.photo_library_outlined,
                color: Color(0xFF0066B2),
              ),
              title: const Text('Choose Photo (Gallery)'),
              onTap: () async {
                Navigator.pop(sheetContext);
                final picked = await ImagePicker().pickImage(
                  source: ImageSource.gallery,
                  imageQuality: 75,
                );
                if (picked != null) {
                  final bytes = await picked.readAsBytes();
                  if (mounted) {
                    setState(() {
                      _proofFileName = picked.name;
                      _proofBytes = bytes;
                    });
                  }
                }
              },
            ),
            ListTile(
              leading: const Icon(
                Icons.picture_as_pdf_outlined,
                color: Color(0xFF0066B2),
              ),
              title: const Text('Choose Receipt / PDF File'),
              onTap: () async {
                Navigator.pop(sheetContext);
                final result = await FilePicker.platform.pickFiles(
                  type: FileType.custom,
                  allowedExtensions: ['jpg', 'jpeg', 'png', 'pdf'],
                  withData: true,
                );
                if (result != null) {
                  final file = result.files.single;
                  Uint8List? bytes = file.bytes;
                  if (bytes == null && !kIsWeb && file.path != null) {
                    bytes = await File(file.path!).readAsBytes();
                  }
                  if (mounted && bytes != null) {
                    setState(() {
                      _proofFileName = file.name;
                      _proofBytes = bytes;
                    });
                  }
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          _isEditing ? "Edit Rent Payment" : "Add Rent Payment",
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              // TENANT CARD - Fixed with widget properties
              _buildSectionCard(
                title: "TENANT",
                child: Row(
                  children: [
                    AppAvatar(
                      name: widget.tenant.fullName,
                      imageUrl: widget.tenant.imageUrl,
                      radius: 24,
                      backgroundColor: const Color(0xFFEAF3FB),
                      foregroundColor: const Color(0xFF0066B2),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Fixed: Correctly displaying the full name
                          Text(
                            widget.tenant.fullName,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                          // Fixed: Correctly displaying portion and house
                          Text(
                            "${widget.tenant.selectedPortion} — ${widget.tenant.selectedProperty}",
                            style: const TextStyle(
                              color: Colors.grey,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        // Logic to change tenant if needed
                      },
                      style: TextButton.styleFrom(
                        backgroundColor: const Color(0xFFE8EAF6),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                      ),
                      child: const Text(
                        "Change",
                        style: TextStyle(color: Color(0xFF3F51B5)),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // PAYMENT DETAILS CARD
              _buildSectionCard(
                title: "PAYMENT DETAILS",
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildLabel("Month"),
                    _buildTextField(
                      hint: "Month",
                      controller: _monthController,
                      readOnly: true,
                      suffixIcon: Icon(Icons.calendar_month),
                      onTap: () async {
                        DateTime? picked = await showDatePicker(
                          context: context,
                          initialDate: DateTime.now(),
                          firstDate: DateTime(2000),
                          lastDate: DateTime(2100),
                        );
                        if (picked != null) {
                          setState(() {
                            _monthController.text = DateFormat(
                              'MMMM yyyy',
                            ).format(picked);
                          });
                        }
                      },
                    ),

                    _buildLabel("Rent Amount (Rs.)"),
                    _buildTextField(
                      initialValue: _rentAmount.toStringAsFixed(0),
                      readOnly: true,
                    ),

                    _buildLabel("Paid Amount (Rs.) *"),
                    _buildTextField(
                      controller: _paidAmountController,
                      hint: "Enter paid amount",
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setState(() {}),
                    ),

                    _buildLabel("Payment Date *"),
                    _buildTextField(
                      controller: _dateController,
                      hint: "Select date",
                      readOnly: true,
                      suffixIcon: const Icon(
                        Icons.calendar_today_outlined,
                        size: 20,
                      ),
                      onTap: () async {
                        DateTime? picked = await showDatePicker(
                          context: context,
                          initialDate: DateTime.now(),
                          firstDate: DateTime(2000),
                          lastDate: DateTime(2100),
                        );
                        if (picked != null) {
                          setState(() {
                            _dateController.text = DateFormat(
                              'dd MMM yyyy',
                            ).format(picked);
                          });
                        }
                      },
                    ),

                    _buildLabel("Payment Method"),
                    _buildDropdown(
                      value: _paymentMethod,
                      items: [
                        "Cash",
                        "EasyPaisa",
                        "Advance",
                        "Bank Transfer",
                        "Cheque",
                        "Maintenance Adjustment",
                      ],
                      onChanged: (val) => setState(() => _paymentMethod = val!),
                    ),

                    _buildLabel("Status"),
                    _buildDropdown(
                      value: _rentStatus,
                      items: [
                        "Paid",
                        "Cut from Maintenance",
                        "Partial",
                        "Unpaid",
                        "Leave",
                      ],
                      onChanged: (val) {
                        if (val == null) return;
                        setState(() {
                          _rentStatus = val;
                          if (val == 'Cut from Maintenance') {
                            final net =
                                (_rentAmount -
                                        _maintenanceDeduction -
                                        _advanceDeduction)
                                    .clamp(0.0, _rentAmount);
                            _paidAmountController.text =
                                (_maintenanceDeduction >= _rentAmount
                                        ? 0
                                        : net.toInt())
                                    .toString();
                          }
                        });
                      },
                    ),

                    _buildLabel("Transaction ID (Optional)"),
                    _buildTextField(
                      controller: _transactionIdController,
                      hint: "e.g. EasyPaisa / Bank reference ID",
                    ),

                    _buildLabel("Notes (Optional)"),
                    _buildTextField(
                      controller: _notesController,
                      hint: "Add notes...",
                      maxLines: 2,
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // DEDUCTIONS & ADVANCE ADJUSTMENTS CARD
              _buildSectionCard(
                title: "DEDUCTIONS & ADVANCE",
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_loadingWorks)
                      const Padding(
                        padding: EdgeInsets.only(bottom: 10),
                        child: AppSkeletonBox(
                          width: double.infinity,
                          height: 44,
                        ),
                      )
                    else if (_tenantWorks.isNotEmpty) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        margin: const EdgeInsets.only(bottom: 10),
                        decoration: BoxDecoration(
                          color: AppColors.primaryLight,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: AppColors.primary.withValues(alpha: 0.25),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'Tap Work to Deduct from Rent:',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.primaryDark,
                                  ),
                                ),
                                TextButton(
                                  style: TextButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    minimumSize: Size.zero,
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  onPressed: () {
                                    final totalWork = _tenantWorks.fold<double>(
                                      0,
                                      (acc, w) => acc + w.amount,
                                    );
                                    final titles = _tenantWorks
                                        .map((w) => w.workTitle)
                                        .take(3)
                                        .join(', ');
                                    _applyWorkCut(totalWork, titles);
                                  },
                                  child: const Text(
                                    'Apply All',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: _tenantWorks.take(6).map((w) {
                                return ActionChip(
                                  label: Text(
                                    "${w.workTitle} • Rs.${w.amount.toInt()} • ${w.effectiveHissa}'s Hissa",
                                    style: const TextStyle(fontSize: 11),
                                  ),
                                  backgroundColor: Colors.white,
                                  side: BorderSide(
                                    color: AppColors.primary.withValues(
                                      alpha: 0.3,
                                    ),
                                  ),
                                  onPressed: () => _applyWorkCut(
                                    w.amount,
                                    "${w.workTitle} (${w.effectiveHissa}'s Hissa • Paid by ${w.paidBy})",
                                  ),
                                );
                              }).toList(),
                            ),
                          ],
                        ),
                      ),
                    ],
                    _buildLabel("Maintenance Deduction (Rs.)"),
                    _buildTextField(
                      controller: _maintenanceDeductionController,
                      hint: "0",
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setState(() {}),
                    ),
                    if (_maintenanceDeduction > 0 ||
                        _advanceDeduction > 0 ||
                        (_rentAmount -
                                _maintenanceDeduction -
                                _advanceDeduction -
                                (double.tryParse(
                                      _paidAmountController.text.trim(),
                                    ) ??
                                    0.0)) >
                            0) ...[
                      const SizedBox(height: 6),
                      Builder(
                        builder: (_) {
                          final paidNow =
                              double.tryParse(
                                _paidAmountController.text.trim(),
                              ) ??
                              0.0;
                          final afterCutsDue =
                              (_rentAmount -
                                      _maintenanceDeduction -
                                      _advanceDeduction)
                                  .clamp(0.0, _rentAmount);
                          final remainingUnpaid = (afterCutsDue - paidNow)
                              .clamp(0.0, _rentAmount);
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'Due After Cuts: Rs. ${afterCutsDue.toInt()}',
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.primaryDark,
                                    ),
                                  ),
                                  if (_maintenanceDeduction > 0)
                                    TextButton(
                                      style: TextButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 2,
                                        ),
                                        minimumSize: Size.zero,
                                        tapTargetSize:
                                            MaterialTapTargetSize.shrinkWrap,
                                      ),
                                      onPressed: () {
                                        setState(() {
                                          _paidAmountController.text = '0';
                                          _rentStatus = 'Cut from Maintenance';
                                        });
                                      },
                                      child: const Text(
                                        'Set Rs. 0 (Cut from Maint)',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: remainingUnpaid > 0
                                      ? AppColors.warningBg
                                      : AppColors.successBg,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  remainingUnpaid > 0
                                      ? 'Remaining Rent Balance (Baqi): Rs. ${remainingUnpaid.toInt()} (will show on Receipt)'
                                      : 'Remaining Rent Balance (Baqi): Rs. 0 (Settled)',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: remainingUnpaid > 0
                                        ? AppColors.warning
                                        : AppColors.success,
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ],
                    _buildLabel("Deduction Reason (Optional)"),
                    _buildTextField(
                      controller: _deductionReasonController,
                      hint: "e.g. Wood work / Plumbing repair",
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildLabel("Advance Deduction"),
                              _buildTextField(
                                controller: _advanceDeductionController,
                                hint: "0",
                                keyboardType: TextInputType.number,
                                onChanged: (_) => setState(() {}),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildLabel("Add Advance"),
                              _buildTextField(
                                controller: _additionalAdvanceController,
                                hint: "0",
                                keyboardType: TextInputType.number,
                                onChanged: (_) => setState(() {}),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _buildLabel("Payment Proof / Receipt (Optional)"),
                    InkWell(
                      onTap: _pickPaymentProof,
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade50,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.grey.shade300),
                        ),
                        child:
                            (_proofBytes != null ||
                                (!_removeExistingProof &&
                                    _existingProofUrl != null &&
                                    _existingProofUrl!.isNotEmpty))
                            ? Row(
                                children: [
                                  if (_proofBytes != null)
                                    (_proofFileName ?? '')
                                            .toLowerCase()
                                            .endsWith('.pdf')
                                        ? Container(
                                            width: 48,
                                            height: 48,
                                            decoration: BoxDecoration(
                                              color: Colors.red.shade50,
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                            ),
                                            child: const Icon(
                                              Icons.picture_as_pdf,
                                              color: Colors.red,
                                            ),
                                          )
                                        : ClipRRect(
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                            child: Image.memory(
                                              _proofBytes!,
                                              width: 48,
                                              height: 48,
                                              fit: BoxFit.cover,
                                            ),
                                          )
                                  else
                                    AppNetworkImage(
                                      imageUrl: _existingProofUrl,
                                      width: 48,
                                      height: 48,
                                      fit: BoxFit.cover,
                                      borderRadius: BorderRadius.circular(8),
                                      errorLabel: '404',
                                    ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      _proofFileName ?? 'Attached Receipt',
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Color(0xFF0066B2),
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(
                                      Icons.close,
                                      color: Colors.red,
                                    ),
                                    onPressed: () => setState(() {
                                      _proofFileName = null;
                                      _proofBytes = null;
                                      _removeExistingProof = true;
                                    }),
                                  ),
                                ],
                              )
                            : Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.receipt_long_outlined,
                                    color: Colors.grey.shade600,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    "Tap to attach receipt image or PDF",
                                    style: TextStyle(
                                      color: Colors.grey.shade700,
                                    ),
                                  ),
                                ],
                              ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // ADVANCE BALANCE INFO
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF3E0),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFFFE0B2)),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          "Current Advance Balance",
                          style: TextStyle(
                            color: Color(0xFFE65100),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        Text(
                          "Rs. ${widget.tenant.advanceAmount.toInt()}",
                          style: const TextStyle(
                            color: Color(0xFFE65100),
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          "Remaining Advance After Entry",
                          style: TextStyle(
                            color: Color(0xFFE65100),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        Text(
                          "Rs. ${_computedRemainingAdvance.toInt()}",
                          style: const TextStyle(
                            color: Color(0xFFE65100),
                            fontWeight: FontWeight.bold,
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
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.all(16),
        color: Colors.white,
        child: ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF0066B2),
            minimumSize: const Size(double.infinity, 50),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          onPressed: _isSaving ? null : _savePayment,
          child: _isSaving
              ? const AppInlineSkeletonPulse(width: 72, height: 14)
              : Text(
                  _isEditing ? "Update Payment" : "Save Payment",
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
        ),
      ),
    );
  }

  Future<void> _savePayment() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);
    try {
      final houseId = await resolveTenantHouseId(widget.tenant);
      if (houseId == null) {
        if (mounted) {
          AppSnackBar.showError(
            context,
            'Unable to locate the property for this tenant.',
          );
        }
        return;
      }

      String? proofUrl = _removeExistingProof ? null : _existingProofUrl;
      if (_proofBytes != null && _proofFileName != null) {
        proofUrl = await CloudinaryService.uploadBytes(
          _proofBytes!,
          filename: _proofFileName!,
          folder: CloudinaryService.receiptsFolder,
        );
      }

      final rentCol = FirebaseFirestore.instance
          .collection("houses")
          .doc(houseId)
          .collection("tenant")
          .doc(widget.tenant.id)
          .collection("monthlyRent");
      final docRef = _isEditing
          ? rentCol.doc(widget.existingDocId)
          : rentCol.doc();

      final remainingAdvance = _computedRemainingAdvance;
      final deductionReason = _deductionReasonController.text.trim();
      final transactionId = _transactionIdController.text.trim();

      final data = PaymentModel(
        id: docRef.id,
        month: _monthController.text.trim(),
        amountPaid: double.tryParse(_paidAmountController.text.trim()) ?? 0.0,
        date: _dateController.text.trim(),
        method: _paymentMethod,
        notes: _notesController.text.trim(),
        createdAt: widget.existingPayment?.createdAt ?? DateTime.now(),
        status: _rentStatus,
        totalMonthlyRent: _rentAmount,
        maintenanceDeduction: _maintenanceDeduction,
        advanceDeduction: _advanceDeduction,
        additionalAdvance: _additionalAdvance,
        remainingAdvance: remainingAdvance,
        deductionReason: deductionReason.isEmpty ? null : deductionReason,
        paymentProofUrl: proofUrl,
        transactionId: transactionId.isEmpty ? null : transactionId,
      );

      await docRef.set(data.toJson());

      // Keep tenant summary fields synced with the latest rent entry
      await FirebaseFirestore.instance
          .collection("houses")
          .doc(houseId)
          .collection("tenant")
          .doc(widget.tenant.id)
          .update({
            'advanceAmount': remainingAdvance,
            'status': _rentStatus,
            'rentreceivedmonth': _dateController.text.trim(),
          });
      widget.tenant.advanceAmount = remainingAdvance;
      widget.tenant.status = _rentStatus;
      widget.tenant.rentreceivedmonth = _dateController.text.trim();

      if (!_isEditing) {
        await NotificationService.logRentAdded(
          tenantId: widget.tenant.id ?? '',
          tenantName: widget.tenant.fullName,
          houseId: houseId,
          month: data.month,
          amountPaid: data.amountPaid,
          method: data.method,
          status: _rentStatus,
        );
      }

      if (mounted) {
        AppSnackBar.showSuccess(
          context,
          _isEditing
              ? 'Rent payment for ${data.month} updated successfully.'
              : 'Rent payment of Rs. ${data.amountPaid.toInt()} recorded for ${data.month}.',
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        AppSnackBar.showError(context, 'Failed to save rent payment: $e');
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  // ... (Your Helper Widgets Remain the Same) ...
  Widget _buildSectionCard({required String title, required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: Colors.grey[700],
              letterSpacing: 1.1,
            ),
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }

  Widget _buildLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, top: 12),
      child: Text(
        text,
        style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14),
      ),
    );
  }

  Widget _buildTextField({
    TextEditingController? controller,
    String? hint,
    String? initialValue,
    bool readOnly = false,
    Widget? suffixIcon,
    VoidCallback? onTap,
    ValueChanged<String>? onChanged,
    int maxLines = 1,
    TextInputType? keyboardType,
  }) {
    return TextFormField(
      controller: controller,
      initialValue: initialValue,
      readOnly: readOnly,
      onTap: onTap,
      onChanged: onChanged,
      maxLines: maxLines,
      keyboardType: keyboardType,
      decoration: InputDecoration(
        hintText: hint,
        suffixIcon: suffixIcon,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 12,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade300),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade300),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF0066B2)),
        ),
        filled: true,
        fillColor: readOnly ? Colors.grey[50] : Colors.white,
      ),
    );
  }

  Widget _buildDropdown({
    required String value,
    required List<String> items,
    required Function(String?) onChanged,
  }) {
    return DropdownButtonFormField<String>(
      initialValue: value,
      items: items
          .map((e) => DropdownMenuItem(value: e, child: Text(e)))
          .toList(),
      onChanged: onChanged,
      decoration: InputDecoration(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 12,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade300),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade300),
        ),
      ),
    );
  }
}

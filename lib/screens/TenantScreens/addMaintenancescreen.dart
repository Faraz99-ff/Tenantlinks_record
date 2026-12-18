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

class AddMaintenanceScreen extends StatefulWidget {
  const AddMaintenanceScreen({
    super.key,
    required this.tenant,
    this.existingWork,
    this.existingDocId,
  });
  final PropertyFormModel tenant;
  final WorkMaintenanceModel? existingWork;
  final String? existingDocId;

  @override
  State<AddMaintenanceScreen> createState() => _AddMaintenanceScreenState();
}

class _AddMaintenanceScreenState extends State<AddMaintenanceScreen> {
  final _formKey = GlobalKey<FormState>();

  // Form input controllers assigned globally
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _dateController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();
  final TextEditingController _deductMonthController = TextEditingController();

  String paidBy = 'Owner';
  String hissa =
      'Owner'; // 'Owner' or 'Tenant' (whose account/hissa the expense belongs to)
  String? attachedFileName;
  Uint8List? _attachedBytes;
  String? _existingReceiptUrl;
  bool _removeExistingReceipt = false;
  String selectedCategory = 'Electrical';
  DateTime selectedDate = DateTime.now();
  bool _deductFromRent = true;
  bool _noCashPaidCutFromMaint = true;
  bool _isLoading = false;

  bool get _isEditing =>
      widget.existingWork != null && widget.existingDocId != null;

  final List<String> categories = [
    'Select Category',
    'Plumbing',
    'Electrical',
    'Paint/Finishing',
    'Gas Work',
    'Carpentry',
    'Roof/Waterproofing',
    'Cleaning',
    'Others',
  ];

  @override
  void initState() {
    super.initState();
    final existing = widget.existingWork;
    if (existing != null) {
      _titleController.text = existing.workTitle;
      _amountController.text = existing.amount.toInt().toString();
      _notesController.text = existing.notes ?? '';
      paidBy = existing.paidBy == 'Tenant' ? 'Tenant' : 'Owner';
      hissa = existing.effectiveHissa == 'Tenant' ? 'Tenant' : 'Owner';
      selectedCategory = categories.contains(existing.category)
          ? existing.category
          : 'Others';
      selectedDate = existing.date;
      attachedFileName = existing.attachmentName;
      _existingReceiptUrl = existing.receiptUrl;
      _deductFromRent = existing.deductFromRent;
      _deductMonthController.text =
          existing.deductedMonth ??
          DateFormat('MMMM yyyy').format(existing.date);
    } else {
      _deductMonthController.text = DateFormat(
        'MMMM yyyy',
      ).format(selectedDate);
    }
    _dateController.text =
        "${selectedDate.month.toString().padLeft(2, '0')}/${selectedDate.day.toString().padLeft(2, '0')}/${selectedDate.year}";
  }

  @override
  void dispose() {
    // Clear field controller references safely from system heap memory
    _titleController.dispose();
    _amountController.dispose();
    _dateController.dispose();
    _notesController.dispose();
    _deductMonthController.dispose();
    super.dispose();
  }

  String _getInitials(String name) {
    if (name.isEmpty) return "";
    List<String> nameParts = name.trim().split(RegExp(r'\s+'));
    if (nameParts.length > 1) {
      return (nameParts[0][0] + nameParts[1][0]).toUpperCase();
    }
    return nameParts[0][0].toUpperCase();
  }

  // Camera Picker Handler
  Future<void> _pickFromCamera() async {
    final ImagePicker picker = ImagePicker();
    final XFile? photo = await picker.pickImage(
      source: ImageSource.camera,
      imageQuality: 75,
    );

    if (photo != null) {
      final bytes = await photo.readAsBytes();
      setState(() {
        attachedFileName = photo.name;
        _attachedBytes = bytes;
      });
    }
  }

  // Local File Directory Picker Handler
  Future<void> _pickFromFolder() async {
    FilePickerResult? result = await FilePicker.platform.pickFiles(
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
      setState(() {
        attachedFileName = file.name;
        _attachedBytes = bytes;
      });
    }
  }

  // Data Pipeline Processor targeting Firebase Collection Reference
  Future<void> _saveMaintenanceToFirestore() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
    });

    try {
      final String? tenantId = widget.tenant.id;
      if (tenantId == null || tenantId.isEmpty) {
        throw 'Tenant ID is missing or invalid.';
      }

      // Step 1: Find the parent house ID dynamically
      final String? houseId = await resolveTenantHouseId(widget.tenant);

      if (houseId == null) {
        throw 'No property match found linked to this specific tenant ID.';
      }

      String? receiptUrl = _removeExistingReceipt ? null : _existingReceiptUrl;
      if (_attachedBytes != null && attachedFileName != null) {
        receiptUrl = await CloudinaryService.uploadBytes(
          _attachedBytes!,
          filename: attachedFileName!,
          folder: CloudinaryService.receiptsFolder,
        );
      }

      // Build a fresh MaintenanceModel payload using properties gathered via field controllers
      final colRef = FirebaseFirestore.instance
          .collection('houses')
          .doc(houseId)
          .collection("tenant")
          .doc(tenantId)
          .collection("maintenancework");
      final docRef = _isEditing
          ? colRef.doc(widget.existingDocId)
          : colRef.doc();
      final targetMonth = _deductMonthController.text.trim().isNotEmpty
          ? _deductMonthController.text.trim()
          : DateFormat('MMMM yyyy').format(selectedDate);

      final maintenanceRecord = WorkMaintenanceModel(
        id: docRef.id,
        tenantName: widget.tenant.fullName,
        propertyName: widget.tenant.selectedProperty ?? "N/A",
        workTitle: _titleController.text.trim(),
        amount: double.parse(_amountController.text.trim()),
        date: selectedDate,
        paidBy: paidBy,
        category: selectedCategory,
        notes: _notesController.text.trim().isEmpty
            ? null
            : _notesController.text.trim(),
        attachmentName: _removeExistingReceipt ? null : attachedFileName,
        receiptUrl: receiptUrl,
        deductFromRent: _deductFromRent,
        deductedMonth: _deductFromRent ? targetMonth : null,
        hissa: hissa,
      );

      // Step 2: Push into the resolved subcollection path
      await docRef.set(maintenanceRecord.toJson());

      // Step 3: Automatically deduct from monthly rent & create/update printable receipt entry
      final alreadyLinkedOnEdit =
          _isEditing && (widget.existingWork?.deductFromRent ?? false);
      if (_deductFromRent && !alreadyLinkedOnEdit) {
        final rentCol = FirebaseFirestore.instance
            .collection('houses')
            .doc(houseId)
            .collection('tenant')
            .doc(tenantId)
            .collection('monthlyRent');

        final existingSnap = await rentCol
            .where('month', isEqualTo: targetMonth)
            .limit(1)
            .get();

        final workReason =
            '${maintenanceRecord.workTitle} ($hissa\'s Hissa • Paid by $paidBy: Rs. ${maintenanceRecord.amount.toInt()})';

        if (existingSnap.docs.isNotEmpty) {
          final rentDoc = existingSnap.docs.first;
          final existingRent = PaymentModel.fromJson(rentDoc.data());
          final totalRent =
              existingRent.totalMonthlyRent ?? widget.tenant.monthlyAmount;
          final newMaintCut =
              (existingRent.maintenanceDeduction ?? 0.0) +
              maintenanceRecord.amount;
          final advCut = existingRent.advanceDeduction ?? 0.0;
          final newPaid = _noCashPaidCutFromMaint
              ? 0.0
              : (existingRent.amountPaid - maintenanceRecord.amount).clamp(
                  0.0,
                  totalRent,
                );
          final combinedReason = (existingRent.deductionReason ?? '').trim();
          final updatedReason = combinedReason.isEmpty
              ? workReason
              : '$combinedReason; $workReason';
          final newStatus = (newPaid == 0 || newMaintCut >= totalRent)
              ? 'Cut from Maintenance'
              : ((newPaid + newMaintCut + advCut) >= totalRent
                    ? 'Cut from Maintenance'
                    : 'Partial');

          await rentDoc.reference.update({
            'amountPaid': newPaid,
            'maintenanceDeduction': newMaintCut,
            'deductionReason': updatedReason,
            'status': newStatus,
            'paymentProofUrl': existingRent.paymentProofUrl ?? receiptUrl,
          });
          await FirebaseFirestore.instance
              .collection('houses')
              .doc(houseId)
              .collection('tenant')
              .doc(tenantId)
              .update({'status': newStatus});
          widget.tenant.status = newStatus;
        } else {
          final totalRent = widget.tenant.monthlyAmount;
          final cashPaid = _noCashPaidCutFromMaint
              ? 0.0
              : (totalRent - maintenanceRecord.amount).clamp(0.0, totalRent);
          final newStatus =
              (_noCashPaidCutFromMaint || maintenanceRecord.amount >= totalRent)
              ? 'Cut from Maintenance'
              : 'Paid';
          final rentDoc = rentCol.doc();
          final newPayment = PaymentModel(
            id: rentDoc.id,
            month: targetMonth,
            amountPaid: cashPaid,
            date: DateFormat('dd MMM yyyy').format(selectedDate),
            method: 'Maintenance Adjustment',
            notes:
                'Auto-deducted from ${maintenanceRecord.workTitle} ($paidBy)',
            createdAt: DateTime.now(),
            status: newStatus,
            totalMonthlyRent: totalRent,
            maintenanceDeduction: maintenanceRecord.amount,
            advanceDeduction: 0.0,
            additionalAdvance: 0.0,
            remainingAdvance: widget.tenant.advanceAmount,
            deductionReason: workReason,
            paymentProofUrl: receiptUrl,
          );
          await rentDoc.set(newPayment.toJson());
          await FirebaseFirestore.instance
              .collection('houses')
              .doc(houseId)
              .collection('tenant')
              .doc(tenantId)
              .update({
                'status': newStatus,
                'rentreceivedmonth': newPayment.date,
              });
          widget.tenant.status = newStatus;
          widget.tenant.rentreceivedmonth = newPayment.date;

          await NotificationService.logRentAdded(
            tenantId: tenantId,
            tenantName: widget.tenant.fullName,
            houseId: houseId,
            month: targetMonth,
            amountPaid: cashPaid,
            method: 'Maintenance Adjustment',
            status: newStatus,
          );
        }
      }

      if (!_isEditing) {
        await NotificationService.logMaintenanceAdded(
          tenantId: tenantId,
          tenantName: widget.tenant.fullName,
          houseId: houseId,
          workTitle: maintenanceRecord.workTitle,
          amount: maintenanceRecord.amount,
          paidBy: maintenanceRecord.paidBy,
        );
      }

      if (!mounted) return;
      AppSnackBar.showSuccess(
        context,
        _isEditing
            ? 'Maintenance entry updated successfully.'
            : 'Maintenance entry added successfully.',
      );

      // Safely pop view panel backward on completion success
      Navigator.pop(context);
    } catch (error) {
      if (mounted) {
        AppSnackBar.showError(context, 'Failed to save entry: $error');
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _showAttachmentOptions() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (BuildContext context) {
        return SafeArea(
          child: Wrap(
            children: [
              const Padding(
                padding: EdgeInsets.all(16.0),
                child: Text(
                  'Select Receipt Source',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
              ListTile(
                leading: const Icon(
                  Icons.camera_alt_outlined,
                  color: AppColors.primary,
                ),
                title: const Text('Take a Photo (Camera)'),
                onTap: () {
                  Navigator.pop(context);
                  _pickFromCamera();
                },
              ),
              ListTile(
                leading: const Icon(
                  Icons.folder_open_outlined,
                  color: AppColors.primary,
                ),
                title: const Text('Choose from Files (Folder)'),
                onTap: () {
                  Navigator.pop(context);
                  _pickFromFolder();
                },
              ),
              if (attachedFileName != null)
                ListTile(
                  leading: const Icon(Icons.delete_outline, color: Colors.red),
                  title: const Text(
                    'Remove Attachment',
                    style: TextStyle(color: Colors.red),
                  ),
                  onTap: () {
                    Navigator.pop(context);
                    setState(() {
                      attachedFileName = null;
                      _attachedBytes = null;
                      _removeExistingReceipt = true;
                    });
                  },
                ),
            ],
          ),
        );
      },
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
          onPressed: () {
            Navigator.pop(context);
          },
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _isEditing ? 'Edit Work / Maintenance' : 'Add Work / Maintenance',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              "${widget.tenant.fullName} - ${widget.tenant.selectedProperty ?? 'N/A'}",
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.8),
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(16.0),
                  children: [
                    _buildTenantCard(),
                    const SizedBox(height: 16),
                    _buildWorkDetailsCard(),
                    const SizedBox(height: 16),
                    _buildRentDeductionCard(),
                    const SizedBox(height: 16),
                    _buildNotesCard(),
                    const SizedBox(height: 16),
                    _buildInfoBanner(),
                  ],
                ),
              ),
              _buildBottomButtons(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTenantCard() {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFE0E0E0), width: 1),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'TENANT',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: Colors.grey,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                CircleAvatar(
                  radius: 24,
                  backgroundColor: AppColors.primaryLight,
                  child: Text(
                    _getInitials(widget.tenant.fullName),
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.tenant.fullName,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        widget.tenant.selectedProperty ?? "N/A",
                        style: const TextStyle(
                          fontSize: 14,
                          color: Colors.grey,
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
    );
  }

  Widget _buildWorkDetailsCard() {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFE0E0E0), width: 1),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'WORK DETAILS',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: Colors.grey,
              ),
            ),
            const SizedBox(height: 16),

            _buildFieldLabel('Work Title *'),
            TextFormField(
              controller: _titleController,
              validator: (value) => (value == null || value.trim().isEmpty)
                  ? 'Please enter work title'
                  : null,
              decoration: _inputDecoration(
                hintText: 'Plumbing, Paint, Electric...',
                icon: Icons.construction,
              ),
            ),
            const SizedBox(height: 16),

            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildFieldLabel('Amount (Rs.) *'),
                      TextFormField(
                        controller: _amountController,
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setState(() {}),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Enter amount';
                          }
                          if (double.tryParse(value) == null) {
                            return 'Invalid number';
                          }
                          return null;
                        },
                        decoration: _inputDecoration(
                          icon: Icons.payments_outlined,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildFieldLabel('Date *'),
                      TextFormField(
                        controller: _dateController,
                        readOnly: true,
                        decoration: _inputDecoration(
                          icon: Icons.calendar_today_outlined,
                        ),
                        onTap: () async {
                          DateTime? pickedDate = await showDatePicker(
                            context: context,
                            initialDate: selectedDate,
                            firstDate: DateTime(2020),
                            lastDate: DateTime(2035),
                          );
                          if (pickedDate != null) {
                            setState(() {
                              selectedDate = pickedDate;
                              _dateController.text =
                                  "${pickedDate.month.toString().padLeft(2, '0')}/${pickedDate.day.toString().padLeft(2, '0')}/${pickedDate.year}";
                            });
                          }
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            _buildFieldLabel('Paid By (Who Paid Cash)'),
            Row(
              children: [
                Expanded(
                  child: _buildToggleButton('By Owner', paidBy == 'Owner'),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildToggleButton('By Tenant', paidBy == 'Tenant'),
                ),
              ],
            ),
            const SizedBox(height: 16),

            _buildFieldLabel("Account / Hissa (Owner's ya Tenant's Hissa)"),
            Row(
              children: [
                Expanded(
                  child: _buildToggleButton(
                    "Owner's Hissa",
                    hissa == 'Owner',
                    onTap: () => setState(() => hissa = 'Owner'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildToggleButton(
                    "Tenant's Hissa",
                    hissa == 'Tenant',
                    onTap: () => setState(() => hissa = 'Tenant'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: AppColors.primaryLight,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                hissa == 'Owner'
                    ? "Selected: Owner's Hissa (Paid by $paidBy) — Owner responsibility"
                    : "Selected: Tenant's Hissa (Paid by $paidBy) — Tenant responsibility",
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primaryDark,
                ),
              ),
            ),
            const SizedBox(height: 16),

            _buildFieldLabel('Category'),
            DropdownButtonFormField<String>(
              initialValue: selectedCategory,
              icon: const Icon(Icons.arrow_drop_down, color: Colors.grey),
              decoration: _inputDecoration(icon: Icons.electric_bolt_outlined),
              items: categories.map((String category) {
                return DropdownMenuItem<String>(
                  value: category,
                  child: Text(
                    category,
                    style: TextStyle(
                      color: category == 'Select Category'
                          ? Colors.grey
                          : Colors.black87,
                    ),
                  ),
                );
              }).toList(),
              onChanged: (String? newValue) {
                if (newValue != null) {
                  setState(() {
                    selectedCategory = newValue;
                  });
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRentDeductionCard() {
    final workAmt = double.tryParse(_amountController.text.trim()) ?? 0.0;
    final monthlyRent = widget.tenant.monthlyAmount;
    final remainingAfterCut = (monthlyRent - workAmt).clamp(0.0, monthlyRent);

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: _deductFromRent
              ? AppColors.primary.withValues(alpha: 0.35)
              : const Color(0xFFE0E0E0),
          width: 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.primaryLight,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.receipt_long_rounded,
                    color: AppColors.primary,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Deduct Work from Monthly Rent',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      Text(
                        'Applies to both Owner & Tenant paid work and keeps Rent Receipt printable',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: _deductFromRent,
                  activeThumbColor: AppColors.primary,
                  onChanged: (val) => setState(() => _deductFromRent = val),
                ),
              ],
            ),
            if (_deductFromRent) ...[
              const SizedBox(height: 12),
              _buildFieldLabel('Target Rent Month'),
              TextFormField(
                controller: _deductMonthController,
                readOnly: true,
                decoration: _inputDecoration(
                  hintText: 'Select rent month',
                  icon: Icons.calendar_month_outlined,
                ),
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: selectedDate,
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2035),
                  );
                  if (picked != null) {
                    setState(() {
                      _deductMonthController.text = DateFormat(
                        'MMMM yyyy',
                      ).format(picked);
                    });
                  }
                },
              ),
              const SizedBox(height: 10),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                activeColor: AppColors.primary,
                value: _noCashPaidCutFromMaint,
                onChanged: (val) =>
                    setState(() => _noCashPaidCutFromMaint = val ?? true),
                title: const Text(
                  'No cash paid — mark as "Cut from Maintenance" (Rs. 0 cash)',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  _noCashPaidCutFromMaint
                      ? (remainingAfterCut > 0
                            ? 'Rent: Rs. ${monthlyRent.toInt()} • Maint. Cut: Rs. ${workAmt.toInt()} • Remaining Due (Baqi): Rs. ${remainingAfterCut.toInt()} (shown on receipt)'
                            : 'Rent: Rs. ${monthlyRent.toInt()} • Maint. Cut: Rs. ${workAmt.toInt()} • Remaining Due: Rs. 0 (Settled)')
                      : 'Remaining cash rent due after cut: Rs. ${remainingAfterCut.toInt()}',
                  style: const TextStyle(fontSize: 11.5),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildNotesCard() {
    bool hasFile =
        attachedFileName != null ||
        (!_removeExistingReceipt &&
            _existingReceiptUrl != null &&
            _existingReceiptUrl!.isNotEmpty);

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFE0E0E0), width: 1),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'NOTES & RECEIPT',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: Colors.grey,
              ),
            ),
            const SizedBox(height: 16),
            _buildFieldLabel('Notes (Optional)'),
            TextFormField(
              controller: _notesController,
              maxLines: 3,
              decoration: _inputDecoration(
                hintText: 'Describe the work done...',
                icon: Icons.description_outlined,
              ),
            ),
            const SizedBox(height: 16),

            _buildFieldLabel('Receipt Image (Optional)'),
            InkWell(
              onTap: _showAttachmentOptions,
              borderRadius: BorderRadius.circular(12),
              child: CustomPaint(
                painter: DashedBorderPainter(
                  color: hasFile
                      ? AppColors.primary.withValues(alpha: 0.45)
                      : Colors.grey.shade400,
                  strokeWidth: 1,
                  radius: 12,
                ),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  decoration: BoxDecoration(
                    color: hasFile
                        ? AppColors.primaryLight
                        : const Color(0xFFF9F9F9),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: hasFile
                      ? Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.check,
                              color: AppColors.primary,
                              size: 28,
                            ),
                            const SizedBox(height: 8),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12.0,
                              ),
                              child: Text(
                                attachedFileName ?? 'Attached Receipt',
                                textAlign: TextAlign.center,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AppColors.primary,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Tap to change',
                              style: TextStyle(
                                color: Colors.grey.shade600,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        )
                      : Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.image_outlined,
                              color: Colors.grey.shade500,
                              size: 32,
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'Tap to attach receipt photo',
                              style: TextStyle(
                                color: Colors.black87,
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'JPG, PNG up to 5 MB',
                              style: TextStyle(
                                color: Colors.grey.shade500,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoBanner() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.primaryLight.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppColors.primary.withValues(alpha: 0.25),
          width: 1,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 2.0),
            child: Icon(Icons.info_outline, color: AppColors.primary, size: 20),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Owner expenses are deducted from property profit. Tenant expenses are logged for reference only.',
              style: TextStyle(
                color: const Color(0xFF1E7E4E).withValues(alpha: 0.9),
                fontSize: 13.5,
                height: 1.4,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomButtons() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      color: Colors.white,
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton(
              onPressed: () {
                Navigator.pop(context);
              },
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
                side: const BorderSide(color: Color(0xFFE0E0E0)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                backgroundColor: const Color(0xFFF5F5F5),
              ),
              child: const Text(
                'Cancel',
                style: TextStyle(color: Colors.black87, fontSize: 16),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 2,
            child: ElevatedButton(
              onPressed: _isLoading ? null : _saveMaintenanceToFirestore,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: _isLoading
                  ? const AppInlineSkeletonPulse(width: 78, height: 14)
                  : const Text(
                      'Save Work',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFieldLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6.0),
      child: Text(
        text,
        style: const TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 14,
          color: Colors.black87,
        ),
      ),
    );
  }

  InputDecoration _inputDecoration({String? hintText, IconData? icon}) {
    return InputDecoration(
      hintText: hintText,
      hintStyle: const TextStyle(color: Colors.grey),
      prefixIcon: icon != null
          ? Icon(icon, color: AppColors.primary, size: 20)
          : null,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFFCCCCCC)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFFE0E0E0)),
      ),
    );
  }

  Widget _buildToggleButton(
    String label,
    bool isSelected, {
    VoidCallback? onTap,
  }) {
    return InkWell(
      onTap:
          onTap ??
          () {
            setState(() {
              paidBy = label.contains('Owner') ? 'Owner' : 'Tenant';
            });
          },
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primaryLight : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected ? AppColors.primary : const Color(0xFFE0E0E0),
            width: isSelected ? 1.5 : 1,
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
            color: isSelected ? AppColors.primary : Colors.black87,
          ),
        ),
      ),
    );
  }
}

class DashedBorderPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;
  final double radius;

  DashedBorderPainter({
    required this.color,
    required this.strokeWidth,
    required this.radius,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke;

    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(0, 0, size.width, size.height),
          Radius.circular(radius),
        ),
      );

    const double dashWidth = 5.0;
    const double dashSpace = 4.0;

    final metrics = path.computeMetrics();
    for (final metric in metrics) {
      double distance = 0.0;
      while (distance < metric.length) {
        final double length = (distance + dashWidth > metric.length)
            ? metric.length - distance
            : dashWidth;
        canvas.drawPath(metric.extractPath(distance, distance + length), paint);
        distance += dashWidth + dashSpace;
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

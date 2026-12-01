import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../models/house_model.dart';
import '../models/tenantdetails.dart';
import '../services/cloudinary_service.dart';
import '../services/notification_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_ui.dart';

class Addtenant extends StatefulWidget {
  const Addtenant({super.key, required this.house});
  final HouseModel house;

  @override
  State<Addtenant> createState() => _AddtenantState();
}

class _AddtenantState extends State<Addtenant> {
  // Controllers for text fields
  final TextEditingController fullnamecontroller = TextEditingController();
  final TextEditingController phonenumbercontroller = TextEditingController();
  final TextEditingController cniccontroller = TextEditingController();
  final TextEditingController _dateController = TextEditingController();
  final TextEditingController _monthlyamountcontroller =
      TextEditingController();
  final TextEditingController _advancecontroller = TextEditingController();
  final TextEditingController _rentmonthcontroller = TextEditingController();
  final TextEditingController _rentreceivedmonthcontroller =
      TextEditingController();

  // State variables for dropdowns, image, and date
  String? selectedProperty;
  String? selectedPortion;
  String? status = "Paid";
  XFile? _pickedImageFile;
  Uint8List? _pickedImageBytes;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final defaultHouseName = widget.house.houseName.trim();
    if (defaultHouseName.isNotEmpty) {
      selectedProperty = defaultHouseName;
    }
  }

  Future<void> _pickTenantImage() async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 75,
    );
    if (picked != null) {
      final bytes = await picked.readAsBytes();
      setState(() {
        _pickedImageFile = picked;
        _pickedImageBytes = bytes;
      });
    }
  }

  // Function to show the calendar
  Future<void> _pickDate() async {
    DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(1900),
      lastDate: DateTime(2100),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(primary: AppColors.primary),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        _dateController.text = DateFormat('d MMM yyyy').format(picked);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text(
          "Add New Tenant",
          style: TextStyle(color: Colors.white),
        ),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            // Section 1: Personal Information
            _buildFormCard(
              title: "PERSONAL INFORMATION",
              children: [
                Center(
                  child: GestureDetector(
                    onTap: _pickTenantImage,
                    child: Column(
                      children: [
                        CircleAvatar(
                          radius: 40,
                          backgroundColor: AppColors.primaryLight,
                          backgroundImage: _pickedImageBytes != null
                              ? MemoryImage(_pickedImageBytes!)
                              : null,
                          child: _pickedImageBytes == null
                              ? const Icon(
                                  Icons.add_a_photo_outlined,
                                  size: 28,
                                  color: AppColors.primary,
                                )
                              : null,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _pickedImageBytes == null
                              ? "Add Tenant Photo (Optional)"
                              : "Tap to change photo",
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                _buildTextField(
                  "Full Name *",
                  "Enter full name",
                  fullnamecontroller,
                ),
                _buildTextField(
                  "Phone Number *",
                  "03XX-XXXXXXX",
                  phonenumbercontroller,
                ),
                _buildTextField("CNIC *", "XXXXX-XXXXXXX-X", cniccontroller),
              ],
            ),
            const SizedBox(height: 20),

            // Section 2: Property & Portion
            _buildFormCard(
              title: "PROPERTY & PORTION",
              children: [
                _buildDropdownField(
                  "Select Property *",
                  "Select property",
                  {
                    if (widget.house.houseName.trim().isNotEmpty)
                      widget.house.houseName.trim(),
                    "Faraz Property",
                    "Estate A",
                    "Estate B",
                  }.toList(),
                  selectedProperty,
                  (val) => setState(() => selectedProperty = val),
                ),
                _buildDropdownField(
                  "Select Portion *",
                  "Select portion",
                  ["Upper Portion", "Lower Portion", "Full House"],
                  selectedPortion,
                  (val) => setState(() => selectedPortion = val),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Section 3: Rent Details
            _buildFormCard(
              title: "RENT DETAILS",
              children: [
                _buildTextField(
                  "Move In Date *",
                  "DD/MM/YYYY",
                  _dateController,
                  onTap: _pickDate,
                  readonly: true,
                ),
                _buildTextField(
                  "Monthly Rent (Rs.) *",
                  "Enter Amount",
                  _monthlyamountcontroller,
                  keyboardType: TextInputType.number,
                ),
                _buildTextField(
                  "Advance Amount (Rs.) *",
                  "Enter Amount",
                  _advancecontroller,
                  keyboardType: TextInputType.number,
                ),
              ],
            ),
            _buildTextField(
              "Rent Month",
              "Rent Month",
              _rentmonthcontroller,
              onTap: () async {
                DateTime? picked = await showDatePicker(
                  context: context,
                  initialDate: DateTime.now(),
                  firstDate: DateTime(1900),
                  lastDate: DateTime(2100),
                  builder: (context, child) {
                    return Theme(
                      data: Theme.of(context).copyWith(
                        colorScheme: const ColorScheme.light(
                          primary: AppColors.primary,
                        ),
                      ),
                      child: child!,
                    );
                  },
                );

                if (picked != null) {
                  setState(() {
                    _rentmonthcontroller.text = DateFormat(
                      'd MMM yyyy',
                    ).format(picked);
                  });
                }
              },
            ),
            _buildTextField(
              "Rent Received Month",
              "Rent Received Month",
              _rentreceivedmonthcontroller,
              onTap: () async {
                DateTime? picked = await showDatePicker(
                  context: context,
                  initialDate: DateTime.now(),
                  firstDate: DateTime(1900),
                  lastDate: DateTime(2100),
                  builder: (context, child) {
                    return Theme(
                      data: Theme.of(context).copyWith(
                        colorScheme: const ColorScheme.light(
                          primary: AppColors.primary,
                        ),
                      ),
                      child: child!,
                    );
                  },
                );

                if (picked != null) {
                  setState(() {
                    _rentreceivedmonthcontroller.text = DateFormat(
                      'd MMM yyyy',
                    ).format(picked);
                  });
                }
              },
            ),
            _buildDropdownField(
              "Status",
              "Status",
              ["Paid", "Unpaid", "Partial", "Pending", "Leave"],
              status, // This is the variable being watched
              (val) {
                setState(() {
                  status = val; // FIX: Update 'status', not 'selectedProperty'
                });
              },
            ),

            const SizedBox(height: 30),

            // Action Buttons
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _isSaving ? null : () => Navigator.pop(context),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: const Text(
                      "Cancel",
                      style: TextStyle(fontSize: 16, color: Colors.black),
                    ),
                  ),
                ),
                const SizedBox(width: 15),
                Expanded(
                  child: ElevatedButton(
                    onPressed: _isSaving ? null : _saveTenantToFirestore,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: _isSaving
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text(
                            "Save Tenant",
                            style: TextStyle(fontSize: 16, color: Colors.white),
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

  // Firestore Save Logic
  Future<void> _saveTenantToFirestore() async {
    if (selectedProperty == null ||
        selectedPortion == null ||
        fullnamecontroller.text.trim().isEmpty) {
      AppSnackBar.showError(
        context,
        'Please fill in all required tenant fields.',
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      String? uploadedImageUrl;
      if (_pickedImageFile != null) {
        uploadedImageUrl = await CloudinaryService.uploadImage(
          _pickedImageFile!,
          folder: CloudinaryService.peopleFolder,
        );
      }

      final id = FirebaseFirestore.instance.collection("tenant").doc().id;
      final advance = double.tryParse(_advancecontroller.text.trim()) ?? 0.0;

      final data = PropertyFormModel(
        id: id,
        houseId: widget.house.id,
        imageUrl: uploadedImageUrl,
        selectedProperty: selectedProperty,
        selectedPortion: selectedPortion,
        fullName: fullnamecontroller.text.trim(),
        phoneNumber: phonenumbercontroller.text.trim(),
        cnic: cniccontroller.text.trim(),
        moveInDate: _dateController.text.trim(),
        monthlyAmount:
            double.tryParse(_monthlyamountcontroller.text.trim()) ?? 0.0,
        advanceAmount: advance,
        initialAdvance: advance,
        status: status ?? "Paid",
        rentmonth: _rentmonthcontroller.text.trim().isEmpty
            ? null
            : _rentmonthcontroller.text.trim(),
        rentreceivedmonth: _rentreceivedmonthcontroller.text.trim().isEmpty
            ? null
            : _rentreceivedmonthcontroller.text.trim(),
      );

      await FirebaseFirestore.instance
          .collection("houses")
          .doc(widget.house.id)
          .collection("tenant")
          .doc(id)
          .set(data.toJson());

      await NotificationService.logTenantAdded(
        tenantId: id,
        tenantName: data.fullName,
        houseId: widget.house.id ?? '',
        propertyName: selectedProperty ?? widget.house.houseName,
        portion: selectedPortion ?? '',
      );

      if (!mounted) return;
      AppSnackBar.showSuccess(
        context,
        '${data.fullName} has been added successfully.',
      );
      Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        AppSnackBar.showError(context, 'Failed to add tenant: $e');
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  // UI Helpers
  Widget _buildFormCard({
    required String title,
    required List<Widget> children,
  }) {
    return Container(
      padding: const EdgeInsets.all(20),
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
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 14,
              color: Colors.black54,
            ),
          ),
          const SizedBox(height: 16),
          ...children,
        ],
      ),
    );
  }

  Widget _buildTextField(
    String label,
    String hint,
    TextEditingController controller, {
    VoidCallback? onTap,
    bool readonly = false,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontWeight: FontWeight.w500)),
          const SizedBox(height: 8),
          TextFormField(
            controller: controller,
            onTap: onTap,
            readOnly: readonly,
            keyboardType: keyboardType,
            decoration: InputDecoration(
              hintText: hint,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 12,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: Colors.grey.shade400),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDropdownField(
    String label,
    String hint,
    List<String> options,
    String? value,
    void Function(String?) onChanged,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontWeight: FontWeight.w500)),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            initialValue: value,
            decoration: InputDecoration(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: Colors.grey.shade400),
              ),
            ),
            hint: Text(hint),
            items: options
                .map((val) => DropdownMenuItem(value: val, child: Text(val)))
                .toList(),
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

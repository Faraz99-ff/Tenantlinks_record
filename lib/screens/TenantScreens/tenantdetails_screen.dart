import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:tenant_link/screens/TenantScreens/tenantfamilymember.dart';
import 'package:tenant_link/screens/TenantScreens/tenantrentscreen.dart';
import 'package:tenant_link/screens/TenantScreens/tenantworkscreen.dart';

import '../../models/tenantdetails.dart';
import '../../services/cloudinary_service.dart';
import '../../services/firestore_helper.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_ui.dart';

class TenantDetailScreen extends StatefulWidget {
  final PropertyFormModel tenant;

  const TenantDetailScreen({super.key, required this.tenant});

  @override
  State<TenantDetailScreen> createState() => _TenantDetailScreenState();
}

class _TenantDetailScreenState extends State<TenantDetailScreen> {
  int _currentIndex = 0;
  late PageController _pageController;

  late String _currentName;
  late String _currentProperty;
  late String _currentPortion;
  late String _currentStatus;
  late String _currentPhone;
  late String _currentCnic;
  late String _currentMoveInDate;
  late double _currentMonthlyAmount;
  late double _currentAdvanceAmount;
  String? _currentImageUrl;
  bool _isUploadingPhoto = false;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: _currentIndex);
    _syncLocalState();
  }

  void _syncLocalState() {
    _currentName = widget.tenant.fullName;
    _currentProperty = widget.tenant.selectedProperty ?? 'Property';
    _currentPortion = widget.tenant.selectedPortion ?? 'Portion';
    _currentStatus = widget.tenant.status;
    _currentPhone = widget.tenant.phoneNumber;
    _currentCnic = widget.tenant.cnic;
    _currentMoveInDate = widget.tenant.moveInDate;
    _currentMonthlyAmount = widget.tenant.monthlyAmount;
    _currentAdvanceAmount = widget.tenant.advanceAmount;
    _currentImageUrl = widget.tenant.imageUrl;
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _updateProfilePhoto() async {
    final hasPhoto = _currentImageUrl != null && _currentImageUrl!.isNotEmpty;
    if (!hasPhoto) {
      await _pickAndUploadPhoto();
      return;
    }

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (sheetCtx) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(
                Icons.photo_library_outlined,
                color: AppColors.primary,
              ),
              title: const Text('Change Profile Photo'),
              onTap: () {
                Navigator.pop(sheetCtx);
                _pickAndUploadPhoto();
              },
            ),
            ListTile(
              leading: const Icon(
                Icons.delete_outline_rounded,
                color: AppColors.danger,
              ),
              title: const Text(
                'Remove Profile Photo',
                style: TextStyle(color: AppColors.danger),
              ),
              onTap: () async {
                Navigator.pop(sheetCtx);
                await _executeFirebaseUpdate({'imageUrl': ''}, () {
                  _currentImageUrl = '';
                  widget.tenant.imageUrl = '';
                });
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickAndUploadPhoto() async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 75,
    );
    if (picked == null) return;
    setState(() => _isUploadingPhoto = true);
    try {
      final url = await CloudinaryService.uploadImage(
        picked,
        folder: CloudinaryService.peopleFolder,
      );
      if (url != null && url.isNotEmpty) {
        await _executeFirebaseUpdate({'imageUrl': url}, () {
          _currentImageUrl = url;
          widget.tenant.imageUrl = url;
        });
      } else if (mounted) {
        AppSnackBar.showError(
          context,
          'Could not upload profile photo. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _isUploadingPhoto = false);
    }
  }

  Future<void> _confirmDeleteTenant() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('Delete Resident'),
        content: Text(
          'Are you sure you want to remove $_currentName permanently?',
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
      final houseId = await resolveTenantHouseId(widget.tenant);
      if (houseId == null || widget.tenant.id == null) return;
      await FirebaseFirestore.instance
          .collection('houses')
          .doc(houseId)
          .collection('tenant')
          .doc(widget.tenant.id)
          .delete();
      if (!mounted) return;
      AppSnackBar.showSuccess(
        context,
        '$_currentName has been removed.',
      );
      Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        AppSnackBar.showError(context, 'Failed to delete resident: $e');
      }
    }
  }

  Future<void> _updateCoreDetails(
    String name,
    String property,
    String portion,
    String status,
  ) async {
    await _executeFirebaseUpdate(
      {
        'fullName': name,
        'selectedProperty': property,
        'selectedPortion': portion,
        'status': status,
      },
      () {
        _currentName = name;
        _currentProperty = property;
        _currentPortion = portion;
        _currentStatus = status;

        widget.tenant.fullName = name;
        widget.tenant.selectedProperty = property;
        widget.tenant.selectedPortion = portion;
        widget.tenant.status = status;
      },
    );
  }

  Future<void> _updateContactAndTenancy(
    String phone,
    String cnic,
    String moveIn,
    double monthly,
    double advance,
  ) async {
    await _executeFirebaseUpdate(
      {
        'phoneNumber': phone,
        'cnic': cnic,
        'moveInDate': moveIn,
        'monthlyAmount': monthly,
        'advanceAmount': advance,
      },
      () {
        _currentPhone = phone;
        _currentCnic = cnic;
        _currentMoveInDate = moveIn;
        _currentMonthlyAmount = monthly;
        _currentAdvanceAmount = advance;

        widget.tenant.phoneNumber = phone;
        widget.tenant.cnic = cnic;
        widget.tenant.moveInDate = moveIn;
        widget.tenant.monthlyAmount = monthly;
        widget.tenant.advanceAmount = advance;
      },
    );
  }

  Future<void> _executeFirebaseUpdate(
    Map<String, dynamic> data,
    VoidCallback localStateUpdate,
  ) async {
    try {
      final houseId = await resolveTenantHouseId(widget.tenant);
      if (houseId == null) return;
      final tenantRef = FirebaseFirestore.instance
          .collection('houses')
          .doc(houseId)
          .collection('tenant')
          .doc(widget.tenant.id);
      await tenantRef.update(data);
      setState(localStateUpdate);
      if (mounted) {
        AppSnackBar.showSuccess(
          context,
          'Tenant records updated successfully.',
        );
      }
    } catch (e) {
      debugPrint('Firebase update logic failed execution error: $e');
      if (mounted) {
        AppSnackBar.showError(context, 'Failed to update tenant records.');
      }
    }
  }

  void _showEditProfileDialog() {
    final nameController = TextEditingController(text: _currentName);
    final propertyController = TextEditingController(text: _currentProperty);
    final portionController = TextEditingController(text: _currentPortion);
    String selectedStatusValue = _currentStatus;
    final List<String> statusOptions = [
      'Paid',
      'Unpaid',
      'Pending',
      'Partial',
      'Leave',
    ];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
            left: 16,
            right: 16,
            top: 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Update Profile Settings',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(labelText: 'Full Name'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: propertyController,
                  decoration: const InputDecoration(labelText: 'Property Name'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: portionController,
                  decoration: const InputDecoration(
                    labelText: 'Selected Portion',
                  ),
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  initialValue: statusOptions.contains(selectedStatusValue)
                      ? selectedStatusValue
                      : statusOptions.first,
                  decoration: const InputDecoration(
                    labelText: 'Payment Status',
                  ),
                  items: statusOptions
                      .map(
                        (status) => DropdownMenuItem(
                          value: status,
                          child: Text(status),
                        ),
                      )
                      .toList(),
                  onChanged: (val) {
                    if (val != null) {
                      setModalState(() => selectedStatusValue = val);
                    }
                  },
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.pop(context);
                      _updateCoreDetails(
                        nameController.text.trim(),
                        propertyController.text.trim(),
                        portionController.text.trim(),
                        selectedStatusValue,
                      );
                    },
                    child: const Text('Save Changes'),
                  ),
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showEditDetailsDialog() {
    final phoneController = TextEditingController(text: _currentPhone);
    final cnicController = TextEditingController(text: _currentCnic);
    final moveInController = TextEditingController(text: _currentMoveInDate);
    final rentController = TextEditingController(
      text: _currentMonthlyAmount.toStringAsFixed(0),
    );
    final advanceController = TextEditingController(
      text: _currentAdvanceAmount.toStringAsFixed(0),
    );

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
          left: 16,
          right: 16,
          top: 24,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Update Contact & Tenancy Info',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: phoneController,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Phone Number'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: cnicController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'CNIC / ID Card'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: moveInController,
                decoration: const InputDecoration(labelText: 'Move In Date'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: rentController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Monthly Rent Amount',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: advanceController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Advance Deposit Amount',
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.pop(context);
                    _updateContactAndTenancy(
                      phoneController.text.trim(),
                      cnicController.text.trim(),
                      moveInController.text.trim(),
                      double.tryParse(rentController.text) ?? 0.0,
                      double.tryParse(advanceController.text) ?? 0.0,
                    );
                  },
                  child: const Text('Update Contact Information'),
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          // Emerald Profile Hero Header (matching screenshot)
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF157A45), Color(0xFF0E5A32)],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(26)),
            ),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 16),
                child: Column(
                  children: [
                    // Top App Row
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        InkWell(
                          onTap: () => Navigator.pop(context),
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.arrow_back_ios_new_rounded,
                              color: Colors.white,
                              size: 16,
                            ),
                          ),
                        ),
                        const Text(
                          'Tenant Profile',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'Edit Bio',
                              icon: const Icon(
                                Icons.edit_outlined,
                                color: Colors.white,
                                size: 20,
                              ),
                              onPressed: _showEditProfileDialog,
                              padding: const EdgeInsets.all(6),
                              constraints: const BoxConstraints(),
                            ),
                            const SizedBox(width: 6),
                            IconButton(
                              tooltip: 'Edit Tenancy Details',
                              icon: const Icon(
                                Icons.tune_rounded,
                                color: Colors.white,
                                size: 20,
                              ),
                              onPressed: _showEditDetailsDialog,
                              padding: const EdgeInsets.all(6),
                              constraints: const BoxConstraints(),
                            ),
                            const SizedBox(width: 6),
                            IconButton(
                              tooltip: 'Delete Resident',
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                color: Colors.white,
                                size: 20,
                              ),
                              onPressed: _confirmDeleteTenant,
                              padding: const EdgeInsets.all(6),
                              constraints: const BoxConstraints(),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    // Profile Avatar with Camera Badge
                    GestureDetector(
                      onTap: _isUploadingPhoto ? null : _updateProfilePhoto,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(3),
                            decoration: const BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                            ),
                            child: AppAvatar(
                              name: _currentName,
                              imageUrl: _currentImageUrl,
                              radius: 38,
                            ),
                          ),
                          Positioned(
                            right: -2,
                            bottom: -2,
                            child: Container(
                              padding: const EdgeInsets.all(5),
                              decoration: BoxDecoration(
                                color: AppColors.primary,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white,
                                  width: 2,
                                ),
                              ),
                              child: _isUploadingPhoto
                                  ? const SizedBox(
                                      width: 12,
                                      height: 12,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 1.8,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.camera_alt_outlined,
                                      size: 13,
                                      color: Colors.white,
                                    ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),

                    Text(
                      _currentName,
                      style: const TextStyle(
                        fontSize: 22,
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 6),

                    // Location Pill
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.location_on_outlined,
                            size: 13,
                            color: Colors.white70,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '$_currentPortion · $_currentProperty',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),

                    // Frosted Status Pill
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.72),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: const BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            _currentStatus,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Translucent Quick Actions Bar inside Hero
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.18),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: _buildHeaderAction(
                              Icons.call_outlined,
                              'Call',
                              onTap: () => AppSnackBar.showInfo(
                                context,
                                'Phone: ${_currentPhone.isEmpty ? 'Not provided' : _currentPhone}',
                              ),
                            ),
                          ),
                          _verticalDivider(),
                          Expanded(
                            child: _buildHeaderAction(
                              Icons.chat_bubble_outline_rounded,
                              'Message',
                              onTap: () => AppSnackBar.showInfo(
                                context,
                                'Message $_currentName at ${_currentPhone.isEmpty ? 'No phone on file' : _currentPhone}.',
                              ),
                            ),
                          ),
                          _verticalDivider(),
                          Expanded(
                            child: _buildHeaderAction(
                              Icons.edit_note_rounded,
                              'Profile',
                              onTap: _showEditProfileDialog,
                            ),
                          ),
                          _verticalDivider(),
                          Expanded(
                            child: _buildHeaderAction(
                              Icons.tune_rounded,
                              'Details',
                              onTap: _showEditDetailsDialog,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Pages
          Expanded(
            child: PageView(
              controller: _pageController,
              onPageChanged: (index) => setState(() => _currentIndex = index),
              children: [
                _OverviewTab(
                  tenant: widget.tenant,
                  onEditDetailsTrigger: _showEditDetailsDialog,
                ),
                FamilyMembersTab(tenant: widget.tenant),
                RentScreen(tenant: widget.tenant),
                WorkHistoryScreen(tenant: widget.tenant),
              ],
            ),
          ),
        ],
      ),

      // Floating Pill Sub-Navigation Bar (matching screenshot)
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          margin: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(28),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.08),
                blurRadius: 18,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildPillNavItem(0, Icons.info_outline_rounded, 'Overview'),
              _buildPillNavItem(1, Icons.people_outline_rounded, 'Members'),
              _buildPillNavItem(2, Icons.monetization_on_outlined, 'Rent'),
              _buildPillNavItem(3, Icons.build_rounded, 'Work'),
            ],
          ),
        ),
      ),
    );
  }

  Widget _verticalDivider() => Container(
    width: 1,
    height: 28,
    color: Colors.white.withValues(alpha: 0.2),
  );

  Widget _buildHeaderAction(
    IconData icon,
    String label, {
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: 19),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11.5,
              color: Colors.white,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPillNavItem(int index, IconData icon, String label) {
    final isSelected = _currentIndex == index;
    return GestureDetector(
      onTap: () {
        setState(() => _currentIndex = index);
        _pageController.animateToPage(
          index,
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeInOut,
        );
      },
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: EdgeInsets.symmetric(
          horizontal: isSelected ? 18 : 14,
          vertical: 10,
        ),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 21,
              color: isSelected ? Colors.white : AppColors.textMuted,
            ),
            if (isSelected) ...[
              const SizedBox(width: 8),
              Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 13.5,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _OverviewTab extends StatefulWidget {
  final PropertyFormModel tenant;
  final VoidCallback onEditDetailsTrigger;
  const _OverviewTab({
    required this.tenant,
    required this.onEditDetailsTrigger,
  });

  @override
  State<_OverviewTab> createState() => _OverviewTabState();
}

class _OverviewTabState extends State<_OverviewTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          GestureDetector(
            onTap: widget.onEditDetailsTrigger,
            child: _buildDetailCard('CONTACT INFO (TAP TO UPDATE)', {
              'Phone': widget.tenant.phoneNumber,
              'CNIC': widget.tenant.cnic,
            }),
          ),
          const SizedBox(height: 14),
          GestureDetector(
            onTap: widget.onEditDetailsTrigger,
            child: _buildDetailCard('TENANCY DETAILS (TAP TO UPDATE)', {
              'Move In Date': widget.tenant.moveInDate,
              'Monthly Rent': 'Rs. ${widget.tenant.monthlyAmount.toInt()}',
              if (widget.tenant.initialAdvance != null)
                'Initial Advance':
                    'Rs. ${widget.tenant.initialAdvance!.toInt()}',
              'Advance Balance': 'Rs. ${widget.tenant.advanceAmount.toInt()}',
            }, highlightValue: 'Monthly Rent'),
          ),
          const SizedBox(height: 14),
          _buildPaymentStatusBox(),
        ],
      ),
    );
  }

  Widget _buildPaymentStatusBox() {
    return AppCard(
      color: AppColors.primaryLight,
      borderColor: AppColors.primary.withValues(alpha: 0.25),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Current Monthly Rent',
                style: TextStyle(color: AppColors.textMuted, fontSize: 12),
              ),
              const SizedBox(height: 2),
              Text(
                'Rs. ${widget.tenant.monthlyAmount.toInt()}',
                style: const TextStyle(
                  color: AppColors.primaryDark,
                  fontWeight: FontWeight.w800,
                  fontSize: 20,
                ),
              ),
            ],
          ),
          StatusBadge(status: widget.tenant.status),
        ],
      ),
    );
  }

  Widget _buildDetailCard(
    String title,
    Map<String, String> items, {
    String? highlightValue,
  }) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 11.5,
                  color: AppColors.textMuted,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                ),
              ),
              const Icon(
                Icons.edit_outlined,
                size: 15,
                color: AppColors.textMuted,
              ),
            ],
          ),
          const SizedBox(height: 8),
          ...items.entries.map(
            (e) => Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        e.key,
                        style: const TextStyle(color: AppColors.textSecondary),
                      ),
                      Text(
                        e.value,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: e.key == highlightValue
                              ? AppColors.primary
                              : AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
                if (e.key != items.keys.last) const Divider(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

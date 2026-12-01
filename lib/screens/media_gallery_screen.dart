import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../services/cloudinary_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_ui.dart';

enum _MediaCategory { property, person, rentReceipt, workReceipt }

class _MediaItem {
  final DocumentReference docRef;
  final String fieldName;
  final dynamic clearValue;
  final String? url;
  final String title;
  final String subtitle;
  final _MediaCategory category;
  final String folder;
  final bool allowPdf;

  _MediaItem({
    required this.docRef,
    required this.fieldName,
    required this.clearValue,
    required this.url,
    required this.title,
    required this.subtitle,
    required this.category,
    required this.folder,
    required this.allowPdf,
  });

  bool get hasMedia => url != null;
  bool get isPdf => hasMedia && url!.toLowerCase().contains('.pdf');

  String get categoryLabel {
    switch (category) {
      case _MediaCategory.property:
        return 'Property';
      case _MediaCategory.person:
        return 'Person';
      case _MediaCategory.rentReceipt:
        return 'Rent Receipt';
      case _MediaCategory.workReceipt:
        return 'Work Receipt';
    }
  }
}

class MediaGalleryScreen extends StatefulWidget {
  const MediaGalleryScreen({super.key});

  @override
  State<MediaGalleryScreen> createState() => _MediaGalleryScreenState();
}

class _MediaGalleryScreenState extends State<MediaGalleryScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _selectedFilter = 'All'; // 'All', 'Properties', 'People', 'Receipts'
  bool _isBusy = false;

  late final Stream<QuerySnapshot> _housesStream;
  late final Stream<QuerySnapshot> _tenantsStream;
  late final Stream<QuerySnapshot> _rentsStream;
  late final Stream<QuerySnapshot> _worksStream;

  @override
  void initState() {
    super.initState();
    _housesStream = FirebaseFirestore.instance.collection('houses').snapshots();
    _tenantsStream = FirebaseFirestore.instance
        .collectionGroup('tenant')
        .snapshots();
    _rentsStream = FirebaseFirestore.instance
        .collectionGroup('monthlyRent')
        .snapshots();
    _worksStream = FirebaseFirestore.instance
        .collectionGroup('maintenancework')
        .snapshots();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<({Uint8List bytes, String filename})?> _pickMediaFile({
    required bool allowPdf,
  }) async {
    if (!allowPdf) {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 75,
      );
      if (picked == null) return null;
      return (bytes: await picked.readAsBytes(), filename: picked.name);
    }

    final choice = await showModalBottomSheet<String>(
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
              title: const Text('Choose Photo (Gallery)'),
              onTap: () => Navigator.pop(sheetCtx, 'gallery'),
            ),
            ListTile(
              leading: const Icon(
                Icons.picture_as_pdf_outlined,
                color: AppColors.primary,
              ),
              title: const Text('Choose Image or PDF File'),
              onTap: () => Navigator.pop(sheetCtx, 'file'),
            ),
          ],
        ),
      ),
    );
    if (choice == null) return null;

    if (choice == 'gallery') {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 75,
      );
      if (picked == null) return null;
      return (bytes: await picked.readAsBytes(), filename: picked.name);
    }

    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['jpg', 'jpeg', 'png', 'pdf'],
      withData: true,
    );
    if (result == null) return null;
    final file = result.files.single;
    Uint8List? bytes = file.bytes;
    if (bytes == null && !kIsWeb && file.path != null) {
      bytes = await File(file.path!).readAsBytes();
    }
    if (bytes == null) return null;
    return (bytes: bytes, filename: file.name);
  }

  Future<void> _replaceMedia(_MediaItem item) async {
    final picked = await _pickMediaFile(allowPdf: item.allowPdf);
    if (picked == null) return;

    setState(() => _isBusy = true);
    try {
      final url = await CloudinaryService.uploadBytes(
        picked.bytes,
        filename: picked.filename,
        folder: item.folder,
      );
      if (url == null || url.isEmpty) {
        if (mounted) {
          AppSnackBar.showError(
            context,
            'Upload failed. Please check your internet connection.',
          );
        }
        return;
      }
      await item.docRef.update({item.fieldName: url});
      if (mounted) {
        AppSnackBar.showSuccess(
          context,
          '${item.categoryLabel} media updated successfully.',
        );
      }
    } catch (e) {
      if (mounted) {
        AppSnackBar.showError(context, 'Failed to update media: $e');
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _deleteMedia(_MediaItem item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('Delete Media'),
        content: Text(
          'Are you sure you want to remove the ${item.categoryLabel.toLowerCase()} media for "${item.title}"?',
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

    setState(() => _isBusy = true);
    try {
      await item.docRef.update({item.fieldName: item.clearValue});
      if (mounted) {
        AppSnackBar.showSuccess(
          context,
          '${item.categoryLabel} media set to null.',
        );
      }
    } catch (e) {
      if (mounted) {
        AppSnackBar.showError(context, 'Failed to remove media: $e');
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _setNullDirect(_MediaItem item) async {
    setState(() => _isBusy = true);
    try {
      await item.docRef.update({item.fieldName: null});
      if (mounted) {
        AppSnackBar.showSuccess(
          context,
          '${item.categoryLabel} picture field set to null.',
        );
      }
    } catch (e) {
      if (mounted) {
        AppSnackBar.showError(context, 'Failed to update media: $e');
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _openAttachMediaDialog(List<_MediaItem> allTargets) async {
    if (allTargets.isEmpty) {
      AppSnackBar.showInfo(
        context,
        'Add a property, tenant, rent, or maintenance record first.',
      );
      return;
    }

    final selected = await showModalBottomSheet<_MediaItem>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        maxChildSize: 0.85,
        builder: (_, scrollCtrl) => Column(
          children: [
            Container(
              margin: const EdgeInsets.symmetric(vertical: 12),
              width: 44,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 18, vertical: 6),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Select Record to Attach / Replace Media',
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ),
            const Divider(),
            Expanded(
              child: ListView.separated(
                controller: scrollCtrl,
                itemCount: allTargets.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (_, idx) {
                  final target = allTargets[idx];
                  final hasExisting = target.hasMedia;
                  return ListTile(
                    leading: CircleAvatar(
                      backgroundColor: AppColors.primaryLight,
                      child: Icon(
                        _iconForCategory(target.category),
                        color: AppColors.primary,
                        size: 20,
                      ),
                    ),
                    title: Text(
                      target.title,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      '${target.categoryLabel} • ${target.subtitle}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: hasExisting
                            ? AppColors.infoBg
                            : AppColors.primaryLight,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        hasExisting ? 'Replace' : 'Attach',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: hasExisting
                              ? AppColors.info
                              : AppColors.primary,
                        ),
                      ),
                    ),
                    onTap: () => Navigator.pop(sheetCtx, target),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );

    if (selected != null && mounted) {
      await _replaceMedia(selected);
    }
  }

  void _showMediaPreview(_MediaItem item) {
    showDialog(
      context: context,
      builder: (dialogCtx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.title,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        Text(
                          '${item.categoryLabel} • ${item.subtitle}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(dialogCtx),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 340),
                child: SizedBox(
                  width: double.infinity,
                  height: item.hasMedia ? null : 180,
                  child: AppNetworkImage(
                    imageUrl: item.url,
                    fit: BoxFit.contain,
                    borderRadius: BorderRadius.circular(12),
                    missingLabel: 'No Media (null)',
                    errorLabel: 'Image unavailable (404)\nYou can set it to null or replace it.',
                    onReplace: () {
                      Navigator.pop(dialogCtx);
                      _replaceMedia(item);
                    },
                    onSetNull: item.hasMedia
                        ? () {
                            Navigator.pop(dialogCtx);
                            _setNullDirect(item);
                          }
                        : null,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  if (item.hasMedia) ...[
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.pop(dialogCtx);
                          _deleteMedia(item);
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.danger,
                          side: const BorderSide(color: AppColors.danger),
                        ),
                        icon: const Icon(Icons.delete_outline_rounded, size: 18),
                        label: const Text('Set null'),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pop(dialogCtx);
                        _replaceMedia(item);
                      },
                      icon: Icon(
                        item.hasMedia
                            ? Icons.edit_outlined
                            : Icons.add_photo_alternate_outlined,
                        size: 18,
                      ),
                      label: Text(
                        item.hasMedia ? 'Edit / Replace' : 'Upload Picture',
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  IconData _iconForCategory(_MediaCategory cat) {
    switch (cat) {
      case _MediaCategory.property:
        return Icons.home_work_rounded;
      case _MediaCategory.person:
        return Icons.person_rounded;
      case _MediaCategory.rentReceipt:
        return Icons.receipt_long_rounded;
      case _MediaCategory.workReceipt:
        return Icons.build_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: StreamBuilder<QuerySnapshot>(
          stream: _housesStream,
          builder: (context, housesSnap) {
            return StreamBuilder<QuerySnapshot>(
              stream: _tenantsStream,
              builder: (context, tenantsSnap) {
                return StreamBuilder<QuerySnapshot>(
                  stream: _rentsStream,
                  builder: (context, rentsSnap) {
                    return StreamBuilder<QuerySnapshot>(
                      stream: _worksStream,
                      builder: (context, worksSnap) {
                        final Map<String, String> tenantNames = {};
                        final List<_MediaItem> allTargets = [];

                        for (final doc in housesSnap.data?.docs ?? []) {
                          final data = doc.data() as Map<String, dynamic>;
                          final url = normalizeMediaUrl(data['imageUrl']);
                          allTargets.add(
                            _MediaItem(
                              docRef: doc.reference,
                              fieldName: 'imageUrl',
                              clearValue: null,
                              url: url,
                              title: (data['houseName'] ?? 'Property')
                                  .toString()
                                  .trim(),
                              subtitle: (data['location'] ?? '').toString(),
                              category: _MediaCategory.property,
                              folder: CloudinaryService.housesFolder,
                              allowPdf: false,
                            ),
                          );
                        }

                        for (final doc in tenantsSnap.data?.docs ?? []) {
                          final data = doc.data() as Map<String, dynamic>;
                          final name = (data['fullName'] ?? 'Resident')
                              .toString()
                              .trim();
                          tenantNames[doc.id] = name;
                          final url = normalizeMediaUrl(data['imageUrl']);
                          allTargets.add(
                            _MediaItem(
                              docRef: doc.reference,
                              fieldName: 'imageUrl',
                              clearValue: null,
                              url: url,
                              title: name,
                              subtitle:
                                  '${data['selectedPortion'] ?? 'Portion'} • ${data['selectedProperty'] ?? 'Property'}',
                              category: _MediaCategory.person,
                              folder: CloudinaryService.peopleFolder,
                              allowPdf: false,
                            ),
                          );
                        }

                        for (final doc in rentsSnap.data?.docs ?? []) {
                          final data = doc.data() as Map<String, dynamic>;
                          final tenantId = doc.reference.parent.parent?.id;
                          final tenantName =
                              tenantNames[tenantId] ?? 'Rent Payment';
                          final url = normalizeMediaUrl(
                            data['paymentProofUrl'],
                          );
                          allTargets.add(
                            _MediaItem(
                              docRef: doc.reference,
                              fieldName: 'paymentProofUrl',
                              clearValue: null,
                              url: url,
                              title: '$tenantName — ${data['month'] ?? ''}',
                              subtitle:
                                  'Rs. ${data['amountPaid'] ?? 0} • ${data['method'] ?? 'Cash'}',
                              category: _MediaCategory.rentReceipt,
                              folder: CloudinaryService.receiptsFolder,
                              allowPdf: true,
                            ),
                          );
                        }

                        for (final doc in worksSnap.data?.docs ?? []) {
                          final data = doc.data() as Map<String, dynamic>;
                          final url = normalizeMediaUrl(data['receiptUrl']);
                          allTargets.add(
                            _MediaItem(
                              docRef: doc.reference,
                              fieldName: 'receiptUrl',
                              clearValue: null,
                              url: url,
                              title: (data['workTitle'] ?? 'Maintenance Work')
                                  .toString(),
                              subtitle:
                                  '${data['tenantName'] ?? ''} • Rs. ${data['amount'] ?? 0}',
                              category: _MediaCategory.workReceipt,
                              folder: CloudinaryService.receiptsFolder,
                              allowPdf: true,
                            ),
                          );
                        }

                        final withMediaCount = allTargets
                            .where((e) => e.hasMedia)
                            .length;
                        final missingCount = allTargets.length - withMediaCount;
                        final propertiesCount = allTargets
                            .where((e) => e.category == _MediaCategory.property)
                            .length;
                        final peopleCount = allTargets
                            .where((e) => e.category == _MediaCategory.person)
                            .length;
                        final receiptsCount = allTargets
                            .where(
                              (e) =>
                                  e.category == _MediaCategory.rentReceipt ||
                                  e.category == _MediaCategory.workReceipt,
                            )
                            .length;

                        final q = _searchController.text.trim().toLowerCase();
                        final filtered = allTargets.where((item) {
                          final matchesFilter =
                              _selectedFilter == 'All' ||
                              (_selectedFilter == 'WithMedia' &&
                                  item.hasMedia) ||
                              (_selectedFilter == 'Missing' &&
                                  !item.hasMedia) ||
                              (_selectedFilter == 'Properties' &&
                                  item.category == _MediaCategory.property) ||
                              (_selectedFilter == 'People' &&
                                  item.category == _MediaCategory.person) ||
                              (_selectedFilter == 'Receipts' &&
                                  (item.category ==
                                          _MediaCategory.rentReceipt ||
                                      item.category ==
                                          _MediaCategory.workReceipt));
                          final matchesQuery =
                              q.isEmpty ||
                              item.title.toLowerCase().contains(q) ||
                              item.subtitle.toLowerCase().contains(q) ||
                              item.categoryLabel.toLowerCase().contains(q);
                          return matchesFilter && matchesQuery;
                        }).toList();

                        return Stack(
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Header
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    16,
                                    14,
                                    16,
                                    12,
                                  ),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      const Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Media Gallery',
                                            style: TextStyle(
                                              fontSize: 24,
                                              fontWeight: FontWeight.w800,
                                              color: AppColors.textPrimary,
                                              letterSpacing: -0.4,
                                            ),
                                          ),
                                          SizedBox(height: 2),
                                          Text(
                                            'View, edit & manage all photos & PDFs',
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              color: AppColors.textMuted,
                                            ),
                                          ),
                                        ],
                                      ),
                                      ElevatedButton.icon(
                                        onPressed: () =>
                                            _openAttachMediaDialog(allTargets),
                                        icon: const Icon(
                                          Icons.add_photo_alternate_outlined,
                                          size: 18,
                                        ),
                                        label: const Text('Add Media'),
                                        style: ElevatedButton.styleFrom(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 11,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              14,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),

                                // Summary Banner
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                  ),
                                  child: Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(14),
                                    decoration: BoxDecoration(
                                      gradient: const LinearGradient(
                                        colors: [
                                          AppColors.primary,
                                          AppColors.primaryDark,
                                        ],
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                      ),
                                      borderRadius: BorderRadius.circular(18),
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceAround,
                                      children: [
                                        _bannerStat(
                                          'All Records',
                                          '${allTargets.length}',
                                        ),
                                        _bannerStat(
                                          'With Media',
                                          '$withMediaCount',
                                        ),
                                        _bannerStat(
                                          'Missing (null)',
                                          '$missingCount',
                                        ),
                                        _bannerStat(
                                          'Receipts',
                                          '$receiptsCount',
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 12),

                                // Search
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                  ),
                                  child: TextField(
                                    controller: _searchController,
                                    decoration: InputDecoration(
                                      hintText:
                                          'Search by property, person, or receipt...',
                                      hintStyle: const TextStyle(
                                        color: AppColors.textMuted,
                                        fontSize: 13,
                                      ),
                                      prefixIcon: const Icon(
                                        Icons.search_rounded,
                                        color: AppColors.primary,
                                      ),
                                      suffixIcon:
                                          _searchController.text.isNotEmpty
                                          ? IconButton(
                                              icon: const Icon(
                                                Icons.close,
                                                size: 18,
                                              ),
                                              onPressed: () {
                                                _searchController.clear();
                                                setState(() {});
                                              },
                                            )
                                          : null,
                                    ),
                                    onChanged: (_) => setState(() {}),
                                  ),
                                ),
                                const SizedBox(height: 10),

                                // Filter Chips
                                SingleChildScrollView(
                                  scrollDirection: Axis.horizontal,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                  ),
                                  child: Row(
                                    children: [
                                      _filterChip(
                                        'All (${allTargets.length})',
                                        'All',
                                      ),
                                      _filterChip(
                                        'With Media ($withMediaCount)',
                                        'WithMedia',
                                      ),
                                      _filterChip(
                                        'Missing / null ($missingCount)',
                                        'Missing',
                                      ),
                                      _filterChip(
                                        'Properties ($propertiesCount)',
                                        'Properties',
                                      ),
                                      _filterChip(
                                        'People ($peopleCount)',
                                        'People',
                                      ),
                                      _filterChip(
                                        'Receipts ($receiptsCount)',
                                        'Receipts',
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 12),

                                // Media Grid
                                Expanded(
                                  child: filtered.isEmpty
                                      ? const EmptyStateView(
                                          icon: Icons.photo_library_outlined,
                                          title: 'No media files found',
                                          subtitle:
                                              'Tap "Add Media" above to upload photos or PDF receipts.',
                                        )
                                      : GridView.builder(
                                          padding: const EdgeInsets.fromLTRB(
                                            16,
                                            2,
                                            16,
                                            24,
                                          ),
                                          gridDelegate:
                                              const SliverGridDelegateWithFixedCrossAxisCount(
                                                crossAxisCount: 2,
                                                crossAxisSpacing: 12,
                                                mainAxisSpacing: 12,
                                                childAspectRatio: 0.78,
                                              ),
                                          itemCount: filtered.length,
                                          itemBuilder: (_, index) =>
                                              _buildMediaTile(filtered[index]),
                                        ),
                                ),
                              ],
                            ),
                            if (_isBusy)
                              Positioned.fill(
                                child: Container(
                                  color: Colors.black26,
                                  child: const Center(
                                    child: CircularProgressIndicator(),
                                  ),
                                ),
                              ),
                          ],
                        );
                      },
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

  Widget _bannerStat(String label, String value) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.8),
            fontSize: 11,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _filterChip(String label, String value) {
    final selected = _selectedFilter == value;
    return GestureDetector(
      onTap: () => setState(() => _selectedFilter = value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        margin: const EdgeInsets.only(right: 8),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : AppColors.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: selected ? Colors.white : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _buildMediaTile(_MediaItem item) {
    return InkWell(
      onTap: () => _showMediaPreview(item),
      borderRadius: BorderRadius.circular(16),
      child: AppCard(
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ClipRRect(
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(15),
                    ),
                    child: AppNetworkImage(
                      imageUrl: item.url,
                      fit: BoxFit.cover,
                      missingLabel: 'No Media (null)',
                      errorLabel: 'Broken / 404',
                      onReplace: () => _replaceMedia(item),
                      onSetNull: item.hasMedia
                          ? () => _setNullDirect(item)
                          : null,
                    ),
                  ),
                  Positioned(
                    left: 8,
                    top: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        item.categoryLabel,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  if (!item.hasMedia)
                    Positioned(
                      right: 8,
                      top: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.textSecondary.withValues(alpha: 0.85),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Text(
                          'null',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 6, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          item.subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 10.5,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ),
                      InkWell(
                        onTap: () => _replaceMedia(item),
                        borderRadius: BorderRadius.circular(8),
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Icon(
                            item.hasMedia
                                ? Icons.edit_outlined
                                : Icons.add_photo_alternate_outlined,
                            size: 16,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                      if (item.hasMedia)
                        InkWell(
                          onTap: () => _deleteMedia(item),
                          borderRadius: BorderRadius.circular(8),
                          child: const Padding(
                            padding: EdgeInsets.all(4),
                            child: Icon(
                              Icons.delete_outline_rounded,
                              size: 16,
                              color: AppColors.danger,
                            ),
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
    );
  }
}

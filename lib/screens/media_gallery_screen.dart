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

enum _GalleryFolder {
  root,
  persons,
  personDetail,
  properties,
  rentReceipts,
  workReceipts,
  missing,
}

class _PersonFolderSummary {
  final String tenantId;
  final String name;
  final String subtitle;
  final String? avatarUrl;
  final List<_MediaItem> items;

  _PersonFolderSummary({
    required this.tenantId,
    required this.name,
    required this.subtitle,
    required this.avatarUrl,
    required this.items,
  });

  int get withMediaCount => items.where((e) => e.hasMedia).length;
  int get missingCount => items.length - withMediaCount;
}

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
  final String? tenantId;
  final String? tenantName;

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
    this.tenantId,
    this.tenantName,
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
  final VoidCallback? onBackToHome;

  const MediaGalleryScreen({super.key, this.onBackToHome});

  @override
  State<MediaGalleryScreen> createState() => _MediaGalleryScreenState();
}

class _MediaGalleryScreenState extends State<MediaGalleryScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _selectedFilter = 'All';
  String _subFilter = 'All'; // 'All', 'WithMedia', 'Missing'
  bool _flatGridView = false;
  _GalleryFolder _currentFolder = _GalleryFolder.root;
  String? _selectedPersonId;
  String _selectedPersonName = '';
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

  void _navigateBackFolder() {
    setState(() {
      _subFilter = 'All';
      if (_currentFolder == _GalleryFolder.personDetail) {
        _currentFolder = _GalleryFolder.persons;
        _selectedPersonId = null;
        _selectedPersonName = '';
      } else {
        _currentFolder = _GalleryFolder.root;
      }
    });
  }

  void _openFolder(_GalleryFolder folder, {String? personId, String? personName}) {
    setState(() {
      _flatGridView = false;
      _currentFolder = folder;
      _subFilter = 'All';
      _selectedPersonId = personId;
      _selectedPersonName = personName ?? '';
    });
  }

  void _handleTopBack() {
    if (_flatGridView) {
      setState(() => _flatGridView = false);
      return;
    }
    if (_currentFolder != _GalleryFolder.root) {
      _navigateBackFolder();
      return;
    }
    if (Navigator.canPop(context)) {
      Navigator.pop(context);
      return;
    }
    widget.onBackToHome?.call();
  }

  String _headerTitle() {
    if (_flatGridView) return 'All Media Files';
    switch (_currentFolder) {
      case _GalleryFolder.root:
        return 'Media Gallery';
      case _GalleryFolder.persons:
        return 'Persons Folders';
      case _GalleryFolder.personDetail:
        return _selectedPersonName.isNotEmpty
            ? _selectedPersonName
            : 'Person Folder';
      case _GalleryFolder.properties:
        return 'Properties Folder';
      case _GalleryFolder.rentReceipts:
        return 'Rent Receipts';
      case _GalleryFolder.workReceipts:
        return 'Work Receipts';
      case _GalleryFolder.missing:
        return 'Missing (null)';
    }
  }

  @override
  Widget build(BuildContext context) {
    final canPopRoute =
        !_flatGridView && _currentFolder == _GalleryFolder.root;
    final showTopBack =
        _flatGridView ||
        _currentFolder != _GalleryFolder.root ||
        Navigator.canPop(context) ||
        widget.onBackToHome != null;
    return PopScope(
      canPop: canPopRoute,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleTopBack();
      },
      child: Scaffold(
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
                          final Map<String, String> tenantSubtitles = {};
                          final Map<String, String?> tenantAvatars = {};
                          final Map<String, String> tenantIdByName = {};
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
                            final sub =
                                '${data['selectedPortion'] ?? 'Portion'} • ${data['selectedProperty'] ?? 'Property'}';
                            final url = normalizeMediaUrl(data['imageUrl']);
                            tenantNames[doc.id] = name;
                            tenantSubtitles[doc.id] = sub;
                            tenantAvatars[doc.id] = url;
                            tenantIdByName[name.toLowerCase()] = doc.id;
                            allTargets.add(
                              _MediaItem(
                                docRef: doc.reference,
                                fieldName: 'imageUrl',
                                clearValue: null,
                                url: url,
                                title: '$name (Profile)',
                                subtitle: sub,
                                category: _MediaCategory.person,
                                folder: CloudinaryService.peopleFolder,
                                allowPdf: false,
                                tenantId: doc.id,
                                tenantName: name,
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
                                tenantId: tenantId,
                                tenantName: tenantName,
                              ),
                            );
                          }

                          for (final doc in worksSnap.data?.docs ?? []) {
                            final data = doc.data() as Map<String, dynamic>;
                            final parentTenantId =
                                doc.reference.parent.parent?.id;
                            final rawName = (data['tenantName'] ?? '')
                                .toString()
                                .trim();
                            final tenantId =
                                parentTenantId ??
                                tenantIdByName[rawName.toLowerCase()];
                            final resolvedName =
                                tenantNames[tenantId] ??
                                (rawName.isNotEmpty ? rawName : 'Unassigned');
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
                                    '$resolvedName • Rs. ${data['amount'] ?? 0}',
                                category: _MediaCategory.workReceipt,
                                folder: CloudinaryService.receiptsFolder,
                                allowPdf: true,
                                tenantId: tenantId,
                                tenantName: resolvedName,
                              ),
                            );
                          }

                          // Group person-linked media (profile photo + rent + work receipts)
                          final Map<String, List<_MediaItem>> groupedByPerson =
                              {};
                          for (final id in tenantNames.keys) {
                            groupedByPerson[id] = [];
                          }
                          for (final item in allTargets) {
                            if (item.category == _MediaCategory.property) {
                              continue;
                            }
                            final key =
                                item.tenantId ??
                                'other_${(item.tenantName ?? 'unassigned').toLowerCase()}';
                            groupedByPerson
                                .putIfAbsent(key, () => [])
                                .add(item);
                          }

                          final List<_PersonFolderSummary> personFolders =
                              groupedByPerson.entries.map((entry) {
                                final id = entry.key;
                                final items = entry.value;
                                final fallbackName = items.isNotEmpty
                                    ? (items.first.tenantName ?? 'Tenant')
                                    : 'Resident';
                                return _PersonFolderSummary(
                                  tenantId: id,
                                  name: tenantNames[id] ?? fallbackName,
                                  subtitle:
                                      tenantSubtitles[id] ?? 'Tenant Folder',
                                  avatarUrl: tenantAvatars[id],
                                  items: items,
                                );
                              }).toList()..sort(
                                (a, b) => a.name.toLowerCase().compareTo(
                                  b.name.toLowerCase(),
                                ),
                              );

                          final withMediaCount = allTargets
                              .where((e) => e.hasMedia)
                              .length;
                          final missingCount =
                              allTargets.length - withMediaCount;
                          final propertyItems = allTargets
                              .where(
                                (e) => e.category == _MediaCategory.property,
                              )
                              .toList();
                          final personItems = allTargets
                              .where((e) => e.category == _MediaCategory.person)
                              .toList();
                          final rentReceiptItems = allTargets
                              .where(
                                (e) => e.category == _MediaCategory.rentReceipt,
                              )
                              .toList();
                          final workReceiptItems = allTargets
                              .where(
                                (e) => e.category == _MediaCategory.workReceipt,
                              )
                              .toList();
                          final missingItems = allTargets
                              .where((e) => !e.hasMedia)
                              .toList();
                          final receiptsCount =
                              rentReceiptItems.length + workReceiptItems.length;

                          final q = _searchController.text.trim().toLowerCase();
                          final attachTargets =
                              (!_flatGridView &&
                                  _currentFolder ==
                                      _GalleryFolder.personDetail &&
                                  _selectedPersonId != null)
                              ? (groupedByPerson[_selectedPersonId!] ??
                                    allTargets)
                              : allTargets;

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
                                      10,
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        if (showTopBack) ...[
                                          Tooltip(
                                            message: 'Back',
                                            child: InkWell(
                                              onTap: _handleTopBack,
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                              child: Container(
                                                padding: const EdgeInsets.all(
                                                  10,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: AppColors.surface,
                                                  borderRadius:
                                                      BorderRadius.circular(12),
                                                  border: Border.all(
                                                    color: AppColors.border,
                                                  ),
                                                ),
                                                child: const Icon(
                                                  Icons
                                                      .arrow_back_ios_new_rounded,
                                                  size: 18,
                                                  color: AppColors.textPrimary,
                                                ),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                        ],
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                _headerTitle(),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontSize: 22,
                                                  fontWeight: FontWeight.w800,
                                                  color: AppColors.textPrimary,
                                                  letterSpacing: -0.4,
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              const Text(
                                                'Folders for Persons, Properties & Receipts',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  color: AppColors.textMuted,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        ElevatedButton.icon(
                                          onPressed: () =>
                                              _openAttachMediaDialog(
                                                attachTargets,
                                              ),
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
                                              borderRadius:
                                                  BorderRadius.circular(14),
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
                                            'Persons',
                                            '${personFolders.length}',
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
                                  const SizedBox(height: 10),

                                  // Search + View Mode Switcher
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: TextField(
                                            controller: _searchController,
                                            decoration: InputDecoration(
                                              hintText:
                                                  'Search folder, person, or file...',
                                              hintStyle: const TextStyle(
                                                color: AppColors.textMuted,
                                                fontSize: 13,
                                              ),
                                              prefixIcon: const Icon(
                                                Icons.search_rounded,
                                                color: AppColors.primary,
                                              ),
                                              suffixIcon:
                                                  _searchController
                                                      .text
                                                      .isNotEmpty
                                                  ? IconButton(
                                                      icon: const Icon(
                                                        Icons.close,
                                                        size: 18,
                                                      ),
                                                      onPressed: () {
                                                        _searchController
                                                            .clear();
                                                        setState(() {});
                                                      },
                                                    )
                                                  : null,
                                            ),
                                            onChanged: (_) => setState(() {}),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        _buildViewModeToggle(),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 10),

                                  // Content Area: Folders Hierarchy vs Flat All-Files Grid
                                  Expanded(
                                    child: ((housesSnap.connectionState ==
                                                    ConnectionState.waiting &&
                                                !housesSnap.hasData) ||
                                            (tenantsSnap.connectionState ==
                                                    ConnectionState.waiting &&
                                                !tenantsSnap.hasData))
                                        ? const AppGridSkeleton(itemCount: 6)
                                        : (_flatGridView
                                              ? _buildFlatGridContent(
                                                  allTargets: allTargets,
                                                  withMediaCount:
                                                      withMediaCount,
                                                  missingCount: missingCount,
                                                  propertiesCount:
                                                      propertyItems.length,
                                                  peopleCount:
                                                      personItems.length,
                                                  receiptsCount: receiptsCount,
                                                  query: q,
                                                )
                                              : _buildFolderContent(
                                                  allTargets: allTargets,
                                                  personFolders: personFolders,
                                                  groupedByPerson:
                                                      groupedByPerson,
                                                  propertyItems: propertyItems,
                                                  rentReceiptItems:
                                                      rentReceiptItems,
                                                  workReceiptItems:
                                                      workReceiptItems,
                                                  missingItems: missingItems,
                                                  query: q,
                                                )),
                                  ),
                                ],
                              ),
                              if (_isBusy)
                                Positioned.fill(
                                  child: Container(
                                    color: Colors.black26,
                                    alignment: Alignment.center,
                                    child: const AppCard(
                                      padding: EdgeInsets.symmetric(
                                        horizontal: 22,
                                        vertical: 16,
                                      ),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          AppSkeletonBox(
                                            width: 140,
                                            height: 12,
                                          ),
                                          SizedBox(height: 8),
                                          Text(
                                            'Updating media...',
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w600,
                                              color: AppColors.textPrimary,
                                            ),
                                          ),
                                        ],
                                      ),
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
      ),
    );
  }

  Widget _buildViewModeToggle() {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _viewToggleButton(
            icon: Icons.folder_outlined,
            tooltip: 'Folders View',
            selected: !_flatGridView,
            onTap: () => setState(() => _flatGridView = false),
          ),
          _viewToggleButton(
            icon: Icons.grid_view_rounded,
            tooltip: 'All Files Grid',
            selected: _flatGridView,
            onTap: () => setState(() => _flatGridView = true),
          ),
        ],
      ),
    );
  }

  Widget _viewToggleButton({
    required IconData icon,
    required String tooltip,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          decoration: BoxDecoration(
            color: selected ? AppColors.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            icon,
            size: 18,
            color: selected ? Colors.white : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _buildFlatGridContent({
    required List<_MediaItem> allTargets,
    required int withMediaCount,
    required int missingCount,
    required int propertiesCount,
    required int peopleCount,
    required int receiptsCount,
    required String query,
  }) {
    final filtered = allTargets.where((item) {
      final matchesFilter =
          _selectedFilter == 'All' ||
          (_selectedFilter == 'WithMedia' && item.hasMedia) ||
          (_selectedFilter == 'Missing' && !item.hasMedia) ||
          (_selectedFilter == 'Properties' &&
              item.category == _MediaCategory.property) ||
          (_selectedFilter == 'People' &&
              item.category == _MediaCategory.person) ||
          (_selectedFilter == 'Receipts' &&
              (item.category == _MediaCategory.rentReceipt ||
                  item.category == _MediaCategory.workReceipt));
      final matchesQuery =
          query.isEmpty ||
          item.title.toLowerCase().contains(query) ||
          item.subtitle.toLowerCase().contains(query) ||
          item.categoryLabel.toLowerCase().contains(query);
      return matchesFilter && matchesQuery;
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              _filterChip(
                'All (${allTargets.length})',
                'All',
                currentValue: _selectedFilter,
                onSelect: (v) => setState(() => _selectedFilter = v),
              ),
              _filterChip(
                'With Media ($withMediaCount)',
                'WithMedia',
                currentValue: _selectedFilter,
                onSelect: (v) => setState(() => _selectedFilter = v),
              ),
              _filterChip(
                'Missing / null ($missingCount)',
                'Missing',
                currentValue: _selectedFilter,
                onSelect: (v) => setState(() => _selectedFilter = v),
              ),
              _filterChip(
                'Properties ($propertiesCount)',
                'Properties',
                currentValue: _selectedFilter,
                onSelect: (v) => setState(() => _selectedFilter = v),
              ),
              _filterChip(
                'People ($peopleCount)',
                'People',
                currentValue: _selectedFilter,
                onSelect: (v) => setState(() => _selectedFilter = v),
              ),
              _filterChip(
                'Receipts ($receiptsCount)',
                'Receipts',
                currentValue: _selectedFilter,
                onSelect: (v) => setState(() => _selectedFilter = v),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Expanded(child: _buildItemsGrid(filtered)),
      ],
    );
  }

  Widget _buildFolderContent({
    required List<_MediaItem> allTargets,
    required List<_PersonFolderSummary> personFolders,
    required Map<String, List<_MediaItem>> groupedByPerson,
    required List<_MediaItem> propertyItems,
    required List<_MediaItem> rentReceiptItems,
    required List<_MediaItem> workReceiptItems,
    required List<_MediaItem> missingItems,
    required String query,
  }) {
    if (_currentFolder == _GalleryFolder.root) {
      if (query.isNotEmpty) {
        final matchingPersons = personFolders
            .where(
              (p) =>
                  p.name.toLowerCase().contains(query) ||
                  p.subtitle.toLowerCase().contains(query),
            )
            .toList();
        final matchingFiles = allTargets
            .where(
              (item) =>
                  item.title.toLowerCase().contains(query) ||
                  item.subtitle.toLowerCase().contains(query) ||
                  item.categoryLabel.toLowerCase().contains(query),
            )
            .toList();
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          children: [
            if (matchingPersons.isNotEmpty) ...[
              const SectionHeader(title: 'Matching Person Folders'),
              const SizedBox(height: 8),
              ...matchingPersons.map(_buildPersonFolderTile),
              const SizedBox(height: 16),
            ],
            SectionHeader(title: 'Matching Files (${matchingFiles.length})'),
            const SizedBox(height: 8),
            if (matchingFiles.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 24),
                child: EmptyStateView(
                  icon: Icons.folder_off_outlined,
                  title: 'No matching folders or files',
                  subtitle: 'Try a different search keyword.',
                ),
              )
            else
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  childAspectRatio: 0.78,
                ),
                itemCount: matchingFiles.length,
                itemBuilder: (_, idx) => _buildMediaTile(matchingFiles[idx]),
              ),
          ],
        );
      }

      final personMediaTotal = personFolders.fold<int>(
        0,
        (total, pf) => total + pf.items.length,
      );
      final personWithMedia = personFolders.fold<int>(
        0,
        (total, pf) => total + pf.withMediaCount,
      );
      final propWithMedia = propertyItems.where((e) => e.hasMedia).length;
      final rentWithMedia = rentReceiptItems.where((e) => e.hasMedia).length;
      final workWithMedia = workReceiptItems.where((e) => e.hasMedia).length;

      final rootCards = [
        _buildCategoryFolderCard(
          title: 'Persons',
          subtitle: '${personFolders.length} person folders',
          countLabel: '$personWithMedia / $personMediaTotal media',
          icon: Icons.people_alt_rounded,
          color: AppColors.primary,
          bgColor: AppColors.primaryLight,
          onTap: () => _openFolder(_GalleryFolder.persons),
        ),
        _buildCategoryFolderCard(
          title: 'Properties',
          subtitle: '${propertyItems.length} properties',
          countLabel: '$propWithMedia / ${propertyItems.length} media',
          icon: Icons.home_work_rounded,
          color: AppColors.info,
          bgColor: AppColors.infoBg,
          onTap: () => _openFolder(_GalleryFolder.properties),
        ),
        _buildCategoryFolderCard(
          title: 'Rent Receipts',
          subtitle: '${rentReceiptItems.length} rent entries',
          countLabel: '$rentWithMedia / ${rentReceiptItems.length} files',
          icon: Icons.receipt_long_rounded,
          color: AppColors.success,
          bgColor: AppColors.successBg,
          onTap: () => _openFolder(_GalleryFolder.rentReceipts),
        ),
        _buildCategoryFolderCard(
          title: 'Work Receipts',
          subtitle: '${workReceiptItems.length} maintenance logs',
          countLabel: '$workWithMedia / ${workReceiptItems.length} files',
          icon: Icons.build_circle_rounded,
          color: AppColors.warning,
          bgColor: AppColors.warningBg,
          onTap: () => _openFolder(_GalleryFolder.workReceipts),
        ),
        _buildCategoryFolderCard(
          title: 'Missing (null)',
          subtitle: '${missingItems.length} without picture',
          countLabel: 'Tap to upload',
          icon: Icons.hide_image_outlined,
          color: AppColors.neutral,
          bgColor: AppColors.neutralBg,
          onTap: () => _openFolder(_GalleryFolder.missing),
        ),
      ];

      return GridView.builder(
        padding: const EdgeInsets.fromLTRB(16, 2, 16, 24),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: 1.05,
        ),
        itemCount: rootCards.length,
        itemBuilder: (_, idx) => rootCards[idx],
      );
    }

    // Sub-pages have a breadcrumb bar
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildBreadcrumbBar(),
        const SizedBox(height: 8),
        if (_currentFolder == _GalleryFolder.persons)
          Expanded(
            child: _buildPersonsListView(personFolders, query),
          )
        else
          Expanded(
            child: _buildFolderItemsView(
              _itemsForCurrentFolder(
                groupedByPerson: groupedByPerson,
                propertyItems: propertyItems,
                rentReceiptItems: rentReceiptItems,
                workReceiptItems: workReceiptItems,
                missingItems: missingItems,
              ),
              query: query,
              showMissingChips: _currentFolder != _GalleryFolder.missing,
            ),
          ),
      ],
    );
  }

  List<_MediaItem> _itemsForCurrentFolder({
    required Map<String, List<_MediaItem>> groupedByPerson,
    required List<_MediaItem> propertyItems,
    required List<_MediaItem> rentReceiptItems,
    required List<_MediaItem> workReceiptItems,
    required List<_MediaItem> missingItems,
  }) {
    switch (_currentFolder) {
      case _GalleryFolder.personDetail:
        return groupedByPerson[_selectedPersonId ?? ''] ?? [];
      case _GalleryFolder.properties:
        return propertyItems;
      case _GalleryFolder.rentReceipts:
        return rentReceiptItems;
      case _GalleryFolder.workReceipts:
        return workReceiptItems;
      case _GalleryFolder.missing:
        return missingItems;
      case _GalleryFolder.root:
      case _GalleryFolder.persons:
        return [];
    }
  }

  Widget _buildBreadcrumbBar() {
    String currentLabel;
    switch (_currentFolder) {
      case _GalleryFolder.persons:
        currentLabel = 'Persons';
        break;
      case _GalleryFolder.personDetail:
        currentLabel = _selectedPersonName;
        break;
      case _GalleryFolder.properties:
        currentLabel = 'Properties';
        break;
      case _GalleryFolder.rentReceipts:
        currentLabel = 'Rent Receipts';
        break;
      case _GalleryFolder.workReceipts:
        currentLabel = 'Work Receipts';
        break;
      case _GalleryFolder.missing:
        currentLabel = 'Missing (null)';
        break;
      case _GalleryFolder.root:
        currentLabel = 'Folders';
        break;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          InkWell(
            onTap: _navigateBackFolder,
            borderRadius: BorderRadius.circular(10),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.border),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.arrow_back_ios_new_rounded,
                    size: 13,
                    color: AppColors.primary,
                  ),
                  SizedBox(width: 4),
                  Text(
                    'Back',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () => _openFolder(_GalleryFolder.root),
                    child: const Text(
                      'Folders',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                  if (_currentFolder == _GalleryFolder.personDetail) ...[
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 4),
                      child: Icon(
                        Icons.chevron_right_rounded,
                        size: 16,
                        color: AppColors.textMuted,
                      ),
                    ),
                    GestureDetector(
                      onTap: () => _openFolder(_GalleryFolder.persons),
                      child: const Text(
                        'Persons',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ],
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 4),
                    child: Icon(
                      Icons.chevron_right_rounded,
                      size: 16,
                      color: AppColors.textMuted,
                    ),
                  ),
                  Text(
                    currentLabel,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryFolderCard({
    required String title,
    required String subtitle,
    required String countLabel,
    required IconData icon,
    required Color color,
    required Color bgColor,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: AppCard(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: bgColor,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(icon, color: color, size: 24),
                ),
                const Icon(
                  Icons.folder_open_rounded,
                  color: AppColors.textMuted,
                  size: 18,
                ),
              ],
            ),
            const Spacer(),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11.5,
                color: AppColors.textMuted,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: bgColor,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                countLabel,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPersonsListView(
    List<_PersonFolderSummary> personFolders,
    String query,
  ) {
    final filtered = personFolders.where((pf) {
      if (query.isEmpty) return true;
      return pf.name.toLowerCase().contains(query) ||
          pf.subtitle.toLowerCase().contains(query);
    }).toList();

    if (filtered.isEmpty) {
      return const EmptyStateView(
        icon: Icons.people_outline_rounded,
        title: 'No person folders found',
        subtitle: 'Add tenants to organize their profile photos & receipts.',
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      itemCount: filtered.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (_, idx) => _buildPersonFolderTile(filtered[idx]),
    );
  }

  Widget _buildPersonFolderTile(_PersonFolderSummary pf) {
    final rentCount = pf.items
        .where((e) => e.category == _MediaCategory.rentReceipt)
        .length;
    final workCount = pf.items
        .where((e) => e.category == _MediaCategory.workReceipt)
        .length;

    return InkWell(
      onTap: () => _openFolder(
        _GalleryFolder.personDetail,
        personId: pf.tenantId,
        personName: pf.name,
      ),
      borderRadius: BorderRadius.circular(16),
      child: AppCard(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                AppAvatar(
                  name: pf.name,
                  imageUrl: pf.avatarUrl,
                  radius: 25,
                ),
                Positioned(
                  right: -3,
                  bottom: -3,
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 1.5),
                    ),
                    child: const Icon(
                      Icons.folder_rounded,
                      size: 11,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    pf.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    pf.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textMuted,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      _miniPill(
                        '${pf.withMediaCount} Media',
                        AppColors.success,
                        AppColors.successBg,
                      ),
                      if (pf.missingCount > 0)
                        _miniPill(
                          '${pf.missingCount} null',
                          AppColors.neutral,
                          AppColors.neutralBg,
                        ),
                      _miniPill(
                        '$rentCount Rent • $workCount Work',
                        AppColors.info,
                        AppColors.infoBg,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              color: AppColors.textMuted,
            ),
          ],
        ),
      ),
    );
  }

  Widget _miniPill(String label, Color color, Color bgColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }

  Widget _buildFolderItemsView(
    List<_MediaItem> folderItems, {
    required String query,
    required bool showMissingChips,
  }) {
    final withMedia = folderItems.where((e) => e.hasMedia).length;
    final missing = folderItems.length - withMedia;

    final filtered = folderItems.where((item) {
      final matchesSub =
          !showMissingChips ||
          _subFilter == 'All' ||
          (_subFilter == 'WithMedia' && item.hasMedia) ||
          (_subFilter == 'Missing' && !item.hasMedia);
      final matchesQuery =
          query.isEmpty ||
          item.title.toLowerCase().contains(query) ||
          item.subtitle.toLowerCase().contains(query) ||
          item.categoryLabel.toLowerCase().contains(query);
      return matchesSub && matchesQuery;
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showMissingChips) ...[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                _filterChip(
                  'All (${folderItems.length})',
                  'All',
                  currentValue: _subFilter,
                  onSelect: (v) => setState(() => _subFilter = v),
                ),
                _filterChip(
                  'With Media ($withMedia)',
                  'WithMedia',
                  currentValue: _subFilter,
                  onSelect: (v) => setState(() => _subFilter = v),
                ),
                _filterChip(
                  'Missing / null ($missing)',
                  'Missing',
                  currentValue: _subFilter,
                  onSelect: (v) => setState(() => _subFilter = v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],
        Expanded(child: _buildItemsGrid(filtered)),
      ],
    );
  }

  Widget _buildItemsGrid(List<_MediaItem> items) {
    if (items.isEmpty) {
      return const EmptyStateView(
        icon: Icons.photo_library_outlined,
        title: 'No media files found',
        subtitle: 'Tap "Add Media" above to upload photos or PDF receipts.',
      );
    }
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 24),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 0.78,
      ),
      itemCount: items.length,
      itemBuilder: (_, index) => AppFadeSlideIn(
        delayMs: (index * 40).clamp(0, 240),
        child: _buildMediaTile(items[index]),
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

  Widget _filterChip(
    String label,
    String value, {
    required String currentValue,
    required ValueChanged<String> onSelect,
  }) {
    final selected = currentValue == value;
    return GestureDetector(
      onTap: () => onSelect(value),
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

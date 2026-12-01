import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../models/house_model.dart';
import '../services/cloudinary_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_ui.dart';

class AddHouseDialog extends StatefulWidget {
  final HouseModel? existingHouse;

  const AddHouseDialog({super.key, this.existingHouse});

  @override
  State<AddHouseDialog> createState() => _AddHouseDialogState();
}

class _AddHouseDialogState extends State<AddHouseDialog> {
  final TextEditingController houseController = TextEditingController();
  final TextEditingController locationController = TextEditingController();

  String selectedPortion = 'Upper Portion';
  String existingImageUrl = '';
  bool _removeExistingImage = false;

  File? imageFile;
  Uint8List? webImage;
  String? pickedFileName;

  bool isLoading = false;

  bool get _isEditing => widget.existingHouse != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingHouse;
    if (existing != null) {
      houseController.text = existing.houseName;
      locationController.text = existing.location;
      const validPortions = ['Upper Portion', 'Lower Portion', 'Full House'];
      selectedPortion = validPortions.contains(existing.portionType)
          ? existing.portionType
          : 'Full House';
      existingImageUrl = existing.imageUrl;
    }
  }

  @override
  void dispose() {
    houseController.dispose();
    locationController.dispose();
    super.dispose();
  }

  Future<void> pickImage() async {
    final pickedImage = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 70,
    );

    if (pickedImage != null) {
      pickedFileName = pickedImage.name;
      final bytes = await pickedImage.readAsBytes();
      setState(() {
        webImage = bytes;
        _removeExistingImage = false;
        if (!kIsWeb) {
          imageFile = File(pickedImage.path);
        }
      });
    }
  }

  Future<String?> uploadImageToCloudinary() async {
    try {
      if (webImage == null && imageFile == null) return null;
      final bytes = webImage ?? await imageFile!.readAsBytes();
      return await CloudinaryService.uploadBytes(
        bytes,
        filename:
            pickedFileName ??
            'house_${DateTime.now().millisecondsSinceEpoch}.jpg',
        folder: CloudinaryService.housesFolder,
      );
    } catch (e) {
      debugPrint('Upload Error: $e');
      return null;
    }
  }

  Future<void> saveHouse() async {
    if (houseController.text.trim().isEmpty) {
      AppSnackBar.showError(context, 'Please enter a property name.');
      return;
    }
    try {
      setState(() => isLoading = true);

      String finalImageUrl = _removeExistingImage ? '' : existingImageUrl;
      if (webImage != null || imageFile != null) {
        final uploaded = await uploadImageToCloudinary();
        if (uploaded != null) {
          finalImageUrl = uploaded;
        }
      }

      if (_isEditing && widget.existingHouse!.id != null) {
        await FirebaseFirestore.instance
            .collection('houses')
            .doc(widget.existingHouse!.id)
            .update({
              'houseName': houseController.text.trim(),
              'location': locationController.text.trim(),
              'portionType': selectedPortion,
              'imageUrl': finalImageUrl,
              'localImage': '',
            });
        if (!mounted) return;
        Navigator.pop(context, true);
        AppSnackBar.showSuccess(context, 'Property updated successfully.');
      } else {
        final docid = FirebaseFirestore.instance.collection('houses').doc().id;
        final data = HouseModel(
          id: docid,
          houseName: houseController.text.trim(),
          location: locationController.text.trim(),
          portionType: selectedPortion,
          imageUrl: finalImageUrl,
          createdAt: DateTime.now(),
          localImage: '',
        );
        await FirebaseFirestore.instance
            .collection('houses')
            .doc(docid)
            .set(data.toJson());

        if (!mounted) return;
        Navigator.pop(context, true);
        AppSnackBar.showSuccess(context, 'Property added successfully.');
      }
    } on FirebaseException catch (e) {
      if (mounted) {
        AppSnackBar.showError(
          context,
          e.message ?? 'Unable to save property. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasNewImage = webImage != null || imageFile != null;
    final hasRemoteImage =
        !_removeExistingImage && existingImageUrl.trim().isNotEmpty;

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(
        _isEditing ? 'Edit Property' : 'Add Property',
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            GestureDetector(
              onTap: pickImage,
              child: Stack(
                children: [
                  Container(
                    height: 130,
                    width: double.infinity,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: AppColors.primaryLight,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: hasNewImage
                        ? Image.memory(webImage!, fit: BoxFit.cover)
                        : hasRemoteImage
                        ? Image.network(
                            existingImageUrl,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => _placeholderBox(),
                          )
                        : _placeholderBox(),
                  ),
                  if (hasNewImage || hasRemoteImage)
                    Positioned(
                      top: 8,
                      right: 8,
                      child: GestureDetector(
                        onTap: () => setState(() {
                          imageFile = null;
                          webImage = null;
                          pickedFileName = null;
                          _removeExistingImage = true;
                        }),
                        child: Container(
                          padding: const EdgeInsets.all(5),
                          decoration: const BoxDecoration(
                            color: Colors.black54,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.close,
                            color: Colors.white,
                            size: 18,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: houseController,
              decoration: const InputDecoration(labelText: 'House Name'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: locationController,
              decoration: const InputDecoration(labelText: 'House Location'),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: selectedPortion,
              items: const [
                DropdownMenuItem(
                  value: 'Upper Portion',
                  child: Text('Upper Portion'),
                ),
                DropdownMenuItem(
                  value: 'Lower Portion',
                  child: Text('Lower Portion'),
                ),
                DropdownMenuItem(
                  value: 'Full House',
                  child: Text('Full House'),
                ),
              ],
              onChanged: (value) => setState(() => selectedPortion = value!),
              decoration: const InputDecoration(labelText: 'Select Portion'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text(
            'Cancel',
            style: TextStyle(color: AppColors.textMuted),
          ),
        ),
        ElevatedButton(
          onPressed: isLoading ? null : saveHouse,
          child: isLoading
              ? const SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(
                    color: Colors.white,
                    strokeWidth: 2,
                  ),
                )
              : Text(_isEditing ? 'Update Property' : 'Save Property'),
        ),
      ],
    );
  }

  Widget _placeholderBox() {
    return const Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.add_a_photo_outlined, size: 34, color: AppColors.primary),
        SizedBox(height: 6),
        Text(
          'Tap to Add House Image',
          style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
        ),
      ],
    );
  }
}

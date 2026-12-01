import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/house_model.dart';
import '../services/cloudinary_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_ui.dart';


class AddHouseDialog extends StatefulWidget {
  const AddHouseDialog({super.key});

  @override
  State<AddHouseDialog> createState() => _AddHouseDialogState();
}

class _AddHouseDialogState extends State<AddHouseDialog> {
  final TextEditingController houseController = TextEditingController();
  final TextEditingController locationController = TextEditingController();

  String selectedPortion = "Upper Portion";

  File? imageFile;
  Uint8List? webImage;
  String? pickedFileName;

  bool isLoading = false;

  /// PICK IMAGE
  Future<void> pickImage() async {
    final pickedImage = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 70,
    );

    if (pickedImage != null) {
      pickedFileName = pickedImage.name;
      if (kIsWeb) {
        // WEB (Chrome)
        final bytes = await pickedImage.readAsBytes();
        setState(() {
          webImage = bytes;
        });
      } else {
        // MOBILE
        setState(() {
          imageFile = File(pickedImage.path);
        });
      }
    }
  }

  Future<String?> uploadImageToCloudinary() async {
    try {
      if (imageFile == null && webImage == null) return null;
      final bytes = webImage ?? await imageFile!.readAsBytes();
      return await CloudinaryService.uploadBytes(
        bytes,
        filename: pickedFileName ?? 'house_${DateTime.now().millisecondsSinceEpoch}.jpg',
        folder: CloudinaryService.housesFolder,
      );
    } catch (e) {
      debugPrint("Upload Error: $e");
      return null;
    }
  }

  /// SAVE DATA IN FIREBASE
  Future<void> saveHouse() async {
    if (houseController.text.trim().isEmpty) {
      AppSnackBar.showError(context, 'Please enter a property name.');
      return;
    }
    try {
      setState(() {
        isLoading = true;
      });

      /// Upload image
      String? imageUrl = await uploadImageToCloudinary();
      String localImage = "";

      /// Save data in firestore
      final docid = FirebaseFirestore.instance.collection("houses").doc().id;
      final data = HouseModel(
        id: docid,
        houseName: houseController.text.trim(),
        location: locationController.text.trim(),
        portionType: selectedPortion,
        imageUrl: imageUrl ?? "",
        createdAt: DateTime.now(),
        localImage: localImage,
      );
      await FirebaseFirestore.instance
          .collection("houses")
          .doc(docid)
          .set(data.toJson());

      if (!mounted) return;
      Navigator.pop(context);

      AppSnackBar.showSuccess(context, 'Property added successfully.');
    } on FirebaseException catch (e) {
      if (mounted) {
        AppSnackBar.showError(
          context,
          e.message ?? 'Unable to add property. Please try again.',
        );
      }
      debugPrint("Firestore Error: $e");
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),

      title: const Text(
        "Add House",
        style: TextStyle(fontWeight: FontWeight.bold),
      ),

      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            /// IMAGE PICKER
            GestureDetector(
              onTap: pickImage,
              child: Stack(
                children: [
                  Container(
                    height: 120,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade200,
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: (kIsWeb && webImage != null)
                        ? Image.memory(webImage!, fit: BoxFit.cover)
                        : (!kIsWeb && imageFile != null)
                        ? Image.file(imageFile!, fit: BoxFit.cover)
                        : const Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.add_a_photo, size: 40, color: Colors.grey),
                        SizedBox(height: 8),
                        Text("Tap to Add House Image"),
                      ],
                    ),
                  ),

                  /// X ICON
                  if (imageFile != null)
                    Positioned(
                      top: 8,
                      right: 8,
                      child: GestureDetector(
                        onTap: () {
                          setState(() {
                            imageFile = null;
                          });
                        },
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: const BoxDecoration(
                            color: Colors.black54,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.close,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            /// HOUSE NAME
            TextField(
              controller: houseController,
              decoration: InputDecoration(
                labelText: "House Name",
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),

            const SizedBox(height: 15),

            /// LOCATION
            TextField(
              controller: locationController,
              decoration: InputDecoration(
                labelText: "House Location",
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),

            const SizedBox(height: 15),

            /// PORTION DROPDOWN
            DropdownButtonFormField<String>(
              initialValue: selectedPortion,
              items: const [
                DropdownMenuItem(
                  value: "Upper Portion",
                  child: Text("Upper Portion"),
                ),
                DropdownMenuItem(
                  value: "Lower Portion",
                  child: Text("Lower Portion"),
                ),
                DropdownMenuItem(
                  value: "Full House",
                  child: Text("Full House"),
                ),
              ],
              onChanged: (value) {
                setState(() {
                  selectedPortion = value!;
                });
              },
              decoration: InputDecoration(
                labelText: "Select Portion",
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
        ),
      ),

      actions: [
        /// CANCEL BUTTON
        TextButton(
          onPressed: () {
            Navigator.pop(context);
          },
          child: const Text(
            "Cancel",
            style: TextStyle(color: AppColors.textMuted),
          ),
        ),

        /// SAVE BUTTON
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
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
              : const Text("Save Property", style: TextStyle(color: Colors.white)),
        ),
      ],
    );
  }
}

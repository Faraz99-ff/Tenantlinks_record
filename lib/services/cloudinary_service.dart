import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

/// Shared helper for uploading images and PDFs to Cloudinary (`dy98aous8`).
class CloudinaryService {
  static const String cloudName = 'dy98aous8';

  /// Unsigned upload preset configured in the Cloudinary dashboard.
  static const String uploadPreset = String.fromEnvironment(
    'CLOUDINARY_UPLOAD_PRESET',
    defaultValue: 'Tenantlinks_images',
  );

  /// Dedicated Cloudinary folders:
  /// - [housesFolder]: Property/house photos
  /// - [peopleFolder]: All tenant/people profile photos in one folder
  /// - [receiptsFolder]: All rent & maintenance receipts and PDFs in one folder
  static const String housesFolder = 'tenant_link/houses';
  static const String peopleFolder = 'tenant_link/tenants';
  static const String receiptsFolder = 'tenant_link/receipts';

  /// Uploads an [XFile] (image or PDF) to Cloudinary under [folder].
  /// Returns the `secure_url` on success, or `null` if the upload fails.
  static Future<String?> uploadImage(
    XFile file, {
    required String folder,
  }) async {
    try {
      final bytes = await file.readAsBytes();
      return await uploadBytes(bytes, filename: file.name, folder: folder);
    } catch (e) {
      debugPrint('Cloudinary upload error: $e');
      return null;
    }
  }

  /// Uploads raw file [bytes] (image or PDF) to Cloudinary under [folder]
  /// using Cloudinary's `/auto/upload` endpoint.
  static Future<String?> uploadBytes(
    Uint8List bytes, {
    required String filename,
    required String folder,
  }) async {
    try {
      final uri = Uri.parse(
        'https://api.cloudinary.com/v1_1/$cloudName/auto/upload',
      );
      final request = http.MultipartRequest('POST', uri)
        ..fields['upload_preset'] = uploadPreset
        ..fields['folder'] = folder
        ..files.add(
          http.MultipartFile.fromBytes('file', bytes, filename: filename),
        );

      final streamed = await request.send();
      final response = await http.Response.fromStream(streamed);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = jsonDecode(response.body) as Map<String, dynamic>;
        return decoded['secure_url'] as String?;
      }
      debugPrint(
        'Cloudinary upload failed (${response.statusCode}): ${response.body}',
      );
      return null;
    } catch (e) {
      debugPrint('Cloudinary uploadBytes error: $e');
      return null;
    }
  }
}

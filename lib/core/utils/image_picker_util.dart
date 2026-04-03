import 'dart:io';
import 'package:image_picker/image_picker.dart';

class ImagePickerUtil {
  static Future<File?> pickAndValidateAvatar() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1024,
      maxHeight: 1024,
      imageQuality: 85,
    );

    if (pickedFile == null) return null;

    final file = File(pickedFile.path);
    final fileSize = await file.length();

    // Validate file size (max 5MB)
    if (fileSize > 5 * 1024 * 1024) {
      throw Exception('Avatar must be less than 5MB');
    }

    // Validate file type
    final extension = pickedFile.path.split('.').last.toLowerCase();
    if (!['jpg', 'jpeg', 'png', 'webp'].contains(extension)) {
      throw Exception('Avatar must be JPG, PNG, or WEBP');
    }

    return file;
  }
}

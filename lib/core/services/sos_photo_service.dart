import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as path;

const int kMaxSosPhotos = 3;
const int kMaxPhotoBytes = 2 * 1024 * 1024; // 2MB

class SosPhotoService {
  final ImagePicker _picker = ImagePicker();

  Future<String?> captureAndUpload({
    required String senderId,
    required int currentPhotoCount,
  }) async {
    if (currentPhotoCount >= kMaxSosPhotos) return null;

    final XFile? picked = await _picker.pickImage(
      source: ImageSource.camera,
      imageQuality: 85,
      preferredCameraDevice: CameraDevice.rear,
    );
    if (picked == null) return null;

    final File original = File(picked.path);
    final int originalSize = await original.length();
    debugPrint('SosPhotoService: captured ${(originalSize / 1024).toStringAsFixed(1)} KB');

    File fileToUpload = original;
    if (originalSize > kMaxPhotoBytes) {
      final File? compressed = await _compress(original, senderId, currentPhotoCount);
      if (compressed != null) fileToUpload = compressed;
    }

    final String? url = await _uploadToFirebaseStorage(
      file: fileToUpload,
      senderId: senderId,
      index: currentPhotoCount,
    );

    if (url != null) {
      await _appendToFirestore(senderId, url);
    }
    return url;
  }

  Future<File?> _compress(File file, String senderId, int index) async {
    try {
      final Directory tmp = await getTemporaryDirectory();
      final String outPath = path.join(tmp.path, 'sos_${senderId}_${index}_c.jpg');
      for (final int q in [70, 50, 30]) {
        final XFile? r = await FlutterImageCompress.compressAndGetFile(
          file.path, outPath, quality: q, format: CompressFormat.jpeg,
        );
        if (r == null) continue;
        final File c = File(r.path);
        if (await c.length() <= kMaxPhotoBytes) return c;
      }
      final XFile? r = await FlutterImageCompress.compressAndGetFile(
        file.path, outPath, quality: 25,
        minWidth: 1024, minHeight: 768, format: CompressFormat.jpeg,
      );
      return r != null ? File(r.path) : null;
    } catch (e) {
      debugPrint('SosPhotoService: compress error: $e');
      return null;
    }
  }

  Future<String?> _uploadToFirebaseStorage({
    required File file,
    required String senderId,
    required int index,
  }) async {
    try {
      final String fileName = 'sos_${senderId}_${index}_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final Reference ref = FirebaseStorage.instance
          .ref()
          .child('sos_photos')
          .child(senderId)
          .child(fileName);

      final UploadTask task = ref.putFile(
        file,
        SettableMetadata(contentType: 'image/jpeg'),
      );

      final TaskSnapshot snapshot = await task.timeout(const Duration(seconds: 60));
      final String url = await snapshot.ref.getDownloadURL();
      debugPrint('SosPhotoService: uploaded → $url');
      return url;
    } catch (e) {
      debugPrint('SosPhotoService: upload error: $e');
      return null;
    }
  }

  Future<void> _appendToFirestore(String senderId, String url) async {
    try {
      await FirebaseFirestore.instance
          .collection('sos_alerts')
          .doc(senderId)
          .update({'photo_urls': FieldValue.arrayUnion([url])});
    } catch (e) {
      debugPrint('SosPhotoService: Firestore error: $e');
    }
  }

  Future<void> deleteAllPhotos(String senderId) async {
    try {
      final ListResult result = await FirebaseStorage.instance
          .ref()
          .child('sos_photos')
          .child(senderId)
          .listAll();
      for (final Reference ref in result.items) {
        await ref.delete();
      }
      await FirebaseFirestore.instance
          .collection('sos_alerts')
          .doc(senderId)
          .update({'photo_urls': []});
    } catch (e) {
      debugPrint('SosPhotoService: delete error: $e');
    }
  }

  Stream<List<String>> photoUrlsStream(String senderId) {
    return FirebaseFirestore.instance
        .collection('sos_alerts')
        .doc(senderId)
        .snapshots()
        .map((doc) {
      if (!doc.exists) return <String>[];
      return List<String>.from(doc.data()?['photo_urls'] ?? []);
    });
  }
}

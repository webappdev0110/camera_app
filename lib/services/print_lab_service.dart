import 'dart:io';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:csv/csv.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;
import '../models/address_model.dart';
import '../models/order_model.dart';

class PrintLabService {
  final FirebaseStorage _storage = FirebaseStorage.instance;

  /// Generate ZIP file with 20 JPEG images and CSV
  Future<Map<String, String>> generateOrderFiles({
    required OrderModel order,
    required List<AddressModel> addresses,
    required List<String> photoPaths,
  }) async {
    try {
      // Generate CSV
      final csvContent = _generateCSV(order, addresses);

      // Generate ZIP
      final zipBytes = await _generateZIP(
        order: order,
        photoPaths: photoPaths,
        csvContent: csvContent,
      );

      // Upload to Firebase Storage
      final zipUrl = await _uploadZipFile(order.id, zipBytes);

      return {
        'zipUrl': zipUrl,
        'csvContent': csvContent,
      };
    } catch (e) {
      debugPrint('Error generating order files: $e');
      rethrow;
    }
  }

  /// Generate CSV content
  String _generateCSV(OrderModel order, List<AddressModel> addresses) {
    final csvRows = <List<dynamic>>[];

    // Header
    csvRows.add([
      'Batch ID',
      'Number of Images',
      'First Name',
      'Last Name',
      'Address Line 1',
      'Address Line 2',
      'Address Line 3',
      'Town/City',
      'County',
      'Postcode',
    ]);

    // For each address, create a row (same Batch ID, same photos)
    for (final address in addresses) {
      csvRows.add([
        order.batchId,
        order.photoCount,
        address.firstName,
        address.lastName,
        address.addressLine1,
        address.addressLine2 ?? '',
        address.phoneNumber, // Phone goes in Address Line 3
        address.townCity,
        address.county,
        address.postcode,
      ]);
    }

    // Add image labels
    csvRows.add([]); // Empty row
    csvRows.add(['Images to be labelled']);

    for (int i = 1; i <= order.photoCount; i++) {
      final imageNumber = i.toString().padLeft(3, '0');
      csvRows.add(['${order.batchId}_$imageNumber']);
    }

    // Convert to CSV string
    final csvString = const ListToCsvConverter().convert(csvRows);
    return csvString;
  }

  /// Generate ZIP file
  Future<Uint8List> _generateZIP({
    required OrderModel order,
    required List<String> photoPaths,
    required String csvContent,
  }) async {
    final archive = Archive();

    // Add CSV file
    archive.addFile(ArchiveFile(
      'Photo_Data.csv',
      csvContent.length,
      csvContent.codeUnits,
    ));

    // Process and add images
    // photoPaths can be either local file paths or Firebase Storage download URLs
    for (int i = 0; i < photoPaths.length && i < order.photoCount; i++) {
      try {
        final imageNumber = (i + 1).toString().padLeft(3, '0');
        final fileName = '${order.batchId}_$imageNumber.jpg';

        Uint8List imageBytes;

        // Check if it's a Firebase Storage URL (starts with http/https)
        if (photoPaths[i].startsWith('http://') || photoPaths[i].startsWith('https://')) {
          // Download from Firebase Storage
          debugPrint('Downloading image from URL: ${photoPaths[i]}');
          final response = await http.get(Uri.parse(photoPaths[i]));
          if (response.statusCode != 200) {
            debugPrint('Failed to download image: ${response.statusCode}');
            continue;
          }
          imageBytes = response.bodyBytes;
        } else {
          // Local file path
          final imageFile = File(photoPaths[i]);
          if (!await imageFile.exists()) {
            debugPrint('Image file not found: ${photoPaths[i]}');
            continue;
          }
          imageBytes = await imageFile.readAsBytes();
        }

        // Process image to ensure 300 DPI (this is a placeholder - actual DPI is metadata)
        // For now, we'll just ensure it's JPEG format
        final image = img.decodeImage(imageBytes);
        if (image != null) {
          // Convert to JPEG if needed and ensure quality
          imageBytes = Uint8List.fromList(img.encodeJpg(image, quality: 95));
        }

        // Add to archive
        archive.addFile(ArchiveFile(
          fileName,
          imageBytes.length,
          imageBytes,
        ));
      } catch (e) {
        debugPrint('Error processing image ${photoPaths[i]}: $e');
      }
    }

    // Create ZIP
    final zipEncoder = ZipEncoder();
    final zipBytes = zipEncoder.encode(archive);

    if (zipBytes == null) {
      throw Exception('Failed to create ZIP file');
    }

    return Uint8List.fromList(zipBytes);
  }

  /// Upload ZIP to Firebase Storage
  Future<String> _uploadZipFile(String orderId, Uint8List zipBytes) async {
    try {
      debugPrint('Uploading ZIP file for order: $orderId, size: ${zipBytes.length} bytes');
      final ref = _storage.ref().child('orders/$orderId/order_$orderId.zip');

      final uploadTask = ref.putData(
        zipBytes,
        SettableMetadata(
          contentType: 'application/zip',
        ),
      );

      final snapshot = await uploadTask;
      final downloadUrl = await snapshot.ref.getDownloadURL();
      debugPrint('ZIP file uploaded successfully: $downloadUrl');

      return downloadUrl;
    } catch (e) {
      debugPrint('Error uploading ZIP file: $e');
      // Check if it's a permission error
      if (e.toString().contains('permission-denied') || 
          e.toString().contains('unauthenticated') ||
          e.toString().contains('unauthorized') ||
          e.toString().contains('User does not have permission')) {
        throw Exception('Storage permission error. Please check Firebase Storage rules.');
      }
      rethrow;
    }
  }

  /// Upload CSV separately (if needed)
  Future<String> uploadCSV(String orderId, String csvContent) async {
    try {
      final ref = _storage.ref().child('orders/$orderId/Photo_Data.csv');

      final uploadTask = ref.putData(
        Uint8List.fromList(csvContent.codeUnits),
        SettableMetadata(
          contentType: 'text/csv',
        ),
      );

      final snapshot = await uploadTask;
      final downloadUrl = await snapshot.ref.getDownloadURL();

      return downloadUrl;
    } catch (e) {
      debugPrint('Error uploading CSV file: $e');
      rethrow;
    }
  }

  /// AMS File Share upload (placeholder - will be implemented when details are provided)
  Future<void> uploadToAMSFileShare({
    required String zipFileUrl,
    required String csvContent,
  }) async {
    // TODO: Implement AMS File Share upload when details are provided
    debugPrint('AMS File Share upload - to be implemented');
    debugPrint('ZIP URL: $zipFileUrl');
    debugPrint('CSV Content length: ${csvContent.length}');
    
    // Placeholder implementation
    // This will be updated when AMS File Share details are provided
    throw UnimplementedError('AMS File Share upload not yet configured');
  }
}


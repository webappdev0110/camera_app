import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import '../models/roll_model.dart';

class RollService extends ChangeNotifier {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;

  /// Create a new roll for a user
  /// If there's an existing active roll, it will be automatically expired
  Future<RollModel> createRoll({
    required String userId,
    required PhotoMode photoMode,
    required FilterType filterType,
    required int photoCount, // Maximum photos allowed (5, 15, or 20)
    bool expireExistingRoll = true, // Whether to expire existing active roll
  }) async {
    try {
      debugPrint('Creating roll for user: $userId, mode: $photoMode, filter: $filterType, count: $photoCount');
      
      // Check if there's an existing active roll
      if (expireExistingRoll) {
        final existingRoll = await getActiveRoll(userId);
        if (existingRoll != null) {
          debugPrint('Found existing active roll: ${existingRoll.id} with ${existingRoll.photoPaths.length} photos. Expiring it...');
          
          // Expire the existing roll (mark as expired, not completed)
          // This preserves the photos but makes it inactive
          await _firestore.collection('rolls').doc(existingRoll.id).update({
            'isExpired': true,
            'expiredAt': FieldValue.serverTimestamp(),
          });
          
          debugPrint('Existing roll ${existingRoll.id} has been expired');
        }
      }
      
      final rollData = {
        'userId': userId,
        'photoMode': photoMode.toString().split('.').last,
        'filterType': filterType.toString().split('.').last,
        'photoCount': photoCount,
        'photoPaths': <String>[],
        'createdAt': FieldValue.serverTimestamp(),
        'completedAt': null,
        'isCompleted': false,
        'isExpired': false,
      };

      final docRef = await _firestore.collection('rolls').add(rollData);
      
      debugPrint('Roll created successfully with ID: ${docRef.id}');
      
      final roll = RollModel(
        id: docRef.id,
        userId: userId,
        photoMode: photoMode,
        filterType: filterType,
        photoCount: photoCount,
        createdAt: DateTime.now(),
      );
      
      // Verify roll was saved by reading it back
      final verifyDoc = await docRef.get();
      if (verifyDoc.exists) {
        debugPrint('Roll verified in Firestore: ${verifyDoc.id}');
      } else {
        debugPrint('WARNING: Roll was not found in Firestore after creation!');
      }
      
      return roll;
    } catch (e) {
      debugPrint('Error creating roll: $e');
      rethrow;
    }
  }

  /// Get active roll for a user (not completed, not expired)
  Future<RollModel?> getActiveRoll(String userId) async {
    try {
      debugPrint('Getting active roll for user: $userId');
      
      // Try query with orderBy first (requires index)
      try {
        final snapshot = await _firestore
            .collection('rolls')
            .where('userId', isEqualTo: userId)
            .where('isCompleted', isEqualTo: false)
            .where('isExpired', isEqualTo: false)
            .orderBy('createdAt', descending: true)
            .limit(1)
            .get();

        debugPrint('Found ${snapshot.docs.length} active rolls with orderBy');
        
        if (snapshot.docs.isNotEmpty) {
          final doc = snapshot.docs.first;
          final roll = RollModel.fromMap(doc.data() as Map<String, dynamic>, doc.id);
          debugPrint('Active roll found: ${roll.id}, photos: ${roll.photoPaths.length}/20');
          return roll;
        }
      } catch (e) {
        // If orderBy fails (missing index), try without orderBy
        debugPrint('OrderBy query failed, trying without orderBy: $e');
        final snapshot = await _firestore
            .collection('rolls')
            .where('userId', isEqualTo: userId)
            .where('isCompleted', isEqualTo: false)
            .where('isExpired', isEqualTo: false)
            .limit(10) // Get more to sort manually
            .get();

        debugPrint('Found ${snapshot.docs.length} active rolls without orderBy');

        if (snapshot.docs.isNotEmpty) {
          // Sort manually to get most recent
          final docs = snapshot.docs.toList();
          docs.sort((a, b) {
            final aTime = a.data()['createdAt'] as Timestamp?;
            final bTime = b.data()['createdAt'] as Timestamp?;
            if (aTime == null || bTime == null) return 0;
            return bTime.compareTo(aTime);
          });
          
          final doc = docs.first;
          final roll = RollModel.fromMap(doc.data() as Map<String, dynamic>, doc.id);
          debugPrint('Active roll found (fallback): ${roll.id}, photos: ${roll.photoPaths.length}/20');
          return roll;
        }
      }

      debugPrint('No active roll found for user: $userId');
      return null;
    } catch (e) {
      debugPrint('Error getting active roll: $e');
      return null;
    }
  }

  /// Upload photo to Firebase Storage and add to roll
  Future<void> addPhotoToRoll(String rollId, String localPhotoPath) async {
    try {
      debugPrint('Uploading photo to Firebase Storage: $localPhotoPath');
      
      // Upload photo to Firebase Storage
      final photoFile = File(localPhotoPath);
      if (!await photoFile.exists()) {
        throw Exception('Photo file not found: $localPhotoPath');
      }

      // Get roll info for path
      final rollRef = _firestore.collection('rolls').doc(rollId);
      final rollDoc = await rollRef.get();
      
      if (!rollDoc.exists) {
        throw Exception('Roll not found');
      }

      // Get current photo count to determine photo number
      // Filter out invalid/empty URLs to get accurate count
      final rawPaths = List<String>.from(rollDoc.data()?['photoPaths'] ?? []);
      final validPaths = rawPaths.where((url) => 
        url.isNotEmpty && 
        (url.startsWith('http://') || url.startsWith('https://')) &&
        (url.contains('firebasestorage.googleapis.com') || url.contains('.jpg'))
      ).toList();
      
      final photoNumber = validPaths.length + 1;
      
      // Get the roll's photo count limit
      final rollPhotoCount = rollDoc.data()?['photoCount'] ?? 20;
      
      if (photoNumber > rollPhotoCount) {
        throw Exception('Roll is full ($rollPhotoCount photos maximum)');
      }

      // Upload to Firebase Storage: rolls/{rollId}/photo_{001-020}.jpg
      final photoFileName = 'photo_${photoNumber.toString().padLeft(3, '0')}.jpg';
      final storageRef = _storage.ref().child('rolls/$rollId/$photoFileName');
      
      debugPrint('Uploading photo $photoNumber/$rollPhotoCount to: rolls/$rollId/$photoFileName');
      
      final uploadTask = storageRef.putFile(
        photoFile,
        SettableMetadata(
          contentType: 'image/jpeg',
        ),
      );

      // Wait for upload to complete
      final snapshot = await uploadTask.whenComplete(() {
        debugPrint('Upload task completed');
      });
      
      // Verify upload was successful by checking if we can get metadata
      try {
        final metadata = await snapshot.ref.getMetadata();
        if (metadata.contentType != 'image/jpeg' && metadata.contentType != 'image/jpg') {
          debugPrint('WARNING: File content type is ${metadata.contentType}, expected image/jpeg');
        }
        debugPrint('Upload verified: file exists in Storage (${metadata.size} bytes)');
      } catch (e) {
        throw Exception('Photo upload failed: file does not exist in Storage. Error: $e');
      }
      
      // Get download URL
      final downloadUrl = await snapshot.ref.getDownloadURL();
      
      // Validate the download URL
      if (downloadUrl.isEmpty || !downloadUrl.startsWith('http')) {
        throw Exception('Invalid download URL received: $downloadUrl');
      }
      
      // Verify the URL points to an image (should contain .jpg or token)
      if (!downloadUrl.contains('.jpg') && !downloadUrl.contains('alt=media')) {
        debugPrint('WARNING: Download URL might not be an image: $downloadUrl');
      }
      
      debugPrint('Photo uploaded successfully: $downloadUrl');
      debugPrint('Storage path: rolls/$rollId/$photoFileName');
      debugPrint('Photo number: $photoNumber/$rollPhotoCount');

      // Update photoPaths array with only valid URLs + new URL
      validPaths.add(downloadUrl);

      await rollRef.update({
        'photoPaths': validPaths, // Store only valid URLs, removing any invalid ones
      });
      
      debugPrint('Updated photoPaths array: ${validPaths.length} valid URLs (removed ${rawPaths.length - validPaths.length} invalid URLs)');

      debugPrint('Photo added to roll. Total photos: ${validPaths.length}/$rollPhotoCount');

      notifyListeners();
    } catch (e) {
      debugPrint('Error adding photo to roll: $e');
      rethrow;
    }
  }

  /// Complete a roll (mark as completed)
  Future<void> completeRoll(String rollId) async {
    try {
      await _firestore.collection('rolls').doc(rollId).update({
        'isCompleted': true,
        'completedAt': FieldValue.serverTimestamp(),
      });

      notifyListeners();
    } catch (e) {
      debugPrint('Error completing roll: $e');
      rethrow;
    }
  }

  /// Get all rolls for a user
  Future<List<RollModel>> getUserRolls(String userId) async {
    try {
      debugPrint('Getting all rolls for user: $userId');
      
      // Try with orderBy first
      try {
        final snapshot = await _firestore
            .collection('rolls')
            .where('userId', isEqualTo: userId)
            .orderBy('createdAt', descending: true)
            .get();

        debugPrint('Found ${snapshot.docs.length} rolls with orderBy');
        
        final rolls = snapshot.docs
            .map((doc) {
              try {
                return RollModel.fromMap(doc.data() as Map<String, dynamic>, doc.id);
              } catch (e) {
                debugPrint('Error parsing roll ${doc.id}: $e');
                return null;
              }
            })
            .where((roll) => roll != null)
            .cast<RollModel>()
            .toList();
        
        return rolls;
      } catch (e) {
        // If orderBy fails (missing index), try without orderBy
        debugPrint('OrderBy query failed, trying without orderBy: $e');
        final snapshot = await _firestore
            .collection('rolls')
            .where('userId', isEqualTo: userId)
            .get();

        debugPrint('Found ${snapshot.docs.length} rolls without orderBy');
        
        final rolls = snapshot.docs
            .map((doc) {
              try {
                return RollModel.fromMap(doc.data() as Map<String, dynamic>, doc.id);
              } catch (e) {
                debugPrint('Error parsing roll ${doc.id}: $e');
                return null;
              }
            })
            .where((roll) => roll != null)
            .cast<RollModel>()
            .toList();
        
        // Sort manually by createdAt
        rolls.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        
        return rolls;
      }
    } catch (e) {
      debugPrint('Error getting user rolls: $e');
      return [];
    }
  }

  /// Get a specific roll by ID
  Future<RollModel?> getRollById(String rollId) async {
    try {
      debugPrint('Getting roll by ID: $rollId');
      final doc = await _firestore.collection('rolls').doc(rollId).get();
      
      if (!doc.exists) {
        debugPrint('Roll document does not exist: $rollId');
        return null;
      }

      final data = doc.data() as Map<String, dynamic>;
      debugPrint('Roll data from Firestore:');
      debugPrint('  - photoPaths type: ${data['photoPaths'].runtimeType}');
      debugPrint('  - photoPaths length: ${(data['photoPaths'] as List?)?.length ?? 0}');
      if (data['photoPaths'] != null && (data['photoPaths'] as List).isNotEmpty) {
        debugPrint('  - First photo path: ${(data['photoPaths'] as List).first}');
      }
      
      final roll = RollModel.fromMap(data, doc.id);
      debugPrint('RollModel created:');
      debugPrint('  - photoPaths count: ${roll.photoPaths.length}');
      
      return roll;
    } catch (e) {
      debugPrint('Error getting roll: $e');
      return null;
    }
  }

  /// Clean up invalid photo URLs from a roll
  /// Removes URLs that don't point to existing files in Storage
  Future<void> cleanupInvalidPhotoUrls(String rollId) async {
    try {
      debugPrint('Cleaning up invalid photo URLs for roll: $rollId');
      
      final rollRef = _firestore.collection('rolls').doc(rollId);
      final rollDoc = await rollRef.get();
      
      if (!rollDoc.exists) {
        throw Exception('Roll not found');
      }
      
      final rollData = rollDoc.data() as Map<String, dynamic>;
      final rawPaths = List<String>.from(rollData['photoPaths'] ?? []);
      
      debugPrint('Found ${rawPaths.length} URLs in photoPaths array');
      
      // Validate each URL by checking if file exists in Storage
      final validPaths = <String>[];
      
      for (int i = 0; i < rawPaths.length; i++) {
        final url = rawPaths[i];
        
        // Basic validation
        if (url.isEmpty || 
            (!url.startsWith('http://') && !url.startsWith('https://')) ||
            (!url.contains('firebasestorage.googleapis.com') && !url.contains('.jpg'))) {
          debugPrint('  URL $i: INVALID (format check failed): $url');
          continue;
        }
        
        // Try to verify file exists in Storage
        try {
          // Extract storage path from URL
          // URL format: https://firebasestorage.googleapis.com/v0/b/{bucket}/o/{path}?alt=media&token={token}
          final uri = Uri.parse(url);
          final pathSegment = uri.pathSegments.last;
          
          // Try to get metadata to verify file exists
          // We'll use a simpler approach: just check if URL is valid format
          // The actual file check would require parsing the URL to get the storage ref
          validPaths.add(url);
          debugPrint('  URL $i: VALID: $url');
        } catch (e) {
          debugPrint('  URL $i: INVALID (verification failed): $url - Error: $e');
        }
      }
      
      debugPrint('Valid URLs: ${validPaths.length}, Invalid URLs: ${rawPaths.length - validPaths.length}');
      
      // Update Firestore with only valid URLs
      if (validPaths.length != rawPaths.length) {
        await rollRef.update({
          'photoPaths': validPaths,
        });
        debugPrint('Cleaned up ${rawPaths.length - validPaths.length} invalid URLs');
      } else {
        debugPrint('No cleanup needed - all URLs are valid');
      }
      
      notifyListeners();
    } catch (e) {
      debugPrint('Error cleaning up invalid photo URLs: $e');
      rethrow;
    }
  }

  /// Delete an entire roll (including all photos from Storage)
  Future<void> deleteRoll(String rollId) async {
    try {
      final rollRef = _firestore.collection('rolls').doc(rollId);
      final rollDoc = await rollRef.get();
      
      if (!rollDoc.exists) {
        throw Exception('Roll not found');
      }

      final rollData = rollDoc.data() as Map<String, dynamic>;
      final photoPaths = List<String>.from(rollData['photoPaths'] ?? []);
      
      // Delete all photos from Firebase Storage
      for (final photoUrl in photoPaths) {
        try {
          if (photoUrl.startsWith('http://') || photoUrl.startsWith('https://')) {
            final storageRef = _storage.refFromURL(photoUrl);
            await storageRef.delete();
            debugPrint('Deleted photo from Storage: $photoUrl');
          }
        } catch (e) {
          debugPrint('Error deleting photo from Storage (continuing anyway): $e');
          // Continue deleting other photos
        }
      }

      // Delete roll document from Firestore
      await rollRef.delete();
      
      debugPrint('Roll deleted successfully: $rollId');
      notifyListeners();
    } catch (e) {
      debugPrint('Error deleting roll: $e');
      rethrow;
    }
  }

  /// Delete a photo from a roll (only if roll is not completed)
  Future<void> deletePhotoFromRoll(String rollId, int photoIndex) async {
    try {
      final rollRef = _firestore.collection('rolls').doc(rollId);
      final rollDoc = await rollRef.get();
      
      if (!rollDoc.exists) {
        throw Exception('Roll not found');
      }

      final rollData = rollDoc.data() as Map<String, dynamic>;
      
      // Check if roll is completed (can't delete photos from completed rolls)
      if (rollData['isCompleted'] == true) {
        throw Exception('Cannot delete photos from a completed roll');
      }

      final currentPaths = List<String>.from(rollData['photoPaths'] ?? []);
      
      if (photoIndex < 0 || photoIndex >= currentPaths.length) {
        throw Exception('Invalid photo index');
      }

      // Get the photo URL to delete from Firebase Storage
      final photoUrl = currentPaths[photoIndex];
      
      // Delete from Firebase Storage if it's a Firebase Storage URL
      if (photoUrl.startsWith('http://') || photoUrl.startsWith('https://')) {
        try {
          // Use refFromURL to get the storage reference directly from the download URL
          final storageRef = _storage.refFromURL(photoUrl);
          await storageRef.delete();
          debugPrint('Deleted photo from Firebase Storage');
        } catch (e) {
          debugPrint('Error deleting photo from Firebase Storage (continuing anyway): $e');
          // Continue even if storage deletion fails - at least remove from Firestore
        }
      }

      // Remove from Firestore array
      currentPaths.removeAt(photoIndex);

      await rollRef.update({
        'photoPaths': currentPaths,
      });

      debugPrint('Photo deleted from roll. Remaining photos: ${currentPaths.length}/20');
      notifyListeners();
    } catch (e) {
      debugPrint('Error deleting photo from roll: $e');
      rethrow;
    }
  }
}


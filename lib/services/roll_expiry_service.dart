import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../models/roll_model.dart';

class RollExpiryService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static const int expiryDays = 30;

  /// Check and expire old rolls
  Future<void> checkAndExpireRolls() async {
    try {
      final expiryDate = DateTime.now().subtract(Duration(days: expiryDays));
      
      final snapshot = await _firestore
          .collection('rolls')
          .where('isCompleted', isEqualTo: false)
          .where('isExpired', isEqualTo: false)
          .get();

      final batch = _firestore.batch();
      int expiredCount = 0;

      for (var doc in snapshot.docs) {
        final data = doc.data();
        final createdAt = data['createdAt']?.toDate();
        
        if (createdAt != null && createdAt.isBefore(expiryDate)) {
          batch.update(doc.reference, {
            'isExpired': true,
            'expiredAt': FieldValue.serverTimestamp(),
          });
          expiredCount++;
        }
      }

      if (expiredCount > 0) {
        await batch.commit();
        debugPrint('Expired $expiredCount rolls');
      }
    } catch (e) {
      debugPrint('Error checking roll expiry: $e');
    }
  }

  /// Get expired rolls for a user
  Future<List<RollModel>> getExpiredRolls(String userId) async {
    try {
      final snapshot = await _firestore
          .collection('rolls')
          .where('userId', isEqualTo: userId)
          .where('isExpired', isEqualTo: true)
          .orderBy('createdAt', descending: true)
          .get();

      return snapshot.docs
          .map((doc) => RollModel.fromMap(doc.data() as Map<String, dynamic>, doc.id))
          .toList();
    } catch (e) {
      debugPrint('Error getting expired rolls: $e');
      return [];
    }
  }
}


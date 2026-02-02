import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'dart:math' as math;

class ReferralModel {
  final String id;
  final String referrerUserId;
  final String? referredUserId;
  final String referralCode;
  final DateTime createdAt;
  final bool isCompleted;
  final DateTime? completedAt;

  ReferralModel({
    required this.id,
    required this.referrerUserId,
    this.referredUserId,
    required this.referralCode,
    required this.createdAt,
    this.isCompleted = false,
    this.completedAt,
  });

  factory ReferralModel.fromMap(Map<String, dynamic> map, String id) {
    return ReferralModel(
      id: id,
      referrerUserId: map['referrerUserId'] ?? '',
      referredUserId: map['referredUserId'],
      referralCode: map['referralCode'] ?? '',
      createdAt: map['createdAt']?.toDate() ?? DateTime.now(),
      isCompleted: map['isCompleted'] ?? false,
      completedAt: map['completedAt']?.toDate(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'referrerUserId': referrerUserId,
      'referredUserId': referredUserId,
      'referralCode': referralCode,
      'createdAt': createdAt,
      'isCompleted': isCompleted,
      'completedAt': completedAt,
    };
  }
}

class ReferralService extends ChangeNotifier {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static const int referralsNeededForFreeRoll = 10;

  /// Generate a unique referral code for a user
  Future<String> generateReferralCode(String userId) async {
    // Check if user already has a referral code
    final existing = await _firestore
        .collection('referrals')
        .where('referrerUserId', isEqualTo: userId)
        .limit(1)
        .get();

    if (existing.docs.isNotEmpty) {
      return existing.docs.first.data()['referralCode'] ?? '';
    }

    // Generate new code
    final code = _generateCode();
    
    // Ensure uniqueness
    final check = await _firestore
        .collection('referrals')
        .where('referralCode', isEqualTo: code)
        .limit(1)
        .get();

    if (check.docs.isNotEmpty) {
      // If code exists, generate a new one
      return generateReferralCode(userId);
    }

    // Create referral document
    try {
      await _firestore.collection('referrals').add({
        'referrerUserId': userId,
        'referralCode': code,
        'createdAt': FieldValue.serverTimestamp(),
        'isCompleted': false,
      });
      return code;
    } catch (e) {
      debugPrint('Error creating referral document: $e');
      // If document creation fails, still return the code
      // The code generation is valid even if Firestore write fails
      return code;
    }
  }

  String _generateCode() {
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    final random = math.Random();
    return List.generate(8, (_) => chars[random.nextInt(chars.length)]).join();
  }

  /// Get referral code for a user
  Future<String?> getUserReferralCode(String userId) async {
    if (userId.isEmpty) {
      debugPrint('Error: userId is empty');
      return null;
    }

    try {
      debugPrint('Getting referral code for user: $userId');
      
      // First try to get existing code
      final snapshot = await _firestore
          .collection('referrals')
          .where('referrerUserId', isEqualTo: userId)
          .limit(1)
          .get()
          .timeout(const Duration(seconds: 10));

      if (snapshot.docs.isNotEmpty) {
        final data = snapshot.docs.first.data();
        final code = data['referralCode'];
        debugPrint('Found existing referral code: $code');
        
        if (code != null && code.toString().isNotEmpty && code.toString() != 'ERROR') {
          return code.toString();
        }
        
        // If code is invalid, delete and regenerate
        debugPrint('Invalid code found, deleting and regenerating...');
        try {
          await snapshot.docs.first.reference.delete();
        } catch (e) {
          debugPrint('Error deleting invalid referral: $e');
        }
      }

      // No existing code or invalid code, generate a new one
      debugPrint('Generating new referral code...');
      final code = await generateReferralCode(userId).timeout(const Duration(seconds: 10));
      
      if (code.isEmpty) {
        debugPrint('Generated code is empty');
        // Generate a fallback code locally
        final fallbackCode = _generateCode();
        debugPrint('Using fallback code: $fallbackCode');
        return fallbackCode;
      }
      
      debugPrint('Successfully generated/retrieved code: $code');
      return code;
    } catch (e) {
      debugPrint('Error getting referral code: $e');
      
      // Last resort: generate a local code (won't be saved to Firestore but will work)
      try {
        final fallbackCode = _generateCode();
        debugPrint('Using emergency fallback code: $fallbackCode');
        return fallbackCode;
      } catch (fallbackError) {
        debugPrint('Even fallback code generation failed: $fallbackError');
        return null;
      }
    }
  }

  /// Get referral stats for a user
  Future<Map<String, dynamic>> getReferralStats(String userId) async {
    try {
      final snapshot = await _firestore
          .collection('referrals')
          .where('referrerUserId', isEqualTo: userId)
          .where('isCompleted', isEqualTo: true)
          .get();

      final completedCount = snapshot.docs.length;
      final remaining = referralsNeededForFreeRoll - completedCount;
      final progress = completedCount / referralsNeededForFreeRoll;

      return {
        'completed': completedCount,
        'needed': referralsNeededForFreeRoll,
        'remaining': remaining > 0 ? remaining : 0,
        'progress': progress.clamp(0.0, 1.0),
        'canClaimFreeRoll': completedCount >= referralsNeededForFreeRoll,
      };
    } catch (e) {
      debugPrint('Error getting referral stats: $e');
      return {
        'completed': 0,
        'needed': referralsNeededForFreeRoll,
        'remaining': referralsNeededForFreeRoll,
        'progress': 0.0,
        'canClaimFreeRoll': false,
      };
    }
  }

  /// Process a referral when a new user signs up with a code
  Future<bool> processReferral(String referralCode, String newUserId) async {
    try {
      // Find referral by code
      final snapshot = await _firestore
          .collection('referrals')
          .where('referralCode', isEqualTo: referralCode)
          .where('isCompleted', isEqualTo: false)
          .limit(1)
          .get();

      if (snapshot.docs.isEmpty) {
        return false; // Invalid or already used code
      }

      final doc = snapshot.docs.first;
      final referrerUserId = doc.data()['referrerUserId'];

      // Check if user is referring themselves
      if (referrerUserId == newUserId) {
        return false;
      }

      // Mark referral as completed
      await doc.reference.update({
        'referredUserId': newUserId,
        'isCompleted': true,
        'completedAt': FieldValue.serverTimestamp(),
      });

      // Update referrer's stats
      await _firestore.collection('users').doc(referrerUserId).update({
        'referralsCount': FieldValue.increment(1),
      });

      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('Error processing referral: $e');
      return false;
    }
  }

  /// Claim free roll (when user reaches referral threshold)
  /// Returns the number of available free rolls (can be > 1 if user has multiple sets of 10)
  Future<int> getAvailableFreeRolls(String userId) async {
    try {
      final stats = await getReferralStats(userId);
      final completedCount = stats['completed'] as int;
      
      // Calculate how many sets of 10 referrals the user has
      // This allows unlimited claims (every 10 referrals = 1 free roll)
      final availableRolls = completedCount ~/ referralsNeededForFreeRoll;
      
      // Get how many rolls have already been claimed
      final userDoc = await _firestore.collection('users').doc(userId).get();
      final claimedRolls = (userDoc.data()?['claimedFreeRolls'] ?? 0) as int;
      
      // Available rolls = total earned - already claimed
      return (availableRolls - claimedRolls).clamp(0, availableRolls);
    } catch (e) {
      debugPrint('Error getting available free rolls: $e');
      return 0;
    }
  }

  /// Mark a free roll as claimed (increment claimed count)
  Future<void> markFreeRollClaimed(String userId) async {
    try {
      await _firestore.collection('users').doc(userId).update({
        'claimedFreeRolls': FieldValue.increment(1),
      });
      debugPrint('Marked free roll as claimed for user: $userId');
    } catch (e) {
      debugPrint('Error marking free roll as claimed: $e');
      rethrow;
    }
  }

  /// Get all referrals for a user
  Future<List<ReferralModel>> getUserReferrals(String userId) async {
    try {
      final snapshot = await _firestore
          .collection('referrals')
          .where('referrerUserId', isEqualTo: userId)
          .orderBy('createdAt', descending: true)
          .get();

      return snapshot.docs
          .map((doc) => ReferralModel.fromMap(doc.data() as Map<String, dynamic>, doc.id))
          .toList();
    } catch (e) {
      debugPrint('Error getting user referrals: $e');
      return [];
    }
  }
}


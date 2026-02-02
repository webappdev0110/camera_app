import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../models/user_model.dart';
import '../models/order_model.dart';
import '../models/roll_model.dart';
import '../models/promo_code_model.dart';

class AdminService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Check if user is admin
  Future<bool> isAdmin(String userId) async {
    try {
      final doc = await _firestore.collection('users').doc(userId).get();
      if (!doc.exists) return false;
      
      final data = doc.data()!;
      return data['isAdmin'] == true;
    } catch (e) {
      debugPrint('Error checking admin status: $e');
      return false;
    }
  }

  /// Get all users
  Future<List<UserModel>> getAllUsers({int? limit}) async {
    try {
      Query query = _firestore.collection('users');
      
      // Try with orderBy first, fallback to simple query if index missing
      try {
        query = query.orderBy('createdAt', descending: true);
        if (limit != null) {
          query = query.limit(limit);
        }
        final snapshot = await query.get();
        debugPrint('Admin: Loaded ${snapshot.docs.length} users');
        return snapshot.docs
            .map((doc) {
              try {
                return UserModel.fromMap(doc.data() as Map<String, dynamic>, doc.id);
              } catch (e) {
                debugPrint('Error parsing user ${doc.id}: $e');
                return null;
              }
            })
            .whereType<UserModel>()
            .toList();
      } catch (orderByError) {
        debugPrint('Error with orderBy, trying without: $orderByError');
        // Fallback: get all users without orderBy
        Query fallbackQuery = _firestore.collection('users');
        if (limit != null) {
          fallbackQuery = fallbackQuery.limit(limit);
        }
        final snapshot = await fallbackQuery.get();
        debugPrint('Admin: Loaded ${snapshot.docs.length} users (fallback)');
        final users = snapshot.docs
            .map((doc) {
              try {
                return UserModel.fromMap(doc.data() as Map<String, dynamic>, doc.id);
              } catch (e) {
                debugPrint('Error parsing user ${doc.id}: $e');
                return null;
              }
            })
            .whereType<UserModel>()
            .toList();
        // Sort manually by createdAt if available
        users.sort((a, b) {
          final aTime = a.createdAt ?? DateTime(1970);
          final bTime = b.createdAt ?? DateTime(1970);
          return bTime.compareTo(aTime);
        });
        return users;
      }
    } catch (e) {
      debugPrint('Error getting all users: $e');
      return [];
    }
  }

  /// Get all orders
  Future<List<OrderModel>> getAllOrders({int? limit}) async {
    try {
      Query query = _firestore.collection('orders');
      
      // Try with orderBy first, fallback to simple query if index missing
      try {
        query = query.orderBy('createdAt', descending: true);
        if (limit != null) {
          query = query.limit(limit);
        }
        final snapshot = await query.get();
        debugPrint('Admin: Loaded ${snapshot.docs.length} orders');
        return snapshot.docs
            .map((doc) {
              try {
                return OrderModel.fromMap(doc.data() as Map<String, dynamic>, doc.id);
              } catch (e) {
                debugPrint('Error parsing order ${doc.id}: $e');
                return null;
              }
            })
            .whereType<OrderModel>()
            .toList();
      } catch (orderByError) {
        debugPrint('Error with orderBy, trying without: $orderByError');
        // Fallback: get all orders without orderBy
        Query fallbackQuery = _firestore.collection('orders');
        if (limit != null) {
          fallbackQuery = fallbackQuery.limit(limit);
        }
        final snapshot = await fallbackQuery.get();
        debugPrint('Admin: Loaded ${snapshot.docs.length} orders (fallback)');
        final orders = snapshot.docs
            .map((doc) {
              try {
                return OrderModel.fromMap(doc.data() as Map<String, dynamic>, doc.id);
              } catch (e) {
                debugPrint('Error parsing order ${doc.id}: $e');
                return null;
              }
            })
            .whereType<OrderModel>()
            .toList();
        // Sort manually by createdAt if available
        orders.sort((a, b) {
          final aTime = a.createdAt ?? DateTime(1970);
          final bTime = b.createdAt ?? DateTime(1970);
          return bTime.compareTo(aTime);
        });
        return orders;
      }
    } catch (e) {
      debugPrint('Error getting all orders: $e');
      return [];
    }
  }

  /// Update order status (admin only)
  Future<void> updateOrderStatus(String orderId, OrderStatus status) async {
    try {
      final updateData = <String, dynamic>{
        'status': status.toString().split('.').last,
      };

      if (status == OrderStatus.shipped) {
        updateData['shippedAt'] = FieldValue.serverTimestamp();
      } else if (status == OrderStatus.delivered) {
        updateData['deliveredAt'] = FieldValue.serverTimestamp();
      } else if (status == OrderStatus.unlocked) {
        updateData['unlockedAt'] = FieldValue.serverTimestamp();
      }

      await _firestore.collection('orders').doc(orderId).update(updateData);
    } catch (e) {
      debugPrint('Error updating order status: $e');
      rethrow;
    }
  }

  /// Set tracking number (admin only)
  Future<void> setTrackingNumber(String orderId, String trackingNumber) async {
    try {
      await _firestore.collection('orders').doc(orderId).update({
        'trackingNumber': trackingNumber,
        'status': OrderStatus.shipped.toString().split('.').last,
        'shippedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('Error setting tracking number: $e');
      rethrow;
    }
  }

  /// Get analytics
  Future<Map<String, dynamic>> getAnalytics() async {
    try {
      debugPrint('Admin: Fetching analytics...');
      
      // Get all users (no filter, includes admins)
      final usersSnapshot = await _firestore.collection('users').get();
      debugPrint('Admin: Found ${usersSnapshot.docs.length} users in Firestore');
      debugPrint('Admin: User document IDs: ${usersSnapshot.docs.map((d) => d.id).toList()}');
      
      // Get all orders
      final ordersSnapshot = await _firestore.collection('orders').get();
      debugPrint('Admin: Found ${ordersSnapshot.docs.length} orders in Firestore');
      
      // Get all rolls
      final rollsSnapshot = await _firestore.collection('rolls').get();
      debugPrint('Admin: Found ${rollsSnapshot.docs.length} rolls in Firestore');
      
      // Get completed referrals
      final referralsSnapshot = await _firestore.collection('referrals')
          .where('isCompleted', isEqualTo: true)
          .get();
      debugPrint('Admin: Found ${referralsSnapshot.docs.length} completed referrals in Firestore');

      // Count orders by status
      int pendingCount = 0;
      int processingCount = 0;
      int shippedCount = 0;
      int deliveredCount = 0;
      
      for (final doc in ordersSnapshot.docs) {
        final data = doc.data();
        final status = data['status']?.toString().toLowerCase() ?? '';
        if (status == 'pending') {
          pendingCount++;
        } else if (status == 'processing') {
          processingCount++;
        } else if (status == 'shipped') {
          shippedCount++;
        } else if (status == 'delivered' || status == 'unlocked') {
          deliveredCount++;
        }
      }

      final analytics = {
        'totalUsers': usersSnapshot.docs.length,
        'totalOrders': ordersSnapshot.docs.length,
        'totalRolls': rollsSnapshot.docs.length,
        'totalReferrals': referralsSnapshot.docs.length,
        'pendingOrders': pendingCount,
        'processingOrders': processingCount,
        'shippedOrders': shippedCount,
        'deliveredOrders': deliveredCount,
      };
      
      debugPrint('Admin: Analytics: $analytics');
      return analytics;
    } catch (e) {
      debugPrint('Error getting analytics: $e');
      debugPrint('Error stack trace: ${StackTrace.current}');
      // Return empty analytics instead of empty map
      return {
        'totalUsers': 0,
        'totalOrders': 0,
        'totalRolls': 0,
        'totalReferrals': 0,
        'pendingOrders': 0,
        'processingOrders': 0,
        'shippedOrders': 0,
        'deliveredOrders': 0,
      };
    }
  }

  /// Promo codes
  Future<List<PromoCode>> getPromoCodes() async {
    try {
      final snapshot = await _firestore
          .collection('promoCodes')
          .orderBy('code')
          .get();
      return snapshot.docs
          .map((d) => PromoCode.fromMap(d.data() as Map<String, dynamic>, d.id))
          .toList();
    } catch (e) {
      debugPrint('Error getting promo codes: $e');
      return [];
    }
  }

  Future<String> createOrUpdatePromoCode(PromoCode promo) async {
    try {
      if (promo.id.isEmpty) {
        final doc = await _firestore.collection('promoCodes').add(promo.toMap());
        return doc.id;
      } else {
        await _firestore.collection('promoCodes').doc(promo.id).set(promo.toMap());
        return promo.id;
      }
    } catch (e) {
      debugPrint('Error saving promo code: $e');
      rethrow;
    }
  }

  Future<void> deletePromoCode(String id) async {
    try {
      await _firestore.collection('promoCodes').doc(id).delete();
    } catch (e) {
      debugPrint('Error deleting promo code: $e');
      rethrow;
    }
  }
}


import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../models/order_model.dart';

class OrderService extends ChangeNotifier {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Create a new order
  Future<OrderModel> createOrder({
    required String userId,
    required String rollId,
    required List<String> addressIds,
    required String photoMode,
    required String filterType,
    int photoCount = 20,
  }) async {
    try {
      debugPrint('Creating order for user: $userId, roll: $rollId');
      
      final orderData = {
        'userId': userId,
        'rollId': rollId,
        'batchId': '', // Will be set to order ID after creation
        'addressIds': addressIds,
        'status': OrderStatus.pending.toString().split('.').last,
        'createdAt': FieldValue.serverTimestamp(),
        'photoCount': photoCount,
        'photoMode': photoMode,
        'filterType': filterType,
      };

      debugPrint('Adding order to Firestore...');
      final docRef = await _firestore.collection('orders').add(orderData);
      debugPrint('Order created with ID: ${docRef.id}');

      // Update batchId to match order ID
      await docRef.update({'batchId': docRef.id});
      debugPrint('Batch ID updated to: ${docRef.id}');

      final order = OrderModel(
        id: docRef.id,
        userId: userId,
        rollId: rollId,
        batchId: docRef.id,
        addressIds: addressIds,
        status: OrderStatus.pending,
        createdAt: DateTime.now(),
        photoCount: photoCount,
        photoMode: photoMode,
        filterType: filterType,
      );

      notifyListeners();
      return order;
    } catch (e) {
      debugPrint('Error creating order: $e');
      // Check if it's a permission error
      if (e.toString().contains('permission-denied') || 
          e.toString().contains('unauthenticated') ||
          e.toString().contains('unauthorized')) {
        throw Exception('Authentication error. Please log in again.');
      }
      rethrow;
    }
  }

  /// Get an order by ID
  Future<OrderModel?> getOrderById(String orderId) async {
    try {
      final doc = await _firestore.collection('orders').doc(orderId).get();

      if (!doc.exists) {
        return null;
      }

      return OrderModel.fromMap(doc.data() as Map<String, dynamic>, doc.id);
    } catch (e) {
      debugPrint('Error getting order: $e');
      return null;
    }
  }

  /// Get all orders for a user
  Future<List<OrderModel>> getUserOrders(String userId) async {
    try {
      debugPrint('Getting orders for user: $userId');
      
      // Try query with orderBy first (requires index)
      try {
        final snapshot = await _firestore
            .collection('orders')
            .where('userId', isEqualTo: userId)
            .orderBy('createdAt', descending: true)
            .get();

        debugPrint('Found ${snapshot.docs.length} orders with orderBy');
        
        final orders = snapshot.docs
            .map((doc) => OrderModel.fromMap(doc.data() as Map<String, dynamic>, doc.id))
            .toList();
        
        return orders;
      } catch (e) {
        // If orderBy fails (missing index), try without orderBy
        debugPrint('OrderBy query failed, trying without orderBy: $e');
        final snapshot = await _firestore
            .collection('orders')
            .where('userId', isEqualTo: userId)
            .get();

        debugPrint('Found ${snapshot.docs.length} orders without orderBy');

        // Sort manually to get most recent first
        final docs = snapshot.docs.toList();
        docs.sort((a, b) {
          final aTime = a.data()['createdAt'] as Timestamp?;
          final bTime = b.data()['createdAt'] as Timestamp?;
          if (aTime == null || bTime == null) return 0;
          return bTime.compareTo(aTime); // Descending (newest first)
        });

        final orders = docs
            .map((doc) => OrderModel.fromMap(doc.data() as Map<String, dynamic>, doc.id))
            .toList();
        
        return orders;
      }
    } catch (e) {
      debugPrint('Error getting user orders: $e');
      // Return empty list but log the error for debugging
      return [];
    }
  }

  /// Get orders by status
  Future<List<OrderModel>> getOrdersByStatus(
      String userId, OrderStatus status) async {
    try {
      final snapshot = await _firestore
          .collection('orders')
          .where('userId', isEqualTo: userId)
          .where('status', isEqualTo: status.toString().split('.').last)
          .orderBy('createdAt', descending: true)
          .get();

      return snapshot.docs
          .map((doc) => OrderModel.fromMap(doc.data() as Map<String, dynamic>, doc.id))
          .toList();
    } catch (e) {
      debugPrint('Error getting orders by status: $e');
      return [];
    }
  }

  /// Update order status
  Future<void> updateOrderStatus(
      String orderId, OrderStatus status) async {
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

      notifyListeners();
    } catch (e) {
      debugPrint('Error updating order status: $e');
      rethrow;
    }
  }

  /// Set tracking number
  Future<void> setTrackingNumber(
      String orderId, String trackingNumber) async {
    try {
      await _firestore.collection('orders').doc(orderId).update({
        'trackingNumber': trackingNumber,
        'status': OrderStatus.shipped.toString().split('.').last,
        'shippedAt': FieldValue.serverTimestamp(),
      });

      notifyListeners();
    } catch (e) {
      debugPrint('Error setting tracking number: $e');
      rethrow;
    }
  }

  /// Update ZIP and CSV file URLs
  Future<void> updateFileUrls(
      String orderId, String zipFileUrl, String csvFileUrl) async {
    try {
      debugPrint('Updating file URLs for order: $orderId');
      await _firestore.collection('orders').doc(orderId).update({
        'zipFileUrl': zipFileUrl,
        'csvFileUrl': csvFileUrl,
        'status': OrderStatus.processing.toString().split('.').last,
      });
      debugPrint('File URLs updated successfully');

      notifyListeners();
    } catch (e) {
      debugPrint('Error updating file URLs: $e');
      // Check if it's a permission error
      if (e.toString().contains('permission-denied') || 
          e.toString().contains('unauthenticated') ||
          e.toString().contains('unauthorized')) {
        throw Exception('Authentication error. Please log in again.');
      }
      rethrow;
    }
  }

  /// Get all orders (for admin)
  Future<List<OrderModel>> getAllOrders({int? limit}) async {
    try {
      Query query = _firestore
          .collection('orders')
          .orderBy('createdAt', descending: true);

      if (limit != null) {
        query = query.limit(limit);
      }

      final snapshot = await query.get();

      return snapshot.docs
          .map((doc) => OrderModel.fromMap(doc.data() as Map<String, dynamic>, doc.id))
          .toList();
    } catch (e) {
      debugPrint('Error getting all orders: $e');
      return [];
    }
  }
}


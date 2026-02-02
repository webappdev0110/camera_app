import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../models/address_model.dart';

class AddressService extends ChangeNotifier {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Save an address for a user
  Future<String> saveAddress(AddressModel address) async {
    try {
      // If this is set as default, unset other defaults
      if (address.isDefault) {
        await _unsetOtherDefaults(address.userId);
      }

      final addressData = address.toMap();
      addressData['createdAt'] = FieldValue.serverTimestamp();

      final docRef = await _firestore
          .collection('addresses')
          .add(addressData);

      notifyListeners();
      return docRef.id;
    } catch (e) {
      debugPrint('Error saving address: $e');
      rethrow;
    }
  }

  /// Update an existing address
  Future<void> updateAddress(AddressModel address) async {
    try {
      // If this is set as default, unset other defaults
      if (address.isDefault) {
        await _unsetOtherDefaults(address.userId, excludeId: address.id);
      }

      final addressData = address.toMap();
      addressData['createdAt'] = FieldValue.serverTimestamp();

      await _firestore
          .collection('addresses')
          .doc(address.id)
          .update(addressData);

      notifyListeners();
    } catch (e) {
      debugPrint('Error updating address: $e');
      rethrow;
    }
  }

  /// Get all addresses for a user
  Future<List<AddressModel>> getUserAddresses(String userId) async {
    try {
      debugPrint('Loading addresses for user: $userId');
      
      // Try with orderBy first (requires index)
      try {
        final snapshot = await _firestore
            .collection('addresses')
            .where('userId', isEqualTo: userId)
            .orderBy('createdAt', descending: true)
            .get();

        debugPrint('Found ${snapshot.docs.length} addresses with orderBy');
        
        final addresses = snapshot.docs
            .map((doc) => AddressModel.fromMap(doc.data() as Map<String, dynamic>, doc.id))
            .toList();
        
        return addresses;
      } catch (e) {
        // If orderBy fails (missing index), try without orderBy
        debugPrint('OrderBy query failed, trying without orderBy: $e');
        final snapshot = await _firestore
            .collection('addresses')
            .where('userId', isEqualTo: userId)
            .get();

        debugPrint('Found ${snapshot.docs.length} addresses without orderBy');
        
        // Sort manually by createdAt
        final docs = snapshot.docs.toList();
        docs.sort((a, b) {
          final aTime = a.data()['createdAt'] as Timestamp?;
          final bTime = b.data()['createdAt'] as Timestamp?;
          if (aTime == null || bTime == null) return 0;
          return bTime.compareTo(aTime); // Descending (newest first)
        });

        final addresses = docs
            .map((doc) => AddressModel.fromMap(doc.data() as Map<String, dynamic>, doc.id))
            .toList();
        
        return addresses;
      }
    } catch (e) {
      debugPrint('Error getting user addresses: $e');
      return [];
    }
  }

  /// Get a specific address by ID
  Future<AddressModel?> getAddressById(String addressId) async {
    try {
      final doc = await _firestore
          .collection('addresses')
          .doc(addressId)
          .get();

      if (!doc.exists) {
        return null;
      }

      return AddressModel.fromMap(doc.data() as Map<String, dynamic>, doc.id);
    } catch (e) {
      debugPrint('Error getting address: $e');
      return null;
    }
  }

  /// Get default address for a user
  Future<AddressModel?> getDefaultAddress(String userId) async {
    try {
      final snapshot = await _firestore
          .collection('addresses')
          .where('userId', isEqualTo: userId)
          .where('isDefault', isEqualTo: true)
          .limit(1)
          .get();

      if (snapshot.docs.isEmpty) {
        return null;
      }

      return AddressModel.fromMap(
          snapshot.docs.first.data(), snapshot.docs.first.id);
    } catch (e) {
      debugPrint('Error getting default address: $e');
      return null;
    }
  }

  /// Set an address as default
  Future<void> setDefaultAddress(String userId, String addressId) async {
    try {
      await _unsetOtherDefaults(userId, excludeId: addressId);

      await _firestore
          .collection('addresses')
          .doc(addressId)
          .update({'isDefault': true});

      notifyListeners();
    } catch (e) {
      debugPrint('Error setting default address: $e');
      rethrow;
    }
  }

  /// Delete an address
  Future<void> deleteAddress(String addressId) async {
    try {
      await _firestore
          .collection('addresses')
          .doc(addressId)
          .delete();

      notifyListeners();
    } catch (e) {
      debugPrint('Error deleting address: $e');
      rethrow;
    }
  }

  /// Unset other default addresses
  Future<void> _unsetOtherDefaults(String userId, {String? excludeId}) async {
    try {
      Query query = _firestore
          .collection('addresses')
          .where('userId', isEqualTo: userId)
          .where('isDefault', isEqualTo: true);

      final snapshot = await query.get();

      final batch = _firestore.batch();
      for (var doc in snapshot.docs) {
        if (excludeId == null || doc.id != excludeId) {
          batch.update(doc.reference, {'isDefault': false});
        }
      }

      if (snapshot.docs.isNotEmpty) {
        await batch.commit();
      }
    } catch (e) {
      debugPrint('Error unsetting defaults: $e');
    }
  }
}


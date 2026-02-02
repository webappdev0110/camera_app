import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_stripe/flutter_stripe.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

class PaymentMethodService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  /// Save a payment method using SetupIntent (creates real Stripe Payment Method)
  Future<void> savePaymentMethod({
    required String cardNumber,
    required String expiryMonth,
    required String expiryYear,
    required String cvv,
    required String cardholderName,
    bool isDefault = false,
  }) async {
    try {
      final user = _auth.currentUser;
      if (user == null) throw Exception('User not authenticated');

      // Remove spaces from card number
      final cleanCardNumber = cardNumber.replaceAll(' ', '');

      debugPrint('Creating SetupIntent for saving payment method...');

      // 1. Create SetupIntent via backend
      const backendUrl = 'https://us-central1-camera-app-12a7d.cloudfunctions.net/createSetupIntent';
      
      final setupIntentResponse = await http.post(
        Uri.parse(backendUrl),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'userId': user.uid}),
      ).timeout(
        const Duration(seconds: 30),
        onTimeout: () {
          throw Exception('Request timeout. Please check your internet connection.');
        },
      );

      if (setupIntentResponse.statusCode != 200) {
        final errorBody = setupIntentResponse.body;
        debugPrint('SetupIntent creation failed: Status ${setupIntentResponse.statusCode}, Body: $errorBody');
        throw Exception('Failed to create SetupIntent. Status: ${setupIntentResponse.statusCode}');
      }

      final setupIntentData = jsonDecode(setupIntentResponse.body);
      final clientSecret = setupIntentData['clientSecret'] as String;
      final customerId = setupIntentData['customerId'] as String;

      if (clientSecret.isEmpty) {
        throw Exception('Invalid SetupIntent: missing client secret');
      }

      debugPrint('SetupIntent created. Confirming with card details...');

      // 2. Confirm SetupIntent with card details using PaymentSheet
      await Stripe.instance.initPaymentSheet(
        paymentSheetParameters: SetupPaymentSheetParameters(
          setupIntentClientSecret: clientSecret,
          merchantDisplayName: 'Syne',
        ),
      );

      await Stripe.instance.presentPaymentSheet();

      // 3. Retrieve the SetupIntent to get the Payment Method ID
      final setupIntent = await Stripe.instance.retrieveSetupIntent(clientSecret);
      final paymentMethodId = setupIntent.paymentMethodId;

      if (paymentMethodId == null) {
        throw Exception('Payment method ID not found after SetupIntent confirmation');
      }

      debugPrint('Payment method created: $paymentMethodId');

      // 4. Save to Firestore with actual Stripe Payment Method ID
      final paymentMethodData = {
        'userId': user.uid,
        'stripePaymentMethodId': paymentMethodId,
        'stripeCustomerId': customerId,
        'cardLast4': cleanCardNumber.length >= 4 
            ? cleanCardNumber.substring(cleanCardNumber.length - 4)
            : '****',
        'expiryMonth': expiryMonth,
        'expiryYear': expiryYear,
        'cardholderName': cardholderName,
        'isDefault': isDefault,
        'createdAt': FieldValue.serverTimestamp(),
      };

      final docRef = await _firestore.collection('payment_methods').add(paymentMethodData);

      debugPrint('Saved payment method to Firestore: ${docRef.id}');
      debugPrint('Payment method data: $paymentMethodData');

      // 5. If this is default, unset other defaults
      if (isDefault) {
        await _unsetOtherDefaults(user.uid, excludeId: docRef.id);
      }
    } catch (e) {
      debugPrint('Error saving payment method: $e');
      rethrow;
    }
  }

  /// Get or create Stripe Customer ID for a user
  Future<String?> _getOrCreateStripeCustomerId(String userId) async {
    try {
      final userDoc = await _firestore.collection('users').doc(userId).get();
      final userData = userDoc.data();

      // Check if customer ID already exists
      if (userData != null && userData['stripeCustomerId'] != null) {
        return userData['stripeCustomerId'] as String;
      }

      // Create customer ID via backend (you'll need to implement this)
      // For now, return null and handle it later
      // You can create a Cloud Function to create Stripe customers
      debugPrint('No Stripe Customer ID found for user: $userId');
      return null;
    } catch (e) {
      debugPrint('Error getting Stripe Customer ID: $e');
      return null;
    }
  }

  /// Get user's payment methods
  Future<List<Map<String, dynamic>>> getUserPaymentMethods() async {
    try {
      final user = _auth.currentUser;
      if (user == null) {
        debugPrint('No user authenticated');
        return [];
      }

      debugPrint('Loading payment methods for user: ${user.uid}');

      // Try with orderBy first, fallback to simple query if index is missing
      QuerySnapshot snapshot;
      try {
        snapshot = await _firestore
            .collection('payment_methods')
            .where('userId', isEqualTo: user.uid)
            .orderBy('createdAt', descending: true)
            .get();
      } catch (e) {
        debugPrint('Error with orderBy query, trying without: $e');
        // Fallback: query without orderBy (might need Firestore index)
        snapshot = await _firestore
            .collection('payment_methods')
            .where('userId', isEqualTo: user.uid)
            .get();
      }

      final methods = snapshot.docs.map((doc) {
        final data = doc.data() as Map<String, dynamic>;
        return {
          'id': doc.id,
          ...data,
        };
      }).toList();

      debugPrint('Found ${methods.length} payment methods');
      for (var method in methods) {
        debugPrint('Payment method: ${method['cardLast4']} - ${method['id']}');
      }

      return methods;
    } catch (e) {
      debugPrint('Error getting user payment methods: $e');
      return [];
    }
  }

  /// Set a payment method as default
  Future<void> setDefaultPaymentMethod(String paymentMethodId) async {
    try {
      final user = _auth.currentUser;
      if (user == null) throw Exception('User not authenticated');

      // Get the payment method document
      final doc = await _firestore
          .collection('payment_methods')
          .doc(paymentMethodId)
          .get();

      if (!doc.exists || doc.data()?['userId'] != user.uid) {
        throw Exception('Payment method not found');
      }

      // Unset other defaults
      await _unsetOtherDefaults(user.uid, excludeId: paymentMethodId);

      // Set this as default
      await _firestore
          .collection('payment_methods')
          .doc(paymentMethodId)
          .update({'isDefault': true});

      debugPrint('Set payment method as default: $paymentMethodId');
    } catch (e) {
      debugPrint('Error setting default payment method: $e');
      rethrow;
    }
  }

  /// Delete a payment method
  Future<void> deletePaymentMethod(String paymentMethodId) async {
    try {
      final user = _auth.currentUser;
      if (user == null) throw Exception('User not authenticated');

      // Get the payment method document
      final doc = await _firestore
          .collection('payment_methods')
          .doc(paymentMethodId)
          .get();

      if (!doc.exists || doc.data()?['userId'] != user.uid) {
        throw Exception('Payment method not found');
      }

      final stripePaymentMethodId = doc.data()?['stripePaymentMethodId'] as String?;
      
      // Note: Detaching from Stripe customer requires a backend endpoint
      // For now, we'll just delete from Firestore
      // You should implement a Cloud Function to detach the payment method from Stripe
      if (stripePaymentMethodId != null) {
        debugPrint('Payment method should be detached from Stripe: $stripePaymentMethodId');
        // TODO: Call backend endpoint to detach payment method
      }

      // Delete from Firestore
      await _firestore.collection('payment_methods').doc(paymentMethodId).delete();

      debugPrint('Deleted payment method: $paymentMethodId');
    } catch (e) {
      debugPrint('Error deleting payment method: $e');
      rethrow;
    }
  }

  /// Unset other default payment methods
  Future<void> _unsetOtherDefaults(String userId, {String? excludeId}) async {
    try {
      QuerySnapshot snapshot;
      
      if (excludeId != null) {
        snapshot = await _firestore
            .collection('payment_methods')
            .where('userId', isEqualTo: userId)
            .where('isDefault', isEqualTo: true)
            .get();
      } else {
        snapshot = await _firestore
            .collection('payment_methods')
            .where('userId', isEqualTo: userId)
            .where('isDefault', isEqualTo: true)
            .get();
      }

      final batch = _firestore.batch();
      for (var doc in snapshot.docs) {
        if (excludeId == null || doc.id != excludeId) {
          batch.update(doc.reference, {'isDefault': false});
        }
      }
      await batch.commit();
    } catch (e) {
      debugPrint('Error unsetting other defaults: $e');
      rethrow;
    }
  }
}


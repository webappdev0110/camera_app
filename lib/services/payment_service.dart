import 'package:flutter/foundation.dart';
import 'dart:io' show Platform;
import 'package:flutter_stripe/flutter_stripe.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

/// Payment Service for Stripe and Apple Pay
/// 
/// NOTE: You need to set up a backend server to handle payment intents securely.
/// This service provides the client-side integration.
/// 
/// For production, you'll need:
/// 1. A backend API endpoint to create payment intents
/// 2. Stripe publishable key in your app
/// 3. Apple Pay merchant ID configured
class PaymentService extends ChangeNotifier {
  bool _isInitialized = false;
  bool _isProcessing = false;

  bool get isInitialized => _isInitialized;
  bool get isProcessing => _isProcessing;

  /// Initialize Stripe with publishable key
  /// Note: Publishable key should be set globally in main.dart
  /// This method just marks the service as initialized
  Future<void> initialize([String? publishableKey]) async {
    try {
      // If publishable key provided, set it (otherwise use global one from main.dart)
      if (publishableKey != null) {
        Stripe.publishableKey = publishableKey;
        await Stripe.instance.applySettings();
      }
      _isInitialized = true;
      notifyListeners();
    } catch (e) {
      debugPrint('Error initializing Stripe: $e');
      rethrow;
    }
  }

  /// Create payment intent on backend (you need to implement this endpoint)
  /// This is a placeholder - replace with your actual backend URL
  Future<Map<String, dynamic>> _createPaymentIntent({
    required int amount,
    required String currency,
  }) async {
    const backendUrl = 'https://us-central1-camera-app-12a7d.cloudfunctions.net/createPaymentIntent';
    
    try {
      final response = await http.post(
        Uri.parse(backendUrl),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'amount': amount,
          'currency': currency,
        }),
      ).timeout(
        const Duration(seconds: 30),
        onTimeout: () {
          throw Exception('Request timeout. Please check your internet connection.');
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['clientSecret'] == null) {
          throw Exception('Invalid response from server: missing client secret');
        }
        return data;
      } else {
        final errorBody = response.body;
        debugPrint('Payment intent creation failed: Status ${response.statusCode}, Body: $errorBody');
        throw Exception('Failed to create payment intent. Status: ${response.statusCode}');
      }
    } on http.ClientException catch (e) {
      debugPrint('Network error creating payment intent: $e');
      throw Exception('Network error. Please check your internet connection.');
    } catch (e) {
      debugPrint('Error creating payment intent: $e');
      rethrow;
    }
  }

  /// Process payment with Stripe using PaymentSheet or saved payment method
  Future<bool> processPayment({
    required int amount, // in cents
    required String currency,
    String? paymentMethodId, // Optional: Use saved payment method
    String? customerId, // Required if using saved payment method
    String? merchantIdentifier, // Optional: For Apple Pay
  }) async {
    if (!_isInitialized) {
      throw Exception('Payment service not initialized');
    }

    try {
      _isProcessing = true;
      notifyListeners();

      // If using saved payment method, use different flow
      if (paymentMethodId != null && customerId != null) {
        return await _processPaymentWithSavedMethod(
          amount: amount,
          currency: currency,
          paymentMethodId: paymentMethodId,
          customerId: customerId,
        );
      }

      // Step 1: Create payment intent via backend
      final paymentIntent = await _createPaymentIntent(
        amount: amount,
        currency: currency,
      );

      final clientSecret = paymentIntent['clientSecret'] as String;
      if (clientSecret.isEmpty) {
        throw Exception('Invalid payment intent: missing client secret');
      }

      // Step 2: Initialize PaymentSheet
      // Note: merchantIdentifier should be configured in Xcode/Info.plist
      // PaymentSheetApplePay doesn't accept merchantIdentifier parameter in this version
      await Stripe.instance.initPaymentSheet(
        paymentSheetParameters: SetupPaymentSheetParameters(
          paymentIntentClientSecret: clientSecret,
          merchantDisplayName: 'Syne',
          applePay: const PaymentSheetApplePay(
            merchantCountryCode: 'US',
          ),
          googlePay: const PaymentSheetGooglePay(
            merchantCountryCode: 'US',
            testEnv: false, // Set to true for testing
          ),
        ),
      );

      // Step 3: Present PaymentSheet to user
      await Stripe.instance.presentPaymentSheet();

      // Step 4: Payment successful
      _isProcessing = false;
      notifyListeners();
      return true;
    } on StripeException catch (e) {
      debugPrint('Stripe payment error: ${e.error.message}');
      _isProcessing = false;
      notifyListeners();
      // Re-throw with user-friendly message
      throw Exception(e.error.message ?? 'Payment was cancelled or failed. Please try again.');
    } catch (e) {
      debugPrint('Payment error: $e');
      _isProcessing = false;
      notifyListeners();
      // Re-throw to let the UI handle the error message
      rethrow;
    }
  }

  /// Process payment with Apple Pay
  /// Note: Uses PaymentSheet which supports Apple Pay automatically on iOS
  Future<bool> processApplePay({
    required int amount,
    required String currency,
    required String merchantIdentifier,
  }) async {
    // PaymentSheet automatically handles Apple Pay on iOS
    // Pass merchantIdentifier to the payment flow
    return await processPayment(
      amount: amount,
      currency: currency,
      merchantIdentifier: merchantIdentifier,
    );
  }

  /// Check if Apple Pay is available
  /// PaymentSheet automatically shows Apple Pay option when available on iOS
  Future<bool> isApplePayAvailable() async {
    try {
      // Check if running on iOS
      if (!Platform.isIOS) {
        return false;
      }
      
      // Try to check Apple Pay availability using Stripe
      // Note: Stripe's PaymentSheet will automatically show Apple Pay if available
      // We can't directly check Apple Pay availability without initializing a payment sheet,
      // so we'll return true for iOS devices and let PaymentSheet handle the actual check
      // The PaymentSheet will only show Apple Pay if:
      // 1. Device supports Apple Pay
      // 2. User has Apple Pay configured
      // 3. Merchant ID is properly configured
      return true; // Return true for iOS - PaymentSheet will handle the actual availability
    } catch (e) {
      debugPrint('Error checking Apple Pay availability: $e');
      return false;
    }
  }

  /// Process payment using a saved payment method
  Future<bool> _processPaymentWithSavedMethod({
    required int amount,
    required String currency,
    required String paymentMethodId,
    required String customerId,
  }) async {
    try {
      const backendUrl = 'https://createpaymentintentwithmethod-x6c6qddhla-uc.a.run.app';
      
      final response = await http.post(
        Uri.parse(backendUrl),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'amount': amount,
          'currency': currency,
          'paymentMethodId': paymentMethodId,
          'customerId': customerId,
        }),
      ).timeout(
        const Duration(seconds: 30),
        onTimeout: () {
          throw Exception('Request timeout. Please check your internet connection.');
        },
      );

      if (response.statusCode != 200) {
        final errorBody = response.body;
        debugPrint('Payment with saved method failed: Status ${response.statusCode}, Body: $errorBody');
        throw Exception('Failed to process payment. Status: ${response.statusCode}');
      }

      final data = jsonDecode(response.body);
      final clientSecret = data['clientSecret'] as String;
      final status = data['status'] as String?;
      final requiresAction = data['requiresAction'] as bool? ?? false;

      if (clientSecret.isEmpty) {
        throw Exception('Invalid payment intent: missing client secret');
      }

      // If payment requires 3D Secure authentication, handle it
      if (requiresAction || status == 'requires_action') {
        debugPrint('Payment requires 3D Secure authentication');
        
        // Handle 3D Secure authentication
        final paymentIntent = await Stripe.instance.handleNextAction(clientSecret);
        
        // Check status - handleNextAction returns a PaymentIntent with status property
        // Status is typically a string like 'succeeded', 'requires_action', etc.
        final paymentStatus = paymentIntent.status.toString();
        
        if (paymentStatus.toLowerCase() == 'succeeded') {
          // Payment successful after 3D Secure
          _isProcessing = false;
          notifyListeners();
          return true;
        } else if (paymentStatus.toLowerCase() == 'requires_action') {
          // Still requires action - this shouldn't happen, but handle it
          throw Exception('Payment requires additional authentication. Please try again.');
        } else {
          throw Exception('Payment failed: $paymentStatus');
        }
      }

      // Payment confirmed successfully without 3D Secure!
      // No PaymentSheet needed - payment is already done on the backend
      if (status == 'succeeded') {
        debugPrint('Payment successful without 3D Secure');
        _isProcessing = false;
        notifyListeners();
        return true;
      }

      // If we get here, something unexpected happened
      throw Exception('Unexpected payment status: $status');
    } catch (e) {
      debugPrint('Error processing payment with saved method: $e');
      _isProcessing = false;
      notifyListeners();
      rethrow;
    }
  }
}


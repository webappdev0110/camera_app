import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../models/roll_model.dart';
import '../../services/payment_service.dart';
import '../../services/roll_service.dart';
import '../../services/auth_service.dart';
import '../../services/payment_method_service.dart';

class ReviewOrderScreen extends StatefulWidget {
  const ReviewOrderScreen({super.key});

  @override
  State<ReviewOrderScreen> createState() => _ReviewOrderScreenState();
}

class _ReviewOrderScreenState extends State<ReviewOrderScreen> {
  String _selectedPaymentMethod = 'card';
  bool _testMode = false; // Test mode bypasses payment
  List<Map<String, dynamic>> _savedPaymentMethods = [];
  bool _isLoadingPaymentMethods = false;
  String? _selectedSavedPaymentMethodId;
  String? _selectedCustomerId;

  @override
  void initState() {
    super.initState();
    _loadSavedPaymentMethods();
  }

  Future<void> _loadSavedPaymentMethods() async {
    setState(() => _isLoadingPaymentMethods = true);
    try {
      final paymentMethodService = PaymentMethodService();
      final methods = await paymentMethodService.getUserPaymentMethods();
      if (mounted) {
        setState(() {
          _savedPaymentMethods = methods;
          // Auto-select default payment method if available
          if (methods.isNotEmpty) {
            final defaultMethod = methods.firstWhere(
              (m) => m['isDefault'] == true,
              orElse: () => methods.first,
            );
            if (defaultMethod.isNotEmpty) {
              _selectedSavedPaymentMethodId = defaultMethod['stripePaymentMethodId'] as String?;
              _selectedCustomerId = defaultMethod['stripeCustomerId'] as String?;
              if (_selectedSavedPaymentMethodId != null) {
                _selectedPaymentMethod = 'saved';
              }
            }
          }
          _isLoadingPaymentMethods = false;
        });
      }
    } catch (e) {
      debugPrint('Error loading payment methods: $e');
      if (mounted) {
        setState(() => _isLoadingPaymentMethods = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = GoRouterState.of(context);
    final extra = state.extra as Map<String, dynamic>?;
    final photoCount = extra?['photoCount'] ?? 20;
    final price = extra?['price'] ?? 15.0;
    final photoMode = extra?['photoMode'] as PhotoMode? ?? PhotoMode.color;
    final filterType = extra?['filterType'] as FilterType? ?? FilterType.standard;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Review Your Order'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Order Summary
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Order Summary',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                      const SizedBox(height: 20),
                      _OrderItem(
                        icon: Icons.camera_roll,
                        label: 'Number of Photos',
                        value: '$photoCount Photos',
                      ),
                      const SizedBox(height: 16),
                      _OrderItem(
                        icon: Icons.palette,
                        label: 'Selected Style',
                        value: photoMode == PhotoMode.color ? 'Color' : 'Black & White',
                      ),
                      const SizedBox(height: 16),
                      _OrderItem(
                        icon: Icons.auto_awesome,
                        label: 'Applied Filter',
                        value: filterType == FilterType.standard ? 'Standard' : 'Vintage',
                      ),
                      const Divider(height: 32),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Total',
                            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                          ),
                          Text(
                            '\$${price.toStringAsFixed(2)}',
                            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: Theme.of(context).colorScheme.primary,
                                ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              // Payment Method
              Text(
                'Choose Your Payment Method',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 16),
              // Saved Payment Methods
              if (_isLoadingPaymentMethods)
                const Center(child: CircularProgressIndicator())
              else if (_savedPaymentMethods.isNotEmpty) ...[
                ..._savedPaymentMethods.map((method) {
                  final cardLast4 = method['cardLast4'] ?? '****';
                  final expiryMonth = method['expiryMonth'] ?? '12';
                  final expiryYear = method['expiryYear'] ?? '26';
                  final isDefault = method['isDefault'] == true;
                  final paymentMethodId = method['stripePaymentMethodId'] as String?;
                  final customerId = method['stripeCustomerId'] as String?;
                  
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _PaymentMethodCard(
                      method: 'saved',
                      title: '**** $cardLast4',
                      subtitle: 'Expires $expiryMonth/$expiryYear${isDefault ? ' (Default)' : ''}',
                      icon: Icons.credit_card,
                      isSelected: _selectedPaymentMethod == 'saved' && 
                                  _selectedSavedPaymentMethodId == paymentMethodId,
                      onTap: () {
                        setState(() {
                          _selectedPaymentMethod = 'saved';
                          _selectedSavedPaymentMethodId = paymentMethodId;
                          _selectedCustomerId = customerId;
                        });
                      },
                    ),
                  );
                }),
                const SizedBox(height: 8),
                const Divider(),
                const SizedBox(height: 8),
              ],
              // New Card Option
              _PaymentMethodCard(
                method: 'card',
                title: 'Pay with New Card',
                icon: Icons.credit_card,
                isSelected: _selectedPaymentMethod == 'card',
                onTap: () {
                  setState(() {
                    _selectedPaymentMethod = 'card';
                    _selectedSavedPaymentMethodId = null;
                    _selectedCustomerId = null;
                  });
                },
              ),
              const SizedBox(height: 12),
              _PaymentMethodCard(
                method: 'apple',
                title: 'Apple Pay',
                icon: Icons.apple,
                isSelected: _selectedPaymentMethod == 'apple',
                onTap: () {
                  setState(() {
                    _selectedPaymentMethod = 'apple';
                  });
                },
              ),
              const SizedBox(height: 12),
              _PaymentMethodCard(
                method: 'google',
                title: 'Google Pay',
                icon: Icons.account_balance_wallet,
                isSelected: _selectedPaymentMethod == 'google',
                onTap: () {
                  setState(() {
                    _selectedPaymentMethod = 'google';
                  });
                },
              ),
              // Test Mode Toggle (Admin Only)
              Builder(
                builder: (context) {
                  final authService = Provider.of<AuthService>(context);
                  if (authService.user?.isAdmin == true) {
                    return Column(
                      children: [
                        const SizedBox(height: 16),
                        Card(
                          color: Colors.orange[50],
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Row(
                              children: [
                                const Icon(Icons.bug_report, color: Colors.orange),
                                const SizedBox(width: 12),
                                const Expanded(
                                  child: Text(
                                    'Test Mode (Admin Only)',
                                    style: TextStyle(fontWeight: FontWeight.bold),
                                  ),
                                ),
                                Switch(
                                  value: _testMode,
                                  onChanged: (value) {
                                    setState(() => _testMode = value);
                                  },
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (_testMode)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              '⚠️ Payment will be bypassed - Roll will be created for free',
                              style: TextStyle(
                                color: Colors.orange[700],
                                fontSize: 12,
                              ),
                            ),
                          ),
                      ],
                    );
                  }
                  return const SizedBox.shrink();
                },
              ),
              const SizedBox(height: 32),
              ElevatedButton(
                onPressed: () async {
                  // Check for active roll BEFORE payment
                  await _checkAndWarnAboutActiveRoll(context, price, photoCount, photoMode, filterType);
                },
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Builder(
                  builder: (context) {
                    final authService = Provider.of<AuthService>(context);
                    final isTestMode = _testMode && authService.user?.isAdmin == true;
                    return Text(isTestMode
                        ? 'Create Free Roll (Test Mode)'
                        : 'Confirm & Submit Order');
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Check for active roll and show warning BEFORE payment
  Future<void> _checkAndWarnAboutActiveRoll(
    BuildContext context,
    double price,
    int photoCount,
    PhotoMode photoMode,
    FilterType filterType,
  ) async {
    final rollService = Provider.of<RollService>(context, listen: false);
    final authService = Provider.of<AuthService>(context, listen: false);
    
    final user = authService.user;
    if (user == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please log in to continue')),
        );
      }
      return;
    }

    // Check if there's an existing active roll
    final existingRoll = await rollService.getActiveRoll(user.uid);
    
    if (existingRoll != null && existingRoll.photoPaths.isNotEmpty) {
      // Show warning dialog BEFORE payment
      final shouldProceed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Active Roll Found'),
          content: Text(
            'You have an active roll with ${existingRoll.photoPaths.length}/${existingRoll.photoCount} photos.\n\n'
            'Creating a new roll will expire your current roll. You can still view the photos later in "My Images" → "Expired Rolls", but you won\'t be able to add more photos to it.\n\n'
            'Do you want to continue with the purchase?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Continue Purchase'),
            ),
          ],
        ),
      );

      if (shouldProceed != true) {
        // User cancelled - don't proceed with payment
        return;
      }
    }

    // Proceed with payment
    await _processPayment(context, price, photoCount, photoMode, filterType);
  }

  Future<void> _processPayment(
    BuildContext context,
    double price,
    int photoCount,
    PhotoMode photoMode,
    FilterType filterType,
  ) async {
    // Show loading dialog
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(
        child: CircularProgressIndicator(),
      ),
    );

    try {
      final paymentService = Provider.of<PaymentService>(context, listen: false);
      final rollService = Provider.of<RollService>(context, listen: false);
      final authService = Provider.of<AuthService>(context, listen: false);
      
      final user = authService.user;
      if (user == null) {
        Navigator.of(context).pop(); // Close loading
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Please log in to continue')),
          );
        }
        return;
      }

      // TEST MODE: Skip payment for admins
      bool paymentSuccess = false;
      String? errorMessage;
      
      if (_testMode && user.isAdmin) {
        // Skip payment in test mode
        paymentSuccess = true;
        debugPrint('TEST MODE: Payment bypassed for admin user');
      } else {
        // Check email verification (optional enforcement - can be enabled/disabled)
        final authService = Provider.of<AuthService>(context, listen: false);
        const enforceEmailVerification = false; // Set to true to require verification for purchases
        
        if (enforceEmailVerification && authService.requiresEmailVerification(enforceVerification: true)) {
          Navigator.of(context).pop(); // Close loading
          if (mounted) {
            showDialog(
              context: context,
              builder: (context) => AlertDialog(
                title: const Text('Email Verification Required'),
                content: const Text(
                  'Please verify your email address before making a purchase. '
                  'Check your inbox for the verification link.',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cancel'),
                  ),
                  TextButton(
                    onPressed: () {
                      Navigator.pop(context);
                      context.push('/profile');
                    },
                    child: const Text('Go to Profile'),
                  ),
                ],
              ),
            );
          }
          return;
        }
        
        // Convert price to cents
        final amountInCents = (price * 100).toInt();

        // Process payment based on selected method
        try {
          if (_selectedPaymentMethod == 'apple') {
          // Check if Apple Pay is available
          final isAvailable = await paymentService.isApplePayAvailable();
          if (!isAvailable) {
            Navigator.of(context).pop(); // Close loading
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Apple Pay is not available on this device')),
              );
            }
            return;
          }
          
          paymentSuccess = await paymentService.processApplePay(
            amount: amountInCents,
            currency: 'usd',
            merchantIdentifier: 'merchant.com.alessandro.cameraapp', // TODO: Replace with your merchant ID
          );
        } else if (_selectedPaymentMethod == 'google') {
          // Google Pay implementation (similar to Apple Pay)
          // For now, use card payment
          paymentSuccess = await paymentService.processPayment(
            amount: amountInCents,
            currency: 'usd',
          );
        } else if (_selectedPaymentMethod == 'saved' && 
                   _selectedSavedPaymentMethodId != null && 
                   _selectedCustomerId != null) {
          // Use saved payment method
          paymentSuccess = await paymentService.processPayment(
            amount: amountInCents,
            currency: 'usd',
            paymentMethodId: _selectedSavedPaymentMethodId,
            customerId: _selectedCustomerId,
          );
        } else {
          // Card payment (new card via PaymentSheet)
          paymentSuccess = await paymentService.processPayment(
            amount: amountInCents,
            currency: 'usd',
          );
        }
        } catch (e) {
          // Payment service throws exceptions for errors
          errorMessage = e.toString().replaceAll('Exception: ', '');
          paymentSuccess = false;
        }
      }

      Navigator.of(context).pop(); // Close loading dialog

      if (paymentSuccess) {
        // Create roll after successful payment (will automatically expire existing roll)
        // Warning was already shown before payment, so proceed directly
        await rollService.createRoll(
          userId: user.uid,
          photoMode: photoMode,
          filterType: filterType,
          photoCount: photoCount,
          expireExistingRoll: true, // Automatically expire existing roll
        );

        // Show success dialog
        if (mounted) {
          showDialog(
            context: context,
            barrierDismissible: false,
            builder: (context) => AlertDialog(
              title: const Text('Payment Successful!'),
              content: const Text('Your roll has been purchased and is ready to use.'),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.of(context).pop();
                    context.go('/home');
                  },
                  child: const Text('Continue'),
                ),
              ],
            ),
          );
        }
      } else {
        // Show error with specific message if available
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(errorMessage ?? 'Payment failed. Please try again.'),
              backgroundColor: Colors.red,
              duration: const Duration(seconds: 4),
            ),
          );
        }
      }
    } catch (e) {
      Navigator.of(context).pop(); // Close loading dialog
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }
}

class _OrderItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _OrderItem({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 20, color: Colors.grey[600]),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            label,
            style: TextStyle(color: Colors.grey[600]),
          ),
        ),
        Text(
          value,
          style: const TextStyle(fontWeight: FontWeight.w500),
        ),
      ],
    );
  }
}

class _PaymentMethodCard extends StatelessWidget {
  final String method;
  final String title;
  final String? subtitle;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;

  const _PaymentMethodCard({
    required this.method,
    required this.title,
    this.subtitle,
    required this.icon,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          border: Border.all(
            color: isSelected
                ? Theme.of(context).colorScheme.primary
                : Colors.grey[300]!,
            width: isSelected ? 2 : 1,
          ),
          borderRadius: BorderRadius.circular(12),
          color: isSelected
              ? Theme.of(context).colorScheme.primary.withOpacity(0.05)
              : Colors.white,
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 24,
              color: isSelected
                  ? Theme.of(context).colorScheme.primary
                  : Colors.grey[600],
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontWeight: FontWeight.w500,
                      color: isSelected
                          ? Theme.of(context).colorScheme.primary
                          : Colors.black,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      subtitle!,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey[600],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (isSelected)
              Icon(
                Icons.check_circle,
                color: Theme.of(context).colorScheme.primary,
              ),
          ],
        ),
      ),
    );
  }
}


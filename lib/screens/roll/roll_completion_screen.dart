import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../models/roll_model.dart';
import '../../services/roll_service.dart';
import '../../services/auth_service.dart';
import '../../services/address_service.dart';
import '../../services/order_service.dart';
import '../../services/print_lab_service.dart';
import '../../models/order_model.dart';
import '../../models/address_model.dart';
import '../address/address_selection_screen.dart';

class RollCompletionScreen extends StatefulWidget {
  final String rollId;

  const RollCompletionScreen({super.key, required this.rollId});

  @override
  State<RollCompletionScreen> createState() => _RollCompletionScreenState();
}

class _RollCompletionScreenState extends State<RollCompletionScreen> {
  RollModel? _roll;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadRoll();
  }

  Future<void> _loadRoll() async {
    try {
      final rollService = Provider.of<RollService>(context, listen: false);
      final roll = await rollService.getRollById(widget.rollId);

      if (mounted) {
        setState(() {
          _roll = roll;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading roll: ${e.toString()}')),
        );
      }
    }
  }

  Future<void> _selectAddresses() async {
    if (_roll == null) return;

    final selectedAddressIds = await context.push<List<String>>(
      '/address/select',
      extra: {'rollId': _roll!.id},
    );

    if (selectedAddressIds != null && selectedAddressIds.isNotEmpty) {
      await _createOrder(selectedAddressIds);
    }
  }

  Future<void> _createOrder(List<String> addressIds) async {
    if (_roll == null) return;

    try {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(child: CircularProgressIndicator()),
      );

      final authService = Provider.of<AuthService>(context, listen: false);
      final orderService = Provider.of<OrderService>(context, listen: false);
      final addressService = Provider.of<AddressService>(context, listen: false);
      final printLabService = PrintLabService();
      
      // Check authentication first
      final user = authService.user;
      if (user == null || !authService.isAuthenticated) {
        if (mounted) {
          Navigator.pop(context);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Please log in to create an order'),
              backgroundColor: Colors.red,
            ),
          );
          context.go('/auth/login');
        }
        return;
      }

      // Get addresses
      final addresses = <AddressModel>[];
      for (final addressId in addressIds) {
        final address = await addressService.getAddressById(addressId);
        if (address != null) {
          addresses.add(address);
        }
      }

      if (addresses.isEmpty) {
        throw Exception('No valid addresses selected');
      }

      // Create order
      final order = await orderService.createOrder(
        userId: user.uid,
        rollId: _roll!.id,
        addressIds: addressIds,
        photoMode: _roll!.photoMode.toString().split('.').last,
        filterType: _roll!.filterType.toString().split('.').last,
        photoCount: _roll!.photoPaths.length,
      );

      // Generate ZIP and CSV
      final files = await printLabService.generateOrderFiles(
        order: order,
        addresses: addresses,
        photoPaths: _roll!.photoPaths,
      );

      // Update order with file URLs
      await orderService.updateFileUrls(order.id, files['zipUrl']!, files['csvContent']!);

      // Update order status to processing
      await orderService.updateOrderStatus(order.id, OrderStatus.processing);

      // Mark roll as completed since order has been created
      final rollService = Provider.of<RollService>(context, listen: false);
      await rollService.completeRoll(_roll!.id);
      debugPrint('Roll ${_roll!.id} marked as completed after order creation');

      if (mounted) {
        Navigator.pop(context); // Close loading dialog

        // Show success and navigate to order detail
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Order created successfully!'),
            backgroundColor: Colors.green,
          ),
        );

        context.go('/orders/${order.id}');
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context); // Close loading dialog
        
        String errorMessage = 'Error creating order';
        if (e.toString().contains('permission-denied') || 
            e.toString().contains('unauthenticated') ||
            e.toString().contains('unauthorized')) {
          errorMessage = 'Authentication error. Please log out and log back in, then try again.';
        } else if (e.toString().contains('Storage permission')) {
          errorMessage = 'Storage permission error. Please check Firebase Storage rules.';
        } else {
          errorMessage = 'Error creating order: ${e.toString()}';
        }
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(errorMessage),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 5),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (_roll == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Roll Complete')),
        body: const Center(child: Text('Roll not found')),
      );
    }

    return Scaffold(
      backgroundColor: Colors.grey[50],
      body: SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const SizedBox(height: 60),
                // Success Icon with Animation
                Container(
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(
                    color: Colors.green.withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.check_circle,
                    size: 80,
                    color: Colors.green,
                  ),
                ),
                const SizedBox(height: 32),
                // Title
                const Text(
                  'Roll Completed! 🎉',
                  style: TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 16),
                // Description
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.05),
                        blurRadius: 10,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      Text(
                        'Your ${_roll!.photoPaths.length} photos are ready to be developed!',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 18,
                          color: Colors.black87,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Choose a delivery address and we\'ll send your prints to you.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey[600],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 48),
                // Action Button
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _selectAddresses,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF007AFF),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 18),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 2,
                    ),
                    child: const Text(
                      'Choose Delivery Address',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                TextButton(
                  onPressed: () => context.go('/home'),
                  child: const Text(
                    'Continue Later',
                    style: TextStyle(
                      fontSize: 16,
                      color: Colors.grey,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}


import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../models/address_model.dart';
import '../../services/address_service.dart';
import '../../services/auth_service.dart';
import 'address_input_screen.dart';

class AddressSelectionScreen extends StatefulWidget {
  final String rollId;
  final Function(List<String> selectedAddressIds) onAddressesSelected;

  const AddressSelectionScreen({
    super.key,
    required this.rollId,
    required this.onAddressesSelected,
  });

  @override
  State<AddressSelectionScreen> createState() => _AddressSelectionScreenState();
}

class _AddressSelectionScreenState extends State<AddressSelectionScreen> {
  List<AddressModel> _addresses = [];
  List<String> _selectedAddressIds = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadAddresses();
  }

  // Reload addresses when screen becomes visible again
  void _refreshAddresses() {
    setState(() => _isLoading = true);
    _loadAddresses();
  }

  Future<void> _loadAddresses() async {
    try {
      final authService = Provider.of<AuthService>(context, listen: false);
      final addressService = Provider.of<AddressService>(context, listen: false);
      final user = authService.user;

      if (user == null) {
        if (mounted) {
          context.go('/auth/login');
        }
        return;
      }

      final addresses = await addressService.getUserAddresses(user.uid);
      if (mounted) {
        setState(() {
          _addresses = addresses;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading addresses: ${e.toString()}')),
        );
      }
    }
  }

  void _toggleAddress(String addressId) {
    setState(() {
      if (_selectedAddressIds.contains(addressId)) {
        _selectedAddressIds.remove(addressId);
      } else {
        if (_selectedAddressIds.length < 2) {
          _selectedAddressIds.add(addressId);
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('You can select up to 2 addresses'),
              backgroundColor: Colors.orange,
            ),
          );
        }
      }
    });
  }

  void _confirmSelection() {
    if (_selectedAddressIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select at least one address'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    widget.onAddressesSelected(_selectedAddressIds);
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Select Delivery Address'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadAddresses,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      'Select 1-2 addresses for delivery',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  Expanded(
                    child: _addresses.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.location_off, size: 64, color: Colors.grey),
                              const SizedBox(height: 16),
                              const Text('No saved addresses'),
                              const SizedBox(height: 8),
                              ElevatedButton.icon(
                                onPressed: () async {
                                  final result = await Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) => const AddressInputScreen(),
                                    ),
                                  );
                                  // Refresh addresses after returning
                                  _refreshAddresses();
                                },
                                icon: const Icon(Icons.add),
                                label: const Text('Add Address'),
                              ),
                            ],
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.all(16),
                          itemCount: _addresses.length + 1,
                          itemBuilder: (context, index) {
                            if (index == _addresses.length) {
                              return Padding(
                                padding: const EdgeInsets.only(top: 16),
                                child: OutlinedButton.icon(
                                  onPressed: () async {
                                    final result = await Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) => const AddressInputScreen(),
                                      ),
                                    );
                                    // Refresh addresses after returning
                                    _refreshAddresses();
                                  },
                                  icon: const Icon(Icons.add),
                                  label: const Text('Add New Address'),
                                ),
                              );
                            }

                            final address = _addresses[index];
                            final isSelected = _selectedAddressIds.contains(address.id);

                            return Card(
                              margin: const EdgeInsets.only(bottom: 12),
                              child: InkWell(
                                onTap: () => _toggleAddress(address.id),
                                child: Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Row(
                                    children: [
                                      Radio<String>(
                                        value: address.id,
                                        groupValue: isSelected ? address.id : null,
                                        onChanged: (_) => _toggleAddress(address.id),
                                      ),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                if (address.label != null)
                                                  Text(
                                                    address.label!,
                                                    style: const TextStyle(
                                                      fontWeight: FontWeight.bold,
                                                      fontSize: 16,
                                                    ),
                                                  ),
                                                if (address.isDefault) ...[
                                                  const SizedBox(width: 8),
                                                  Container(
                                                    padding: const EdgeInsets.symmetric(
                                                        horizontal: 8, vertical: 4),
                                                    decoration: BoxDecoration(
                                                      color: Colors.green,
                                                      borderRadius: BorderRadius.circular(12),
                                                    ),
                                                    child: const Text(
                                                      'Default',
                                                      style: TextStyle(
                                                        color: Colors.white,
                                                        fontSize: 12,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ],
                                            ),
                                            const SizedBox(height: 8),
                                            Text('${address.firstName} ${address.lastName}'),
                                            Text(address.addressLine1),
                                            if (address.addressLine2 != null)
                                              Text(address.addressLine2!),
                                            Text('${address.townCity}, ${address.county}'),
                                            Text(address.postcode),
                                            Text(address.country),
                                            Text(address.phoneNumber),
                                          ],
                                        ),
                                      ),
                                      IconButton(
                                        icon: const Icon(Icons.edit_outlined),
                                        onPressed: () async {
                                          final result = await Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (context) => AddressInputScreen(existingAddress: address),
                                            ),
                                          );
                                          // Refresh addresses after returning
                                          _refreshAddresses();
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                ),
                if (_addresses.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.05),
                          blurRadius: 10,
                          offset: const Offset(0, -2),
                        ),
                      ],
                    ),
                    child: SafeArea(
                      child: ElevatedButton(
                        onPressed: _selectedAddressIds.isEmpty ? null : _confirmSelection,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _selectedAddressIds.isEmpty 
                              ? Colors.grey[300] 
                              : const Color(0xFF007AFF),
                          foregroundColor: _selectedAddressIds.isEmpty 
                              ? Colors.grey[600] 
                              : Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 18),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          elevation: 0,
                        ),
                        child: Text(
                          _selectedAddressIds.isEmpty
                              ? 'Select at least 1 address'
                              : 'Confirm ${_selectedAddressIds.length} Address${_selectedAddressIds.length > 1 ? 'es' : ''}',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            ),
    );
  }
}


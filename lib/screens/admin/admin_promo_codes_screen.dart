import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../services/admin_service.dart';
import '../../models/promo_code_model.dart';

class AdminPromoCodesScreen extends StatefulWidget {
  const AdminPromoCodesScreen({super.key});

  @override
  State<AdminPromoCodesScreen> createState() => _AdminPromoCodesScreenState();
}

class _AdminPromoCodesScreenState extends State<AdminPromoCodesScreen> {
  final AdminService _adminService = AdminService();
  bool _isLoading = true;
  List<PromoCode> _promoCodes = [];

  @override
  void initState() {
    super.initState();
    _loadPromoCodes();
  }

  Future<void> _loadPromoCodes() async {
    setState(() => _isLoading = true);
    try {
      final codes = await _adminService.getPromoCodes();
      if (mounted) {
        setState(() {
          _promoCodes = codes;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading promo codes: $e')),
        );
      }
    }
  }

  Future<void> _openEditDialog([PromoCode? promo]) async {
    final codeController = TextEditingController(text: promo?.code ?? '');
    final discountController =
        TextEditingController(text: promo?.discountPercent.toString() ?? '10');
    final maxUsesController =
        TextEditingController(text: promo?.maxUses?.toString() ?? '');
    bool isActive = promo?.isActive ?? true;

    final formKey = GlobalKey<FormState>();

    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(promo == null ? 'Create Promo Code' : 'Edit Promo Code'),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: codeController,
                  decoration: const InputDecoration(
                    labelText: 'Code',
                    hintText: 'e.g. WELCOME10',
                  ),
                  textCapitalization: TextCapitalization.characters,
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Please enter a code';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: discountController,
                  decoration: const InputDecoration(
                    labelText: 'Discount (%)',
                    hintText: 'e.g. 10',
                  ),
                  keyboardType: TextInputType.number,
                  validator: (value) {
                    final v = double.tryParse(value ?? '');
                    if (v == null || v <= 0 || v > 100) {
                      return 'Enter a value between 1 and 100';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: maxUsesController,
                  decoration: const InputDecoration(
                    labelText: 'Max Uses (optional)',
                    hintText: 'Leave empty for unlimited',
                  ),
                  keyboardType: TextInputType.number,
                ),
                const SizedBox(height: 12),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Active'),
                  value: isActive,
                  onChanged: (v) => setState(() => isActive = v),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;

              final code = codeController.text.trim().toUpperCase();
              final discount = double.parse(discountController.text.trim());
              final maxUses = maxUsesController.text.trim().isEmpty
                  ? null
                  : int.tryParse(maxUsesController.text.trim());

              final newPromo = PromoCode(
                id: promo?.id ?? '',
                code: code,
                discountPercent: discount,
                maxUses: maxUses,
                usedCount: promo?.usedCount ?? 0,
                isActive: isActive,
                validFrom: promo?.validFrom,
                validUntil: promo?.validUntil,
              );

              try {
                await _adminService.createOrUpdatePromoCode(newPromo);
                if (mounted) {
                  Navigator.pop(context, true);
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Error saving promo code: $e')),
                  );
                }
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (result == true) {
      await _loadPromoCodes();
    }
  }

  Future<void> _deletePromoCode(PromoCode promo) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Promo Code'),
        content: Text('Are you sure you want to delete "${promo.code}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        await _adminService.deletePromoCode(promo.id);
        await _loadPromoCodes();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error deleting promo code: $e')),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Promo Codes'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: () => _openEditDialog(),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadPromoCodes,
              child: _promoCodes.isEmpty
                  ? ListView(
                      children: const [
                        SizedBox(height: 120),
                        Center(
                          child: Text(
                            'No promo codes yet.\nTap + to create one.',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ],
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: _promoCodes.length,
                      itemBuilder: (context, index) {
                        final promo = _promoCodes[index];
                        return Card(
                          margin: const EdgeInsets.only(bottom: 12),
                          child: ListTile(
                            title: Text(
                              promo.code,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const SizedBox(height: 4),
                                Text(
                                  '${promo.discountPercent.toStringAsFixed(0)}% off'
                                  '${promo.maxUses != null ? ' • ${promo.usedCount}/${promo.maxUses} uses' : ''}',
                                ),
                                if (!promo.isActive)
                                  const Text(
                                    'Inactive',
                                    style: TextStyle(color: Colors.red),
                                  ),
                              ],
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: const Icon(Icons.edit, color: Colors.blue),
                                  onPressed: () => _openEditDialog(promo),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.delete_outline, color: Colors.red),
                                  onPressed: () => _deletePromoCode(promo),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
    );
  }
}



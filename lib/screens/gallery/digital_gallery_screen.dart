import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:share_plus/share_plus.dart';
import '../../models/order_model.dart';
import '../../services/order_service.dart';
import '../../services/roll_service.dart';
import '../../services/auth_service.dart';

class DigitalGalleryScreen extends StatefulWidget {
  final String orderId;

  const DigitalGalleryScreen({super.key, required this.orderId});

  @override
  State<DigitalGalleryScreen> createState() => _DigitalGalleryScreenState();
}

class _DigitalGalleryScreenState extends State<DigitalGalleryScreen> {
  OrderModel? _order;
  List<String> _photoPaths = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadGallery();
  }

  Future<void> _loadGallery() async {
    try {
      final orderService = Provider.of<OrderService>(context, listen: false);
      final rollService = Provider.of<RollService>(context, listen: false);
      final order = await orderService.getOrderById(widget.orderId);

      if (order != null) {
        final roll = await rollService.getRollById(order.rollId);
        if (roll != null) {
          if (mounted) {
            setState(() {
              _order = order;
              _photoPaths = roll.photoPaths;
              _isLoading = false;
            });
          }
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading gallery: ${e.toString()}')),
        );
      }
    }
  }

  void _viewPhoto(int index) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => _PhotoViewerScreen(
          photoPaths: _photoPaths,
          initialIndex: index,
        ),
      ),
    );
  }

  Future<void> _shareAll() async {
    try {
      // Share all photos (simplified - would need to share actual files)
      await Share.share('Check out my photos from Syne!');
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error sharing: ${e.toString()}')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (_order == null || _photoPaths.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Gallery')),
        body: const Center(child: Text('No photos available')),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text('Order #${_order!.batchId.substring(0, 8)}'),
      ),
      body: Column(
        children: [
          // Order info
          Padding(
            padding: const EdgeInsets.all(16),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Total Photos: ${_photoPaths.length}',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (_order!.deliveredAt != null)
                      Text(
                        'Delivered: ${_order!.deliveredAt!.toString().split(' ')[0]}',
                        style: const TextStyle(color: Colors.grey),
                      ),
                  ],
                ),
              ),
            ),
          ),
          // Photo grid
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.all(16),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
              ),
              itemCount: _photoPaths.length,
              itemBuilder: (context, index) {
                return InkWell(
                  onTap: () => _viewPhoto(index),
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      color: Colors.grey[200],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.asset(
                        _photoPaths[index],
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) {
                          return const Center(
                            child: Icon(Icons.image_not_supported),
                          );
                        },
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          // Action buttons
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 4,
                  offset: const Offset(0, -2),
                ),
              ],
            ),
            child: SafeArea(
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => context.pop(),
                      icon: const Icon(Icons.arrow_back),
                      label: const Text('Back'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _shareAll,
                      icon: const Icon(Icons.share),
                      label: const Text('Share All'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PhotoViewerScreen extends StatelessWidget {
  final List<String> photoPaths;
  final int initialIndex;

  const _PhotoViewerScreen({
    required this.photoPaths,
    required this.initialIndex,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Photo ${initialIndex + 1} of ${photoPaths.length}'),
      ),
      body: Center(
        child: Image.asset(
          photoPaths[initialIndex],
          fit: BoxFit.contain,
          errorBuilder: (context, error, stackTrace) {
            return const Center(
              child: Icon(Icons.image_not_supported, size: 64),
            );
          },
        ),
      ),
    );
  }
}


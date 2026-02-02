import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../models/order_model.dart';
import '../../services/order_service.dart';
import '../../services/auth_service.dart';
import '../../services/roll_service.dart';
import '../../models/roll_model.dart';

class OrderDetailScreen extends StatefulWidget {
  final String orderId;

  const OrderDetailScreen({super.key, required this.orderId});

  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  OrderModel? _order;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadOrder();
  }

  Future<void> _loadOrder() async {
    try {
      final orderService = Provider.of<OrderService>(context, listen: false);
      final order = await orderService.getOrderById(widget.orderId);

      if (mounted) {
        setState(() {
          _order = order;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading order: ${e.toString()}')),
        );
      }
    }
  }

  Widget _buildTimelineStep({
    required String title,
    required IconData icon,
    required bool isCompleted,
    required bool isCurrent,
    String? date,
  }) {
    return Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isCompleted || isCurrent
                ? Colors.blue
                : Colors.grey[300],
          ),
          child: Icon(
            icon,
            color: isCompleted || isCurrent ? Colors.white : Colors.grey[600],
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontWeight: isCurrent ? FontWeight.bold : FontWeight.normal,
                  color: isCompleted || isCurrent
                      ? Colors.black
                      : Colors.grey[600],
                ),
              ),
              if (date != null)
                Text(
                  date,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey[600],
                  ),
                ),
            ],
          ),
        ),
        if (isCurrent)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.green,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Text(
              'In Progress',
              style: TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (_order == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Order Details')),
        body: const Center(child: Text('Order not found')),
      );
    }

    final order = _order!;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
        title: Text('Order #${order.batchId.substring(0, 8)}'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Status Card
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Current Status',
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: _getStatusColor(order.status),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        order.statusDisplay,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            // Timeline
            const Text(
              'Order Progress',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            _buildTimelineStep(
              title: 'Photos Taken',
              icon: Icons.camera_alt,
              isCompleted: true,
              isCurrent: false,
              date: order.createdAt.toString().split(' ')[0],
            ),
            const SizedBox(height: 16),
            _buildTimelineStep(
              title: 'Processing',
              icon: Icons.settings,
              isCompleted: order.status.index > OrderStatus.pending.index,
              isCurrent: order.status == OrderStatus.processing,
            ),
            const SizedBox(height: 16),
            _buildTimelineStep(
              title: 'Printing',
              icon: Icons.print,
              isCompleted: order.status.index > OrderStatus.processing.index,
              isCurrent: order.status == OrderStatus.printing,
            ),
            const SizedBox(height: 16),
            _buildTimelineStep(
              title: 'Shipped',
              icon: Icons.local_shipping,
              isCompleted: order.status.index > OrderStatus.printing.index,
              isCurrent: order.status == OrderStatus.shipped,
              date: order.shippedAt?.toString().split(' ')[0],
            ),
            const SizedBox(height: 16),
            _buildTimelineStep(
              title: 'Delivered',
              icon: Icons.check_circle,
              isCompleted: order.status.index >= OrderStatus.delivered.index,
              isCurrent: order.status == OrderStatus.delivered,
              date: order.deliveredAt?.toString().split(' ')[0],
            ),
            const SizedBox(height: 24),
            // Order Details
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Order Details',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 16),
                    _buildDetailRow('Order ID', order.batchId),
                    _buildDetailRow('Photos', '${order.photoCount}'),
                    _buildDetailRow('Photo Mode', order.photoMode),
                    _buildDetailRow('Filter', order.filterType),
                    if (order.trackingNumber != null)
                      _buildDetailRow('Tracking', order.trackingNumber!),
                  ],
                ),
              ),
            ),
            if (order.status == OrderStatus.delivered ||
                order.status == OrderStatus.unlocked) ...[
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => context.push('/gallery/${order.id}'),
                      icon: const Icon(Icons.photo_library),
                      label: const Text('View Gallery'),
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _reprintOrder(order),
                      icon: const Icon(Icons.refresh),
                      label: const Text('Reprint'),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(color: Colors.grey),
          ),
          Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  Color _getStatusColor(OrderStatus status) {
    switch (status) {
      case OrderStatus.pending:
        return Colors.orange;
      case OrderStatus.processing:
      case OrderStatus.printing:
        return Colors.blue;
      case OrderStatus.shipped:
        return Colors.purple;
      case OrderStatus.delivered:
      case OrderStatus.unlocked:
        return Colors.green;
    }
  }

  Future<void> _reprintOrder(OrderModel order) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reprint Order'),
        content: const Text(
          'This will create a new order with the same photos and settings. You will need to select delivery addresses again.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Reprint'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        final rollService = Provider.of<RollService>(context, listen: false);
        final roll = await rollService.getRollById(order.rollId);

        if (roll != null) {
          // Navigate to address selection for reprint
          context.push('/roll/complete/${roll.id}');
        } else {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Original roll not found')),
            );
          }
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error: ${e.toString()}')),
          );
        }
      }
    }
  }
}


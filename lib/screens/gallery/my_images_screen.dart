import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:share_plus/share_plus.dart';
import '../../services/auth_service.dart';
import '../../services/roll_service.dart';
import '../../services/order_service.dart';
import '../../services/address_service.dart';
import '../../services/print_lab_service.dart';
import '../../models/roll_model.dart';
import '../../models/order_model.dart';
import '../../models/address_model.dart';
import '../../widgets/bottom_nav_bar.dart';

class MyImagesScreen extends StatefulWidget {
  const MyImagesScreen({super.key});

  @override
  State<MyImagesScreen> createState() => _MyImagesScreenState();
}

class _MyImagesScreenState extends State<MyImagesScreen> with SingleTickerProviderStateMixin {
  RollModel? _activeRoll;
  List<OrderModel> _deliveredOrders = [];
  List<RollModel> _expiredRolls = [];
  bool _isLoading = true;
  int? _selectedIndex;
  List<String> _allPhotos = [];
  List<String> _photoSources = []; // Track which order/roll each photo belongs to
  late TabController _tabController;
  int _currentTab = 0; // 0 = All Photos, 1 = Expired Rolls

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (mounted && !_tabController.indexIsChanging) {
        setState(() {
          _currentTab = _tabController.index;
        });
      }
    });
    _loadImages();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadImages() async {
    try {
      final authService = Provider.of<AuthService>(context, listen: false);
      final rollService = Provider.of<RollService>(context, listen: false);
      final orderService = Provider.of<OrderService>(context, listen: false);
      final user = authService.user;

      if (user == null) {
        if (mounted) {
          setState(() => _isLoading = false);
        }
        return;
      }

      // Load active roll
      final activeRoll = await rollService.getActiveRoll(user.uid);
      
      // Load all rolls to find expired ones
      final allRolls = await rollService.getUserRolls(user.uid);
      debugPrint('Total rolls found: ${allRolls.length}');
      
      // If getUserRolls returns empty but we have an active roll, 
      // manually add the active roll to the list for debugging
      if (allRolls.isEmpty && activeRoll != null) {
        debugPrint('WARNING: getUserRolls returned empty but active roll exists: ${activeRoll.id}');
        // Try to get the active roll directly
        final activeRollData = await rollService.getRollById(activeRoll.id);
        if (activeRollData != null) {
          allRolls.add(activeRollData);
          debugPrint('Added active roll to list manually');
        }
      }
      
      // Filter expired rolls: isExpired=true OR (not active, not completed, has photos)
      // BUT exclude completed rolls (delivered rolls should not appear here)
      final expiredRolls = allRolls.where((r) {
        // Don't show completed rolls (they've been delivered)
        if (r.isCompleted) {
          return false;
        }
        
        final isExpired = r.isExpired;
        final hasPhotos = r.photoPaths.isNotEmpty;
        final notActive = r.id != activeRoll?.id; // Not the current active roll
        
        // Show if: explicitly expired OR (not active, not completed, has photos)
        final shouldShow = isExpired || (notActive && hasPhotos);
        
        if (shouldShow) {
          debugPrint('Expired roll found: ${r.id}, isExpired: $isExpired, photos: ${r.photoPaths.length}');
        }
        
        return shouldShow;
      }).toList();
      
      debugPrint('Expired rolls count: ${expiredRolls.length}');
      
      // Load delivered orders (unlocked photos)
      final allOrders = await orderService.getUserOrders(user.uid);
      final deliveredOrders = allOrders.where((o) => 
        o.status == OrderStatus.delivered || o.status == OrderStatus.unlocked
      ).toList();

      // Load photos from delivered orders
      final List<String> unlockedPhotos = [];
      final List<String> photoSources = [];
      
      for (var order in deliveredOrders) {
        final roll = await rollService.getRollById(order.rollId);
        if (roll != null && roll.photoPaths.isNotEmpty) {
          unlockedPhotos.addAll(roll.photoPaths);
          // Track source for each photo
          for (var _ in roll.photoPaths) {
            photoSources.add('Order #${order.batchId.substring(0, 8)}');
          }
        }
      }

      // Combine active roll photos and unlocked photos
      final List<String> allPhotos = [];
      final List<String> allSources = [];
      
      if (activeRoll != null && activeRoll.photoPaths.isNotEmpty) {
        allPhotos.addAll(activeRoll.photoPaths);
        for (var _ in activeRoll.photoPaths) {
          allSources.add('Active Roll');
        }
      }
      
      allPhotos.addAll(unlockedPhotos);
      allSources.addAll(photoSources);

      if (mounted) {
        setState(() {
          _activeRoll = activeRoll;
          _deliveredOrders = deliveredOrders;
          _expiredRolls = expiredRolls;
          _allPhotos = allPhotos;
          _photoSources = allSources;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('Error loading images: $e');
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _viewPhoto(int index) {
    setState(() => _selectedIndex = index);
    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        child: Stack(
          children: [
            Center(
              child: InteractiveViewer(
                child: CachedNetworkImage(
                  imageUrl: _allPhotos[index],
                  fit: BoxFit.contain,
                  errorWidget: (context, url, error) => const Icon(
                    Icons.error,
                    color: Colors.white,
                    size: 48,
                  ),
                ),
              ),
            ),
            Positioned(
              top: 40,
              right: 20,
              child: IconButton(
                icon: const Icon(Icons.close, color: Colors.white),
                onPressed: () => Navigator.pop(context),
              ),
            ),
            Positioned(
              bottom: 20,
              left: 0,
              right: 0,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${index + 1} / ${_allPhotos.length}',
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ).then((_) => setState(() => _selectedIndex = null));
  }

  Widget _buildExpiredRollsTab() {
    if (_expiredRolls.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.archive_outlined, size: 64, color: Colors.grey[400]),
            const SizedBox(height: 16),
            Text(
              'No expired rolls',
              style: TextStyle(
                fontSize: 18,
                color: Colors.grey[600],
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Expired rolls will appear here when you buy a new roll\nbefore finishing your current one.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey[500],
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _loadImages,
              icon: const Icon(Icons.refresh),
              label: const Text('Refresh'),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _expiredRolls.length,
      itemBuilder: (context, index) {
        final roll = _expiredRolls[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: InkWell(
            onTap: () => _viewExpiredRoll(roll),
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.camera_roll, color: Colors.orange[700]),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Expired Roll',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.grey[800],
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.orange[100],
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '${roll.photoPaths.length}/${roll.photoCount} photos',
                          style: TextStyle(
                            color: Colors.orange[900],
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${roll.photoMode.toString().split('.').last.toUpperCase()} • ${roll.filterType.toString().split('.').last.toUpperCase()}',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey[600],
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (roll.photoPaths.isNotEmpty)
                    SizedBox(
                      height: 80,
                      child: ListView.builder(
                        scrollDirection: Axis.horizontal,
                        itemCount: roll.photoPaths.length > 5 ? 5 : roll.photoPaths.length,
                        itemBuilder: (context, photoIndex) {
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: CachedNetworkImage(
                                imageUrl: roll.photoPaths[photoIndex],
                                width: 80,
                                height: 80,
                                fit: BoxFit.cover,
                                errorWidget: (context, url, error) => Container(
                                  width: 80,
                                  height: 80,
                                  color: Colors.grey[300],
                                  child: const Icon(Icons.broken_image),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  const SizedBox(height: 16),
                  // Action buttons
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () => _deliverExpiredRoll(roll),
                          icon: const Icon(Icons.local_shipping, size: 18),
                          label: const Text('Deliver'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF007AFF),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            elevation: 0,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _shareExpiredRoll(roll),
                          icon: const Icon(Icons.share, size: 18),
                          label: const Text('Share'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.blue,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _deleteExpiredRoll(context, roll, index),
                          icon: const Icon(Icons.delete_outline, size: 18),
                          label: const Text('Delete'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.red,
                            side: const BorderSide(color: Colors.red),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _viewExpiredRoll(RollModel roll) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppBar(
              title: Text('Expired Roll - ${roll.photoPaths.length} photos'),
              automaticallyImplyLeading: false,
              actions: [
                IconButton(
                  icon: const Icon(Icons.share),
                  tooltip: 'Share',
                  onPressed: () {
                    Navigator.pop(context);
                    _shareExpiredRoll(roll);
                  },
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            Expanded(
              child: GridView.builder(
                padding: const EdgeInsets.all(16),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                ),
                itemCount: roll.photoPaths.length,
                itemBuilder: (context, index) {
                  return GestureDetector(
                    onTap: () {
                      Navigator.pop(context);
                      setState(() {
                        _allPhotos = roll.photoPaths;
                        _selectedIndex = index;
                      });
                      _viewPhoto(index);
                    },
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: CachedNetworkImage(
                        imageUrl: roll.photoPaths[index],
                        fit: BoxFit.cover,
                        errorWidget: (context, url, error) => Container(
                          color: Colors.grey[300],
                          child: const Icon(Icons.broken_image),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  ElevatedButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                      _deliverExpiredRoll(roll);
                    },
                    icon: const Icon(Icons.local_shipping),
                    label: const Text('Deliver'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF007AFF),
                      foregroundColor: Colors.white,
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                      _shareExpiredRoll(roll);
                    },
                    icon: const Icon(Icons.share),
                    label: const Text('Share Roll'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                      _deleteExpiredRoll(context, roll, _expiredRolls.indexOf(roll));
                    },
                    icon: const Icon(Icons.delete_outline, color: Colors.red),
                    label: const Text('Delete Roll', style: TextStyle(color: Colors.red)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _deliverExpiredRoll(RollModel roll) async {
    try {
      final authService = Provider.of<AuthService>(context, listen: false);
      final user = authService.user;

      if (user == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Please log in to deliver this roll'),
              backgroundColor: Colors.red,
            ),
          );
          context.go('/auth/login');
        }
        return;
      }

      // Check if roll has photos
      if (roll.photoPaths.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('This roll has no photos to deliver'),
              backgroundColor: Colors.orange,
            ),
          );
        }
        return;
      }

      // Navigate to address selection
      final selectedAddressIds = await context.push<List<String>>(
        '/address/select',
        extra: {'rollId': roll.id},
      );

      if (selectedAddressIds == null || selectedAddressIds.isEmpty) {
        // User cancelled address selection
        return;
      }

      // Create order for expired roll
      await _createOrderForExpiredRoll(roll, selectedAddressIds);
    } catch (e) {
      debugPrint('Error delivering expired roll: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error delivering roll: ${e.toString()}'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 5),
          ),
        );
      }
    }
  }

  Future<void> _createOrderForExpiredRoll(
    RollModel roll,
    List<String> addressIds,
  ) async {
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

      final user = authService.user;
      if (user == null) {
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
        rollId: roll.id,
        addressIds: addressIds,
        photoMode: roll.photoMode.toString().split('.').last,
        filterType: roll.filterType.toString().split('.').last,
        photoCount: roll.photoPaths.length,
      );

      // Generate ZIP and CSV
      final files = await printLabService.generateOrderFiles(
        order: order,
        addresses: addresses,
        photoPaths: roll.photoPaths,
      );

      // Update order with file URLs
      await orderService.updateFileUrls(order.id, files['zipUrl']!, files['csvContent']!);

      // Update order status to processing
      await orderService.updateOrderStatus(order.id, OrderStatus.processing);

      // Mark roll as completed since order has been created
      final rollService = Provider.of<RollService>(context, listen: false);
      await rollService.completeRoll(roll.id);
      debugPrint('Expired roll ${roll.id} marked as completed after order creation');

      if (mounted) {
        Navigator.pop(context); // Close loading dialog

        // Show success and navigate to order detail
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Order created successfully! Your expired roll is now being processed.'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 4),
          ),
        );

        // Refresh the expired rolls list
        _loadImages();

        // Navigate to order detail
        context.push('/orders/${order.id}');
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

  Future<void> _shareExpiredRoll(RollModel roll) async {
    try {
      if (roll.photoPaths.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No photos to share')),
        );
        return;
      }

      // Share the first photo URL (or you could share all URLs)
      // For better UX, you might want to download and share actual images
      final shareText = 'Check out my expired roll with ${roll.photoPaths.length} photos!\n\n'
          '${roll.photoPaths.first}';
      
      await Share.share(
        shareText,
        subject: 'My Expired Roll from Syne',
      );
    } catch (e) {
      debugPrint('Error sharing expired roll: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error sharing: ${e.toString()}')),
        );
      }
    }
  }

  Future<void> _deleteExpiredRoll(BuildContext context, RollModel roll, int index) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Expired Roll?'),
        content: Text(
          'This will permanently delete this expired roll and all ${roll.photoPaths.length} photos.\n\n'
          'This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      final rollService = Provider.of<RollService>(context, listen: false);
      
      // Delete roll from Firestore (this will also need to delete photos from Storage)
      // For now, we'll just mark it as deleted or remove it from Firestore
      // Note: We need to add a deleteRoll method to RollService
      
      // Show loading
      if (mounted) {
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) => const Center(child: CircularProgressIndicator()),
        );
      }

      // Delete roll using RollService method
      await rollService.deleteRoll(roll.id);

      if (mounted) {
        Navigator.pop(context); // Close loading
        // Remove from local list
        setState(() {
          _expiredRolls.removeAt(index);
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Expired roll deleted successfully'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      debugPrint('Error deleting expired roll: $e');
      if (mounted) {
        Navigator.pop(context); // Close loading if still open
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error deleting roll: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.home),
          tooltip: 'Home',
          onPressed: () => context.go('/home'),
        ),
        title: const Text(
          'My Images',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 20,
          ),
        ),
        elevation: 0,
        backgroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadImages,
            tooltip: 'Refresh',
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          onTap: (index) {
            setState(() {
              _currentTab = index;
            });
          },
          tabs: const [
            Tab(text: 'All Photos'),
            Tab(text: 'Expired Rolls'),
          ],
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadImages,
              child: _currentTab == 0
                  ? (_allPhotos.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.photo_library_outlined,
                                size: 64,
                                color: Colors.grey[400],
                              ),
                              const SizedBox(height: 16),
                              Text(
                                'No photos yet',
                                style: TextStyle(
                                  fontSize: 18,
                                  color: Colors.grey[600],
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Start taking photos to see them here',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: Colors.grey[500],
                                ),
                              ),
                              const SizedBox(height: 24),
                              ElevatedButton.icon(
                                onPressed: () => context.go('/camera'),
                                icon: const Icon(Icons.camera_alt),
                                label: const Text('Start Camera'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF007AFF),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 24,
                                    vertical: 12,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (_activeRoll != null && _activeRoll!.photoPaths.isNotEmpty) ...[
                              Padding(
                                padding: const EdgeInsets.all(16),
                                child: Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: Colors.blue[50],
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: Colors.blue[200]!),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(Icons.camera_roll, color: Colors.blue[700]),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          'Active Roll: ${_activeRoll!.photoPaths.length}/${_activeRoll!.photoCount} photos',
                                          style: TextStyle(
                                            color: Colors.blue[900],
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                            Expanded(
                              child: GridView.builder(
                                padding: const EdgeInsets.all(16),
                                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 3,
                                  crossAxisSpacing: 8,
                                  mainAxisSpacing: 8,
                                ),
                                itemCount: _allPhotos.length,
                                itemBuilder: (context, index) {
                                  return GestureDetector(
                                    onTap: () => _viewPhoto(index),
                                    child: Container(
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(8),
                                        color: Colors.grey[200],
                                      ),
                                      child: Stack(
                                        fit: StackFit.expand,
                                        children: [
                                          ClipRRect(
                                            borderRadius: BorderRadius.circular(8),
                                            child: CachedNetworkImage(
                                              imageUrl: _allPhotos[index],
                                              fit: BoxFit.cover,
                                              errorWidget: (context, url, error) => Container(
                                                color: Colors.grey[300],
                                                child: const Icon(
                                                  Icons.broken_image,
                                                  color: Colors.grey,
                                                ),
                                              ),
                                            ),
                                          ),
                                          Positioned(
                                            top: 4,
                                            right: 4,
                                            child: Container(
                                              padding: const EdgeInsets.symmetric(
                                                horizontal: 6,
                                                vertical: 2,
                                              ),
                                              decoration: BoxDecoration(
                                                color: Colors.black54,
                                                borderRadius: BorderRadius.circular(10),
                                              ),
                                              child: Text(
                                                '${index + 1}',
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ],
                        ))
                  : _buildExpiredRollsTab(),
            ),
      bottomNavigationBar: ModernBottomNavBar(
        currentIndex: 1,
        onTap: (_) {},
      ),
    );
  }
}


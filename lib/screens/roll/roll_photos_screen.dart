import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:share_plus/share_plus.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import '../../models/roll_model.dart';
import '../../services/roll_service.dart';
import '../../services/auth_service.dart';

class RollPhotosScreen extends StatefulWidget {
  final String rollId;

  const RollPhotosScreen({super.key, required this.rollId});

  @override
  State<RollPhotosScreen> createState() => _RollPhotosScreenState();
}

class _RollPhotosScreenState extends State<RollPhotosScreen> {
  RollModel? _roll;
  bool _isLoading = true;
  int? _selectedIndex;

  @override
  void initState() {
    super.initState();
    _loadRoll();
  }

  Future<void> _loadRoll() async {
    try {
      final rollService = Provider.of<RollService>(context, listen: false);
      debugPrint('=== Loading Roll for Photos Screen ===');
      debugPrint('Requested Roll ID: ${widget.rollId}');
      
      final roll = await rollService.getRollById(widget.rollId);
      
      if (roll != null && mounted) {
        debugPrint('=== Roll Photos Screen Debug ===');
        debugPrint('Roll ID: ${roll.id}');
        debugPrint('Is completed: ${roll.isCompleted}');
        debugPrint('Photo paths count: ${roll.photoPaths.length}');
        debugPrint('Photo paths: ${roll.photoPaths}');
        if (roll.photoPaths.isNotEmpty) {
          debugPrint('First photo URL: ${roll.photoPaths.first}');
          debugPrint('Last photo URL: ${roll.photoPaths.last}');
          // Check each URL
          for (int i = 0; i < roll.photoPaths.length; i++) {
            final url = roll.photoPaths[i];
            debugPrint('  Photo $i: ${url.isEmpty ? "EMPTY" : (url.startsWith("http") ? "VALID URL" : "INVALID: $url")}');
          }
        } else {
          debugPrint('WARNING: photoPaths is empty!');
        }
        debugPrint('================================');
        
        setState(() {
          _roll = roll;
          _isLoading = false;
        });
      } else if (mounted) {
        debugPrint('ERROR: Roll not found for ID: ${widget.rollId}');
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Roll not found')),
        );
      }
    } catch (e) {
      debugPrint('ERROR loading roll: $e');
      debugPrint('Stack trace: ${StackTrace.current}');
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading roll: ${e.toString()}')),
        );
      }
    }
  }

  /// Check if URL is a valid image URL
  bool _isValidImageUrl(String url) {
    if (url.isEmpty) return false;
    if (!url.startsWith('http://') && !url.startsWith('https://')) return false;
    
    // Firebase Storage URLs should contain these patterns
    final validPatterns = [
      'firebasestorage.googleapis.com',
      '.jpg',
      '.jpeg',
      '.png',
      'alt=media', // Firebase Storage token
    ];
    
    return validPatterns.any((pattern) => url.contains(pattern));
  }

  Future<void> _deletePhoto(int index) async {
    if (_roll == null) return;

    // Show confirmation dialog
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Photo?'),
        content: const Text(
          'Are you sure you want to delete this photo? This action cannot be undone.\n\n'
          'You will be able to take a new photo to replace it.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      final rollService = Provider.of<RollService>(context, listen: false);
      
      // Show loading
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Row(
              children: [
                SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                  ),
                ),
                SizedBox(width: 12),
                Text('Deleting photo...'),
              ],
            ),
            duration: Duration(seconds: 5),
          ),
        );
      }

      await rollService.deletePhotoFromRoll(_roll!.id, index);

      // Reload roll
      await _loadRoll();

      if (mounted) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Photo deleted successfully'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error deleting photo: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _sharePhoto(int index) async {
    if (_roll == null || index >= _roll!.photoPaths.length) return;

    try {
      final photoUrl = _roll!.photoPaths[index];
      if (!_isValidImageUrl(photoUrl)) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Invalid photo URL')),
          );
        }
        return;
      }

      // Show loading
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Row(
              children: [
                SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                  ),
                ),
                SizedBox(width: 12),
                Text('Preparing photo to share...'),
              ],
            ),
            duration: Duration(seconds: 10),
          ),
        );
      }

      // Download image
      final response = await http.get(Uri.parse(photoUrl));
      if (response.statusCode != 200) {
        throw Exception('Failed to download image');
      }

      // Save to temporary file
      final tempDir = await getTemporaryDirectory();
      final file = File('${tempDir.path}/share_photo_${DateTime.now().millisecondsSinceEpoch}.jpg');
      await file.writeAsBytes(response.bodyBytes);

      // Share the file
      await Share.shareXFiles(
        [XFile(file.path)],
        text: 'Check out this photo from my Syne camera roll! 📸',
      );

      // Clean up
      if (mounted) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
      }
    } catch (e) {
      debugPrint('Error sharing photo: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error sharing photo: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _shareAllPhotos() async {
    if (_roll == null || _roll!.photoPaths.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No photos to share')),
        );
      }
      return;
    }

    try {
      // Show loading
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                  ),
                ),
                const SizedBox(width: 12),
                Text('Preparing ${_roll!.photoPaths.length} photos to share...'),
              ],
            ),
            duration: const Duration(seconds: 30),
          ),
        );
      }

      // Download all images
      final tempDir = await getTemporaryDirectory();
      final List<XFile> files = [];

      for (int i = 0; i < _roll!.photoPaths.length; i++) {
        final photoUrl = _roll!.photoPaths[i];
        if (!_isValidImageUrl(photoUrl)) continue;

        try {
          final response = await http.get(Uri.parse(photoUrl));
          if (response.statusCode == 200) {
            final file = File('${tempDir.path}/share_photo_${i}_${DateTime.now().millisecondsSinceEpoch}.jpg');
            await file.writeAsBytes(response.bodyBytes);
            files.add(XFile(file.path));
          }
        } catch (e) {
          debugPrint('Error downloading photo $i: $e');
        }
      }

      if (files.isEmpty) {
        throw Exception('No photos could be downloaded');
      }

      // Share all files
      await Share.shareXFiles(
        files,
        text: 'Check out my ${files.length} photos from my Syne camera roll! 📸',
      );

      // Clean up
      if (mounted) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
      }
    } catch (e) {
      debugPrint('Error sharing all photos: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error sharing photos: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _viewPhoto(int index) {
    setState(() {
      _selectedIndex = index;
    });

    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        child: Stack(
          children: [
            Center(
              child: InteractiveViewer(
                child: CachedNetworkImage(
                  imageUrl: _roll!.photoPaths[index],
                  fit: BoxFit.contain,
                  placeholder: (context, url) => const Center(
                    child: CircularProgressIndicator(),
                  ),
                  errorWidget: (context, url, error) => const Center(
                    child: Icon(Icons.error, color: Colors.white, size: 48),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: IconButton(
                icon: const Icon(Icons.close, color: Colors.white),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
            // Share button (for completed/delivered rolls)
            if (_roll!.isCompleted)
              Positioned(
                bottom: 8,
                left: 8,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.of(context).pop();
                    _sharePhoto(index);
                  },
                  icon: const Icon(Icons.share),
                  label: const Text('Share'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF007AFF),
                    foregroundColor: Colors.white,
                  ),
                ),
              ),
            // Delete button (only if roll is not completed)
            if (!_roll!.isCompleted)
              Positioned(
                bottom: 8,
                right: 8,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.of(context).pop();
                    _deletePhoto(index);
                  },
                  icon: const Icon(Icons.delete),
                  label: const Text('Delete'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red,
                    foregroundColor: Colors.white,
                  ),
                ),
              ),
          ],
        ),
      ),
    ).then((_) {
      setState(() {
        _selectedIndex = null;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        appBar: null,
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (_roll == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('My Photos')),
        body: const Center(child: Text('Roll not found')),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text('My Photos (${_roll!.photoPaths.length}/20)'),
        actions: [
          // Share all button (only for completed/delivered rolls)
          if (_roll!.isCompleted && _roll!.photoPaths.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.share),
              tooltip: 'Share All Photos',
              onPressed: _shareAllPhotos,
            ),
        ],
      ),
      body: _roll!.photoPaths.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.photo_library_outlined,
                      size: 64, color: Colors.grey[400]),
                  const SizedBox(height: 16),
                  Text(
                    'No photos yet',
                    style: TextStyle(
                      fontSize: 18,
                      color: Colors.grey[600],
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
                ],
              ),
            )
          : GridView.builder(
              padding: const EdgeInsets.all(16),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: 8,
                mainAxisSpacing: 8,
              ),
              itemCount: _roll!.photoPaths.length,
              itemBuilder: (context, index) {
                return Stack(
                  children: [
                    InkWell(
                      onTap: () => _viewPhoto(index),
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8),
                          color: Colors.grey[200],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: _roll!.photoPaths[index].isEmpty
                              ? Container(
                                  color: Colors.grey[300],
                                  child: const Center(
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(Icons.broken_image, color: Colors.grey),
                                        SizedBox(height: 4),
                                        Text(
                                          'No URL',
                                          style: TextStyle(
                                            fontSize: 10,
                                            color: Colors.grey,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                )
                              : _isValidImageUrl(_roll!.photoPaths[index])
                                  ? CachedNetworkImage(
                                      imageUrl: _roll!.photoPaths[index],
                                      fit: BoxFit.cover,
                                      httpHeaders: {
                                        'Accept': 'image/*',
                                      },
                                      placeholder: (context, url) => Container(
                                        color: Colors.grey[200],
                                        child: const Center(
                                          child: CircularProgressIndicator(),
                                        ),
                                      ),
                                      errorWidget: (context, url, error) {
                                        debugPrint('ERROR loading image at index $index');
                                        debugPrint('  URL: ${_roll!.photoPaths[index]}');
                                        debugPrint('  Error: $error');
                                        debugPrint('  Error type: ${error.runtimeType}');
                                        return Container(
                                          color: Colors.grey[200],
                                          child: Column(
                                            mainAxisAlignment: MainAxisAlignment.center,
                                            children: [
                                              const Icon(Icons.error, color: Colors.red),
                                              const SizedBox(height: 4),
                                              Text(
                                                'Failed',
                                                style: TextStyle(
                                                  fontSize: 10,
                                                  color: Colors.red[700],
                                                ),
                                              ),
                                            ],
                                          ),
                                        );
                                      },
                                    )
                                  : Container(
                                      color: Colors.orange[100],
                                      child: Column(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          const Icon(Icons.warning, color: Colors.orange),
                                          const SizedBox(height: 4),
                                          Text(
                                            'Invalid URL',
                                            style: TextStyle(
                                              fontSize: 10,
                                              color: Colors.orange[700],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                        ),
                      ),
                    ),
                    // Photo number badge
                    Positioned(
                      top: 4,
                      left: 4,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.6),
                          borderRadius: BorderRadius.circular(4),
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
                    // Share button (for completed/delivered rolls)
                    if (_roll!.isCompleted)
                      Positioned(
                        top: 4,
                        right: 4,
                        child: InkWell(
                          onTap: () => _sharePhoto(index),
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: const Color(0xFF007AFF),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.share,
                              color: Colors.white,
                              size: 16,
                            ),
                          ),
                        ),
                      ),
                    // Delete button (only if roll is not completed)
                    if (!_roll!.isCompleted)
                      Positioned(
                        top: 4,
                        right: 4,
                        child: InkWell(
                          onTap: () => _deletePhoto(index),
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: Colors.red,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.close,
                              color: Colors.white,
                              size: 16,
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
    );
  }
}


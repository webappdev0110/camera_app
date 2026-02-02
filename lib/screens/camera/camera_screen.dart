import 'dart:io';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:camera/camera.dart';
import '../../services/camera_service.dart';
import '../../services/roll_service.dart';
import '../../services/auth_service.dart';
import '../../models/roll_model.dart';
import '../../widgets/bottom_nav_bar.dart';

class CameraScreen extends StatefulWidget {
  const CameraScreen({super.key});

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen> {
  PhotoMode _selectedPhotoMode = PhotoMode.color;
  FilterType _selectedFilterType = FilterType.standard;
  RollModel? _currentRoll;
  bool _isInitializing = true;
  bool _isLoadingRoll = true;
  bool _isUploading = false; // Prevent taking photos while uploading
  bool _isMuted = false; // Shutter sound mute
  bool _showGrid = false; // Grid lines
  int _timerSeconds = 0; // Timer: 0 = off, 3 = 3s, 10 = 10s
  double _zoomLevel = 1.0; // Zoom level

  @override
  void initState() {
    super.initState();
    _initializeCamera();
    _loadOrCreateRoll();
  }

  Future<void> _loadOrCreateRoll() async {
    try {
      final authService = Provider.of<AuthService>(context, listen: false);
      final rollService = Provider.of<RollService>(context, listen: false);
      final user = authService.user;

      if (user == null) {
        if (mounted) {
          context.go('/auth/login');
        }
        return;
      }

      // Try to get active roll (purchased roll)
      var roll = await rollService.getActiveRoll(user.uid);

      // If no active roll, check if there's a recently completed roll
      if (roll == null) {
        // Check for recently completed roll (within last 24 hours)
        final allRolls = await rollService.getUserRolls(user.uid);
        RollModel? recentCompletedRoll;
        
        try {
          recentCompletedRoll = allRolls.firstWhere(
            (r) => r.isCompleted && 
                   r.completedAt != null &&
                   r.completedAt!.isAfter(DateTime.now().subtract(const Duration(hours: 24))),
          );
        } catch (e) {
          // No recent completed roll found
          recentCompletedRoll = null;
        }
        
        if (recentCompletedRoll != null && recentCompletedRoll.id.isNotEmpty) {
          // Roll was recently completed, redirect to order screen
          if (mounted) {
            setState(() => _isLoadingRoll = false);
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Your roll is complete! Please check your orders.'),
                duration: Duration(seconds: 3),
              ),
            );
            Future.delayed(const Duration(milliseconds: 500), () {
              if (mounted) {
                context.go('/orders');
              }
            });
          }
          return;
        }
        
        // No active roll and no recent completed roll - need to purchase
        if (mounted) {
          setState(() => _isLoadingRoll = false);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('No active roll found. Please purchase a roll first.'),
              duration: Duration(seconds: 3),
            ),
          );
          // Navigate to purchase screen
          Future.delayed(const Duration(milliseconds: 500), () {
            if (mounted) {
              context.go('/purchase/choose-roll');
            }
          });
        }
        return;
      }

      // Load existing roll settings
      setState(() {
        _selectedPhotoMode = roll!.photoMode;
        _selectedFilterType = roll!.filterType;
        _currentRoll = roll;
        _isLoadingRoll = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _isLoadingRoll = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading roll: $e')),
        );
      }
    }
  }

  Future<void> _initializeCamera() async {
    try {
      final cameraService = Provider.of<CameraService>(context, listen: false);
      await cameraService.initializeCamera();
      if (mounted) {
        setState(() => _isInitializing = false);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Camera initialization failed: $e')),
        );
        context.pop();
      }
    }
  }

  Future<void> _takePhoto() async {
    if (_currentRoll == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Roll not loaded. Please try again.')),
      );
      return;
    }

    if (_currentRoll!.isFull) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Roll is full! Complete the roll to proceed.')),
      );
      return;
    }

    // Prevent taking photos while uploading
    if (_isUploading) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please wait for the previous photo to finish uploading...'),
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }

    // Handle timer delay
    if (_timerSeconds > 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Taking photo in $_timerSeconds seconds...'),
          duration: Duration(seconds: _timerSeconds),
        ),
      );
      await Future.delayed(Duration(seconds: _timerSeconds));
      if (!mounted) return;
    }

    try {
      final cameraService = Provider.of<CameraService>(context, listen: false);
      final rollService = Provider.of<RollService>(context, listen: false);
      
      final photoPath = await cameraService.takePhoto(
        photoMode: _selectedPhotoMode,
        filterType: _selectedFilterType,
      );

      if (photoPath != null && mounted) {
        // Set uploading flag to prevent concurrent uploads
        setState(() {
          _isUploading = true;
        });

        // Show uploading indicator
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
                Text('Uploading photo...'),
              ],
            ),
            duration: Duration(seconds: 5),
          ),
        );

        try {
          // Upload photo to Firebase Storage and save to roll
          await rollService.addPhotoToRoll(_currentRoll!.id, photoPath);

          // Reload roll to get updated photo count
          final updatedRoll = await rollService.getRollById(_currentRoll!.id);
          
          if (updatedRoll != null && mounted) {
            setState(() {
              _currentRoll = updatedRoll;
              _isUploading = false; // Clear uploading flag
            });

            // Show brief feedback (no preview, just confirmation)
            ScaffoldMessenger.of(context).hideCurrentSnackBar();
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Photo ${updatedRoll.photoPaths.length}/${updatedRoll.photoCount} captured and saved!'),
                duration: const Duration(seconds: 2),
                backgroundColor: Colors.green,
              ),
            );

            // If roll is complete, navigate to completion screen
            if (updatedRoll.isFull) {
              await rollService.completeRoll(updatedRoll.id);
              _handleRollComplete();
            }
          } else if (mounted) {
            setState(() {
              _isUploading = false; // Clear uploading flag even on error
            });
          }
        } catch (uploadError) {
          // Upload failed - clear flag and show error
          if (mounted) {
            setState(() {
              _isUploading = false;
            });
            ScaffoldMessenger.of(context).hideCurrentSnackBar();
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Failed to upload photo: $uploadError'),
                backgroundColor: Colors.red,
                duration: const Duration(seconds: 5),
              ),
            );
          }
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isUploading = false; // Clear flag on any error
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to take photo: $e')),
        );
      }
    }
  }

  void _handleRollComplete() {
    // Navigate to roll completion screen which will handle address selection
    if (_currentRoll != null) {
      context.go('/roll/complete/${_currentRoll!.id}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final cameraService = Provider.of<CameraService>(context);

    if (_isInitializing || _isLoadingRoll) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    if (!cameraService.isInitialized || cameraService.controller == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Camera')),
        body: const Center(
          child: Text('Camera not available'),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            // Camera Preview
            Positioned.fill(
              child: CameraPreview(cameraService.controller!),
            ),
            // 10x15cm (2:3) framing guide
            Center(
              child: AspectRatio(
                aspectRatio: 2 / 3,
                child: Stack(
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: Colors.white.withOpacity(0.9),
                          width: 2,
                        ),
                        borderRadius: BorderRadius.circular(16),
                        color: Colors.transparent,
                      ),
                    ),
                    // Grid lines (if enabled) - Rule of thirds
                    if (_showGrid)
                      Positioned(
                        left: 0,
                        right: 0,
                        top: 0,
                        bottom: 0,
                        child: Column(
                          children: [
                            Expanded(child: Container()),
                            Container(height: 1, color: Colors.white.withOpacity(0.3)),
                            Expanded(child: Container()),
                            Container(height: 1, color: Colors.white.withOpacity(0.3)),
                            Expanded(child: Container()),
                          ],
                        ),
                      ),
                    if (_showGrid)
                      Positioned(
                        left: 0,
                        right: 0,
                        top: 0,
                        bottom: 0,
                        child: Row(
                          children: [
                            Expanded(child: Container()),
                            Container(width: 1, color: Colors.white.withOpacity(0.3)),
                            Expanded(child: Container()),
                            Container(width: 1, color: Colors.white.withOpacity(0.3)),
                            Expanded(child: Container()),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
            // Top Controls
            Positioned(
              top: 16,
              left: 16,
              right: 16,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    icon: const Icon(Icons.home, color: Colors.white),
                    tooltip: 'Home',
                    onPressed: () => context.go('/home'),
                  ),
                  Row(
                    children: [
                      // View Photos Button (if there are photos)
                      if (_currentRoll != null && _currentRoll!.photoPaths.isNotEmpty)
                        IconButton(
                          icon: const Icon(Icons.photo_library, color: Colors.white),
                          tooltip: 'View Photos',
                          onPressed: () {
                            context.push('/roll/photos/${_currentRoll!.id}');
                          },
                        ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.6),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          _currentRoll != null
                              ? '${_currentRoll!.photoPaths.length}/${_currentRoll!.photoCount}'
                              : '0/${_currentRoll?.photoCount ?? 20}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            // Bottom Controls
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Colors.black.withOpacity(0.8),
                    ],
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Top row: Mute, Timer, Grid
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        // Mute/Unmute shutter sound
                        IconButton(
                          iconSize: 28,
                          onPressed: (cameraService.isTakingPhoto || _isUploading)
                              ? null
                              : () {
                                  setState(() {
                                    _isMuted = !_isMuted;
                                  });
                                },
                          icon: Icon(
                            _isMuted ? Icons.volume_off : Icons.volume_up,
                            color: _isMuted ? Colors.white70 : Colors.white,
                          ),
                        ),
                        // Timer
                        IconButton(
                          iconSize: 28,
                          onPressed: (cameraService.isTakingPhoto || _isUploading)
                              ? null
                              : () {
                                  setState(() {
                                    if (_timerSeconds == 0) {
                                      _timerSeconds = 3;
                                    } else if (_timerSeconds == 3) {
                                      _timerSeconds = 10;
                                    } else {
                                      _timerSeconds = 0;
                                    }
                                  });
                                },
                          icon: Stack(
                            alignment: Alignment.center,
                            children: [
                              Icon(
                                Icons.timer,
                                color: _timerSeconds > 0 ? Colors.white : Colors.white70,
                                size: 28,
                              ),
                              if (_timerSeconds > 0)
                                Positioned(
                                  bottom: 0,
                                  child: Text(
                                    '$_timerSeconds',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        // Grid lines toggle
                        IconButton(
                          iconSize: 28,
                          onPressed: (cameraService.isTakingPhoto || _isUploading)
                              ? null
                              : () {
                                  setState(() {
                                    _showGrid = !_showGrid;
                                  });
                                },
                          icon: Icon(
                            Icons.grid_on,
                            color: _showGrid ? Colors.white : Colors.white70,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    // Main controls row: Flash, Shutter, Switch Camera
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        // Flash toggle
                        IconButton(
                          iconSize: 28,
                          onPressed: (cameraService.isTakingPhoto || _isUploading)
                              ? null
                              : () => cameraService.toggleFlash(),
                          icon: Icon(
                            cameraService.flashMode == FlashMode.off
                                ? Icons.flash_off
                                : cameraService.flashMode == FlashMode.auto
                                    ? Icons.flash_auto
                                    : Icons.flash_on,
                            color: Colors.white,
                          ),
                        ),
                        // Capture button
                        GestureDetector(
                          onTap: (cameraService.isTakingPhoto || _isUploading) ? null : _takePhoto,
                          child: Container(
                            width: 80,
                            height: 80,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white,
                                width: 4,
                              ),
                              color: Colors.transparent,
                            ),
                            child: (cameraService.isTakingPhoto || _isUploading)
                                ? const Center(
                                    child: CircularProgressIndicator(
                                      color: Colors.white,
                                    ),
                                  )
                                : Container(
                                    margin: const EdgeInsets.all(8),
                                    decoration: const BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: Colors.white,
                                    ),
                                  ),
                          ),
                        ),
                        // Switch camera
                        IconButton(
                          iconSize: 28,
                          onPressed: (cameraService.isTakingPhoto || _isUploading || !cameraService.hasMultipleCameras)
                              ? null
                              : () => cameraService.switchCamera(),
                          icon: const Icon(
                            Icons.cameraswitch,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'No preview • No retake',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 12),
                    // Bottom thumbnail strip (non-clickable)
                    if (_currentRoll != null && _currentRoll!.photoPaths.isNotEmpty)
                      SizedBox(
                        height: 56,
                        child: ListView.builder(
                          scrollDirection: Axis.horizontal,
                          itemCount: _currentRoll!.photoPaths.length.clamp(0, 10),
                          itemBuilder: (context, index) {
                            final reversedIndex = _currentRoll!.photoPaths.length - 1 - index;
                            final path = _currentRoll!.photoPaths[reversedIndex];
                            return Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: Image.network(
                                  path,
                                  width: 48,
                                  height: 56,
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stackTrace) => Container(
                                    width: 48,
                                    height: 56,
                                    color: Colors.white10,
                                    child: const Icon(
                                      Icons.broken_image,
                                      color: Colors.white54,
                                      size: 20,
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: ModernBottomNavBar(
        currentIndex: 0,
        onTap: (_) {},
      ),
    );
  }

}


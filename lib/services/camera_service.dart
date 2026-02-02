import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:camera/camera.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import '../models/roll_model.dart';
import '../models/filter_config.dart';

class CameraService extends ChangeNotifier {
  CameraController? _controller;
  List<CameraDescription>? _cameras;
  bool _isInitialized = false;
  bool _isTakingPhoto = false;
  int _selectedCameraIndex = 0;
  FlashMode _flashMode = FlashMode.off;

  CameraController? get controller => _controller;
  bool get isInitialized => _isInitialized;
  bool get isTakingPhoto => _isTakingPhoto;
  bool get hasMultipleCameras => _cameras != null && _cameras!.length > 1;
  FlashMode get flashMode => _flashMode;

  Future<void> initializeCamera() async {
    try {
      // Request camera permission
      final status = await Permission.camera.request();
      if (!status.isGranted) {
        throw Exception('Camera permission denied');
      }

      _cameras = await availableCameras();
      if (_cameras == null || _cameras!.isEmpty) {
        throw Exception('No cameras available');
      }

      _controller = CameraController(
        _cameras![_selectedCameraIndex],
        ResolutionPreset.high,
        enableAudio: false,
      );

      await _controller!.initialize();
      await _controller!.setFlashMode(_flashMode);
      _isInitialized = true;
      notifyListeners();
    } catch (e) {
      debugPrint('Camera initialization error: $e');
      _isInitialized = false;
      notifyListeners();
      rethrow;
    }
  }

  Future<String?> takePhoto({
    required PhotoMode photoMode,
    required FilterType filterType,
  }) async {
    if (_controller == null || !_isInitialized || _isTakingPhoto) {
      return null;
    }

    try {
      _isTakingPhoto = true;
      notifyListeners();

      final XFile imageFile = await _controller!.takePicture();
      final File file = File(imageFile.path);

      // Create config from photo mode and filter type
      final config = FilterConfig(
        photoMode: photoMode,
        filterType: filterType,
      );

      // Apply filter based on config
      final processedFile = await applyFilterToFile(file, config: config);

      _isTakingPhoto = false;
      notifyListeners();

      return processedFile.path;
    } catch (e) {
      debugPrint('Take photo error: $e');
      _isTakingPhoto = false;
      notifyListeners();
      return null;
    }
  }

  Future<void> switchCamera() async {
    if (_cameras == null || _cameras!.length < 2) return;

    try {
      _selectedCameraIndex = (_selectedCameraIndex + 1) % _cameras!.length;

      final oldController = _controller;
      _controller = CameraController(
        _cameras![_selectedCameraIndex],
        ResolutionPreset.high,
        enableAudio: false,
      );

      await oldController?.dispose();
      await _controller!.initialize();
      await _controller!.setFlashMode(_flashMode);

      _isInitialized = true;
      notifyListeners();
    } catch (e) {
      debugPrint('Switch camera error: $e');
    }
  }

  Future<void> toggleFlash() async {
    if (_controller == null) return;

    try {
      // Cycle OFF -> AUTO -> ALWAYS -> OFF
      if (_flashMode == FlashMode.off) {
        _flashMode = FlashMode.auto;
      } else if (_flashMode == FlashMode.auto) {
        _flashMode = FlashMode.always;
      } else {
        _flashMode = FlashMode.off;
      }

      await _controller!.setFlashMode(_flashMode);
      notifyListeners();
    } catch (e) {
      debugPrint('Toggle flash error: $e');
    }
  }

  /// Apply filter to a file (used for testing and actual photo capture)
  Future<File> applyFilterToFile(
    File originalFile, {
    required FilterConfig config,
  }) async {
    return _applyFilter(originalFile, config: config);
  }

  Future<File> _applyFilter(
    File originalFile, {
    required FilterConfig config,
  }) async {
    try {
      final bytes = await originalFile.readAsBytes();
      img.Image? image = img.decodeImage(bytes);

      if (image == null) {
        return originalFile;
      }

      // Apply photo mode (Color or B&W)
      if (config.photoMode == PhotoMode.blackAndWhite) {
        image = _applyBlackAndWhite(image, config);
      }

      // Apply filter type
      if (config.filterType == FilterType.grainyVintage) {
        image = _applyVintageEffect(image, config);
      } else {
        image = _applyStandardFilter(image, config);
      }

      // Apply advanced color grading (always applied)
      image = _applyAdvancedColorGrading(image, config);
      
      // Apply advanced effects
      image = _applyAdvancedEffects(image, config);

      // Save processed image
      final processedBytes = img.encodeJpg(image, quality: 95);
      final tempDir = await getTemporaryDirectory();
      final processedPath = '${tempDir.path}/${DateTime.now().millisecondsSinceEpoch}.jpg';
      final processedFile = File(processedPath);
      await processedFile.writeAsBytes(processedBytes);

      return processedFile;
    } catch (e) {
      debugPrint('Filter application error: $e');
      return originalFile;
    }
  }

  /// Apply Black & White conversion with configurable parameters
  img.Image _applyBlackAndWhite(img.Image image, FilterConfig config) {
    // First convert to grayscale
    image = img.grayscale(image);
    
    // Apply contrast, brightness, and gamma adjustments
    final contrastFactor = (100.0 + config.bwContrast) / 100.0;
    final brightnessOffset = config.bwBrightness * 2.55; // Convert -100..100 to -255..255
    final gamma = config.bwGamma;
    
    for (int y = 0; y < image.height; y++) {
      for (int x = 0; x < image.width; x++) {
        final pixel = image.getPixel(x, y);
        final gray = pixel.r.toInt(); // In grayscale, r=g=b
        
        // Apply contrast
        var adjusted = ((gray - 128) * contrastFactor + 128).clamp(0, 255);
        
        // Apply brightness
        adjusted = (adjusted + brightnessOffset).clamp(0, 255);
        
        // Apply gamma correction
        adjusted = (255 * math.pow(adjusted / 255.0, 1.0 / gamma)).round().clamp(0, 255);
        
        image.setPixelRgba(x, y, adjusted, adjusted, adjusted, 255);
      }
    }
    
    return image;
  }

  /// Apply vintage/grainy filter with configurable parameters
  img.Image _applyVintageEffect(img.Image image, FilterConfig config) {
    final random = math.Random();
    final centerX = image.width / 2.0;
    final centerY = image.height / 2.0;
    final maxDist = math.sqrt(centerX * centerX + centerY * centerY);
    final isBlackAndWhite = config.photoMode == PhotoMode.blackAndWhite;
    
    for (int y = 0; y < image.height; y++) {
      for (int x = 0; x < image.width; x++) {
        final pixel = image.getPixel(x, y);
        var r = pixel.r.toInt();
        var g = pixel.g.toInt();
        var b = pixel.b.toInt();
        
        // Skip color effects if in B&W mode (image is already grayscale)
        if (!isBlackAndWhite) {
          // Apply desaturation
          if (config.vintageDesaturation > 0) {
            final gray = (0.299 * r + 0.587 * g + 0.114 * b).round();
            r = (r * (1 - config.vintageDesaturation) + gray * config.vintageDesaturation).round();
            g = (g * (1 - config.vintageDesaturation) + gray * config.vintageDesaturation).round();
            b = (b * (1 - config.vintageDesaturation) + gray * config.vintageDesaturation).round();
          }
          
          // Apply sepia tone (based on intensity)
          if (config.vintageSepiaIntensity > 0) {
            final tr = (0.393 * r + 0.769 * g + 0.189 * b);
            final tg = (0.349 * r + 0.686 * g + 0.168 * b);
            final tb = (0.272 * r + 0.534 * g + 0.131 * b);
            
            r = (r * (1 - config.vintageSepiaIntensity) + tr * config.vintageSepiaIntensity).round();
            g = (g * (1 - config.vintageSepiaIntensity) + tg * config.vintageSepiaIntensity).round();
            b = (b * (1 - config.vintageSepiaIntensity) + tb * config.vintageSepiaIntensity).round();
          }
          
          // Apply warmth (temperature shift)
          if (config.vintageWarmth != 0) {
            final warmth = config.vintageWarmth / 100.0;
            if (warmth > 0) {
              // Warmer (more red/yellow)
              r = ((r + warmth * 20).clamp(0, 255)).round();
              b = ((b - warmth * 10).clamp(0, 255)).round();
            } else {
              // Cooler (more blue)
              r = ((r + warmth * 20).clamp(0, 255)).round();
              b = ((b - warmth * 10).clamp(0, 255)).round();
            }
          }
        }
        
        // Apply contrast
        if (config.vintageContrast != 0) {
          final contrastFactor = (100.0 + config.vintageContrast) / 100.0;
          r = ((r - 128) * contrastFactor + 128).clamp(0, 255).round();
          g = ((g - 128) * contrastFactor + 128).clamp(0, 255).round();
          b = ((b - 128) * contrastFactor + 128).clamp(0, 255).round();
        }
        
        // Apply brightness
        if (config.vintageBrightness != 0) {
          final brightnessOffset = config.vintageBrightness * 2.55;
          r = (r + brightnessOffset).clamp(0, 255).round();
          g = (g + brightnessOffset).clamp(0, 255).round();
          b = (b + brightnessOffset).clamp(0, 255).round();
        }
        
        // Add grain
        if (config.vintageGrainAmount > 0) {
          final grain = (random.nextDouble() * config.vintageGrainAmount * 2 - config.vintageGrainAmount).round();
          r = ((r + grain).clamp(0, 255)).round();
          g = ((g + grain).clamp(0, 255)).round();
          b = ((b + grain).clamp(0, 255)).round();
        }
        
        // Apply vignette
        if (config.vintageVignette > 0) {
          final distX = x - centerX;
          final distY = y - centerY;
          final dist = math.sqrt(distX * distX + distY * distY);
          final vignetteFactor = 1.0 - (dist / maxDist) * config.vintageVignette;
          
          r = (r * vignetteFactor).clamp(0, 255).round();
          g = (g * vignetteFactor).clamp(0, 255).round();
          b = (b * vignetteFactor).clamp(0, 255).round();
        }
        
        image.setPixelRgba(x, y, r, g, b, 255);
      }
    }
    return image;
  }

  /// Apply standard filter with configurable parameters
  img.Image _applyStandardFilter(img.Image image, FilterConfig config) {
    for (int y = 0; y < image.height; y++) {
      for (int x = 0; x < image.width; x++) {
        final pixel = image.getPixel(x, y);
        var r = pixel.r.toInt();
        var g = pixel.g.toInt();
        var b = pixel.b.toInt();
        
        // Apply contrast
        if (config.standardContrast != 0) {
          final contrastFactor = (100.0 + config.standardContrast) / 100.0;
          r = ((r - 128) * contrastFactor + 128).clamp(0, 255).round();
          g = ((g - 128) * contrastFactor + 128).clamp(0, 255).round();
          b = ((b - 128) * contrastFactor + 128).clamp(0, 255).round();
        }
        
        // Apply saturation
        if (config.standardSaturation != 0) {
          final saturationFactor = (100.0 + config.standardSaturation) / 100.0;
          final gray = (0.299 * r + 0.587 * g + 0.114 * b).round();
          r = ((r - gray) * saturationFactor + gray).clamp(0, 255).round();
          g = ((g - gray) * saturationFactor + gray).clamp(0, 255).round();
          b = ((b - gray) * saturationFactor + gray).clamp(0, 255).round();
        }
        
        // Apply brightness
        if (config.standardBrightness != 0) {
          final brightnessOffset = config.standardBrightness * 2.55;
          r = (r + brightnessOffset).clamp(0, 255).round();
          g = (g + brightnessOffset).clamp(0, 255).round();
          b = (b + brightnessOffset).clamp(0, 255).round();
        }
        
        // Apply sharpness (simplified - would need convolution for proper sharpening)
        if (config.standardSharpness > 0 && x > 0 && y > 0 && x < image.width - 1 && y < image.height - 1) {
          // Simple unsharp mask approximation
          final sharpnessFactor = config.standardSharpness / 100.0;
          final center = (r + g + b) / 3.0;
          final neighbor = image.getPixel(x - 1, y - 1);
          final neighborAvg = (neighbor.r + neighbor.g + neighbor.b) / 3.0;
          final diff = (center - neighborAvg) * sharpnessFactor;
          
          r = (r + diff).clamp(0, 255).round();
          g = (g + diff).clamp(0, 255).round();
          b = (b + diff).clamp(0, 255).round();
        }
        
        image.setPixelRgba(x, y, r, g, b, 255);
      }
    }
    return image;
  }

  /// Apply advanced color grading (tone curves, RGB channels, split toning, color temperature)
  /// Note: Skips color adjustments if in B&W mode
  img.Image _applyAdvancedColorGrading(img.Image image, FilterConfig config) {
    final isBlackAndWhite = config.photoMode == PhotoMode.blackAndWhite;
    
    for (int y = 0; y < image.height; y++) {
      for (int x = 0; x < image.width; x++) {
        final pixel = image.getPixel(x, y);
        var r = pixel.r.toInt();
        var g = pixel.g.toInt();
        var b = pixel.b.toInt();
        final a = pixel.a.toInt();
        
        // Calculate luminance for tone curve
        final luminance = (0.299 * r + 0.587 * g + 0.114 * b) / 255.0;
        
        // Apply tone curves (shadows, midtones, highlights)
        double toneAdjustment = 0.0;
        if (luminance < 0.33) {
          // Shadows
          toneAdjustment = config.shadowsCurve / 100.0;
        } else if (luminance < 0.66) {
          // Midtones
          toneAdjustment = config.midtonesCurve / 100.0;
        } else {
          // Highlights
          toneAdjustment = config.highlightsCurve / 100.0;
        }
        
        if (toneAdjustment != 0) {
          r = ((r - 128) * (1.0 + toneAdjustment) + 128).clamp(0, 255).round();
          g = ((g - 128) * (1.0 + toneAdjustment) + 128).clamp(0, 255).round();
          b = ((b - 128) * (1.0 + toneAdjustment) + 128).clamp(0, 255).round();
        }
        
        // Skip color adjustments if in B&W mode
        if (!isBlackAndWhite) {
          // Apply RGB channel adjustments
          if (config.redChannel != 0) {
            final factor = (100.0 + config.redChannel) / 100.0;
            r = (r * factor).clamp(0, 255).round();
          }
          if (config.greenChannel != 0) {
            final factor = (100.0 + config.greenChannel) / 100.0;
            g = (g * factor).clamp(0, 255).round();
          }
          if (config.blueChannel != 0) {
            final factor = (100.0 + config.blueChannel) / 100.0;
            b = (b * factor).clamp(0, 255).round();
          }
          
          // Apply split toning (shadows and highlights tint)
          if (luminance < 0.5 && config.shadowsTint != 0) {
            // Shadows tint
            final tint = config.shadowsTint / 100.0;
            if (tint > 0) {
              // Warm (orange)
              r = ((r + tint * 15).clamp(0, 255)).round();
              b = ((b - tint * 10).clamp(0, 255)).round();
            } else {
              // Cool (blue)
              r = ((r + tint * 15).clamp(0, 255)).round();
              b = ((b - tint * 10).clamp(0, 255)).round();
            }
          } else if (luminance >= 0.5 && config.highlightsTint != 0) {
            // Highlights tint
            final tint = config.highlightsTint / 100.0;
            if (tint > 0) {
              // Warm (orange)
              r = ((r + tint * 15).clamp(0, 255)).round();
              b = ((b - tint * 10).clamp(0, 255)).round();
            } else {
              // Cool (blue)
              r = ((r + tint * 15).clamp(0, 255)).round();
              b = ((b - tint * 10).clamp(0, 255)).round();
            }
          }
          
          // Apply color temperature (more granular than warmth)
          if (config.colorTemperature != 5500.0) {
            final temp = config.colorTemperature;
            double tempAdjustment;
            if (temp < 5500) {
              // Warmer (lower temp = more orange)
              tempAdjustment = (5500 - temp) / 5500.0;
              r = ((r + tempAdjustment * 30).clamp(0, 255)).round();
              b = ((b - tempAdjustment * 20).clamp(0, 255)).round();
            } else {
              // Cooler (higher temp = more blue)
              tempAdjustment = (temp - 5500) / 2500.0;
              r = ((r - tempAdjustment * 20).clamp(0, 255)).round();
              b = ((b + tempAdjustment * 30).clamp(0, 255)).round();
            }
          }
        }
        
        image.setPixelRgba(x, y, r, g, b, a);
      }
    }
    return image;
  }

  /// Apply advanced effects (grain, vignette, chromatic aberration, blur, film stock)
  img.Image _applyAdvancedEffects(img.Image image, FilterConfig config) {
    final random = math.Random();
    final centerX = image.width / 2.0;
    final centerY = image.height / 2.0;
    final maxDist = math.sqrt(centerX * centerX + centerY * centerY);
    
    // Apply advanced grain (type and size)
    if (config.grainType > 0 && config.grainSize > 0) {
      final grainAmount = config.vintageGrainAmount > 0 ? config.vintageGrainAmount : 10.0;
      final grainPattern = config.grainType.round();
      
      for (int y = 0; y < image.height; y++) {
        for (int x = 0; x < image.width; x++) {
          final pixel = image.getPixel(x, y);
          var r = pixel.r.toInt();
          var g = pixel.g.toInt();
          var b = pixel.b.toInt();
          
          double grain = 0.0;
          if (grainPattern == 0) {
            // Uniform grain
            grain = (random.nextDouble() * 2 - 1) * grainAmount * config.grainSize;
          } else if (grainPattern == 1) {
            // Film-like grain (more in shadows)
            final luminance = (0.299 * r + 0.587 * g + 0.114 * b) / 255.0;
            final grainIntensity = (1.0 - luminance) * 1.5; // More grain in dark areas
            grain = (random.nextDouble() * 2 - 1) * grainAmount * config.grainSize * grainIntensity;
          } else {
            // Coarse grain
            grain = (random.nextDouble() * 2 - 1) * grainAmount * config.grainSize * 1.5;
          }
          
          r = ((r + grain).clamp(0, 255)).round();
          g = ((g + grain).clamp(0, 255)).round();
          b = ((b + grain).clamp(0, 255)).round();
          
          image.setPixelRgba(x, y, r, g, b, pixel.a.toInt());
        }
      }
    }
    
    // Apply advanced vignette (with size control)
    if (config.vignetteSize > 0) {
      final vignetteIntensity = config.vintageVignette > 0 ? config.vintageVignette : 0.2;
      
      for (int y = 0; y < image.height; y++) {
        for (int x = 0; x < image.width; x++) {
          final pixel = image.getPixel(x, y);
          var r = pixel.r.toInt();
          var g = pixel.g.toInt();
          var b = pixel.b.toInt();
          
          final distX = x - centerX;
          final distY = y - centerY;
          final dist = math.sqrt(distX * distX + distY * distY);
          final normalizedDist = dist / maxDist;
          
          // Apply vignette size - vignette starts at config.vignetteSize distance
          double vignetteFactor = 1.0;
          if (normalizedDist > config.vignetteSize) {
            final vignetteDist = (normalizedDist - config.vignetteSize) / (1.0 - config.vignetteSize);
            vignetteFactor = 1.0 - (vignetteDist * vignetteIntensity);
          }
          
          r = (r * vignetteFactor).clamp(0, 255).round();
          g = (g * vignetteFactor).clamp(0, 255).round();
          b = (b * vignetteFactor).clamp(0, 255).round();
          
          image.setPixelRgba(x, y, r, g, b, pixel.a.toInt());
        }
      }
    }
    
    // Apply chromatic aberration (color fringing at edges)
    if (config.chromaticAberration > 0) {
      for (int y = 0; y < image.height; y++) {
        for (int x = 0; x < image.width; x++) {
          final pixel = image.getPixel(x, y);
          final distX = x - centerX;
          final distY = y - centerY;
          final dist = math.sqrt(distX * distX + distY * distY);
          final normalizedDist = dist / maxDist;
          
          if (normalizedDist > 0.7) {
            // Apply chromatic aberration at edges
            final aberration = (normalizedDist - 0.7) * config.chromaticAberration * 2.0;
            final offsetX = (distX / dist * aberration * 2).round();
            final offsetY = (distY / dist * aberration * 2).round();
            
            var r = pixel.r.toInt();
            var g = pixel.g.toInt();
            var b = pixel.b.toInt();
            
            // Shift red channel outward, blue channel inward
            if (x + offsetX >= 0 && x + offsetX < image.width && 
                y + offsetY >= 0 && y + offsetY < image.height) {
              final redPixel = image.getPixel(x + offsetX, y + offsetY);
              r = redPixel.r.toInt();
            }
            if (x - offsetX >= 0 && x - offsetX < image.width && 
                y - offsetY >= 0 && y - offsetY < image.height) {
              final bluePixel = image.getPixel(x - offsetX, y - offsetY);
              b = bluePixel.b.toInt();
            }
            
            image.setPixelRgba(x, y, r, g, b, pixel.a.toInt());
          }
        }
      }
    }
    
    // Apply blur (simplified box blur)
    if (config.blurRadius > 0) {
      final radius = config.blurRadius.round();
      if (radius > 0) {
        // Simple box blur - average pixels in radius
        final blurred = img.copyResize(image, width: image.width, height: image.height);
        for (int y = radius; y < image.height - radius; y++) {
          for (int x = radius; x < image.width - radius; x++) {
            int rSum = 0, gSum = 0, bSum = 0, count = 0;
            for (int dy = -radius; dy <= radius; dy++) {
              for (int dx = -radius; dx <= radius; dx++) {
                final p = image.getPixel(x + dx, y + dy);
                rSum += p.r.toInt();
                gSum += p.g.toInt();
                bSum += p.b.toInt();
                count++;
              }
            }
            blurred.setPixelRgba(
              x, y,
              (rSum / count).round(),
              (gSum / count).round(),
              (bSum / count).round(),
              image.getPixel(x, y).a.toInt(),
            );
          }
        }
        image = blurred;
      }
    }
    
    // Apply film stock simulation (color grading presets)
    if (config.filmStock > 0) {
      final stock = config.filmStock.round();
      for (int y = 0; y < image.height; y++) {
        for (int x = 0; x < image.width; x++) {
          final pixel = image.getPixel(x, y);
          var r = pixel.r.toInt();
          var g = pixel.g.toInt();
          var b = pixel.b.toInt();
          
          if (stock == 1) {
            // Kodak - warm, high contrast
            r = ((r * 1.05).clamp(0, 255)).round();
            g = ((g * 1.02).clamp(0, 255)).round();
            b = ((b * 0.98).clamp(0, 255)).round();
          } else if (stock == 2) {
            // Fuji - cooler, vibrant
            r = ((r * 0.98).clamp(0, 255)).round();
            g = ((g * 1.03).clamp(0, 255)).round();
            b = ((b * 1.05).clamp(0, 255)).round();
          } else if (stock == 3) {
            // Agfa - muted, desaturated
            final gray = (0.299 * r + 0.587 * g + 0.114 * b).round();
            r = ((r * 0.9 + gray * 0.1).clamp(0, 255)).round();
            g = ((g * 0.9 + gray * 0.1).clamp(0, 255)).round();
            b = ((b * 0.9 + gray * 0.1).clamp(0, 255)).round();
          }
          
          image.setPixelRgba(x, y, r, g, b, pixel.a.toInt());
        }
      }
    }
    
    return image;
  }

  void disposeCamera() {
    _controller?.dispose();
    _controller = null;
    _isInitialized = false;
    notifyListeners();
  }

  @override
  void dispose() {
    disposeCamera();
    super.dispose();
  }
}


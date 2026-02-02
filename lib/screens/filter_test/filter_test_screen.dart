import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../models/filter_config.dart';
import '../../models/roll_model.dart';
import '../../services/camera_service.dart';

/// Filter Testing Screen
/// 
/// Use this screen to:
/// 1. Load a test image
/// 2. Apply filters with different parameters
/// 3. Adjust parameters with sliders
/// 4. See results in real-time
/// 5. Fine-tune until you get the desired effect
class FilterTestScreen extends StatefulWidget {
  const FilterTestScreen({super.key});

  @override
  State<FilterTestScreen> createState() => _FilterTestScreenState();
}

class _FilterTestScreenState extends State<FilterTestScreen> {
  File? _testImage;
  File? _processedImage;
  bool _isProcessing = false;
  
  FilterConfig _currentConfig = FilterConfig.vintageColor();

  Future<void> _pickTestImage() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: ImageSource.gallery);
    
    if (pickedFile != null) {
      setState(() {
        _testImage = File(pickedFile.path);
        _processedImage = null;
      });
    }
  }

  Future<void> _applyFilter() async {
    if (_testImage == null) return;

    setState(() => _isProcessing = true);

    try {
      final cameraService = Provider.of<CameraService>(context, listen: false);
      final processed = await cameraService.applyFilterToFile(
        _testImage!,
        config: _currentConfig,
      );

      setState(() {
        _processedImage = processed;
        _isProcessing = false;
      });
    } catch (e) {
      setState(() => _isProcessing = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Filter Testing & Tuning'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Image Selection
            ElevatedButton.icon(
              onPressed: _pickTestImage,
              icon: const Icon(Icons.image),
              label: const Text('Pick Test Image'),
            ),
            const SizedBox(height: 16),
            
            // Image Preview
            if (_testImage != null) ...[
              Row(
                children: [
                  Expanded(
                    child: Column(
                      children: [
                        const Text('Original', style: TextStyle(fontWeight: FontWeight.bold)),
                        const SizedBox(height: 8),
                        GestureDetector(
                          onTap: () => _showFullScreenImage(_testImage!, 'Original'),
                          child: Image.file(_testImage!, height: 200, fit: BoxFit.contain),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      children: [
                        const Text('Filtered', style: TextStyle(fontWeight: FontWeight.bold)),
                        const SizedBox(height: 8),
                        if (_isProcessing)
                          const CircularProgressIndicator()
                        else if (_processedImage != null)
                          GestureDetector(
                            onTap: () => _showFullScreenImage(_processedImage!, 'Filtered'),
                            child: Image.file(_processedImage!, height: 200, fit: BoxFit.contain),
                          )
                        else
                          Container(
                            height: 200,
                            color: Colors.grey[200],
                            child: const Center(child: Text('Apply filter to see result')),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _isProcessing ? null : _applyFilter,
                      child: _isProcessing
                          ? const CircularProgressIndicator()
                          : const Text('Apply Filter'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (_processedImage != null)
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () => _showFullScreenImage(_processedImage!, 'Filtered Result'),
                        icon: const Icon(Icons.fullscreen),
                        label: const Text('Full Screen'),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 24),
            ],

            // Filter Mode Selection
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Filter Mode', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: ChoiceChip(
                            label: const Text('Color'),
                            selected: _currentConfig.photoMode == PhotoMode.color,
                            onSelected: (selected) {
                              if (selected) {
                                setState(() {
                                  _currentConfig = _currentConfig.copyWith(photoMode: PhotoMode.color);
                                });
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ChoiceChip(
                            label: const Text('B&W'),
                            selected: _currentConfig.photoMode == PhotoMode.blackAndWhite,
                            onSelected: (selected) {
                              if (selected) {
                                setState(() {
                                  _currentConfig = _currentConfig.copyWith(photoMode: PhotoMode.blackAndWhite);
                                });
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: ChoiceChip(
                            label: const Text('Standard'),
                            selected: _currentConfig.filterType == FilterType.standard,
                            onSelected: (selected) {
                              if (selected) {
                                setState(() {
                                  _currentConfig = _currentConfig.copyWith(filterType: FilterType.standard);
                                });
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ChoiceChip(
                            label: const Text('Vintage'),
                            selected: _currentConfig.filterType == FilterType.grainyVintage,
                            onSelected: (selected) {
                              if (selected) {
                                setState(() {
                                  _currentConfig = _currentConfig.copyWith(filterType: FilterType.grainyVintage);
                                });
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Parameter Sliders
            if (_currentConfig.filterType == FilterType.grainyVintage) ...[
              _buildParameterSection('Vintage Filter Parameters', [
                _buildSlider(
                  'Sepia Intensity',
                  _currentConfig.vintageSepiaIntensity,
                  0.0,
                  1.0,
                  (value) => setState(() {
                    _currentConfig = _currentConfig.copyWith(vintageSepiaIntensity: value);
                  }),
                ),
                _buildSlider(
                  'Grain Amount',
                  _currentConfig.vintageGrainAmount,
                  0.0,
                  50.0,
                  (value) => setState(() {
                    _currentConfig = _currentConfig.copyWith(vintageGrainAmount: value);
                  }),
                ),
                _buildSlider(
                  'Desaturation',
                  _currentConfig.vintageDesaturation,
                  0.0,
                  1.0,
                  (value) => setState(() {
                    _currentConfig = _currentConfig.copyWith(vintageDesaturation: value);
                  }),
                ),
                _buildSlider(
                  'Warmth',
                  _currentConfig.vintageWarmth,
                  -100.0,
                  100.0,
                  (value) => setState(() {
                    _currentConfig = _currentConfig.copyWith(vintageWarmth: value);
                  }),
                ),
                _buildSlider(
                  'Contrast',
                  _currentConfig.vintageContrast,
                  -100.0,
                  100.0,
                  (value) => setState(() {
                    _currentConfig = _currentConfig.copyWith(vintageContrast: value);
                  }),
                ),
                _buildSlider(
                  'Brightness',
                  _currentConfig.vintageBrightness,
                  -100.0,
                  100.0,
                  (value) => setState(() {
                    _currentConfig = _currentConfig.copyWith(vintageBrightness: value);
                  }),
                ),
                _buildSlider(
                  'Vignette',
                  _currentConfig.vintageVignette,
                  0.0,
                  1.0,
                  (value) => setState(() {
                    _currentConfig = _currentConfig.copyWith(vintageVignette: value);
                  }),
                ),
              ]),
            ] else ...[
              _buildParameterSection('Standard Filter Parameters', [
                _buildSlider(
                  'Contrast',
                  _currentConfig.standardContrast,
                  -100.0,
                  100.0,
                  (value) => setState(() {
                    _currentConfig = _currentConfig.copyWith(standardContrast: value);
                  }),
                ),
                _buildSlider(
                  'Saturation',
                  _currentConfig.standardSaturation,
                  -100.0,
                  100.0,
                  (value) => setState(() {
                    _currentConfig = _currentConfig.copyWith(standardSaturation: value);
                  }),
                ),
                _buildSlider(
                  'Brightness',
                  _currentConfig.standardBrightness,
                  -100.0,
                  100.0,
                  (value) => setState(() {
                    _currentConfig = _currentConfig.copyWith(standardBrightness: value);
                  }),
                ),
                _buildSlider(
                  'Sharpness',
                  _currentConfig.standardSharpness,
                  0.0,
                  100.0,
                  (value) => setState(() {
                    _currentConfig = _currentConfig.copyWith(standardSharpness: value);
                  }),
                ),
              ]),
            ],

            if (_currentConfig.photoMode == PhotoMode.blackAndWhite) ...[
              _buildParameterSection('Black & White Parameters', [
                _buildSlider(
                  'Contrast',
                  _currentConfig.bwContrast,
                  -100.0,
                  100.0,
                  (value) => setState(() {
                    _currentConfig = _currentConfig.copyWith(bwContrast: value);
                  }),
                ),
                _buildSlider(
                  'Brightness',
                  _currentConfig.bwBrightness,
                  -100.0,
                  100.0,
                  (value) => setState(() {
                    _currentConfig = _currentConfig.copyWith(bwBrightness: value);
                  }),
                ),
                _buildSlider(
                  'Gamma',
                  _currentConfig.bwGamma,
                  0.1,
                  3.0,
                  (value) => setState(() {
                    _currentConfig = _currentConfig.copyWith(bwGamma: value);
                  }),
                ),
              ]),
            ],

            // Advanced Color Grading Parameters (always available)
            _buildParameterSection('Advanced Color Grading', [
              _buildSlider(
                'Shadows Curve',
                _currentConfig.shadowsCurve,
                -100.0,
                100.0,
                (value) => setState(() {
                  _currentConfig = _currentConfig.copyWith(shadowsCurve: value);
                }),
              ),
              _buildSlider(
                'Midtones Curve',
                _currentConfig.midtonesCurve,
                -100.0,
                100.0,
                (value) => setState(() {
                  _currentConfig = _currentConfig.copyWith(midtonesCurve: value);
                }),
              ),
              _buildSlider(
                'Highlights Curve',
                _currentConfig.highlightsCurve,
                -100.0,
                100.0,
                (value) => setState(() {
                  _currentConfig = _currentConfig.copyWith(highlightsCurve: value);
                }),
              ),
              _buildSlider(
                'Red Channel',
                _currentConfig.redChannel,
                -100.0,
                100.0,
                (value) => setState(() {
                  _currentConfig = _currentConfig.copyWith(redChannel: value);
                }),
              ),
              _buildSlider(
                'Green Channel',
                _currentConfig.greenChannel,
                -100.0,
                100.0,
                (value) => setState(() {
                  _currentConfig = _currentConfig.copyWith(greenChannel: value);
                }),
              ),
              _buildSlider(
                'Blue Channel',
                _currentConfig.blueChannel,
                -100.0,
                100.0,
                (value) => setState(() {
                  _currentConfig = _currentConfig.copyWith(blueChannel: value);
                }),
              ),
              _buildSlider(
                'Shadows Tint',
                _currentConfig.shadowsTint,
                -100.0,
                100.0,
                (value) => setState(() {
                  _currentConfig = _currentConfig.copyWith(shadowsTint: value);
                }),
              ),
              _buildSlider(
                'Highlights Tint',
                _currentConfig.highlightsTint,
                -100.0,
                100.0,
                (value) => setState(() {
                  _currentConfig = _currentConfig.copyWith(highlightsTint: value);
                }),
              ),
              _buildSliderWithFormatter(
                'Color Temperature',
                _currentConfig.colorTemperature,
                2000.0,
                8000.0,
                (value) => setState(() {
                  _currentConfig = _currentConfig.copyWith(colorTemperature: value);
                }),
                (value) => '${value.round()}K',
              ),
            ]),

            // Advanced Effects Parameters
            _buildParameterSection('Advanced Effects', [
              _buildSlider(
                'Grain Type',
                _currentConfig.grainType,
                0.0,
                2.0,
                (value) => setState(() {
                  _currentConfig = _currentConfig.copyWith(grainType: value);
                }),
              ),
              _buildSlider(
                'Grain Size',
                _currentConfig.grainSize,
                0.5,
                3.0,
                (value) => setState(() {
                  _currentConfig = _currentConfig.copyWith(grainSize: value);
                }),
              ),
              _buildSlider(
                'Vignette Size',
                _currentConfig.vignetteSize,
                0.0,
                1.0,
                (value) => setState(() {
                  _currentConfig = _currentConfig.copyWith(vignetteSize: value);
                }),
              ),
              _buildSlider(
                'Chromatic Aberration',
                _currentConfig.chromaticAberration,
                0.0,
                1.0,
                (value) => setState(() {
                  _currentConfig = _currentConfig.copyWith(chromaticAberration: value);
                }),
              ),
              _buildSlider(
                'Blur Radius',
                _currentConfig.blurRadius,
                0.0,
                5.0,
                (value) => setState(() {
                  _currentConfig = _currentConfig.copyWith(blurRadius: value);
                }),
              ),
              _buildSlider(
                'Film Stock',
                _currentConfig.filmStock,
                0.0,
                3.0,
                (value) => setState(() {
                  _currentConfig = _currentConfig.copyWith(filmStock: value);
                }),
              ),
            ]),

            const SizedBox(height: 24),
            // Export Configuration
            Card(
              color: Colors.blue[50],
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Current Configuration Values',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _currentConfig.toJson().toString(),
                      style: const TextStyle(fontSize: 12, fontFamily: 'monospace'),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Copy these values and update FilterConfig defaults when satisfied.',
                      style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildParameterSection(String title, List<Widget> sliders) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            ...sliders,
          ],
        ),
      ),
    );
  }

  Widget _buildSlider(
    String label,
    double value,
    double min,
    double max,
    ValueChanged<double> onChanged,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(label),
              Text(
                value.toStringAsFixed(1),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ],
          ),
          Slider(
            value: value,
            min: min,
            max: max,
            divisions: ((max - min) / 0.1).round(),
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }

  Widget _buildSliderWithFormatter(
    String label,
    double value,
    double min,
    double max,
    ValueChanged<double> onChanged,
    String Function(double) formatter,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(label),
              Text(
                formatter(value),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ],
          ),
          Slider(
            value: value,
            min: min,
            max: max,
            divisions: ((max - min) / 10).round(),
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }

  void _showFullScreenImage(File imageFile, String title) {
    showDialog(
      context: context,
      barrierColor: Colors.black87,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: EdgeInsets.zero,
        child: Stack(
          children: [
            Center(
              child: InteractiveViewer(
                minScale: 0.5,
                maxScale: 4.0,
                child: Image.file(
                  imageFile,
                  fit: BoxFit.contain,
                ),
              ),
            ),
            Positioned(
              top: 40,
              right: 20,
              child: IconButton(
                icon: const Icon(Icons.close, color: Colors.white, size: 30),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
            Positioned(
              top: 40,
              left: 20,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  title,
                  style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}


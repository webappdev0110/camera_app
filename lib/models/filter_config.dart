import 'roll_model.dart';

/// Filter configuration model for easy tuning
/// 
/// This class contains ALL parameters that can be adjusted to fine-tune filters.
/// Test with real images and adjust these values until you get the desired effect.
class FilterConfig {
  // Photo Mode: Color or Black & White
  final PhotoMode photoMode;
  
  // Filter Type: Standard or Grainy Vintage
  final FilterType filterType;
  
  // ========== BLACK & WHITE FILTER PARAMETERS ==========
  
  /// Contrast adjustment for B&W
  /// Range: -100 to 100
  /// 0 = no change, positive = more contrast, negative = less contrast
  final double bwContrast;
  
  /// Brightness adjustment for B&W
  /// Range: -100 to 100
  /// 0 = no change, positive = brighter, negative = darker
  final double bwBrightness;
  
  /// Gamma correction for B&W
  /// Range: 0.1 to 3.0
  /// 1.0 = no change, <1.0 = brighter, >1.0 = darker
  final double bwGamma;
  
  // ========== VINTAGE FILTER PARAMETERS ==========
  
  /// Sepia tone intensity
  /// Range: 0.0 to 1.0
  /// 0.0 = no sepia, 1.0 = full sepia effect
  final double vintageSepiaIntensity;
  
  /// Grain/noise amount
  /// Range: 0 to 50
  /// 0 = no grain, higher = more grain/noise
  final double vintageGrainAmount;
  
  /// Saturation reduction
  /// Range: 0.0 to 1.0
  /// 0.0 = full color, 1.0 = fully desaturated
  final double vintageDesaturation;
  
  /// Warmth/temperature shift
  /// Range: -100 to 100
  /// Negative = cooler (blue), positive = warmer (orange/yellow)
  final double vintageWarmth;
  
  /// Contrast adjustment for vintage
  /// Range: -100 to 100
  final double vintageContrast;
  
  /// Brightness adjustment for vintage
  /// Range: -100 to 100
  final double vintageBrightness;
  
  /// Vignette (dark edges) intensity
  /// Range: 0.0 to 1.0
  /// 0.0 = no vignette, 1.0 = strong vignette
  final double vintageVignette;
  
  // ========== STANDARD FILTER PARAMETERS ==========
  
  /// Contrast adjustment for standard filter
  /// Range: -100 to 100
  final double standardContrast;
  
  /// Saturation adjustment for standard filter
  /// Range: -100 to 100
  /// Negative = less saturated, positive = more saturated
  final double standardSaturation;
  
  /// Brightness adjustment for standard filter
  /// Range: -100 to 100
  final double standardBrightness;
  
  /// Sharpness for standard filter
  /// Range: 0 to 100
  /// 0 = no sharpening, higher = more sharp
  final double standardSharpness;

  // ========== ADVANCED COLOR GRADING PARAMETERS ==========
  
  /// Shadows curve adjustment (tone curve for dark areas)
  /// Range: -100 to 100
  /// Negative = lift shadows, positive = darken shadows
  final double shadowsCurve;
  
  /// Midtones curve adjustment (tone curve for mid-range)
  /// Range: -100 to 100
  /// Negative = darken midtones, positive = brighten midtones
  final double midtonesCurve;
  
  /// Highlights curve adjustment (tone curve for bright areas)
  /// Range: -100 to 100
  /// Negative = brighten highlights, positive = darken highlights
  final double highlightsCurve;
  
  /// Red channel adjustment (HSL)
  /// Range: -100 to 100
  /// Negative = less red, positive = more red
  final double redChannel;
  
  /// Green channel adjustment (HSL)
  /// Range: -100 to 100
  /// Negative = less green, positive = more green
  final double greenChannel;
  
  /// Blue channel adjustment (HSL)
  /// Range: -100 to 100
  /// Negative = less blue, positive = more blue
  final double blueChannel;
  
  /// Shadows tint (color cast in shadows)
  /// Range: -100 to 100
  /// Negative = cool (blue), positive = warm (orange)
  final double shadowsTint;
  
  /// Highlights tint (color cast in highlights)
  /// Range: -100 to 100
  /// Negative = cool (blue), positive = warm (orange)
  final double highlightsTint;
  
  /// Color temperature (more granular than warmth)
  /// Range: 2000 to 8000 (Kelvin)
  /// Lower = warmer, higher = cooler
  final double colorTemperature;
  
  /// Grain type/pattern (0=uniform, 1=film-like, 2=coarse)
  /// Range: 0 to 2
  final double grainType;
  
  /// Grain size (pixel size of grain)
  /// Range: 0.5 to 3.0
  final double grainSize;
  
  /// Vignette size (how far from center vignette starts)
  /// Range: 0.0 to 1.0
  /// 0.0 = full image, 1.0 = very tight center
  final double vignetteSize;
  
  /// Chromatic aberration intensity
  /// Range: 0.0 to 1.0
  /// 0.0 = none, 1.0 = strong color fringing
  final double chromaticAberration;
  
  /// Blur radius (for soft focus effects)
  /// Range: 0.0 to 5.0
  /// 0.0 = no blur, higher = more blur
  final double blurRadius;
  
  /// Film stock simulation (0=none, 1=Kodak, 2=Fuji, 3=Agfa)
  /// Range: 0 to 3
  final double filmStock;

  FilterConfig({
    required this.photoMode,
    required this.filterType,
    // B&W defaults - ADJUST THESE
    this.bwContrast = 10.0,
    this.bwBrightness = 0.0,
    this.bwGamma = 1.0,
    // Vintage defaults - ADJUST THESE
    this.vintageSepiaIntensity = 0.7,
    this.vintageGrainAmount = 15.0,
    this.vintageDesaturation = 0.3,
    this.vintageWarmth = 20.0,
    this.vintageContrast = 5.0,
    this.vintageBrightness = -5.0,
    this.vintageVignette = 0.2,
    // Standard defaults - ADJUST THESE
    this.standardContrast = 5.0,
    this.standardSaturation = 0.0,
    this.standardBrightness = 0.0,
    this.standardSharpness = 10.0,
    // Advanced defaults - ADJUST THESE
    this.shadowsCurve = 0.0,
    this.midtonesCurve = 0.0,
    this.highlightsCurve = 0.0,
    this.redChannel = 0.0,
    this.greenChannel = 0.0,
    this.blueChannel = 0.0,
    this.shadowsTint = 0.0,
    this.highlightsTint = 0.0,
    this.colorTemperature = 5500.0, // Daylight
    this.grainType = 1.0, // Film-like
    this.grainSize = 1.0,
    this.vignetteSize = 0.5,
    this.chromaticAberration = 0.0,
    this.blurRadius = 0.0,
    this.filmStock = 0.0,
  });

  // Factory methods for easy preset creation
  factory FilterConfig.standardColor() {
    return FilterConfig(
      photoMode: PhotoMode.color,
      filterType: FilterType.standard,
    );
  }

  factory FilterConfig.vintageColor() {
    return FilterConfig(
      photoMode: PhotoMode.color,
      filterType: FilterType.grainyVintage,
    );
  }

  factory FilterConfig.standardBw() {
    return FilterConfig(
      photoMode: PhotoMode.blackAndWhite,
      filterType: FilterType.standard,
    );
  }

  factory FilterConfig.vintageBw() {
    return FilterConfig(
      photoMode: PhotoMode.blackAndWhite,
      filterType: FilterType.grainyVintage,
    );
  }

  // Create a copy with modified values (for tuning)
  FilterConfig copyWith({
    PhotoMode? photoMode,
    FilterType? filterType,
    double? bwContrast,
    double? bwBrightness,
    double? bwGamma,
    double? vintageSepiaIntensity,
    double? vintageGrainAmount,
    double? vintageDesaturation,
    double? vintageWarmth,
    double? vintageContrast,
    double? vintageBrightness,
    double? vintageVignette,
    double? standardContrast,
    double? standardSaturation,
    double? standardBrightness,
    double? standardSharpness,
    double? shadowsCurve,
    double? midtonesCurve,
    double? highlightsCurve,
    double? redChannel,
    double? greenChannel,
    double? blueChannel,
    double? shadowsTint,
    double? highlightsTint,
    double? colorTemperature,
    double? grainType,
    double? grainSize,
    double? vignetteSize,
    double? chromaticAberration,
    double? blurRadius,
    double? filmStock,
  }) {
    return FilterConfig(
      photoMode: photoMode ?? this.photoMode,
      filterType: filterType ?? this.filterType,
      bwContrast: bwContrast ?? this.bwContrast,
      bwBrightness: bwBrightness ?? this.bwBrightness,
      bwGamma: bwGamma ?? this.bwGamma,
      vintageSepiaIntensity: vintageSepiaIntensity ?? this.vintageSepiaIntensity,
      vintageGrainAmount: vintageGrainAmount ?? this.vintageGrainAmount,
      vintageDesaturation: vintageDesaturation ?? this.vintageDesaturation,
      vintageWarmth: vintageWarmth ?? this.vintageWarmth,
      vintageContrast: vintageContrast ?? this.vintageContrast,
      vintageBrightness: vintageBrightness ?? this.vintageBrightness,
      vintageVignette: vintageVignette ?? this.vintageVignette,
      standardContrast: standardContrast ?? this.standardContrast,
      standardSaturation: standardSaturation ?? this.standardSaturation,
      standardBrightness: standardBrightness ?? this.standardBrightness,
      standardSharpness: standardSharpness ?? this.standardSharpness,
      shadowsCurve: shadowsCurve ?? this.shadowsCurve,
      midtonesCurve: midtonesCurve ?? this.midtonesCurve,
      highlightsCurve: highlightsCurve ?? this.highlightsCurve,
      redChannel: redChannel ?? this.redChannel,
      greenChannel: greenChannel ?? this.greenChannel,
      blueChannel: blueChannel ?? this.blueChannel,
      shadowsTint: shadowsTint ?? this.shadowsTint,
      highlightsTint: highlightsTint ?? this.highlightsTint,
      colorTemperature: colorTemperature ?? this.colorTemperature,
      grainType: grainType ?? this.grainType,
      grainSize: grainSize ?? this.grainSize,
      vignetteSize: vignetteSize ?? this.vignetteSize,
      chromaticAberration: chromaticAberration ?? this.chromaticAberration,
      blurRadius: blurRadius ?? this.blurRadius,
      filmStock: filmStock ?? this.filmStock,
    );
  }

  // Export to JSON for saving configurations
  Map<String, dynamic> toJson() {
    return {
      'photoMode': photoMode.toString().split('.').last,
      'filterType': filterType.toString().split('.').last,
      'bwContrast': bwContrast,
      'bwBrightness': bwBrightness,
      'bwGamma': bwGamma,
      'vintageSepiaIntensity': vintageSepiaIntensity,
      'vintageGrainAmount': vintageGrainAmount,
      'vintageDesaturation': vintageDesaturation,
      'vintageWarmth': vintageWarmth,
      'vintageContrast': vintageContrast,
      'vintageBrightness': vintageBrightness,
      'vintageVignette': vintageVignette,
      'standardContrast': standardContrast,
      'standardSaturation': standardSaturation,
      'standardBrightness': standardBrightness,
      'standardSharpness': standardSharpness,
      'shadowsCurve': shadowsCurve,
      'midtonesCurve': midtonesCurve,
      'highlightsCurve': highlightsCurve,
      'redChannel': redChannel,
      'greenChannel': greenChannel,
      'blueChannel': blueChannel,
      'shadowsTint': shadowsTint,
      'highlightsTint': highlightsTint,
      'colorTemperature': colorTemperature,
      'grainType': grainType,
      'grainSize': grainSize,
      'vignetteSize': vignetteSize,
      'chromaticAberration': chromaticAberration,
      'blurRadius': blurRadius,
      'filmStock': filmStock,
    };
  }

  // Create from JSON
  factory FilterConfig.fromJson(Map<String, dynamic> json) {
    return FilterConfig(
      photoMode: PhotoMode.values.firstWhere(
        (e) => e.toString().split('.').last == json['photoMode'],
        orElse: () => PhotoMode.color,
      ),
      filterType: FilterType.values.firstWhere(
        (e) => e.toString().split('.').last == json['filterType'],
        orElse: () => FilterType.standard,
      ),
      bwContrast: (json['bwContrast'] ?? 10.0).toDouble(),
      bwBrightness: (json['bwBrightness'] ?? 0.0).toDouble(),
      bwGamma: (json['bwGamma'] ?? 1.0).toDouble(),
      vintageSepiaIntensity: (json['vintageSepiaIntensity'] ?? 0.7).toDouble(),
      vintageGrainAmount: (json['vintageGrainAmount'] ?? 15.0).toDouble(),
      vintageDesaturation: (json['vintageDesaturation'] ?? 0.3).toDouble(),
      vintageWarmth: (json['vintageWarmth'] ?? 20.0).toDouble(),
      vintageContrast: (json['vintageContrast'] ?? 5.0).toDouble(),
      vintageBrightness: (json['vintageBrightness'] ?? -5.0).toDouble(),
      vintageVignette: (json['vintageVignette'] ?? 0.2).toDouble(),
      standardContrast: (json['standardContrast'] ?? 5.0).toDouble(),
      standardSaturation: (json['standardSaturation'] ?? 0.0).toDouble(),
      standardBrightness: (json['standardBrightness'] ?? 0.0).toDouble(),
      standardSharpness: (json['standardSharpness'] ?? 10.0).toDouble(),
      shadowsCurve: (json['shadowsCurve'] ?? 0.0).toDouble(),
      midtonesCurve: (json['midtonesCurve'] ?? 0.0).toDouble(),
      highlightsCurve: (json['highlightsCurve'] ?? 0.0).toDouble(),
      redChannel: (json['redChannel'] ?? 0.0).toDouble(),
      greenChannel: (json['greenChannel'] ?? 0.0).toDouble(),
      blueChannel: (json['blueChannel'] ?? 0.0).toDouble(),
      shadowsTint: (json['shadowsTint'] ?? 0.0).toDouble(),
      highlightsTint: (json['highlightsTint'] ?? 0.0).toDouble(),
      colorTemperature: (json['colorTemperature'] ?? 5500.0).toDouble(),
      grainType: (json['grainType'] ?? 1.0).toDouble(),
      grainSize: (json['grainSize'] ?? 1.0).toDouble(),
      vignetteSize: (json['vignetteSize'] ?? 0.5).toDouble(),
      chromaticAberration: (json['chromaticAberration'] ?? 0.0).toDouble(),
      blurRadius: (json['blurRadius'] ?? 0.0).toDouble(),
      filmStock: (json['filmStock'] ?? 0.0).toDouble(),
    );
  }
}


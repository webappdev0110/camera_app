import 'package:flutter/foundation.dart';

enum PhotoMode { color, blackAndWhite }
enum FilterType { standard, grainyVintage }

class RollModel {
  final String id;
  final String userId;
  final PhotoMode photoMode;
  final FilterType filterType;
  final int photoCount; // Maximum photos allowed in this roll (5, 15, or 20)
  final List<String> photoPaths;
  final DateTime createdAt;
  final DateTime? completedAt;
  final bool isCompleted;
  final bool isExpired;

  RollModel({
    required this.id,
    required this.userId,
    required this.photoMode,
    required this.filterType,
    this.photoCount = 20, // Default to 20 for backward compatibility
    this.photoPaths = const [],
    required this.createdAt,
    this.completedAt,
    this.isCompleted = false,
    this.isExpired = false,
  });

  int get photosRemaining => photoCount - photoPaths.length;
  bool get isFull => photoPaths.length >= photoCount;

  factory RollModel.fromMap(Map<String, dynamic> map, String id) {
    return RollModel(
      id: id,
      userId: map['userId'] ?? '',
      photoMode: PhotoMode.values.firstWhere(
        (e) => e.toString() == 'PhotoMode.${map['photoMode']}',
        orElse: () => PhotoMode.color,
      ),
      filterType: FilterType.values.firstWhere(
        (e) => e.toString() == 'FilterType.${map['filterType']}',
        orElse: () => FilterType.standard,
      ),
      photoCount: map['photoCount'] ?? 20, // Default to 20 for backward compatibility
      photoPaths: () {
        final paths = map['photoPaths'];
        debugPrint('=== Parsing photoPaths ===');
        debugPrint('Raw paths type: ${paths.runtimeType}');
        debugPrint('Raw paths value: $paths');
        
        if (paths == null) {
          debugPrint('photoPaths is null, returning empty list');
          return <String>[];
        }
        
        if (paths is List) {
          debugPrint('photoPaths is a List with ${paths.length} items');
          // Filter out any null or empty strings, and ensure they're strings
          final validPaths = <String>[];
          for (var i = 0; i < paths.length; i++) {
            final item = paths[i];
            debugPrint('  Item $i: type=${item.runtimeType}, value=$item');
            if (item != null && item.toString().isNotEmpty) {
              validPaths.add(item.toString());
            } else {
              debugPrint('  Item $i is null or empty, skipping');
            }
          }
          debugPrint('Valid paths count: ${validPaths.length}');
          debugPrint('Valid paths: $validPaths');
          return validPaths;
        }
        
        debugPrint('photoPaths is not a List, returning empty list');
        return <String>[];
      }(),
      createdAt: map['createdAt']?.toDate() ?? DateTime.now(),
      completedAt: map['completedAt']?.toDate(),
      isCompleted: map['isCompleted'] ?? false,
      isExpired: map['isExpired'] ?? false,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'photoMode': photoMode.toString().split('.').last,
      'filterType': filterType.toString().split('.').last,
      'photoCount': photoCount,
      'photoPaths': photoPaths,
      'createdAt': createdAt,
      'completedAt': completedAt,
      'isCompleted': isCompleted,
      'isExpired': isExpired,
    };
  }
}


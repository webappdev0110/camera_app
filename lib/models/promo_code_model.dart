import 'package:cloud_firestore/cloud_firestore.dart';

class PromoCode {
  final String id;
  final String code;
  final double discountPercent;
  final DateTime? validFrom;
  final DateTime? validUntil;
  final int? maxUses;
  final int usedCount;
  final bool isActive;

  PromoCode({
    required this.id,
    required this.code,
    required this.discountPercent,
    this.validFrom,
    this.validUntil,
    this.maxUses,
    this.usedCount = 0,
    this.isActive = true,
  });

  factory PromoCode.fromMap(Map<String, dynamic> map, String id) {
    return PromoCode(
      id: id,
      code: (map['code'] ?? '').toString(),
      discountPercent: (map['discountPercent'] as num?)?.toDouble() ?? 0.0,
      validFrom: map['validFrom'] != null ? (map['validFrom'] as Timestamp).toDate() : null,
      validUntil: map['validUntil'] != null ? (map['validUntil'] as Timestamp).toDate() : null,
      maxUses: map['maxUses'] as int?,
      usedCount: (map['usedCount'] as num?)?.toInt() ?? 0,
      isActive: map['isActive'] == null ? true : map['isActive'] as bool,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'code': code.toUpperCase(),
      'discountPercent': discountPercent,
      'validFrom': validFrom,
      'validUntil': validUntil,
      'maxUses': maxUses,
      'usedCount': usedCount,
      'isActive': isActive,
    };
  }
}



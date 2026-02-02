enum OrderStatus {
  pending,      // Roll completed, waiting for address/export
  processing,   // ZIP/CSV generated, sent to lab
  printing,     // Lab is printing
  shipped,      // Lab shipped prints
  delivered,    // Prints delivered
  unlocked,     // Digital gallery unlocked
}

class OrderModel {
  final String id;
  final String userId;
  final String rollId;
  final String batchId; // Matches Firebase Order ID
  final List<String> addressIds; // 1-2 addresses
  final OrderStatus status;
  final String? trackingNumber;
  final DateTime createdAt;
  final DateTime? shippedAt;
  final DateTime? deliveredAt;
  final DateTime? unlockedAt;
  final int photoCount; // Should be 20
  final String photoMode; // 'color' or 'blackAndWhite'
  final String filterType; // 'standard' or 'grainyVintage'
  final String? zipFileUrl; // Firebase Storage URL
  final String? csvFileUrl; // Firebase Storage URL

  OrderModel({
    required this.id,
    required this.userId,
    required this.rollId,
    required this.batchId,
    required this.addressIds,
    this.status = OrderStatus.pending,
    this.trackingNumber,
    required this.createdAt,
    this.shippedAt,
    this.deliveredAt,
    this.unlockedAt,
    this.photoCount = 20,
    required this.photoMode,
    required this.filterType,
    this.zipFileUrl,
    this.csvFileUrl,
  });

  factory OrderModel.fromMap(Map<String, dynamic> map, String id) {
    return OrderModel(
      id: id,
      userId: map['userId'] ?? '',
      rollId: map['rollId'] ?? '',
      batchId: map['batchId'] ?? id, // Default to order ID if not set
      addressIds: List<String>.from(map['addressIds'] ?? []),
      status: OrderStatus.values.firstWhere(
        (e) => e.toString() == 'OrderStatus.${map['status']}',
        orElse: () => OrderStatus.pending,
      ),
      trackingNumber: map['trackingNumber'],
      createdAt: map['createdAt']?.toDate() ?? DateTime.now(),
      shippedAt: map['shippedAt']?.toDate(),
      deliveredAt: map['deliveredAt']?.toDate(),
      unlockedAt: map['unlockedAt']?.toDate(),
      photoCount: map['photoCount'] ?? 20,
      photoMode: map['photoMode'] ?? 'color',
      filterType: map['filterType'] ?? 'standard',
      zipFileUrl: map['zipFileUrl'],
      csvFileUrl: map['csvFileUrl'],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'rollId': rollId,
      'batchId': batchId,
      'addressIds': addressIds,
      'status': status.toString().split('.').last,
      'trackingNumber': trackingNumber,
      'createdAt': createdAt,
      'shippedAt': shippedAt,
      'deliveredAt': deliveredAt,
      'unlockedAt': unlockedAt,
      'photoCount': photoCount,
      'photoMode': photoMode,
      'filterType': filterType,
      'zipFileUrl': zipFileUrl,
      'csvFileUrl': csvFileUrl,
    };
  }

  String get statusDisplay {
    switch (status) {
      case OrderStatus.pending:
        return 'Pending';
      case OrderStatus.processing:
        return 'Processing';
      case OrderStatus.printing:
        return 'Printing';
      case OrderStatus.shipped:
        return 'Shipped';
      case OrderStatus.delivered:
        return 'Delivered';
      case OrderStatus.unlocked:
        return 'Unlocked';
    }
  }
}


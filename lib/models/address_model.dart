class AddressModel {
  final String id;
  final String userId;
  final String firstName;
  final String lastName;
  final String addressLine1;
  final String? addressLine2;
  final String townCity;
  final String county;
  final String postcode;
  final String phoneNumber;
  final String country;
  final bool isDefault;
  final String? label; // e.g., "Home", "Work"
  final DateTime createdAt;

  AddressModel({
    required this.id,
    required this.userId,
    required this.firstName,
    required this.lastName,
    required this.addressLine1,
    this.addressLine2,
    required this.townCity,
    required this.county,
    required this.postcode,
    required this.phoneNumber,
      required this.country,
    this.isDefault = false,
    this.label,
    required this.createdAt,
  });

  factory AddressModel.fromMap(Map<String, dynamic> map, String id) {
    return AddressModel(
      id: id,
      userId: map['userId'] ?? '',
      firstName: map['firstName'] ?? '',
      lastName: map['lastName'] ?? '',
      addressLine1: map['addressLine1'] ?? '',
      addressLine2: map['addressLine2'],
      townCity: map['townCity'] ?? '',
      county: map['county'] ?? '',
      postcode: map['postcode'] ?? '',
      phoneNumber: map['phoneNumber'] ?? '',
      country: map['country'] ?? 'United Kingdom',
      isDefault: map['isDefault'] ?? false,
      label: map['label'],
      createdAt: map['createdAt']?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'firstName': firstName,
      'lastName': lastName,
      'addressLine1': addressLine1,
      'addressLine2': addressLine2,
      'townCity': townCity,
      'county': county,
      'postcode': postcode,
      'phoneNumber': phoneNumber,
      'country': country,
      'isDefault': isDefault,
      'label': label,
      'createdAt': createdAt,
    };
  }

  // Format for CSV export
  String get fullAddress => [
        addressLine1,
        if (addressLine2 != null && addressLine2!.isNotEmpty) addressLine2,
        townCity,
        county,
        postcode,
      ].join(', ');
}


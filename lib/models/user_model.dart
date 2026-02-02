class UserModel {
  final String uid;
  final String? email;
  final String? displayName;
  final String? firstName;
  final String? lastName;
  final String? photoURL;
  final DateTime createdAt;
  final int rollsPurchased;
  final int rollsCompleted;
  final int referralsCount;
  final bool isAdmin;
  final String? adminUsername; // 'manager' or 'fortune'

  UserModel({
    required this.uid,
    this.email,
    this.displayName,
    this.firstName,
    this.lastName,
    this.photoURL,
    required this.createdAt,
    this.rollsPurchased = 0,
    this.rollsCompleted = 0,
    this.referralsCount = 0,
    this.isAdmin = false,
    this.adminUsername,
  });

  factory UserModel.fromMap(Map<String, dynamic> map, String uid) {
    return UserModel(
      uid: uid,
      email: map['email'],
      displayName: map['displayName'],
      firstName: map['firstName'],
      lastName: map['lastName'],
      photoURL: map['photoURL'],
      createdAt: map['createdAt']?.toDate() ?? DateTime.now(),
      rollsPurchased: map['rollsPurchased'] ?? 0,
      rollsCompleted: map['rollsCompleted'] ?? 0,
      referralsCount: map['referralsCount'] ?? 0,
      isAdmin: map['isAdmin'] ?? false,
      adminUsername: map['adminUsername'],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'email': email,
      'displayName': displayName,
      'firstName': firstName,
      'lastName': lastName,
      'photoURL': photoURL,
      'createdAt': createdAt,
      'rollsPurchased': rollsPurchased,
      'rollsCompleted': rollsCompleted,
      'referralsCount': referralsCount,
      'isAdmin': isAdmin,
      'adminUsername': adminUsername,
    };
  }
}


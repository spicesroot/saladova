class CustomerProfile {
  final String id;
  final String phone;
  final String? fullName;
  final String? email;
  final String wellnessGoal;
  final String status;
  final DateTime? createdAt;

  const CustomerProfile({
    required this.id,
    required this.phone,
    this.fullName,
    this.email,
    required this.wellnessGoal,
    this.status = 'ACTIVE',
    this.createdAt,
  });

  bool get isProfileComplete => fullName != null && fullName!.trim().isNotEmpty;

  String get displayName =>
      (fullName != null && fullName!.trim().isNotEmpty) ? fullName!.trim() : 'SALADOVA Member';

  CustomerProfile copyWith({
    String? id,
    String? phone,
    String? fullName,
    String? email,
    bool clearEmail = false,
    String? wellnessGoal,
    String? status,
    DateTime? createdAt,
  }) {
    return CustomerProfile(
      id: id ?? this.id,
      phone: phone ?? this.phone,
      fullName: fullName ?? this.fullName,
      email: clearEmail ? null : (email ?? this.email),
      wellnessGoal: wellnessGoal ?? this.wellnessGoal,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  factory CustomerProfile.fromJson(Map<String, dynamic> json) {
    return CustomerProfile(
      id: (json['id'] ?? '').toString(),
      phone: (json['phone'] ?? '').toString(),
      fullName: json['fullName']?.toString(),
      email: json['email']?.toString(),
      wellnessGoal: (json['wellnessGoal']?.toString()) ?? 'EVERYDAY_WELLNESS',
      status: (json['status']?.toString()) ?? 'ACTIVE',
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString())
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'phone': phone,
      'fullName': fullName,
      'email': email,
      'wellnessGoal': wellnessGoal,
      'status': status,
      if (createdAt != null) 'createdAt': createdAt!.toIso8601String(),
    };
  }
}

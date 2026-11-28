import 'admin_role.dart';

class AdminUser {
  final String id;
  final String phone;
  final String fullName;
  final String? email;
  final AdminRoleType role;
  final String rawRole;
  final bool isActive;

  const AdminUser({
    required this.id,
    required this.phone,
    required this.fullName,
    required this.role,
    required this.rawRole,
    required this.isActive,
    this.email,
  });

  factory AdminUser.fromJson(Map<String, dynamic> json) {
    final roleField = json['role'];
    final roleStr = roleField is Map<String, dynamic>
        ? (roleField['name'] ?? '').toString()
        : (roleField ?? '').toString();
    return AdminUser(
      id: (json['id'] ?? '').toString(),
      phone: (json['phone'] ?? '').toString(),
      fullName: (json['fullName'] ?? 'SALADOVA Admin').toString(),
      email: json['email']?.toString(),
      role: AdminRoleType.fromServerRole(roleStr),
      rawRole: roleStr,
      isActive: json['isActive'] != false,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'phone': phone,
        'fullName': fullName,
        'email': email,
        'role': rawRole,
        'isActive': isActive,
      };
}

enum UserRole { owner, tenant }

class AuthUser {
  const AuthUser({
    required this.id,
    required this.role,
    required this.email,
    required this.name,
    this.phone,
    this.avatarPath,
  });

  factory AuthUser.fromJson(Map<String, dynamic> json) => AuthUser(
        id: json['id'] as String,
        role: json['role'] == 'OWNER' ? UserRole.owner : UserRole.tenant,
        email: json['email'] as String,
        name: json['name'] as String,
        phone: json['phone'] as String?,
        avatarPath: json['avatarPath'] as String?,
      );

  final String id;
  final UserRole role;
  final String email;
  final String name;
  final String? phone;
  final String? avatarPath;
}

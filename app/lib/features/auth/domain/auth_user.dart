enum UserRole { owner, tenant }

class AuthUser {
  const AuthUser({
    required this.id,
    required this.role,
    required this.email,
    required this.name,
    this.phone,
    this.avatarPath,
    this.mustChangePassword = false,
  });

  factory AuthUser.fromJson(Map<String, dynamic> json) => AuthUser(
        id: json['id'] as String,
        role: json['role'] == 'OWNER' ? UserRole.owner : UserRole.tenant,
        email: json['email'] as String,
        name: json['name'] as String,
        phone: json['phone'] as String?,
        avatarPath: json['avatarPath'] as String?,
        // Tolerant read: the backend adds this flag for admin-issued temporary
        // passwords; absent (older payloads) means no forced change.
        mustChangePassword: json['mustChangePassword'] == true,
      );

  final String id;
  final UserRole role;
  final String email;
  final String name;
  final String? phone;
  final String? avatarPath;

  /// True when an admin issued this account a temporary password: the router
  /// holds the user on /profile/change-password until they set their own.
  final bool mustChangePassword;
}

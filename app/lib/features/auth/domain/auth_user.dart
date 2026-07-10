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
    this.emailVerified = true,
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
        // Tolerant read, but the OPPOSITE default: only an explicit `false`
        // counts as unverified, so legacy payloads (key absent) never nag
        // existing accounts with the verify-email banner.
        emailVerified: json['emailVerified'] != false,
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

  /// False until the user redeems the 6-digit code emailed at registration.
  /// Soft state: nothing is blocked — the UI only offers a verify nudge.
  final bool emailVerified;
}

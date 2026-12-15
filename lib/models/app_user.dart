enum UserRole { owner, service, kitchen }

extension UserRoleX on UserRole {
  String get label {
    switch (this) {
      case UserRole.owner:
        return 'Owner';
      case UserRole.service:
        return 'Service staff';
      case UserRole.kitchen:
        return 'Kitchen staff';
    }
  }

  static UserRole? fromName(String? name) {
    for (final r in UserRole.values) {
      if (r.name == name) return r;
    }
    return null;
  }
}

class AppUser {
  final int id;
  final String name;
  final String email;
  final UserRole role;
  final bool active;

  const AppUser({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.active = true,
  });

  factory AppUser.fromJson(Map<String, dynamic> json) => AppUser(
        id: json['id'] as int,
        name: (json['name'] ?? '') as String,
        email: (json['email'] ?? '') as String,
        role: UserRoleX.fromName(json['role'] as String?) ?? UserRole.service,
        active: (json['active'] ?? true) as bool,
      );
}

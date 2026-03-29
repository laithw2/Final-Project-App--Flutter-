enum UserRole {
  safetyOfficer,
  worker,
  admin,
}

class AppUser {
  final String username;
  final UserRole role;
  final String displayName;

  const AppUser({
    required this.username,
    required this.role,
    required this.displayName,
  });

  static String getHomeRoute(UserRole role) {
    switch (role) {
      case UserRole.safetyOfficer:
        return '/officer-home';
      case UserRole.worker:
        return '/worker-home';
      case UserRole.admin:
        return '/admin-home';
    }
  }
}

enum UserRole {
  safetyOfficer,
  worker,
  admin,
}

class AppUser {
  final String username;
  final UserRole role;
  final String displayName;
  final String? token;
  final String? userId;

  const AppUser({
    required this.username,
    required this.role,
    required this.displayName,
    this.token,
    this.userId,
  });

  /// Maps API role integer to [UserRole].
  /// 0 = Admin, 1 = SafetyOfficer, 2 = Worker
  static UserRole roleFromApi(int roleCode) {
    switch (roleCode) {
      case 0:
        return UserRole.admin;
      case 1:
        return UserRole.safetyOfficer;
      case 2:
        return UserRole.worker;
      default:
        return UserRole.worker;
    }
  }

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

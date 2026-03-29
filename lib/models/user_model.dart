enum UserRole {
  safetyOfficer,
  worker,
  admin,
}

class MockUser {
  final String username;
  final String password;
  final UserRole role;
  final String displayName;

  const MockUser({
    required this.username,
    required this.password,
    required this.role,
    required this.displayName,
  });
}

class MockAuthService {
  static const List<MockUser> _users = [
    MockUser(
      username: 'officer',
      password: '123456',
      role: UserRole.safetyOfficer,
      displayName: 'Safety Officer',
    ),
    MockUser(
      username: 'worker',
      password: '123456',
      role: UserRole.worker,
      displayName: 'Worker',
    ),
    MockUser(
      username: 'admin',
      password: '123456',
      role: UserRole.admin,
      displayName: 'Admin',
    ),
  ];

  static MockUser? login(String username, String password) {
    try {
      return _users.firstWhere(
        (user) => user.username == username && user.password == password,
      );
    } catch (_) {
      return null;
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

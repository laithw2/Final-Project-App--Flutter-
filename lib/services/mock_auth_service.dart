import '../models/user_model.dart';
import 'auth_service.dart';

/// Mock implementation for local development and testing.
/// Replace this with [RealAuthService] when your backend is ready.
class MockAuthService implements AuthService {
  static const _mockCredentials = [
    {'username': 'officer', 'password': '123456', 'role': UserRole.safetyOfficer, 'displayName': 'Safety Officer'},
    {'username': 'worker', 'password': '123456', 'role': UserRole.worker, 'displayName': 'Worker'},
    {'username': 'admin', 'password': '123456', 'role': UserRole.admin, 'displayName': 'Admin'},
  ];

  @override
  Future<AppUser?> login(String username, String password) async {
    // Simulate network latency
    await Future.delayed(const Duration(milliseconds: 600));

    for (final cred in _mockCredentials) {
      if (cred['username'] == username && cred['password'] == password) {
        return AppUser(
          username: cred['username'] as String,
          role: cred['role'] as UserRole,
          displayName: cred['displayName'] as String,
        );
      }
    }
    return null;
  }
}

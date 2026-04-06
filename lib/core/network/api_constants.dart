/// Central API configuration for the Salamtak backend.
class ApiConstants {
  ApiConstants._();

  static const String baseUrl = 'http://62.84.179.155:8080';

  // Auth
  static const String loginPath = '/auth/login';

  // Users (GET = list, POST = create, DELETE = remove)
  static const String usersPath = '/users';

  // Update user role
  static const String updateRolePath = '/users/updateRole';

  // Update user password
  static const String updatePasswordPath = '/users/updatePassword';
}

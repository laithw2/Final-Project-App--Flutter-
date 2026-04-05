/// Central API configuration for the Salamtak backend.
class ApiConstants {
  ApiConstants._();

  static const String baseUrl = 'http://62.84.179.155:8080';

  // Auth
  static const String loginPath = '/auth/login';

  // Users (GET = list, POST = create)
  static const String usersPath = '/users';
}

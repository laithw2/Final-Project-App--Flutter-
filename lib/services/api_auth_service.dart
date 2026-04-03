import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/user_model.dart';
import 'auth_service.dart';

/// Real API implementation that calls the backend login endpoint.
class ApiAuthService implements AuthService {
  static const String _baseUrl = 'http://62.84.179.155:8080';

  @override
  Future<AppUser?> login(String username, String password) async {
    try {
      final response = await http.post(
        Uri.parse('$_baseUrl/auth/login'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'username': username,
          'password': password,
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;

        // Check if login was successful (token present, no error)
        final token = data['token'] as String?;
        if (token == null || token.isEmpty) return null;

        final roleCode = data['role'] as int? ?? 2;
        final role = AppUser.roleFromApi(roleCode);

        return AppUser(
          username: username,
          role: role,
          displayName: username,
          token: token,
        );
      }

      // Non-200 status → login failed
      return null;
    } catch (e) {
      // Network error, timeout, etc.
      return null;
    }
  }
}

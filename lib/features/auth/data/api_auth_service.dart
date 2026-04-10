import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../../core/models/user_model.dart';
import '../../../core/network/api_constants.dart';
import 'auth_service.dart';

/// Real API implementation that calls the backend login endpoint.
class ApiAuthService implements AuthService {
  @override
  Future<AppUser?> login(String username, String password) async {
    try {
      final response = await http.post(
        Uri.parse('${ApiConstants.baseUrl}${ApiConstants.loginPath}'),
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
        final userId = data['userId'] as String?;

        return AppUser(
          username: username,
          role: role,
          displayName: username,
          token: token,
          userId: userId,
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

import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../../core/models/user_model.dart';
import '../../../core/network/api_constants.dart';
import '../../../core/services/fcm_service.dart';
import '../../../core/services/secure_storage_service.dart';
import 'auth_service.dart';

/// Real API implementation that calls the backend login endpoint.
///
/// Flow:
///   1. Retrieve FCM token (non-blocking — null if Firebase is not configured)
///   2. POST to /auth/login including the fcmToken in the body
///   3. Persist returned JWT via [SecureStorageService]
class AuthApiService implements AuthService {
  @override
  Future<AppUser?> login(String username, String password) async {
    try {
      // Step 1: Get FCM token before calling the API (may be null if Firebase
      // is not yet configured — backend must accept null fcmToken gracefully).
      final fcmToken = await FcmService.getToken();

      // Step 2: Call the login endpoint
      final response = await http.post(
        Uri.parse('${ApiConstants.baseUrl}${ApiConstants.loginPath}'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'username': username,
          'password': password,
          'fcmToken': fcmToken, // null coerces to JSON null — backend ignores it
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;

        // Check if login was successful (token present, no error)
        final token = data['token'] as String?;
        if (token == null || token.isEmpty) return null;

        final roleCode = data['role'] as int? ?? 2;
        final role     = AppUser.roleFromApi(roleCode);
        final userId   = data['userId'] as String?;

        // Step 3: Persist credentials securely
        await SecureStorageService.saveToken(token);
        await SecureStorageService.saveUsername(username);
        if (userId != null) {
          await SecureStorageService.saveUserId(userId);
        }

        return AppUser(
          username:    username,
          role:        role,
          displayName: username,
          token:       token,
          userId:      userId,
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

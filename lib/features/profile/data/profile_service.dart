import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../../../core/network/api_constants.dart';
import 'profile_model.dart';

/// HTTP service for fetching the current user's profile.
class ProfileService {
  ProfileService._();

  /// GET /users/SearchByKey?Key={key}
  ///
  /// [key] is the logged-in user's username or ID (retrieved from SecureStorage).
  /// Returns the parsed [UserProfile].
  static Future<UserProfile> fetchProfile({
    required String token,
    required String key,
  }) async {
    final uri = Uri.parse(
      '${ApiConstants.baseUrl}${ApiConstants.searchByKeyPath}'
      '?Key=${Uri.encodeComponent(key)}',
    );

    final response = await http.get(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );

    debugPrint('── fetchProfile RESPONSE ──────────────────────────────────');
    debugPrint('  Status : ${response.statusCode}');
    debugPrint(
      '  Body   : ${response.body.substring(0, response.body.length.clamp(0, 300))}...',
    );
    debugPrint('──────────────────────────────────────────────────────────');

    if (response.statusCode == 200) {
      final body = response.body.trim();
      if (body.isEmpty || body == 'null') {
        throw Exception('Empty profile response');
      }

      final dynamic decoded = jsonDecode(body);

      // API may return a single object or a list with one item
      if (decoded is List && decoded.isNotEmpty) {
        return UserProfile.fromJson(decoded.first as Map<String, dynamic>);
      } else if (decoded is Map<String, dynamic>) {
        return UserProfile.fromJson(decoded);
      }

      throw Exception('Unexpected profile response format');
    }

    throw Exception(
      'Failed to load profile (${response.statusCode}): ${response.body}',
    );
  }
}

import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import '../../../core/network/api_constants.dart';

// ── API User model ──
class ApiUser {
  final String id;
  final String fullName;
  final String username;
  final String? phone;
  final int role;
  final String? imgImage;
  final Uint8List? imageBytes;
  final bool active;

  ApiUser({
    required this.id,
    required this.fullName,
    required this.username,
    this.phone,
    required this.role,
    this.imgImage,
    this.imageBytes,
    required this.active,
  });

  factory ApiUser.fromJson(Map<String, dynamic> json) {
    final imgStr = json['imgImage'] as String?;

    // Decode Base64 → bytes once at parse time
    Uint8List? decodedBytes;
    if (imgStr != null && imgStr.isNotEmpty) {
      try {
        decodedBytes = base64Decode(imgStr);
      } catch (_) {
        decodedBytes = null;
      }
    }

    return ApiUser(
      id: json['id'] as String? ?? '',
      fullName: json['fullName'] as String? ?? '',
      username: json['username'] as String? ?? '',
      phone: json['phone'] as String?,
      role: json['role'] as int? ?? 2,
      imgImage: imgStr,
      imageBytes: decodedBytes,
      active: json['active'] as bool? ?? false,
    );
  }

  /// Whether we have a valid decoded image
  bool get hasImage => imageBytes != null && imageBytes!.isNotEmpty;

  /// 0 = مدير, 1 = مسؤول سلامة, 2 = عامل
  String get roleArabic {
    switch (role) {
      case 0:
        return 'مدير';
      case 1:
        return 'مسؤول سلامة';
      case 2:
        return 'عامل';
      default:
        return 'عامل';
    }
  }

  /// First 2 characters of name for avatar initials
  String get avatarInitials {
    final parts = fullName.trim().split(' ');
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}';
    }
    return fullName.isNotEmpty
        ? fullName.substring(0, fullName.length.clamp(0, 2))
        : '؟';
  }

  String get statusArabic => active ? 'نشط' : 'غير نشط';
}

// ── User Management Service ──
class UserManagementService {
  /// Fetches all users from the backend.
  static Future<List<ApiUser>> fetchUsers({
    required String token,
    int limit = 50,
    int page = 1,
  }) async {
    final response = await http.get(
      Uri.parse(
          '${ApiConstants.baseUrl}${ApiConstants.usersPath}?limit=$limit&page=$page'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );

    if (response.statusCode == 200) {
      final List<dynamic> data = jsonDecode(response.body);
      return data
          .map((e) => ApiUser.fromJson(e as Map<String, dynamic>))
          .toList();
    }

    throw Exception('Failed to load users (${response.statusCode})');
  }

  /// Creates a new user via POST /users.
  /// [imgBase64] is the Base64-encoded image string (nullable).
  /// [level] maps: 0 = مدير, 1 = مسؤول سلامة, 2 = عامل.
  static Future<String> createUser({
    required String token,
    required String name,
    required String phone,
    required String username,
    required String password,
    required int level,
    String? imgBase64,
  }) async {
    final body = {
      'name': name,
      'phone': phone,
      'username': username,
      'password': password,
      'level': level,
      'imgImage': imgBase64 ?? '',
    };

    final response = await http.post(
      Uri.parse('${ApiConstants.baseUrl}${ApiConstants.usersPath}'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode(body),
    );

    if (response.statusCode == 200 || response.statusCode == 201) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      return data['responce'] as String? ?? 'User created successfully';
    }

    throw Exception('Failed to create user (${response.statusCode})');
  }

  /// Deletes a user by username via DELETE /users?username=
  static Future<void> deleteUser({
    required String token,
    required String username,
  }) async {
    final response = await http.delete(
      Uri.parse(
          '${ApiConstants.baseUrl}${ApiConstants.usersPath}?username=$username'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );

    if (response.statusCode != 200 && response.statusCode != 204) {
      throw Exception('Failed to delete user (${response.statusCode})');
    }
  }

  /// Updates a user's role via PUT /users/updateRole?newRole=&userName=
  /// [newRole]: 0 = مدير, 1 = مسؤول سلامة, 2 = عامل
  static Future<void> updateUserRole({
    required String token,
    required String username,
    required int newRole,
  }) async {
    final response = await http.put(
      Uri.parse(
          '${ApiConstants.baseUrl}${ApiConstants.updateRolePath}?newRole=$newRole&userName=$username'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );

    if (response.statusCode != 200) {
      throw Exception('Failed to update role (${response.statusCode})');
    }
  }

  /// Updates a user's password via PUT /users/updatePassword.
  /// Sends { "username": ..., "newPassword": ... } in the request body.
  static Future<void> updatePassword({
    required String token,
    required String username,
    required String newPassword,
  }) async {
    final response = await http.put(
      Uri.parse('${ApiConstants.baseUrl}${ApiConstants.updatePasswordPath}'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'username': username,
        'newPassword': newPassword,
      }),
    );

    if (response.statusCode != 200) {
      throw Exception('Failed to update password (${response.statusCode})');
    }
  }
}

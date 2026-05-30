import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';

/// User profile data from the `/users/SearchByKey` API endpoint.
class UserProfile {
  final String id;
  final String fullName;
  final String username;
  final String? phone;
  final int level;
  final String role;
  final String? imgImage;
  final Uint8List? imageBytes;
  final bool active;

  const UserProfile({
    required this.id,
    required this.fullName,
    required this.username,
    this.phone,
    required this.level,
    required this.role,
    this.imgImage,
    this.imageBytes,
    required this.active,
  });

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    final imgStr = json['imgImage'] as String?;

    // Decode Base64 → bytes once at parse time (safe — catches malformed data)
    Uint8List? decodedBytes;
    if (imgStr != null && imgStr.isNotEmpty) {
      try {
        decodedBytes = base64Decode(imgStr);
      } catch (_) {
        decodedBytes = null;
      }
    }

    return UserProfile(
      id: json['id'] as String? ?? '',
      fullName: json['fullName'] as String? ?? '',
      username: json['username'] as String? ?? '',
      phone: json['phone'] as String?,
      level: json['level'] as int? ?? 2,
      role: json['role'] as String? ?? 'Worker',
      imgImage: imgStr,
      imageBytes: decodedBytes,
      active: json['active'] as bool? ?? false,
    );
  }

  /// Whether we have a valid decoded image.
  bool get hasImage => imageBytes != null && imageBytes!.isNotEmpty;

  // ── Arabic helpers ───────────────────────────────────────────────────────

  /// Arabic role label based on [level].
  String get roleArabic => switch (level) {
    0 => 'مدير النظام',
    1 => 'مسؤول سلامة',
    _ => 'عامل',
  };

  /// English role label for the badge.
  String get roleEnglish => switch (level) {
    0 => 'System Admin',
    1 => 'Safety Officer',
    _ => 'General Worker',
  };

  /// Arabic account status.
  String get statusArabic => active ? 'نشط' : 'غير نشط';

  /// Role badge color.
  Color get roleColor => switch (level) {
    0 => const Color(0xFF6A1B9A),   // deep purple for admin
    1 => const Color(0xFF005EA4),   // brand blue for officer
    _ => const Color(0xFF48626E),   // muted blue-grey for worker
  };

  /// Role badge background color.
  Color get roleBgColor => switch (level) {
    0 => const Color(0xFFF3E5F5),   // light purple
    1 => const Color(0xFFD3E4FF),   // light blue
    _ => const Color(0xFFECEEF0),   // light grey
  };

  /// First 2 characters of name for avatar initials.
  String get avatarInitials {
    final parts = fullName.trim().split(' ');
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}';
    }
    return fullName.isNotEmpty
        ? fullName.substring(0, fullName.length.clamp(0, 2))
        : '؟';
  }
}

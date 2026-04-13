import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Thin wrapper around [FlutterSecureStorage] for JWT token persistence.
///
/// Uses:
///   - Android: EncryptedSharedPreferences
///   - iOS: Keychain
class SecureStorageService {
  SecureStorageService._();

  static const FlutterSecureStorage _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  static const String _tokenKey    = 'auth_token';
  static const String _usernameKey = 'auth_username';
  static const String _userIdKey   = 'auth_user_id';

  // ── Token ────────────────────────────────────────────────────────────────

  static Future<void> saveToken(String token) =>
      _storage.write(key: _tokenKey, value: token);

  static Future<String?> getToken() => _storage.read(key: _tokenKey);

  static Future<void> deleteToken() => _storage.delete(key: _tokenKey);

  // ── Username ─────────────────────────────────────────────────────────────

  static Future<void> saveUsername(String username) =>
      _storage.write(key: _usernameKey, value: username);

  static Future<String?> getUsername() => _storage.read(key: _usernameKey);

  // ── User ID ──────────────────────────────────────────────────────────────

  static Future<void> saveUserId(String userId) =>
      _storage.write(key: _userIdKey, value: userId);

  static Future<String?> getUserId() => _storage.read(key: _userIdKey);

  // ── Clear all ────────────────────────────────────────────────────────────

  /// Clears all stored auth data (call on logout).
  static Future<void> clearAll() => _storage.deleteAll();
}

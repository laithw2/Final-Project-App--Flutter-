import '../../../core/models/user_model.dart';

/// Abstract auth contract. The UI depends ONLY on this interface.
/// Swap implementations without touching any screen code.
abstract class AuthService {
  /// Attempts login. Returns [AppUser] on success, `null` on failure.
  Future<AppUser?> login(String username, String password);
}

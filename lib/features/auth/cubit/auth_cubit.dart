import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/models/user_model.dart';
import '../../../core/services/secure_storage_service.dart';
import '../data/auth_service.dart';

// ─────────────────────────────────────────────────────────────────────────────
//  States
// ─────────────────────────────────────────────────────────────────────────────

abstract class AuthState {
  const AuthState();
}

/// Initial state — no login attempt has been made yet.
class AuthInitial extends AuthState {
  const AuthInitial();
}

/// Login request is in-flight.
class AuthLoading extends AuthState {
  const AuthLoading();
}

/// Login succeeded — contains the authenticated [user].
class AuthAuthenticated extends AuthState {
  final AppUser user;
  const AuthAuthenticated(this.user);
}

/// Login failed — contains an Arabic [message] for UI display.
class AuthError extends AuthState {
  final String message;
  const AuthError(this.message);
}

/// User has logged out — navigate back to login screen.
class AuthLoggedOut extends AuthState {
  const AuthLoggedOut();
}

// ─────────────────────────────────────────────────────────────────────────────
//  Cubit
// ─────────────────────────────────────────────────────────────────────────────

/// Manages authentication state: login, logout, and secure credential cleanup.
///
/// Usage:
/// ```dart
/// BlocProvider(
///   create: (_) => AuthCubit(authService: ApiAuthService()),
///   child: LoginScreen(),
/// )
/// ```
///
/// State flow:
///   [AuthInitial] → [AuthLoading] → [AuthAuthenticated] (success)
///                                 → [AuthError]         (failure)
///   [AuthAuthenticated] → [AuthLoggedOut] (on logout)
class AuthCubit extends Cubit<AuthState> {
  final AuthService _authService;

  AuthCubit({required AuthService authService})
      : _authService = authService,
        super(const AuthInitial());

  /// Attempts to log in with the given [username] and [password].
  ///
  /// Emits [AuthLoading] immediately, then either [AuthAuthenticated] on
  /// success or [AuthError] on failure. After emitting [AuthError], the state
  /// is reset to [AuthInitial] so the user can retry.
  Future<void> login(String username, String password) async {
    emit(const AuthLoading());

    try {
      final user = await _authService.login(username, password);

      if (user != null) {
        emit(AuthAuthenticated(user));
      } else {
        emit(const AuthError('اسم المستخدم أو كلمة المرور غير صحيحة'));
        // Reset to initial so the form is re-enabled for retry
        emit(const AuthInitial());
      }
    } catch (e) {
      debugPrint('AuthCubit.login error: $e');
      emit(const AuthError(
        'خطأ في الاتصال بالخادم. تحقق من اتصالك بالإنترنت.',
      ));
      // Reset to initial so the form is re-enabled for retry
      emit(const AuthInitial());
    }
  }

  /// Clears all persisted credentials and emits [AuthLoggedOut].
  Future<void> logout() async {
    try {
      await SecureStorageService.clearAll();
    } catch (e) {
      debugPrint('AuthCubit.logout error clearing storage: $e');
    }
    emit(const AuthLoggedOut());
  }
}

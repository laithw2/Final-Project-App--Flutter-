import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../data/user_management_service.dart';

// ─────────────────────────────────────────────────────────────────────────────
//  States
// ─────────────────────────────────────────────────────────────────────────────

abstract class UserManagementState {
  const UserManagementState();
}

/// Initial state — no data has been fetched yet.
class UserManagementInitial extends UserManagementState {
  const UserManagementInitial();
}

/// User list is being loaded for the first time.
class UserManagementLoading extends UserManagementState {
  const UserManagementLoading();
}

/// User list loaded successfully.
class UserManagementLoaded extends UserManagementState {
  final List<ApiUser> users;

  const UserManagementLoaded({required this.users});

  UserManagementLoaded copyWith({List<ApiUser>? users}) {
    return UserManagementLoaded(users: users ?? this.users);
  }

  /// Total users count.
  int get totalCount => users.length;

  /// Admin (level 0) count.
  int get adminCount => users.where((u) => u.role == 0).length;

  /// Safety officer (level 1) count.
  int get officerCount => users.where((u) => u.role == 1).length;

  /// Worker (level 2) count.
  int get workerCount => users.where((u) => u.role == 2).length;

  /// Filter users by search query (name, username, or Arabic role).
  List<ApiUser> filterByQuery(String query) {
    if (query.isEmpty) return users;
    final q = query.toLowerCase();
    return users
        .where((u) =>
            u.fullName.toLowerCase().contains(q) ||
            u.username.toLowerCase().contains(q) ||
            u.roleArabic.contains(q))
        .toList();
  }
}

/// An error occurred during any user management operation.
class UserManagementError extends UserManagementState {
  final String message;
  const UserManagementError(this.message);
}

/// A mutation (create, delete, update role, update password) is in-flight.
/// The [operationType] identifies what is happening for targeted UI feedback.
class UserManagementOperating extends UserManagementState {
  final UserOperationType operationType;
  final String? targetUsername;
  const UserManagementOperating({
    required this.operationType,
    this.targetUsername,
  });
}

/// A mutation completed successfully. Contains the [message] for snackbar
/// display and the [updatedState] with refreshed data.
class UserManagementOperationSuccess extends UserManagementState {
  final String message;
  final UserManagementLoaded updatedState;
  const UserManagementOperationSuccess({
    required this.message,
    required this.updatedState,
  });
}

// ─────────────────────────────────────────────────────────────────────────────
//  Operation types
// ─────────────────────────────────────────────────────────────────────────────

enum UserOperationType {
  create,
  delete,
  updateRole,
  updatePassword,
}

// ─────────────────────────────────────────────────────────────────────────────
//  Cubit
// ─────────────────────────────────────────────────────────────────────────────

/// Manages admin user management state: fetch, create, delete, update role,
/// and update password.
///
/// Usage:
/// ```dart
/// BlocProvider(
///   create: (_) => UserManagementCubit(),
///   child: AdminHomeScreen(),
/// )
/// ```
///
/// State flow:
///   [UserManagementInitial] → [UserManagementLoading] → [UserManagementLoaded]
///                                                     → [UserManagementError]
///
///   Mutations:
///   [UserManagementLoaded] → [UserManagementOperating]
///                          → [UserManagementOperationSuccess] → [UserManagementLoaded]
///                          → [UserManagementError] → [UserManagementLoaded] (restored)
class UserManagementCubit extends Cubit<UserManagementState> {
  UserManagementCubit() : super(const UserManagementInitial());

  /// Cached token for subsequent API calls.
  String _token = '';

  // ── Fetch users ──────────────────────────────────────────────────────────

  /// Loads all users from the API. Resets state to [UserManagementLoading]
  /// then emits [UserManagementLoaded] or [UserManagementError].
  Future<void> loadUsers({required String token}) async {
    _token = token;
    emit(const UserManagementLoading());

    try {
      final users = await UserManagementService.fetchUsers(token: _token);
      emit(UserManagementLoaded(users: users));
    } catch (e) {
      debugPrint('UserManagementCubit.loadUsers error: $e');
      emit(const UserManagementError(
        'خطأ في تحميل المستخدمين. تحقق من اتصالك بالإنترنت.',
      ));
    }
  }

  /// Re-fetches the user list silently (keeps the current list visible until
  /// the new data arrives). Useful after navigation returns from add-user.
  Future<void> refreshUsers() async {
    try {
      final users = await UserManagementService.fetchUsers(token: _token);
      emit(UserManagementLoaded(users: users));
    } catch (e) {
      debugPrint('UserManagementCubit.refreshUsers error: $e');
      // Silently fail — keep showing existing data
    }
  }

  // ── Create user ──────────────────────────────────────────────────────────

  /// Creates a new user then re-fetches the full list.
  Future<void> createUser({
    required String name,
    required String phone,
    required String username,
    required String password,
    required int level,
    String? imgBase64,
  }) async {
    final previous = state;

    emit(const UserManagementOperating(
      operationType: UserOperationType.create,
    ));

    try {
      await UserManagementService.createUser(
        token: _token,
        name: name,
        phone: phone,
        username: username,
        password: password,
        level: level,
        imgBase64: imgBase64,
      );

      // Re-fetch to get the authoritative list with the new user
      final users = await UserManagementService.fetchUsers(token: _token);
      final loaded = UserManagementLoaded(users: users);

      emit(UserManagementOperationSuccess(
        message: 'تم إنشاء المستخدم بنجاح',
        updatedState: loaded,
      ));
      emit(loaded);
    } catch (e) {
      debugPrint('UserManagementCubit.createUser error: $e');
      emit(const UserManagementError('فشل في إنشاء المستخدم. حاول مرة أخرى.'));
      // Restore previous state so the list remains usable
      if (previous is UserManagementLoaded) {
        emit(previous);
      }
    }
  }

  // ── Delete user ──────────────────────────────────────────────────────────

  /// Deletes the user then removes them from the in-memory list optimistically.
  Future<void> deleteUser({required String username}) async {
    final previous = state;
    if (previous is! UserManagementLoaded) return;

    emit(UserManagementOperating(
      operationType: UserOperationType.delete,
      targetUsername: username,
    ));

    try {
      await UserManagementService.deleteUser(token: _token, username: username);

      // Optimistic removal from local list
      final updatedUsers =
          previous.users.where((u) => u.username != username).toList();
      final loaded = UserManagementLoaded(users: updatedUsers);

      emit(UserManagementOperationSuccess(
        message: 'تم حذف المستخدم بنجاح',
        updatedState: loaded,
      ));
      emit(loaded);
    } catch (e) {
      debugPrint('UserManagementCubit.deleteUser error: $e');
      emit(const UserManagementError('فشل في حذف المستخدم. حاول مرة أخرى.'));
      // Restore previous loaded state
      emit(previous);
    }
  }

  // ── Update role ──────────────────────────────────────────────────────────

  /// Updates the user's role then re-fetches the full list.
  Future<void> updateUserRole({
    required String username,
    required int newRole,
  }) async {
    final previous = state;
    if (previous is! UserManagementLoaded) return;

    emit(UserManagementOperating(
      operationType: UserOperationType.updateRole,
      targetUsername: username,
    ));

    try {
      await UserManagementService.updateUserRole(
        token: _token,
        username: username,
        newRole: newRole,
      );

      // Re-fetch so all fields (including role-dependent ones) are consistent
      final users = await UserManagementService.fetchUsers(token: _token);
      final loaded = UserManagementLoaded(users: users);

      emit(UserManagementOperationSuccess(
        message: 'تم تحديث الدور بنجاح',
        updatedState: loaded,
      ));
      emit(loaded);
    } catch (e) {
      debugPrint('UserManagementCubit.updateUserRole error: $e');
      emit(const UserManagementError('فشل في تحديث الدور. حاول مرة أخرى.'));
      // Restore previous loaded state
      emit(previous);
    }
  }

  // ── Update password ──────────────────────────────────────────────────────

  /// Updates a user's password. No list re-fetch needed since passwords don't
  /// appear in the UI.
  Future<void> updatePassword({
    required String username,
    required String newPassword,
  }) async {
    final previous = state;

    emit(UserManagementOperating(
      operationType: UserOperationType.updatePassword,
      targetUsername: username,
    ));

    try {
      await UserManagementService.updatePassword(
        token: _token,
        username: username,
        newPassword: newPassword,
      );

      // Password updates don't change the visible user list — restore loaded
      final loaded = previous is UserManagementLoaded
          ? previous
          : const UserManagementLoaded(users: []);

      emit(UserManagementOperationSuccess(
        message: 'تم تحديث كلمة المرور بنجاح',
        updatedState: loaded,
      ));
      emit(loaded);
    } catch (e) {
      debugPrint('UserManagementCubit.updatePassword error: $e');
      emit(const UserManagementError(
        'فشل في تحديث كلمة المرور. حاول مرة أخرى.',
      ));
      // Restore previous state
      if (previous is UserManagementLoaded) {
        emit(previous);
      }
    }
  }
}

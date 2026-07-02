import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/services/secure_storage_service.dart';
import '../data/profile_model.dart';
import '../data/profile_service.dart';

// ─────────────────────────────────────────────────────────────────────────────
//  States
// ─────────────────────────────────────────────────────────────────────────────

abstract class ProfileState {
  const ProfileState();
}

/// Initial state — no profile has been fetched yet.
class ProfileInitial extends ProfileState {
  const ProfileInitial();
}

/// Profile is being loaded.
class ProfileLoading extends ProfileState {
  const ProfileLoading();
}

/// Profile loaded successfully.
class ProfileLoaded extends ProfileState {
  final UserProfile profile;
  const ProfileLoaded(this.profile);
}

/// An error occurred while loading the profile.
class ProfileError extends ProfileState {
  final String message;
  const ProfileError(this.message);
}

// ─────────────────────────────────────────────────────────────────────────────
//  Cubit
// ─────────────────────────────────────────────────────────────────────────────

/// Manages profile state: fetches the current user's profile from the API.
///
/// On [loadProfile], retrieves the saved username from [SecureStorageService]
/// and uses it as the `Key` parameter for the SearchByKey endpoint.
class ProfileCubit extends Cubit<ProfileState> {
  ProfileCubit() : super(const ProfileInitial());

  /// Fetches the current user's profile.
  ///
  /// Reads the userId from secure storage, then calls the SearchByKey API.
  Future<void> loadProfile({required String token}) async {
    emit(const ProfileLoading());

    try {
      // Retrieve the stored userId to use as the search key
      final userId = await SecureStorageService.getUserId();

      if (userId == null || userId.isEmpty) {
        emit(const ProfileError('لم يتم العثور على بيانات المستخدم.'));
        return;
      }

      final profile = await ProfileService.fetchProfile(
        token: token,
        key: userId,
      );

      emit(ProfileLoaded(profile));
    } catch (e) {
      debugPrint('ProfileCubit.loadProfile error: $e');
      emit(const ProfileError(
        'خطأ في تحميل الملف الشخصي. تحقق من اتصالك بالإنترنت.',
      ));
    }
  }
}

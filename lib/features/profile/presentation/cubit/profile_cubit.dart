import 'package:flutter_bloc/flutter_bloc.dart';
import '../../data/profile_repository.dart';
import '../../domain/entities/user_profile.dart';

/// Holds the current [UserProfile] app-wide so the "You" hub and the edit form
/// stay in sync. Kept intentionally small — load once, save on edit.
class ProfileCubit extends Cubit<UserProfile> {
  final ProfileRepository _repo;

  ProfileCubit(this._repo) : super(UserProfile.empty);

  Future<void> load() async {
    final p = await _repo.loadProfile();
    emit(p);
  }

  Future<void> save(UserProfile profile) async {
    final saved = await _repo.saveProfile(profile);
    emit(saved);
  }

  /// Seed the phone number from the auth flow the first time, without clobbering
  /// a value the user has already set.
  void seedPhoneIfEmpty(String? phone) {
    if (phone == null || phone.isEmpty) return;
    if (state.phoneNumber == null || state.phoneNumber!.isEmpty) {
      emit(state.copyWith(phoneNumber: phone));
    }
  }
}

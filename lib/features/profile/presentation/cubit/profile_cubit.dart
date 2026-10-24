import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/storage/token_storage.dart';
import '../../data/profile_repository.dart';
import '../../domain/entities/user_profile.dart';
import '../../../../core/localization/app_localizations.dart';

class ProfileState {
  final UserProfile profile;
  final bool loading;
  final bool loaded;
  final Object? error;
  const ProfileState({
    this.profile = UserProfile.empty,
    this.loading = false,
    this.loaded = false,
    this.error,
  });
}

/// Reload after each account change; discard results belonging to an old session.
class ProfileCubit extends Cubit<ProfileState> {
  final ProfileRepository _repo;
  int _generation = 0;
  ProfileCubit(this._repo) : super(const ProfileState()) {
    TokenStorage.changes.addListener(_sessionChanged);
  }

  void _sessionChanged() {
    _generation++;
    emit(const ProfileState());
    if (TokenStorage.isAuthenticated) load();
  }

  Future<void> load() async {
    final generation = ++_generation;
    emit(ProfileState(profile: state.profile, loading: true));
    try {
      final profile = await _repo.loadProfile();
      if (!isClosed && generation == _generation) {
        emit(ProfileState(profile: profile, loaded: true));
      }
    } catch (error) {
      if (!isClosed && generation == _generation) {
        emit(ProfileState(profile: state.profile, error: error));
      }
    }
  }

  Future<void> save(UserProfile profile) async {
    final generation = ++_generation;
    final saved = await _repo.saveProfile(profile);
    if (isClosed || generation != _generation) {
      throw StateError(tr('Your account changed. Please sign in again.'));
    }
    emit(ProfileState(profile: saved, loaded: true));
  }

  /// Deletes the account on the server. Signing out is left to the caller, so
  /// a failure leaves the user signed in and able to try again.
  Future<void> deleteAccount() => _repo.deleteAccount();

  @override
  Future<void> close() {
    TokenStorage.changes.removeListener(_sessionChanged);
    return super.close();
  }
}

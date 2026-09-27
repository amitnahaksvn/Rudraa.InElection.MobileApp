import '../../../core/network/api_client.dart';
import '../domain/entities/user_profile.dart';
import '../../../core/storage/token_storage.dart';

/// The API is authoritative. A failed read/save must never look like an empty
/// profile or a successful save. Avoid a shared device cache across accounts.
class ProfileRepository {
  final ApiClient _client;
  const ProfileRepository(this._client);

  Future<UserProfile> loadProfile() async {
    if (!TokenStorage.isAuthenticated) return UserProfile.empty;
    final data = await _client.get('/api/Users/me') as Map<String, dynamic>;
    final profile = UserProfile.fromJson(data);
    return profile.copyWith(
      phoneNumber: TokenStorage.phoneNumber ?? profile.phoneNumber,
    );
  }

  Future<UserProfile> saveProfile(UserProfile profile) async {
    if (!TokenStorage.isAuthenticated) {
      throw const ApiException(401, 'Sign in to save your profile.');
    }
    final data =
        await _client.post('/api/Users/me', profile.toJson())
            as Map<String, dynamic>;
    return UserProfile.fromJson(data);
  }

  /// Permanently deletes the signed-in account on the server. The caller
  /// signs out locally afterwards; the old token no longer authorises anything.
  Future<void> deleteAccount() async {
    if (!TokenStorage.isAuthenticated) {
      throw const ApiException(401, 'Sign in to delete your account.');
    }
    await _client.delete('/api/Users/me');
  }
}

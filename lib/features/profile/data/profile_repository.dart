import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/network/api_client.dart';
import '../domain/entities/user_profile.dart';
import '../../../core/storage/token_storage.dart';

/// Loads and persists the user's profile.
///
/// Local-first: the profile is always cached in `shared_preferences` so the UI
/// works offline and is instant. Every load also tries the backend
/// (`GET /api/Users/me`) and every save mirrors to `PUT /api/Users/me`; network
/// failures are swallowed so the local copy remains the source of truth until
/// the backend is reachable.
class ProfileRepository {
  static const _cacheKey = 'user_profile_cache';
  final ApiClient _client;

  const ProfileRepository(this._client);

  Future<UserProfile> loadProfile() async {
    if (!TokenStorage.isAuthenticated) return UserProfile.empty;
    final cached = await _readCache();
    try {
      final data = await _client.get('/api/Users/me') as Map<String, dynamic>;
      final remote = UserProfile.fromJson(data);
      await _writeCache(remote);
      return remote;
    } catch (_) {
      // Offline / endpoint not deployed yet / unauthenticated — use the cache.
      return cached;
    }
  }

  Future<UserProfile> saveProfile(UserProfile profile) async {
    await _writeCache(profile);
    try {
      await _client.post('/api/Users/me', profile.toJson());
    } catch (_) {
      // Keep the local copy; it will sync on a later successful save.
    }
    return profile;
  }

  Future<UserProfile> _readCache() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_cacheKey);
    if (raw == null) return UserProfile.empty;
    try {
      return UserProfile.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return UserProfile.empty;
    }
  }

  Future<void> _writeCache(UserProfile profile) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_cacheKey, jsonEncode(profile.toJson()));
  }
}

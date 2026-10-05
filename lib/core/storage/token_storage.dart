import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The signed-in session: a short-lived access token, and the refresh token
/// that renews it without another SMS code (see [ApiClient]).
class TokenStorage {
  static const _key = 'auth_token';
  static const _phoneKey = 'auth_phone';
  static const _refreshKey = 'auth_refresh';
  static const _refreshExpiresKey = 'auth_refresh_expires';
  static String? _token;
  static String? _phone;
  static String? _refresh;
  static DateTime? _refreshExpires;
  static final changes = ValueNotifier<int>(0);
  static bool sessionExpired = false;

  static Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _token = prefs.getString(_key);
    _phone = prefs.getString(_phoneKey);
    _refresh = prefs.getString(_refreshKey);
    _refreshExpires = DateTime.tryParse(
      prefs.getString(_refreshExpiresKey) ?? '',
    );
    sessionExpired = false;
    if (_token == 'dev-bypass-token' ||
        (_token != null && _expired && !_renewable)) {
      await clear(expired: _token != 'dev-bypass-token');
    }
  }

  // Claims are display/cache hints only; the API validates the JWT signature.
  static Map<String, dynamic> get _claims {
    try {
      final parts = _token!.split('.');
      return jsonDecode(
            utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
          )
          as Map<String, dynamic>;
    } catch (_) {
      return const {};
    }
  }

  static bool get _expired => _expiresWithin(Duration.zero);

  static bool _expiresWithin(Duration margin) {
    final exp = _claims['exp'];
    return exp is num &&
        DateTime.now().add(margin).millisecondsSinceEpoch >= exp * 1000;
  }

  /// Whether the refresh token can still renew an expired access token.
  static bool get _renewable =>
      _refresh != null &&
      (_refreshExpires == null || DateTime.now().isBefore(_refreshExpires!));

  static String? get token => _token;
  static String? get refreshToken => _renewable ? _refresh : null;

  /// Signed in: the access token is current, or can be renewed for free.
  static bool get isAuthenticated =>
      _token != null &&
      _token != 'dev-bypass-token' &&
      (!_expired || _renewable);

  /// Renew before the next request rather than send one that will be refused.
  static bool get needsRefresh =>
      _token != null &&
      _renewable &&
      _expiresWithin(const Duration(minutes: 1));
  static String? get accountId => _claims['sub'] as String?;
  static String? get phoneNumber {
    if (!isAuthenticated) return null;
    final name = _claims['unique_name'];
    return _phone ?? (name is String && name.startsWith('+') ? name : null);
  }

  static Future<void> save(
    String token, {
    String? phoneNumber,
    String? refreshToken,
    DateTime? refreshExpiresAt,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, token);
    if (phoneNumber == null) {
      await prefs.remove(_phoneKey);
    } else {
      await prefs.setString(_phoneKey, phoneNumber);
    }
    await _saveRefresh(prefs, refreshToken, refreshExpiresAt);
    _token = token;
    _phone = phoneNumber;
    sessionExpired = false;
    changes.value++;
  }

  /// Swaps in renewed tokens for the same account, keeping its phone number.
  /// Not a session change, so [changes] listeners (which reload the account's
  /// data) are left alone.
  static Future<void> renew(
    String token, {
    required String refreshToken,
    DateTime? refreshExpiresAt,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, token);
    await _saveRefresh(prefs, refreshToken, refreshExpiresAt);
    _token = token;
  }

  static Future<void> _saveRefresh(
    SharedPreferences prefs,
    String? refreshToken,
    DateTime? expiresAt,
  ) async {
    _refresh = refreshToken;
    _refreshExpires = refreshToken == null ? null : expiresAt;
    if (refreshToken == null) {
      await prefs.remove(_refreshKey);
    } else {
      await prefs.setString(_refreshKey, refreshToken);
    }
    if (_refreshExpires == null) {
      await prefs.remove(_refreshExpiresKey);
    } else {
      await prefs.setString(
        _refreshExpiresKey,
        _refreshExpires!.toUtc().toIso8601String(),
      );
    }
  }

  static Future<void> clear({
    bool expired = false,
    String? expectedToken,
  }) async {
    if (expectedToken != null && expectedToken != _token) return;
    _token = null;
    _phone = null;
    _refresh = null;
    _refreshExpires = null;
    sessionExpired = expired;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
    await prefs.remove(_phoneKey);
    await prefs.remove(_refreshKey);
    await prefs.remove(_refreshExpiresKey);
    changes.value++;
  }
}

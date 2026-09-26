import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class TokenStorage {
  static const _key = 'auth_token';
  static const _phoneKey = 'auth_phone';
  static String? _token;
  static String? _phone;
  static final changes = ValueNotifier<int>(0);
  static bool sessionExpired = false;

  static Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _token = prefs.getString(_key);
    _phone = prefs.getString(_phoneKey);
    sessionExpired = false;
    if (_token == 'dev-bypass-token' || (_token != null && _expired)) {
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

  static bool get _expired {
    final exp = _claims['exp'];
    return exp is num && DateTime.now().millisecondsSinceEpoch >= exp * 1000;
  }

  static String? get token => _token;
  static bool get isAuthenticated =>
      _token != null && _token != 'dev-bypass-token' && !_expired;
  static String? get accountId => _claims['sub'] as String?;
  static String? get phoneNumber {
    if (!isAuthenticated) return null;
    final name = _claims['unique_name'];
    return _phone ?? (name is String && name.startsWith('+') ? name : null);
  }

  static Future<void> save(String token, {String? phoneNumber}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, token);
    if (phoneNumber == null) {
      await prefs.remove(_phoneKey);
    } else {
      await prefs.setString(_phoneKey, phoneNumber);
    }
    _token = token;
    _phone = phoneNumber;
    sessionExpired = false;
    changes.value++;
  }

  static Future<void> clear({
    bool expired = false,
    String? expectedToken,
  }) async {
    if (expectedToken != null && expectedToken != _token) return;
    _token = null;
    _phone = null;
    sessionExpired = expired;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
    await prefs.remove(_phoneKey);
    changes.value++;
  }
}

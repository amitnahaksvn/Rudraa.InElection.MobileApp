import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../constants/api_constants.dart';
import '../storage/onboarding_storage.dart';

/// The labels and languages the API can change without an app release
/// (`/api/AppConfig/languages` and `/api/AppConfig/strings/{code}`).
///
/// The API's labels override the tables the app ships, key for key, so a wrong
/// translation is fixed for every reader within a launch, and a language the
/// app doesn't ship can be added with a full table of its own. Both are cached
/// on the device, so they apply offline and from the first frame of the next
/// launch; the API is asked again on every launch and language change, with
/// the table's version as an ETag so an unchanged table is a few bytes.
class RemoteStrings {
  static const _languagesKey = 'remote_languages';
  static String _stringsKey(String code) => 'remote_strings_$code';
  static String _versionKey(String code) => 'remote_strings_version_$code';

  static final Map<String, Map<String, String>> _tables = {};

  /// Bumped whenever a downloaded table or language list changes what is shown,
  /// so the app can relabel.
  static final ValueNotifier<int> changes = ValueNotifier(0);

  /// How the API is reached; tests replace it.
  @visibleForTesting
  static http.Client? transport;

  /// [key] in [code] as the API last said, or null when it has no override.
  static String? lookup(String code, String key) => _tables[code]?[key];

  /// Loads what earlier launches downloaded. Before [OnboardingStorage.init],
  /// so a language added from the API is known when the saved choice is read.
  static Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final languages = prefs.getString(_languagesKey);
    if (languages != null) {
      try {
        OnboardingStorage.setLanguages(_parseLanguages(jsonDecode(languages)));
      } catch (error) {
        debugPrint('Ignoring cached languages: $error');
      }
    }
    for (final key in prefs.getKeys().where(
      (k) => k.startsWith('remote_strings_') && !k.contains('version'),
    )) {
      try {
        final code = key.substring('remote_strings_'.length);
        _tables[code] = Map<String, String>.from(
          jsonDecode(prefs.getString(key)!) as Map,
        );
      } catch (error) {
        debugPrint('Ignoring cached labels $key: $error');
      }
    }
  }

  /// Asks the API for the languages and [code]'s labels, in the background.
  /// Never throws: offline, the cached (or shipped) labels stand.
  static Future<void> refresh(String code) async {
    var changed = false;
    try {
      changed |= await _refreshLanguages();
    } catch (error) {
      debugPrint('Could not refresh the languages: $error');
    }
    try {
      changed |= await _refreshStrings(code);
    } catch (error) {
      debugPrint('Could not refresh the $code labels: $error');
    }
    if (changed) changes.value++;
  }

  static Future<bool> _refreshLanguages() async {
    final res = await _get('/api/AppConfig/languages');
    if (res.statusCode != 200) return false;
    final languages = _parseLanguages(jsonDecode(utf8.decode(res.bodyBytes)));
    if (languages.isEmpty) return false;
    final before = jsonEncode(
      OnboardingStorage.languages.map((l) => l.toJson()).toList(),
    );
    OnboardingStorage.setLanguages(languages);
    final after = jsonEncode(
      OnboardingStorage.languages.map((l) => l.toJson()).toList(),
    );
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _languagesKey,
      jsonEncode(languages.map((l) => l.toJson()).toList()),
    );
    return before != after;
  }

  static Future<bool> _refreshStrings(String code) async {
    final prefs = await SharedPreferences.getInstance();
    final version = prefs.getString(_versionKey(code));
    final res = await _get(
      '/api/AppConfig/strings/$code',
      headers: {if (version != null) 'If-None-Match': '"$version"'},
    );
    if (res.statusCode == 304 || res.statusCode != 200) return false;
    final body = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    final strings = Map<String, String>.from(body['strings'] as Map? ?? {});
    final changed = !mapEquals(strings, _tables[code] ?? const {});
    _tables[code] = strings;
    await prefs.setString(_stringsKey(code), jsonEncode(strings));
    await prefs.setString(_versionKey(code), body['version'] as String? ?? '');
    return changed;
  }

  static List<AppLanguage> _parseLanguages(Object? json) => [
    for (final item
        in (json as List<dynamic>).whereType<Map<String, dynamic>>())
      if (item['code'] is String) AppLanguage.fromJson(item),
  ];

  static Future<http.Response> _get(
    String path, {
    Map<String, String> headers = const {},
  }) {
    final uri = Uri.parse('$kBaseUrl$path');
    final get = transport?.get ?? http.get;
    return get(uri, headers: headers).timeout(const Duration(seconds: 15));
  }

  @visibleForTesting
  static void reset() {
    _tables.clear();
    changes.value = 0;
  }
}

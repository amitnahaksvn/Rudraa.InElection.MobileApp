import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persists the reader's Data Saver preference.
///
/// When enabled, the feed prefers smaller thumbnails (`thumbnailUrl`, 480x320)
/// over full-resolution images and skips speculative background photo
/// prefetching — reducing cellular bandwidth on metered or slow connections.
class DataSaverStorage {
  static const String _key = 'data_saver_enabled';

  static SharedPreferences? _prefs;

  /// Live value notified whenever the reader toggles Data Saver in Settings.
  static final ValueNotifier<bool> enabled = ValueNotifier<bool>(false);

  static bool get isEnabled => enabled.value;

  static Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    enabled.value = _prefs?.getBool(_key) ?? false;
  }

  static Future<void> setEnabled(bool value) async {
    enabled.value = value;
    _prefs ??= await SharedPreferences.getInstance();
    await _prefs?.setBool(_key, value);
  }

  @visibleForTesting
  static void debugReset() {
    _prefs = null;
    enabled.value = false;
  }
}

import 'package:shared_preferences/shared_preferences.dart';

/// Loaded before the first frame so a saved light theme never flashes dark.
class ThemeStorage {
  static const preferenceKey = 'dark_mode';
  static bool _isDark = true;
  static Future<void>? _pending;

  static bool get isDark => _isDark;

  static Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _isDark = prefs.getBool(preferenceKey) ?? true;
    _pending = null;
  }

  static Future<void> setDark(bool value) {
    _isDark = value;
    // Rapid toggles must reach disk in the same order as the visible changes.
    return _pending = _writeAfter(_pending, value);
  }

  static Future<void> _writeAfter(Future<void>? previous, bool value) async {
    if (previous != null) {
      try {
        await previous;
      } catch (_) {
        // A failed write must not prevent a later choice from being saved.
      }
    }
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setBool(preferenceKey, value)) {
      throw StateError('Could not save theme preference');
    }
  }
}

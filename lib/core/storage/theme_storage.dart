import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Loaded before the first frame, including migration of the old boolean setting.
class ThemeStorage {
  static const preferenceKey = 'dark_mode';
  static const modePreferenceKey = 'theme_mode';
  static ThemeMode _mode = ThemeMode.system;
  static Future<void>? _pending;
  static ThemeMode get mode => _mode;
  static bool get isDark => _mode == ThemeMode.dark;

  static Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(modePreferenceKey);
    _mode = switch (saved) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      'system' => ThemeMode.system,
      // The legacy boolean cannot distinguish the old default from a choice.
      // Only an explicitly saved three-way preference overrides the device.
      _ => ThemeMode.system,
    };
    _pending = null;
  }

  static Future<void> setDark(bool value) =>
      setMode(value ? ThemeMode.dark : ThemeMode.light);

  static Future<void> setMode(ThemeMode value) {
    _mode = value;
    return _pending = _writeAfter(_pending, value);
  }

  static Future<void> _writeAfter(
    Future<void>? previous,
    ThemeMode value,
  ) async {
    if (previous != null) {
      try {
        await previous;
      } catch (_) {
        /* Allow the next choice to save. */
      }
    }
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setString(modePreferenceKey, value.name)) {
      throw StateError('Could not save theme preference');
    }
    if (value != ThemeMode.system) {
      await prefs.setBool(preferenceKey, value == ThemeMode.dark);
    }
  }
}

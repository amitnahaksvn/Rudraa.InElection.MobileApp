import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// The installed build's version, as the store lists it.
///
/// Read from the platform (CFBundleShortVersionString / versionName), which
/// CI sets from the release tag — v1.0.11 ships as 1.0.11 — so what the You
/// page shows always matches the store and TestFlight.
class AppVersion {
  static String _name = '';
  static String _build = '';

  /// "1.0.11 (28)", or empty before [init] or when the platform can't say.
  static String get label => _name.isEmpty
      ? ''
      : _build.isEmpty
      ? _name
      : '$_name ($_build)';

  /// "1.0.11", or empty before [init] or when the platform can't say.
  static String get name => _name;

  static Future<void> init() async {
    try {
      final info = await PackageInfo.fromPlatform();
      _name = info.version;
      _build = info.buildNumber;
    } catch (error) {
      debugPrint('App version unavailable: $error');
    }
  }

  @visibleForTesting
  static void debugSet(String name, String build) {
    _name = name;
    _build = build;
  }
}

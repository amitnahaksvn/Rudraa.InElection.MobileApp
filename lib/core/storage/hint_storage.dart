import 'package:shared_preferences/shared_preferences.dart';

/// Remembers which one-time coach hints (see `SwipeHint`) the reader has
/// acted on, so each is gone for good once they have.
class HintStorage {
  static const _prefix = 'hint_seen_';

  static Future<bool> seen(String id) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('$_prefix$id') ?? false;
  }

  static Future<void> markSeen(String id) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('$_prefix$id', true);
  }
}

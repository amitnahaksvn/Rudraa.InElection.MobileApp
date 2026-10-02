import 'package:shared_preferences/shared_preferences.dart';

/// The reader's high-priority alerts choice, and whether this install is
/// currently on the push topic.
///
/// Two values because they can disagree: the choice is saved the moment the
/// switch moves, but joining or leaving the topic needs the network. Whatever
/// did not reach Firebase is retried at the next launch.
class NotificationStorage {
  static const enabledKey = 'high_priority_alerts';
  static const joinedKey = 'high_priority_topic_joined';

  static Future<bool> enabled() async =>
      (await SharedPreferences.getInstance()).getBool(enabledKey) ?? false;

  static Future<bool> joined() async =>
      (await SharedPreferences.getInstance()).getBool(joinedKey) ?? false;

  static Future<void> setEnabled(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setBool(enabledKey, value)) {
      throw StateError('Could not save the alerts preference');
    }
  }

  static Future<void> setJoined(bool value) async =>
      (await SharedPreferences.getInstance()).setBool(joinedKey, value);
}

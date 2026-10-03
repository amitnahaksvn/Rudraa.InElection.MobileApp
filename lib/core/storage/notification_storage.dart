import 'package:shared_preferences/shared_preferences.dart';

/// The kinds of alert a reader can switch on, each its own Firebase topic.
///
/// The topic names must match the API's `PushNotifications:Topic` and
/// `PushNotifications:SummaryTopic`.
enum AlertTopic {
  /// Breaking, high-impact stories, one push per story.
  highPriority(
    'high-priority-news',
    'high_priority_alerts',
    'high_priority_topic_joined',
  ),

  /// The evening's day summary, and Sunday's week summary.
  summaries('news-summaries', 'summary_alerts', 'summary_topic_joined');

  final String topic;
  final String enabledKey;
  final String joinedKey;

  const AlertTopic(this.topic, this.enabledKey, this.joinedKey);
}

/// The reader's choice for each [AlertTopic], and whether this install is
/// currently on that topic.
///
/// Two values because they can disagree: the choice is saved the moment the
/// switch moves, but joining or leaving the topic needs the network. Whatever
/// did not reach Firebase is retried at the next launch.
class NotificationStorage {
  /// Set once the one-time "turn on alerts?" prompt has been shown, whatever
  /// the answer, so it is never shown again on this install.
  static const offeredKey = 'alerts_prompt_offered';

  static Future<bool> offered() async =>
      (await SharedPreferences.getInstance()).getBool(offeredKey) ?? false;

  static Future<void> markOffered() async =>
      (await SharedPreferences.getInstance()).setBool(offeredKey, true);

  static Future<bool> enabled(AlertTopic topic) async =>
      (await SharedPreferences.getInstance()).getBool(topic.enabledKey) ??
      false;

  static Future<bool> joined(AlertTopic topic) async =>
      (await SharedPreferences.getInstance()).getBool(topic.joinedKey) ?? false;

  static Future<void> setEnabled(AlertTopic topic, bool value) async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setBool(topic.enabledKey, value)) {
      throw StateError('Could not save the alerts preference');
    }
  }

  static Future<void> setJoined(AlertTopic topic, bool value) async =>
      (await SharedPreferences.getInstance()).setBool(topic.joinedKey, value);
}

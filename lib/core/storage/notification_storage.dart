import 'package:shared_preferences/shared_preferences.dart';

/// The kinds of alert a reader can switch on, each its own Firebase topic.
///
/// The topic names must match the API's `PushNotifications:Topic` and
/// `PushNotifications:SummaryTopic`.
enum AlertTopic {
  /// Critical breaking stories, one push per story.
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

  /// The exact topic this install is on for [topic], when it is on one: the
  /// high-priority alerts are a per-time-zone topic (`high-priority-news-p0530`)
  /// that changes with the reader's zone and daylight saving. Null for an
  /// install that joined before topics were per zone, which is on the plain
  /// [AlertTopic.topic] if [joined] says so.
  static Future<String?> joinedName(AlertTopic topic) async =>
      (await SharedPreferences.getInstance()).getString(
        '${topic.joinedKey}_name',
      );

  /// The alerts whose tap has already opened a page, newest last.
  static const openedKey = 'alerts_opened_ids';

  /// How many tapped alerts are remembered: far more than are ever still
  /// sitting in the recent-apps list.
  static const _openedKept = 30;

  /// Records the tap on the alert [messageId], and returns whether it is the
  /// first. Android hands an app relaunched from recent apps the intent it
  /// was first opened with, so the alert that opened it days ago comes back
  /// as `getInitialMessage` and would open its story again, over the one the
  /// reader came for.
  static Future<bool> markOpened(String messageId) async {
    final prefs = await SharedPreferences.getInstance();
    final opened = prefs.getStringList(openedKey) ?? const [];
    if (opened.contains(messageId)) return false;
    final kept = [...opened, messageId];
    await prefs.setStringList(
      openedKey,
      kept.length > _openedKept
          ? kept.sublist(kept.length - _openedKept)
          : kept,
    );
    return true;
  }

  static Future<void> setJoined(
    AlertTopic topic,
    bool value, {
    String? name,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(topic.joinedKey, value);
    if (value && name != null) {
      await prefs.setString('${topic.joinedKey}_name', name);
    } else if (!value) {
      await prefs.remove('${topic.joinedKey}_name');
    }
  }
}

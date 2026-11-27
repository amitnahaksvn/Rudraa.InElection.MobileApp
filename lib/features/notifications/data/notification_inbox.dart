import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/localization/news_language.dart';
import '../../../core/network/api_client.dart';
import '../../../core/storage/notification_storage.dart';
import '../../news/data/story_follows.dart';
import '../../news/domain/entities/news_article.dart';

/// What an inbox row is.
enum InboxKind { top, story, summary }

/// One alert the reader was sent, as the inbox shows it.
class InboxItem {
  final int id;
  final InboxKind kind;
  final DateTime sentAt;

  /// The story's headline (translated where it has been), else the alert's text.
  final String title;

  /// The link the alert carried; opening it does what tapping the alert did.
  final Uri? link;

  /// For a story update: the followed story's name.
  final String? storyName;

  /// For a summary: `day` or `week`, and its date (yyyy-MM-dd).
  final String? summaryPeriod;
  final String? summaryKey;

  /// The story as a feed row (photo, source), when it still exists.
  final NewsArticle? article;

  const InboxItem({
    required this.id,
    required this.kind,
    required this.sentAt,
    required this.title,
    this.link,
    this.storyName,
    this.summaryPeriod,
    this.summaryKey,
    this.article,
  });

  factory InboxItem.fromJson(Map<String, dynamic> json) {
    final article = json['article'];
    return InboxItem(
      id: (json['id'] as num).toInt(),
      kind: switch (json['kind']) {
        'story' => InboxKind.story,
        'summary' => InboxKind.summary,
        _ => InboxKind.top,
      },
      sentAt:
          DateTime.tryParse(json['sentAt'] as String? ?? '')?.toLocal() ??
          DateTime.now(),
      title: (json['title'] as String? ?? '').trim(),
      link: Uri.tryParse(json['link'] as String? ?? ''),
      storyName: json['storyName'] as String?,
      summaryPeriod: json['summaryPeriod'] as String?,
      summaryKey: json['summaryKey'] as String?,
      article: article is Map<String, dynamic>
          ? NewsArticle.fromJson(article)
          : null,
    );
  }
}

class InboxPage {
  final List<InboxItem> items;
  final String? nextCursor;
  const InboxPage(this.items, this.nextCursor);
}

/// Which alerts this install receives, as the inbox API takes them.
class InboxTopics {
  final bool topStories;
  final bool summaries;
  final List<String> stories;

  const InboxTopics({
    required this.topStories,
    required this.summaries,
    required this.stories,
  });

  bool get isEmpty => !topStories && !summaries && stories.isEmpty;

  List<String> get params => [
    'top=$topStories',
    'summaries=$summaries',
    if (stories.isNotEmpty) 'stories=${stories.take(100).join(',')}',
  ];
}

/// The alerts this reader was sent in the last 30 days, read from the API so
/// one that arrived while the app was closed (which iOS never hands the app)
/// is there too. Also keeps the unread dot: [unread] is true while the newest
/// alert is newer than the newest one the reader has seen in the inbox.
class NotificationInbox {
  static const _seenKey = 'notification_inbox_seen_id';
  static ApiClient client = const ApiClient(
    baseUrl: kBaseUrl,
    timeout: Duration(seconds: 20),
  );

  static final ValueNotifier<bool> unread = ValueNotifier(false);

  /// The alerts this install is set to receive.
  static Future<InboxTopics> topics() async => InboxTopics(
    topStories: await NotificationStorage.enabled(AlertTopic.highPriority),
    summaries: await NotificationStorage.enabled(AlertTopic.summaries),
    stories: StoryFollows.follows.value.keys.toList(),
  );

  static Future<InboxPage> page({InboxTopics? topics, String? before}) async {
    final t = topics ?? await NotificationInbox.topics();
    if (t.isEmpty) return const InboxPage([], null);
    final params = [
      ...t.params,
      'limit=30',
      if (before != null) 'before=${Uri.encodeQueryComponent(before)}',
    ];
    final data =
        await client.getPublic(
              withNewsLanguage('/api/Notifications/inbox?${params.join('&')}'),
            )
            as Map<String, dynamic>;
    final items = (data['items'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(InboxItem.fromJson)
        .where((item) => item.title.isNotEmpty && item.link != null)
        .toList();
    return InboxPage(items, data['nextCursor'] as String?);
  }

  /// Re-checks the unread dot. Never throws: the dot is a nicety.
  static Future<void> refresh() async {
    try {
      final t = await topics();
      if (t.isEmpty) {
        unread.value = false;
        return;
      }
      final data =
          await client.getPublic(
                '/api/Notifications/inbox/latest?${t.params.join('&')}',
              )
              as Map<String, dynamic>;
      final latest = (data['latestId'] as num?)?.toInt();
      final prefs = await SharedPreferences.getInstance();
      final seen = prefs.getInt(_seenKey);
      if (latest != null && seen == null) {
        // A first run is not a backlog of "new" alerts: start from now.
        await prefs.setInt(_seenKey, latest);
        unread.value = false;
        return;
      }
      unread.value = latest != null && latest > (seen ?? 0);
    } catch (error) {
      debugPrint('Inbox check failed: $error');
    }
  }

  /// The reader has seen everything up to [id] (the newest row on screen).
  static Future<void> markSeen(int id) async {
    final prefs = await SharedPreferences.getInstance();
    if ((prefs.getInt(_seenKey) ?? 0) < id) await prefs.setInt(_seenKey, id);
    unread.value = false;
  }
}

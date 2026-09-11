import 'package:intl/intl.dart';

// News-feed domain models.
//
// The live news service crawls hundreds of RSS/API sources and exposes a
// cursor-paginated feed. A [NewsArticle] is one crawled item (headline, AI
// summary, source, image); [NewsFeedPage] wraps a page of them with the
// opaque `nextCursor` used to fetch older items; [NewsFilterOptions] lists the
// distinct sources/categories (with counts) the feed can be narrowed by.

class NewsArticle {
  final String id;
  final bool newsFeed;
  final String? incidentId;
  final String? eventId;
  final String? incidentName;
  final String? storyKind;
  final int? eventCount;
  final String title;
  final String summary;
  final String source;
  final String url;
  final String? sourceType;
  final String? feedName;
  final String? language;
  final String? country;
  final String? imageUrl;
  final String category;
  final List<String> tags;
  final bool isAiProcessed;
  final DateTime? publishedAt;
  final DateTime? crawledAt;

  const NewsArticle({
    required this.id,
    this.newsFeed = false,
    this.incidentId,
    this.eventId,
    this.incidentName,
    this.storyKind,
    this.eventCount,
    required this.title,
    required this.summary,
    required this.source,
    required this.url,
    this.sourceType,
    this.feedName,
    this.language,
    this.country,
    this.imageUrl,
    required this.category,
    this.tags = const [],
    this.isAiProcessed = false,
    this.publishedAt,
    this.crawledAt,
  });

  /// Best available timestamp to show/sort by — when the item was published,
  /// falling back to when it was crawled.
  DateTime? get displayTime => publishedAt ?? crawledAt;

  static DateTime? _parseDate(dynamic v) {
    if (v is! String || v.isEmpty) return null;
    return DateTime.tryParse(v);
  }

  factory NewsArticle.fromJson(Map<String, dynamic> json) => NewsArticle(
    id: json['id'] as String? ?? '',
    newsFeed: (json['newsFeed'] ?? json['NewsFeed']) == true,
    incidentId: json['incidentId'] as String?,
    eventId: json['eventId'] as String?,
    incidentName: json['incidentName'] as String?,
    storyKind: json['storyKind'] as String?,
    eventCount: json['eventCount'] as int?,
    title: json['title'] as String? ?? '',
    summary: json['summary'] as String? ?? '',
    source: json['source'] as String? ?? '',
    url: json['url'] as String? ?? '',
    sourceType: json['sourceType'] as String?,
    feedName: json['feedName'] as String?,
    language: json['language'] as String?,
    country: json['country'] as String?,
    imageUrl: json['imageUrl'] as String?,
    category: json['category'] as String? ?? 'General',
    tags:
        (json['tags'] as List<dynamic>?)?.map((e) => e.toString()).toList() ??
        const [],
    isAiProcessed: json['isAiProcessed'] as bool? ?? false,
    publishedAt: _parseDate(json['publishedAt']),
    crawledAt: _parseDate(json['crawledAt']),
  );
}

/// A compact "time since publish" label (e.g. `5m ago`, `3h ago`, `12 Jul`).
String newsTimeAgo(DateTime? dt) {
  if (dt == null) return '';
  final diff = DateTime.now().toUtc().difference(dt.toUtc());
  if (diff.isNegative || diff.inMinutes < 1) return 'just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
  if (diff.inHours < 24) return '${diff.inHours}h ago';
  if (diff.inDays < 7) return '${diff.inDays}d ago';
  return DateFormat('d MMM').format(dt.toLocal());
}

/// Clips [text] to at most [maxWords] words, appending an ellipsis if anything
/// was dropped.
///
/// The feed shows the summary in full up to a word budget rather than clipping
/// it to a fixed number of lines: line-clipping cuts mid-sentence at a point
/// that depends on the device width, so the same story reads differently on
/// different phones. A word budget is stable and lands on a word boundary.
String clipToWords(String text, int maxWords) {
  final words = text.trim().split(RegExp(r'\s+'));
  if (words.length <= maxWords) return text.trim();
  return '${words.take(maxWords).join(' ')}…';
}

/// The summary to show for [article], clipped to [maxWords] — or an empty string
/// when there is nothing worth showing.
///
/// Some crawled items arrive with the summary set to a copy of the headline. The
/// feed renders headline and summary one above the other, so passing that through
/// prints the same sentence twice; better to show nothing.
String articleDisplaySummary(NewsArticle article, {int maxWords = 100}) {
  final summary = article.summary.trim();
  if (summary.isEmpty) return '';
  if (summary.toLowerCase() == article.title.trim().toLowerCase()) return '';
  return clipToWords(summary, maxWords);
}

class NewsFeedPage {
  final List<NewsArticle> items;

  /// Opaque cursor for the next (older) page, or null when the feed is
  /// exhausted. Pass it back as the `before` argument.
  final String? nextCursor;

  const NewsFeedPage({required this.items, this.nextCursor});

  bool get hasMore => nextCursor != null;

  factory NewsFeedPage.fromJson(Map<String, dynamic> json) => NewsFeedPage(
    items:
        (json['items'] as List<dynamic>?)
            ?.map((e) => NewsArticle.fromJson(e as Map<String, dynamic>))
            .toList() ??
        const [],
    nextCursor: json['nextCursor'] as String?,
  );
}

/// A single filterable value with how many articles carry it.
class NewsFilterOption {
  final String value;
  final int count;

  const NewsFilterOption({required this.value, required this.count});

  factory NewsFilterOption.fromJson(Map<String, dynamic> json) =>
      NewsFilterOption(
        value: json['value'] as String? ?? '',
        count: (json['count'] as num?)?.toInt() ?? 0,
      );
}

class NewsFilterOptions {
  final List<NewsFilterOption> sourceTypes;
  final List<NewsFilterOption> sources;
  final List<NewsFilterOption> categories;

  const NewsFilterOptions({
    this.sourceTypes = const [],
    this.sources = const [],
    this.categories = const [],
  });

  static List<NewsFilterOption> _list(dynamic v) =>
      (v as List<dynamic>?)
          ?.map((e) => NewsFilterOption.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [];

  factory NewsFilterOptions.fromJson(Map<String, dynamic> json) =>
      NewsFilterOptions(
        sourceTypes: _list(json['sourceTypes']),
        sources: _list(json['sources']),
        categories: _list(json['categories']),
      );
}

class StoryTimeline {
  final String description;
  final List<NewsArticle> items;
  final String? nextCursor;
  const StoryTimeline({
    required this.description,
    required this.items,
    this.nextCursor,
  });
  factory StoryTimeline.fromJson(Map<String, dynamic> json) => StoryTimeline(
    description: json['description'] as String? ?? '',
    items: (json['items'] as List<dynamic>? ?? [])
        .map((item) => NewsArticle.fromJson(item as Map<String, dynamic>))
        .toList(),
    nextCursor: json['nextCursor'] as String?,
  );
}

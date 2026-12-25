import 'event_insight.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/localization/english_date.dart';
import '../../../../core/storage/data_saver_storage.dart';

// News-feed domain models.
//
// The live news service crawls hundreds of RSS/API sources and exposes a
// cursor-paginated feed. A [NewsArticle] is one crawled item (headline, AI
// summary, source, image); [NewsFeedPage] wraps a page of them with the
// opaque `nextCursor` used to fetch older items; [NewsFilterOptions] lists the
// distinct sources/categories (with counts) the feed can be narrowed by.

/// One publisher's report of a timeline event.
///
/// The ingestion service keeps every outlet's coverage of an event but promotes
/// only one report into the feed. These are the rest: the timeline names them so
/// a reader can see how widely an event was covered and open any one outlet's
/// report — [id] is that report's article id, so it opens in the app rather
/// than on the publisher's site.
class NewsArticleSource {
  final String id;
  final String name;
  final String url;

  /// This report's own headline, as the app holds it.
  ///
  /// What the reader is actually choosing between: eight outlets on one event
  /// are eight accounts of it, and a list of brand names says nothing about how
  /// they differ. Empty for a record the service has no headline for, and for
  /// an API deployment that predates the field — the row then leads with the
  /// publisher's name, as it used to.
  final String title;

  const NewsArticleSource({
    required this.id,
    required this.name,
    required this.url,
    this.title = '',
  });

  factory NewsArticleSource.fromJson(Map<String, dynamic> json) =>
      NewsArticleSource(
        id: json['id'] as String? ?? '',
        name: json['source'] as String? ?? '',
        url: json['url'] as String? ?? '',
        title: json['title'] as String? ?? '',
      );

  /// The publisher's own domain, used to find its favicon and to mark whose
  /// report a row is.
  String? get host {
    final uri = Uri.tryParse(url);
    if (uri == null || uri.host.isEmpty) return null;
    return uri.host.startsWith('www.') ? uri.host.substring(4) : uri.host;
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'source': name,
    'url': url,
    if (title.isNotEmpty) 'title': title,
  };
}

/// How consequential the ingestion service judged an event to be.
///
/// Drives two things: which stories lead the feed, and how much room an entry
/// is given in a story's chronology. [unknown] covers both a missing value and
/// one the pipeline starts writing after this build ships — an unrecognised
/// band must still render, at the bottom, rather than disappear.
enum ArticleImpact {
  critical,
  high,
  medium,
  low,
  unknown;

  static ArticleImpact parse(String? value) =>
      switch (value?.trim().toLowerCase()) {
        // "Breaking" predates the four-band vocabulary and still appears on a
        // handful of records; it belongs at the top, not in the catch-all.
        'breaking' || 'critical' => ArticleImpact.critical,
        'high' => ArticleImpact.high,
        'medium' => ArticleImpact.medium,
        'low' => ArticleImpact.low,
        _ => ArticleImpact.unknown,
      };

  String get label => switch (this) {
    critical => tr('Top Story'),
    high => tr('Major'),
    medium => tr('Notable'),
    low => tr('Minor'),
    unknown => tr('Priority not rated'),
  };

  /// Whether this is breaking news, the band alerts go out for at once.
  bool get isCritical => this == ArticleImpact.critical;

  /// Whether this is a development a reader should not have to hunt for.
  bool get isMajor =>
      this == ArticleImpact.critical || this == ArticleImpact.high;
}

class NewsArticle {
  final String id;
  final bool newsFeed;
  final String? incidentId;
  final String? eventId;
  final String? incidentName;
  final String? storyKind;
  final int? eventCount;

  /// When the event this article reports actually happened, as recorded on the
  /// event itself.
  ///
  /// Settles which day a story belongs to in the feed, and is the fallback for
  /// the label when the publisher filed no time of their own.
  final DateTime? eventDate;

  /// The event's impact band, falling back to the article's own for the older
  /// records whose event no longer resolves.
  final ArticleImpact impact;
  final String title;
  final String summary;
  final String source;
  final String url;
  final String? sourceType;
  final String? feedName;
  final String? language;
  final String? country;
  final String? imageUrl;

  /// A small (480 x 320) copy of [imageUrl] for a feed-list/card view, so a slow connection
  /// isn't downloading the full picture just to show it in a small card - null for an article
  /// predating this field, or when [imageUrl] was never one of the service's own storage's
  /// pictures. Use [cardImageUrl] rather than this directly; it falls back to [imageUrl].
  final String? thumbnailUrl;
  final String category;
  final List<String> tags;
  final bool isAiProcessed;
  final DateTime? publishedAt;
  final DateTime? crawledAt;

  /// Whether the pipeline currently lists this story as trending. The feed
  /// marks it with a trending icon; false wherever the API doesn't say.
  final bool isTrending;

  /// Whether the pipeline judged this story good news: a development that
  /// helps people rather than one that harms them. A fact about the event, so
  /// every report of it agrees; false wherever the API doesn't say.
  final bool isGoodNews;

  /// The Indian state the story is about, and the district or city inside it,
  /// as the pipeline named them (in English). Null wherever the API doesn't
  /// say, or the story is about neither.
  final String? state;
  final String? district;

  /// What the story changes or decides, as the pipeline put it: usually two or
  /// three short points, and empty for most stories.
  final List<String> whyItMatters;

  /// Who, what, why and at whom; null unless the API sent one (see [EventInsight]).
  final EventInsight? insight;

  /// Every outlet that reported this article's event. Populated by the story
  /// timeline; empty everywhere else, because the feed query never looked.
  final List<NewsArticleSource> sources;

  const NewsArticle({
    required this.id,
    this.newsFeed = false,
    this.incidentId,
    this.eventId,
    this.incidentName,
    this.storyKind,
    this.eventCount,
    this.eventDate,
    this.impact = ArticleImpact.unknown,
    required this.title,
    required this.summary,
    required this.source,
    required this.url,
    this.sourceType,
    this.feedName,
    this.language,
    this.country,
    this.imageUrl,
    this.thumbnailUrl,
    required this.category,
    this.tags = const [],
    this.isAiProcessed = false,
    this.publishedAt,
    this.crawledAt,
    this.isTrending = false,
    this.isGoodNews = false,
    this.state,
    this.district,
    this.whyItMatters = const [],
    this.insight,
    this.sources = const [],
  });

  /// The timestamp to show: when the publisher filed, falling back to the
  /// event's own date and then to when the crawler saw it.
  ///
  /// [publishedAt] rather than [eventDate] because ingestion writes roughly
  /// half of all events with a date but no clock, stored as midnight UTC: those
  /// rows all printed the same relative time, wrong by up to a day. Where an
  /// event does carry a clock the two agree. The feed orders a day the same
  /// way, so the times run monotonically down the list.
  DateTime? get displayTime => publishedAt ?? eventDate ?? crawledAt;

  /// Whether this article has a photograph the app can actually fetch.
  ///
  /// Every story is presented photo-led, so an item without one has no
  /// presentation and is dropped rather than shown as an empty frame. A URL
  /// that isn't http(s) — a `data:` blob, a path relative to the publisher's
  /// own site — can't be loaded from here, so it counts as absent.
  /// The picture to request for a small feed-list/card view: [thumbnailUrl] when there is one,
  /// else the full [imageUrl]. Use [imageUrl] directly for a full-screen/detail view instead.
  String? get cardImageUrl {
    final thumb = thumbnailUrl?.trim() ?? '';
    return thumb.isNotEmpty ? thumb : imageUrl;
  }

  /// Full-resolution [imageUrl] normally, or smaller [cardImageUrl] (480x320)
  /// when the reader enabled Data Saver in Settings.
  String? get preferredImageUrl =>
      DataSaverStorage.isEnabled ? cardImageUrl : imageUrl;

  bool get hasFetchableImage {
    final url = imageUrl?.trim() ?? '';
    if (url.isEmpty) return false;
    final uri = Uri.tryParse(url);
    return uri != null &&
        (uri.scheme == 'https' || uri.scheme == 'http') &&
        uri.host.isNotEmpty;
  }

  /// How many events the ingestion service has linked to this story's incident.
  ///
  /// A chronology needs somewhere to go: one or two entries is the article the
  /// reader is already looking at, told twice. [NewsArticle.eventCount] counts
  /// the incident's events, so the timeline is worth opening past two.
  bool get hasTimeline => incidentId != null && (eventCount ?? 0) > 2;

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
    eventDate: _parseDate(json['eventDate']),
    impact: ArticleImpact.parse(json['impact'] as String?),
    title: json['title'] as String? ?? '',
    summary: json['summary'] as String? ?? '',
    source: json['source'] as String? ?? '',
    url: json['url'] as String? ?? '',
    sourceType: json['sourceType'] as String?,
    feedName: json['feedName'] as String?,
    language: json['language'] as String?,
    country: json['country'] as String?,
    imageUrl: json['imageUrl'] as String?,
    thumbnailUrl: json['thumbnailUrl'] as String?,
    category: json['category'] as String? ?? 'General',
    tags:
        (json['tags'] as List<dynamic>?)?.map((e) => e.toString()).toList() ??
        const [],
    isAiProcessed: json['isAiProcessed'] as bool? ?? false,
    publishedAt: _parseDate(json['publishedAt']),
    crawledAt: _parseDate(json['crawledAt']),
    isTrending: json['isTrending'] == true,
    isGoodNews: json['goodNews'] == true,
    state: _clean(json['state']),
    district: _clean(json['district']),
    whyItMatters: (json['whyItMatters'] as List<dynamic>? ?? const [])
        .map((e) => e?.toString().trim() ?? '')
        .where((e) => e.isNotEmpty)
        .map(asSentence)
        .toList(),
    insight: EventInsight.fromJson(json['insight']),
    sources:
        (json['sources'] as List<dynamic>?)
            ?.map((e) => NewsArticleSource.fromJson(e as Map<String, dynamic>))
            .toList() ??
        const [],
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'newsFeed': newsFeed,
    if (incidentId != null) 'incidentId': incidentId,
    if (eventId != null) 'eventId': eventId,
    if (incidentName != null) 'incidentName': incidentName,
    if (storyKind != null) 'storyKind': storyKind,
    if (eventCount != null) 'eventCount': eventCount,
    if (eventDate != null) 'eventDate': eventDate!.toUtc().toIso8601String(),
    'impact': impact.name,
    'title': title,
    'summary': summary,
    'source': source,
    'url': url,
    if (sourceType != null) 'sourceType': sourceType,
    if (feedName != null) 'feedName': feedName,
    if (language != null) 'language': language,
    if (country != null) 'country': country,
    if (imageUrl != null) 'imageUrl': imageUrl,
    if (thumbnailUrl != null) 'thumbnailUrl': thumbnailUrl,
    'category': category,
    if (tags.isNotEmpty) 'tags': tags,
    'isAiProcessed': isAiProcessed,
    if (publishedAt != null)
      'publishedAt': publishedAt!.toUtc().toIso8601String(),
    if (crawledAt != null) 'crawledAt': crawledAt!.toUtc().toIso8601String(),
    'isTrending': isTrending,
    'goodNews': isGoodNews,
    if (state != null) 'state': state,
    if (district != null) 'district': district,
    if (whyItMatters.isNotEmpty) 'whyItMatters': whyItMatters,
    if (insight != null) 'insight': insight!.toJson(),
    if (sources.isNotEmpty) 'sources': [for (final s in sources) s.toJson()],
  };
}

/// A "time since publish" label: `just now`, `5 minutes ago`, `3 hours ago`,
/// `1 day ago`, and a date (`12 Jul`) once a story is a week old.
///
/// Written out rather than abbreviated. `5m ago` saves a few characters and
/// spends them on the reader working out whether m is minutes or months; every
/// other language the app speaks already wrote it out, so English was the odd
/// one. The same label serves the feed, the chronology and search, so a story's
/// age reads the same wherever it is met.
String newsTimeAgo(DateTime? dt) {
  if (dt == null) return '';
  final diff = DateTime.now().toUtc().difference(dt.toUtc());
  if (diff.isNegative || diff.inMinutes < 1) return tr('just now');
  if (diff.inMinutes < 60) {
    final n = diff.inMinutes;
    return n == 1 ? tr('1 minute ago') : trf('{n} minutes ago', {'n': '$n'});
  }
  if (diff.inHours < 24) {
    final n = diff.inHours;
    return n == 1 ? tr('1 hour ago') : trf('{n} hours ago', {'n': '$n'});
  }
  if (diff.inDays < 7) {
    final n = diff.inDays;
    return n == 1 ? tr('1 day ago') : trf('{n} days ago', {'n': '$n'});
  }
  return englishDate('d MMM').format(dt.toLocal());
}

/// [text] ending as a sentence does: with a full stop when it has no closing
/// mark of its own.
///
/// "Why it matters" points arrive from the pipeline some with a full stop and
/// some without, and set one under another the bare ones read as cut off. A
/// point in Hindi or Odia takes the danda (।), as those languages end a
/// sentence with it; anything else a full stop. A closing quote or bracket is
/// looked behind, so `said "we will."` is left as it is.
String asSentence(String text) {
  final trimmed = text.trimRight();
  if (trimmed.isEmpty) return trimmed;
  final body = trimmed.replaceFirst(RegExp('["\'”’)\\]»]+\$'), '');
  if (RegExp(r'[.!?।॥…:;]$').hasMatch(body)) return trimmed;
  // Devanagari (Hindi) and Odia blocks.
  final last = trimmed.runes.last;
  final danda =
      (last >= 0x0900 && last <= 0x097F) || (last >= 0x0B00 && last <= 0x0B7F);
  return '$trimmed${danda ? '।' : '.'}';
}

/// The summary to show for [article], whole — or an empty string when there is
/// nothing worth showing.
///
/// Nothing is clipped here any more. Ingestion settles the length now, so a
/// word budget in the app could only cut a summary the pipeline had already
/// sized, and it cut differently per language: the budget was counted in
/// English words and scaled by a per-language factor, which guessed wrong
/// often enough to end whole Hindi summaries in an ellipsis.
///
/// Some crawled items arrive with the summary set to a copy of the headline. The
/// feed renders headline and summary one above the other, so passing that through
/// prints the same sentence twice; better to show nothing.
String articleDisplaySummary(NewsArticle article) {
  final summary = article.summary.trim();
  if (summary.isEmpty) return '';
  if (summary.toLowerCase() == article.title.trim().toLowerCase()) return '';
  return summary;
}

/// A tag as it should be shown: `delhi government` becomes `Delhi Government`.
///
/// Ingestion writes tags in lower case, which reads as an internal key rather
/// than a label once it is sitting on a chip beside a headline.
///
/// [context] is prose from the same article — its headline and summary. Indian
/// political tags are full of acronyms (`bsp`, `bjp`, `ysrcp`), and title-casing
/// those to `Bsp` beside a headline that says `BSP` looks like a mistake. Rather
/// than keep a list of party names that will always be one short, the tag
/// borrows the casing the article itself uses for the same word.
String articleTagLabel(String tag, {String context = ''}) {
  final acronyms = _acronymsIn(context);
  return tag
      .trim()
      .split(RegExp(r'\s+'))
      .where((word) => word.isNotEmpty)
      .map(
        (word) => acronyms.contains(word.toUpperCase())
            ? word.toUpperCase()
            : _capitalised(word),
      )
      .join(' ');
}

/// The words [text] writes in capitals, which is how it marks an abbreviation.
Set<String> _acronymsIn(String text) {
  final words = text
      .split(RegExp(r'[^A-Za-z]+'))
      .where((word) => word.length > 1)
      .toList();
  final capitalised = words.where((word) => word == word.toUpperCase()).toSet();
  // A headline set entirely in capitals is shouting, not abbreviating, and
  // taking its word for it would upper-case the whole tag.
  return capitalised.length > words.length / 2 ? const {} : capitalised;
}

String _capitalised(String word) {
  // Already an acronym in the data — title-casing `BJP` to `Bjp` would be
  // worse than leaving it alone.
  if (word == word.toUpperCase()) return word;
  return word[0].toUpperCase() + word.substring(1);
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

/// A name from the API with nothing in it: null.
String? _clean(Object? value) {
  final text = value is String ? value.trim() : '';
  return text.isEmpty ? null : text;
}

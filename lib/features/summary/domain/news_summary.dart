/// A week or a day of political news as the API summarises it: the period's
/// top events, with what each led to and who it named.
library;

import '../../news/domain/entities/news_article.dart';

enum SummaryKind {
  week,
  day;

  String get path => this == week ? 'weeks' : 'days';
}

DateTime _date(Object? value) =>
    DateTime.tryParse(value as String? ?? '') ?? DateTime(1970);

String _text(Object? value) => value as String? ?? '';

String? _optional(Object? value) {
  final text = (value as String?)?.trim();
  return text == null || text.isEmpty ? null : text;
}

List<T> _list<T>(Object? value, T Function(Map<String, dynamic>) map) =>
    (value as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(map)
        .toList(growable: false);

class SummaryLeader {
  final int personId;
  final String name;
  final String? photoUrl;

  const SummaryLeader({
    required this.personId,
    required this.name,
    this.photoUrl,
  });

  factory SummaryLeader.fromJson(Map<String, dynamic> json) => SummaryLeader(
    personId: (json['personId'] as num?)?.toInt() ?? 0,
    name: _text(json['name']),
    photoUrl: _optional(json['photoUrl']),
  );
}

/// Another event worth reading next. [rank] is set when it is one of the
/// period's own top events, which the summary moves to rather than opens.
class SummaryRelated {
  final String eventId;
  final String headline;
  final String summary;
  final String? imageUrl;
  final DateTime date;
  final String source;
  final String url;
  final int? rank;

  const SummaryRelated({
    required this.eventId,
    required this.headline,
    required this.summary,
    required this.date,
    required this.source,
    required this.url,
    this.imageUrl,
    this.rank,
  });

  factory SummaryRelated.fromJson(Map<String, dynamic> json) => SummaryRelated(
    eventId: _text(json['eventId']),
    headline: _text(json['headline']),
    summary: _text(json['summary']),
    imageUrl: _optional(json['imageUrl']),
    date: _date(json['date']),
    source: _text(json['source']),
    url: _text(json['url']),
    rank: (json['rank'] as num?)?.toInt(),
  );
}

class SummaryEvent {
  final int rank;
  final String storyId;
  final String storyName;
  final String eventId;
  final String headline;
  final String summary;
  final String? imageUrl;

  /// A small copy of [imageUrl], shown blurred while the photograph downloads;
  /// null where the API holds none.
  final String? thumbnailUrl;
  final DateTime date;
  final String? location;
  final List<String> tags;

  /// What the event is about, from the API's fixed list ("Parliament",
  /// "States", "Elections", "Judiciary", "Policy" … "Other"); empty when an
  /// older API did not say.
  final String category;
  final String impact;
  final int sourceCount;
  final String source;
  final String url;

  /// How many days of the period the story was among the top stories.
  final int daysInNews;
  final List<String> keyPoints;

  /// Why the event matters, in a line or two each; empty where the pipeline
  /// gave none.
  final List<String> whyItMatters;
  final List<SummaryLeader> leaders;
  final List<SummaryRelated> related;

  /// Every publisher that reported the event, the summary's own report first.
  /// Empty from an API that does not list them.
  final List<NewsArticleSource> sources;

  const SummaryEvent({
    required this.rank,
    required this.storyId,
    required this.storyName,
    required this.eventId,
    required this.headline,
    required this.summary,
    required this.date,
    required this.source,
    required this.url,
    this.imageUrl,
    this.thumbnailUrl,
    this.location,
    this.tags = const [],
    this.category = '',
    this.impact = '',
    this.sourceCount = 1,
    this.daysInNews = 1,
    this.keyPoints = const [],
    this.whyItMatters = const [],
    this.leaders = const [],
    this.related = const [],
    this.sources = const [],
  });

  /// The event as the feed knows a story, for liking, saving and sharing it:
  /// its own report, which is the first outlet's. The id is empty where the
  /// API names no outlets, and such a story can be shared but not kept.
  NewsArticle toArticle() => NewsArticle(
    id: sources.isEmpty ? '' : sources.first.id,
    eventId: eventId,
    eventDate: date,
    title: headline,
    summary: summary,
    source: source,
    url: url,
    imageUrl: imageUrl,
    thumbnailUrl: thumbnailUrl,
    category: category,
    tags: tags,
    sources: sources,
  );

  /// A related event opened on its own, outside any summary's top list.
  factory SummaryEvent.fromRelated(SummaryRelated related) => SummaryEvent(
    rank: 0,
    storyId: '',
    storyName: '',
    eventId: related.eventId,
    headline: related.headline,
    summary: related.summary,
    imageUrl: related.imageUrl,
    date: related.date,
    source: related.source,
    url: related.url,
  );

  factory SummaryEvent.fromJson(Map<String, dynamic> json) => SummaryEvent(
    rank: (json['rank'] as num?)?.toInt() ?? 0,
    storyId: _text(json['storyId']),
    storyName: _text(json['storyName']),
    eventId: _text(json['eventId']),
    headline: _text(json['headline']),
    summary: _text(json['summary']),
    imageUrl: _optional(json['imageUrl']),
    thumbnailUrl: _optional(json['thumbnailUrl']),
    date: _date(json['date']),
    location: _optional(json['location']),
    tags: (json['tags'] as List<dynamic>? ?? const [])
        .whereType<String>()
        .toList(growable: false),
    category: _text(json['category']).trim(),
    impact: _text(json['impact']),
    sourceCount: (json['sourceCount'] as num?)?.toInt() ?? 1,
    source: _text(json['source']),
    url: _text(json['url']),
    daysInNews: (json['daysInNews'] as num?)?.toInt() ?? 1,
    keyPoints: (json['keyPoints'] as List<dynamic>? ?? const [])
        .whereType<String>()
        .toList(growable: false),
    whyItMatters: (json['whyItMatters'] as List<dynamic>? ?? const [])
        .whereType<String>()
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .map(asSentence)
        .toList(growable: false),
    leaders: _list(json['leaders'], SummaryLeader.fromJson),
    related: _list(json['related'], SummaryRelated.fromJson),
    sources: _list(
      json['sources'],
      NewsArticleSource.fromJson,
    ).where((s) => s.url.isNotEmpty).toList(growable: false),
  );
}

/// How many of a period's events fall in one category.
class SummaryCategory {
  final String category;
  final int count;

  const SummaryCategory({required this.category, required this.count});

  factory SummaryCategory.fromJson(Map<String, dynamic> json) =>
      SummaryCategory(
        category: _text(json['category']),
        count: (json['count'] as num?)?.toInt() ?? 0,
      );
}

class SummaryStats {
  final int keyEvents;
  final int leaders;

  /// Top stories that ran on more than one day.
  final int developing;
  final int storiesAnalysed;

  const SummaryStats({
    this.keyEvents = 0,
    this.leaders = 0,
    this.developing = 0,
    this.storiesAnalysed = 0,
  });

  factory SummaryStats.fromJson(Map<String, dynamic> json) => SummaryStats(
    keyEvents: (json['keyEvents'] as num?)?.toInt() ?? 0,
    leaders: (json['leaders'] as num?)?.toInt() ?? 0,
    developing: (json['developing'] as num?)?.toInt() ?? 0,
    storiesAnalysed: (json['storiesAnalysed'] as num?)?.toInt() ?? 0,
  );
}

class SummaryPeriod {
  final SummaryKind kind;
  final DateTime start;
  final DateTime end;

  /// False while the period is still going: this week, or today.
  final bool isComplete;
  final String overview;
  final String? heroImageUrl;
  final SummaryStats stats;

  /// The period's events by category, as the API counts them: its three
  /// largest categories, then "Other" for the rest. Empty from an older API.
  final List<SummaryCategory> categoryBreakdown;
  final List<SummaryEvent> events;

  const SummaryPeriod({
    required this.kind,
    required this.start,
    required this.end,
    required this.overview,
    required this.stats,
    required this.events,
    this.isComplete = true,
    this.heroImageUrl,
    this.categoryBreakdown = const [],
  });

  /// The event, by its index in [events], that a line of the [overview]
  /// names; null where none does.
  ///
  /// The overview lists the period's stories by headline, "|" between them,
  /// not in [events]' order, and a long headline arrives cut short and closed
  /// with a full stop. A line can also name one of an event's other reports
  /// rather than its own headline, so those are searched after the events'.
  int? eventForOverviewLine(String line) {
    final key = _headlineKey(line);
    // Too little left to tell one story from another.
    if (key.length < 12) return null;
    bool names(String headline) {
      final other = _headlineKey(headline);
      return other.length >= 12 &&
          (other.startsWith(key) || key.startsWith(other));
    }

    for (final (i, event) in events.indexed) {
      if (names(event.headline)) return i;
    }
    for (final (i, event) in events.indexed) {
      if (event.related.any((r) => names(r.headline)) ||
          event.sources.any((s) => names(s.title))) {
        return i;
      }
    }
    return null;
  }

  /// A headline reduced to its words, so a cut-short line still matches the
  /// headline it was cut from whatever its punctuation.
  ///
  /// Letters and digits of any script, and the vowel signs that belong to
  /// them: Hindi, Telugu and Odia headlines are written in letters and signs
  /// that are not `a-z`, and reduced to nothing by a Latin-only key none of
  /// their overview lines found its story.
  static String _headlineKey(String headline) => headline
      .toLowerCase()
      .replaceAll(RegExp(r'[^\p{L}\p{M}\p{N}]+', unicode: true), ' ')
      .trim();

  factory SummaryPeriod.fromJson(Map<String, dynamic> json) => SummaryPeriod(
    kind: json['kind'] == 'day' ? SummaryKind.day : SummaryKind.week,
    start: _date(json['start']),
    end: _date(json['end']),
    isComplete: json['isComplete'] as bool? ?? true,
    overview: _text(json['overview']),
    heroImageUrl: _optional(json['heroImageUrl']),
    stats: SummaryStats.fromJson(
      json['stats'] as Map<String, dynamic>? ?? const {},
    ),
    categoryBreakdown: _list(
      json['categoryBreakdown'],
      SummaryCategory.fromJson,
    ).where((c) => c.category.isNotEmpty).toList(growable: false),
    events: _list(json['events'], SummaryEvent.fromJson),
  );
}

class SummaryPage {
  final List<SummaryPeriod> items;

  /// Pass back as `before` for older periods; null at the first summary held.
  final String? nextBefore;

  const SummaryPage({required this.items, this.nextBefore});

  factory SummaryPage.fromJson(Map<String, dynamic> json) => SummaryPage(
    items: _list(
      json['items'],
      SummaryPeriod.fromJson,
    ).where((p) => p.events.isNotEmpty).toList(growable: false),
    nextBefore: _optional(json['nextBefore']),
  );
}

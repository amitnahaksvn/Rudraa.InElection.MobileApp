/// A week or a day of political news as the API summarises it: the period's
/// top events, with what each led to and who it named.
library;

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
  final DateTime date;
  final String? location;
  final List<String> tags;
  final String impact;
  final int sourceCount;
  final String source;
  final String url;

  /// How many days of the period the story was among the top stories.
  final int daysInNews;
  final List<String> keyPoints;
  final List<SummaryLeader> leaders;
  final List<SummaryRelated> related;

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
    this.location,
    this.tags = const [],
    this.impact = '',
    this.sourceCount = 1,
    this.daysInNews = 1,
    this.keyPoints = const [],
    this.leaders = const [],
    this.related = const [],
  });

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
    date: _date(json['date']),
    location: _optional(json['location']),
    tags: (json['tags'] as List<dynamic>? ?? const [])
        .whereType<String>()
        .toList(growable: false),
    impact: _text(json['impact']),
    sourceCount: (json['sourceCount'] as num?)?.toInt() ?? 1,
    source: _text(json['source']),
    url: _text(json['url']),
    daysInNews: (json['daysInNews'] as num?)?.toInt() ?? 1,
    keyPoints: (json['keyPoints'] as List<dynamic>? ?? const [])
        .whereType<String>()
        .toList(growable: false),
    leaders: _list(json['leaders'], SummaryLeader.fromJson),
    related: _list(json['related'], SummaryRelated.fromJson),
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
  });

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

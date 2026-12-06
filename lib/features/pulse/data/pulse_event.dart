import 'package:intl/intl.dart';

import '../../../core/network/api_client.dart';
import '../../news/data/repositories/news_repository.dart';
import '../../news/domain/entities/news_article.dart';

/// A state election's figures. What the server does not know is left empty.
class StateElection {
  final String? description, expectedLabel, expectedNote, voters, lastResult;
  final int? lastResultYear;
  final List<int> pastResultYears;
  final List<({String name, String date, bool done})> milestones;

  /// The contesting parties, by their code in the party list.
  final List<String> partyCodes;

  /// The file of the state's past elections.
  final String? resultsUrl;

  const StateElection({
    this.description,
    this.expectedLabel,
    this.expectedNote,
    this.voters,
    this.lastResult,
    this.lastResultYear,
    this.pastResultYears = const [],
    this.milestones = const [],
    this.partyCodes = const [],
    this.resultsUrl,
  });

  factory StateElection.fromJson(Map<String, dynamic> json) => StateElection(
    description: json['description'] as String?,
    expectedLabel: json['expectedLabel'] as String?,
    expectedNote: json['expectedNote'] as String?,
    voters: json['voters'] as String?,
    lastResult: json['lastResult'] as String?,
    lastResultYear: (json['lastResultYear'] as num?)?.toInt(),
    pastResultYears: [
      for (final year in json['pastResultYears'] as List? ?? const [])
        (year as num).toInt(),
    ],
    resultsUrl: json['resultsUrl'] as String?,
    partyCodes: [
      for (final code in json['partyCodes'] as List? ?? const [])
        code as String,
    ],
    milestones: [
      for (final m in json['milestones'] as List? ?? const [])
        (
          name: (m as Map<String, dynamic>)['name'] as String? ?? '',
          date: m['date'] as String? ?? '',
          done: m['done'] == true,
        ),
    ],
  );
}

/// An event the server lists for the Pulse page. Dates arrive as "yyyy-MM" or
/// "yyyy-MM-dd", as sometimes only the month is known.
class PulseEvent {
  final String incidentId, name, status;
  final String? type, tagline, expectedDate, actualStartDate, actualEndDate;
  final String? imageUrl, imageCredit;
  final int developments;

  /// Assembly seats, for an election.
  final int? seats;

  /// What a state election's page shows.
  final StateElection election;

  const PulseEvent({
    required this.incidentId,
    required this.name,
    required this.status,
    this.type,
    this.tagline,
    this.expectedDate,
    this.actualStartDate,
    this.actualEndDate,
    this.imageUrl,
    this.imageCredit,
    this.developments = 0,
    this.seats,
    this.election = const StateElection(),
  });

  factory PulseEvent.fromJson(Map<String, dynamic> json) => PulseEvent(
    incidentId: json['incidentId'] as String,
    name: json['name'] as String,
    status: json['status'] as String? ?? '',
    type: json['type'] as String?,
    tagline: json['tagline'] as String?,
    expectedDate: json['expectedDate'] as String?,
    actualStartDate: json['actualStartDate'] as String?,
    actualEndDate: json['actualEndDate'] as String?,
    imageUrl: json['imageUrl'] as String?,
    imageCredit: json['imageCredit'] as String?,
    developments: (json['developments'] as num?)?.toInt() ?? 0,
    seats: (json['seats'] as num?)?.toInt(),
    election: StateElection.fromJson(
      json['election'] as Map<String, dynamic>? ?? const {},
    ),
  );

  bool get isParliament => type == 'ParliamentSession';

  /// The picture shipped for the type, where the server names none.
  String get fallbackImage => switch (type) {
    'ParliamentSession' => 'assets/pulse/parliament.jpg',
    'UnionBudget' => 'assets/pulse/budget.jpg',
    _ => 'assets/pulse/election.jpg',
  };

  /// The name without its year, which the dates beside it already give.
  String get title => name.replaceFirst(RegExp(r'\s+\d{4}$'), '');

  DateTime? get start => _day(actualStartDate);
  DateTime? get end => _day(actualEndDate);

  /// "Dec 21–30", "Feb 2027" where only a month is expected, or empty.
  String get when {
    final from = start, to = end;
    if (from != null) {
      final first = DateFormat('MMM d').format(from);
      if (to == null) return first;
      return from.month == to.month
          ? '$first–${to.day}'
          : '$first – ${DateFormat('MMM d').format(to)}';
    }
    final expected = expectedDate;
    if (expected == null) return '';
    final month = DateTime.tryParse(
      expected.length == 7 ? '$expected-01' : expected,
    );
    if (month == null) return '';
    return DateFormat(
      expected.length == 7 ? 'MMM y' : 'MMM d, y',
    ).format(month);
  }

  static DateTime? _day(String? value) =>
      value == null || value.length != 10 ? null : DateTime.tryParse(value);

  /// Reads the list; tests replace it.
  static Future<List<PulseEvent>> Function() load = fetch;

  /// The newest developments of an event; tests replace it.
  static Future<List<NewsArticle>> Function(String incidentId) news =
      (incidentId) async => (await NewsRepository(
        client: const ApiClient(),
      ).getTimeline(incidentId)).items;

  /// The developments that matter, newest first; tests replace it.
  static Future<List<NewsArticle>> Function(String incidentId) keyStories =
      (incidentId) => fetchKeyStories(
        NewsRepository(client: const ApiClient()),
        incidentId,
      );

  static bool isKey(NewsArticle a) =>
      a.impact == ArticleImpact.critical ||
      a.impact == ArticleImpact.high ||
      a.isGoodNews ||
      a.isTrending;

  /// Walks the chronology, which runs newest first, until there are enough.
  static Future<List<NewsArticle>> fetchKeyStories(
    NewsRepository repository,
    String incidentId, {
    int enough = 20,
    int pages = 3,
  }) async {
    final found = <NewsArticle>[];
    String? cursor;
    for (var page = 0; page < pages && found.length < enough; page++) {
      final timeline = await repository.getTimeline(incidentId, before: cursor);
      found.addAll(timeline.items.where(isKey));
      cursor = timeline.nextCursor;
      if (cursor == null) break;
    }
    return found;
  }

  static Future<List<PulseEvent>> fetch() async {
    final body = await const ApiClient().getPublic(
      '/api/NewsFeed/pulse',
      cacheFor: const Duration(minutes: 5),
    );
    return [
      for (final item in body as List)
        PulseEvent.fromJson(item as Map<String, dynamic>),
    ];
  }
}

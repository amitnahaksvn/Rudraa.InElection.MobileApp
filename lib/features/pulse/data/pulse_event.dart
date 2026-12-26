import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

import '../../../core/network/api_client.dart';
import '../../../core/localization/news_language.dart';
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

  /// The state's name in the reader's language, for titles.
  final String? stateName;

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
    this.stateName,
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
    stateName: json['stateName'] as String?,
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

/// What a parliament or budget session's page shows beyond its dates. All of
/// it comes from the server's `session` object; a section with no data is not
/// drawn, so a new session needs only data, never an app update.
class SessionInfo {
  /// Dates Parliament does not sit (yyyy-MM-dd), dimmed on the calendar.
  final Set<String> offDays;

  /// Where the calendar stops counting weekends as off days, when the session
  /// sits on them (a Budget Saturday): dates listed here count as sitting.
  final Set<String> sittingDays;
  final List<({String title, String? detail, String? image})> highlights;
  final int? billCount;
  final String? billLabel;
  final List<({String name, String? status})> bills;
  final List<String> watch;
  final String? liveUrl, liveLabel, liveNote;

  /// The picture beside the highlights, and the links behind "View Full
  /// Schedule" and "Learn More"; a button with no link is not drawn.
  final String? highlightImage, heroImage, scheduleUrl, watchUrl;

  const SessionInfo({
    this.offDays = const {},
    this.sittingDays = const {},
    this.highlights = const [],
    this.billCount,
    this.billLabel,
    this.bills = const [],
    this.watch = const [],
    this.liveUrl,
    this.liveLabel,
    this.liveNote,
    this.highlightImage,
    this.heroImage,
    this.scheduleUrl,
    this.watchUrl,
  });

  factory SessionInfo.fromJson(Map<String, dynamic> json) {
    Set<String> days(String key) => {
      for (final d in json[key] as List? ?? const []) d as String,
    };
    final bills = [
      for (final b in json['bills'] as List? ?? const [])
        if (b is Map<String, dynamic>)
          (name: b['name'] as String? ?? '', status: b['status'] as String?),
    ];
    return SessionInfo(
      offDays: days('offDays'),
      sittingDays: days('sittingDays'),
      highlights: [
        for (final h in json['highlights'] as List? ?? const [])
          if (h is Map<String, dynamic>)
            (
              title: h['title'] as String? ?? '',
              detail: h['detail'] as String?,
              image: h['image'] as String?,
            ),
      ],
      billCount: (json['billCount'] as num?)?.toInt() ?? bills.length,
      billLabel: json['billLabel'] as String?,
      bills: bills,
      watch: [for (final w in json['watch'] as List? ?? const []) w as String],
      liveUrl: json['liveUrl'] as String?,
      liveLabel: json['liveLabel'] as String?,
      liveNote: json['liveNote'] as String?,
      highlightImage: json['highlightImage'] as String?,
      heroImage: json['heroImage'] as String?,
      scheduleUrl: json['scheduleUrl'] as String?,
      watchUrl: json['watchUrl'] as String?,
    );
  }

  /// The session's file in storage, `SessionData/<incidentId>.json`: adding a
  /// session needs only that file. Tests replace the loader.
  static Future<SessionInfo?> Function(String incidentId) file = fetchFile;

  static Future<SessionInfo?> fetchFile(String incidentId) async {
    try {
      final response = await http
          .get(
            Uri.parse(
              'https://qxydqiyqingyojqdbtvf.supabase.co/storage/v1/object/public/images/SessionData/$incidentId.json',
            ),
          )
          .timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) return null;
      return SessionInfo.fromJson(
        jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>,
      );
    } catch (_) {
      return null;
    }
  }

  bool get isEmpty =>
      highlights.isEmpty &&
      bills.isEmpty &&
      (billCount ?? 0) == 0 &&
      watch.isEmpty &&
      liveUrl == null;
}

/// A smaller copy of a picture the storage holds, about a third of the bytes,
/// in the same shape. An event's picture has one saved beside it, in `small/`,
/// which the storage's cache serves at once; other pictures are resized as they
/// are asked for. Other addresses are returned as they are.
String pulsePhoto(String url) {
  const stored = '/storage/v1/object/public/';
  if (!url.contains('.supabase.co$stored') || url.contains('?')) return url;
  const events = '${stored}images/IncidentImage/';
  final at = url.indexOf(events);
  if (at >= 0) {
    final name = url.substring(at + events.length);
    // Anything deeper is a copy already.
    if (name.contains('/')) return url;
    return '${url.substring(0, at + events.length)}small/$name';
  }
  final sized = url.replaceFirst(stored, '/storage/v1/render/image/public/');
  return '$sized?width=800&quality=70&resize=contain';
}

/// An event the server lists for the Pulse page. Dates arrive as "yyyy-MM" or
/// "yyyy-MM-dd", as sometimes only the month is known.
class PulseEvent {
  final String incidentId, name, status;
  final String? type, tagline, expectedDate, actualStartDate, actualEndDate;
  final String? imageUrl, imageCredit;
  final int developments;

  /// What the event page shows beyond the basics, from the server's `details`
  /// object: venue, category label, logo, highlights, a fact, a link. Every key
  /// is optional, and a section with no data is not drawn.
  final Map<String, dynamic> details;

  /// Assembly seats, for an election.
  final int? seats;

  /// What a state election's page shows.
  final StateElection election;

  /// What a parliament or budget session's page shows.
  final SessionInfo session;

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
    this.details = const {},
    this.seats,
    this.election = const StateElection(),
    this.session = const SessionInfo(),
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
    details: json['details'] is Map<String, dynamic>
        ? json['details'] as Map<String, dynamic>
        : const {},
    election: StateElection.fromJson(
      json['election'] as Map<String, dynamic>? ?? const {},
    ),
    session: SessionInfo.fromJson(
      json['session'] as Map<String, dynamic>? ?? const {},
    ),
  );

  bool get isParliament => type == 'ParliamentSession';

  /// The Pulse page's pill this topic is under ("Elections", "Conflicts"…),
  /// from the record's `Details.tab`; empty where it names none.
  String get tab => switch (details['tab']) {
    final String tab => tab.trim(),
    _ => '',
  };

  /// How the record splits the event's screen into pages side by side: the
  /// section names of each, from `details.pages`. Empty where it does not.
  List<List<String>> get pages => [
    if (details['pages'] case final List<dynamic> raw)
      for (final page in raw)
        if (page case {'sections': final List<dynamic> names})
          [for (final name in names) '$name'],
  ];

  /// The record's picture, else the one stored under the incident's id
  /// (`IncidentImage/<id>.jpg`). Never another event's.
  String get picture =>
      imageUrl ??
      'https://qxydqiyqingyojqdbtvf.supabase.co/storage/v1/object/public/images/IncidentImage/$incidentId.jpg';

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

  /// The Major Events page's own file in storage, `MajorEvents/events.json`,
  /// for the events the server's list does not carry: adding one needs only
  /// that file. Tests replace the loader.
  static Future<List<PulseEvent>> Function() majorFile = fetchMajorFile;

  static Future<List<PulseEvent>> fetchMajorFile() async {
    try {
      final response = await http
          .get(
            Uri.parse(
              'https://qxydqiyqingyojqdbtvf.supabase.co/storage/v1/object/public/images/MajorEvents/events.json',
            ),
          )
          .timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) return const [];
      final body = jsonDecode(utf8.decode(response.bodyBytes));
      final list = body is Map ? body['events'] : body;
      return [
        for (final item in list as List? ?? const [])
          if (item is Map<String, dynamic> && item['incidentId'] is String)
            PulseEvent.fromJson(item),
      ];
    } catch (_) {
      return const [];
    }
  }

  /// A story list that fails is asked for again: a server that is starting up,
  /// or briefly busy, answers on a later try.
  static Future<T> patiently<T>(
    Future<T> Function() load, {
    List<Duration> waits = const [Duration(seconds: 1), Duration(seconds: 4)],
  }) async {
    for (final wait in waits) {
      try {
        return await load();
      } catch (_) {
        await Future<void>.delayed(wait);
      }
    }
    return load();
  }

  /// The newest developments of an event; tests replace it.
  static Future<List<NewsArticle>> Function(String incidentId) news =
      (incidentId) => patiently(
        () async => (await NewsRepository(
          client: const ApiClient(),
        ).getTimeline(incidentId)).items,
      );

  /// Every development of an event, newest first; tests replace it.
  static Future<List<NewsArticle>> Function(String incidentId) allNews =
      (incidentId) async {
        final repository = NewsRepository(client: const ApiClient());
        final first = await patiently(() => repository.getTimeline(incidentId));
        final found = [...first.items];
        var cursor = first.nextCursor;
        // At most 300 stories; a later page that fails costs only itself.
        for (var page = 1; page < 10 && cursor != null; page++) {
          try {
            final next = await repository.getTimeline(
              incidentId,
              before: cursor,
            );
            found.addAll(next.items);
            cursor = next.nextCursor;
          } catch (_) {
            break;
          }
        }
        return found;
      };

  /// The developments that matter, newest first; tests replace it.
  static Future<List<NewsArticle>> Function(String incidentId) keyStories =
      (incidentId) => patiently(
        () => fetchKeyStories(
          NewsRepository(client: const ApiClient()),
          incidentId,
        ),
      );

  /// Only the critical developments are key stories, unless the election's
  /// data names other levels.
  static bool isKey(
    NewsArticle a, {
    Set<ArticleImpact> impacts = const {ArticleImpact.critical},
  }) => impacts.contains(a.impact);

  /// Walks the chronology, which runs newest first, until there are enough.
  static Future<List<NewsArticle>> fetchKeyStories(
    NewsRepository repository,
    String incidentId, {
    int enough = 20,
    int pages = 3,
    Set<ArticleImpact> impacts = const {ArticleImpact.critical},
  }) async {
    final found = <NewsArticle>[];
    String? cursor;
    for (var page = 0; page < pages && found.length < enough; page++) {
      final timeline = await repository.getTimeline(incidentId, before: cursor);
      found.addAll(timeline.items.where((a) => isKey(a, impacts: impacts)));
      cursor = timeline.nextCursor;
      if (cursor == null) break;
    }
    return found;
  }

  static Future<List<PulseEvent>> fetch() async {
    final body = await const ApiClient().getPublic(
      withNewsLanguage('/api/NewsFeed/pulse'),
      cacheFor: const Duration(minutes: 5),
    );
    return [
      for (final item in body as List)
        PulseEvent.fromJson(item as Map<String, dynamic>),
    ];
  }
}

/// One of the page's tiles, as the database words it. What it does not say is
/// left to the app.
class PulseTile {
  final String? title, tag, subtitle, image;

  const PulseTile({this.title, this.tag, this.subtitle, this.image});

  factory PulseTile.fromJson(Object? json) => json is Map
      ? PulseTile(
          title: json['title'] as String?,
          tag: json['tag'] as String?,
          subtitle: json['subtitle'] as String?,
          image: json['image'] as String?,
        )
      : const PulseTile();
}

/// The Pulse page's heading and tiles, from the database's `PulsePage` record,
/// so changing them needs no app update.
class PulsePageContent {
  /// The heading, and the word of it drawn in the accent colour.
  final String? title, highlight, subtitle;
  final PulseTile majorEvents, manifestos, schemes;

  /// The order of the pills on the page, from the record's `tabs`; a topic's
  /// pill it does not name comes after these.
  final List<String> tabs;

  const PulsePageContent({
    this.title,
    this.highlight,
    this.subtitle,
    this.majorEvents = const PulseTile(),
    this.manifestos = const PulseTile(),
    this.schemes = const PulseTile(),
    this.tabs = const [],
  });

  factory PulsePageContent.fromJson(Map<String, dynamic> json) =>
      PulsePageContent(
        title: json['title'] as String?,
        highlight: json['highlight'] as String?,
        subtitle: json['subtitle'] as String?,
        majorEvents: PulseTile.fromJson(json['majorEvents']),
        manifestos: PulseTile.fromJson(json['manifestos']),
        schemes: PulseTile.fromJson(json['schemes']),
        tabs: [
          if (json['tabs'] case final List tabs)
            for (final tab in tabs)
              if (tab is String) tab,
        ],
      );

  /// The tiles' pictures, where the record names them.
  Iterable<String> get images => [
    for (final tile in [majorEvents, manifestos, schemes])
      if (tile.image?.startsWith('http') ?? false) tile.image!,
  ];

  /// Reads the record; tests replace it.
  static Future<PulsePageContent> Function() load = fetch;

  static Future<PulsePageContent> fetch() async {
    try {
      final body = await const ApiClient().getPublic(
        withNewsLanguage('/api/NewsFeed/pulse/page'),
        cacheFor: const Duration(minutes: 5),
      );
      return PulsePageContent.fromJson(body as Map<String, dynamic>);
    } catch (_) {
      return const PulsePageContent();
    }
  }
}

import 'dart:convert';

import 'package:http/http.dart' as http;

import 'election_template.dart';

/// What a party promises for the coming election.
class Manifesto {
  final String party;
  final String? releasedOn, url;

  /// Said under the name where these are not a released manifesto.
  final String? note;
  final List<String> points;

  /// "Manifesto" unless the party has only announced promises.
  final String kind;
  final String? title, summary;

  /// The party's own copy: the document itself, or the page it is on.
  final String? pdf, website;

  /// The whole document, heading by heading.
  final List<({String title, List<String> points})> sections;

  Manifesto.fromJson(Map<String, dynamic> json)
    : party = json['party'] as String,
      releasedOn = json['releasedOn'] as String?,
      url = json['url'] as String?,
      note = json['note'] as String?,
      points = [...(json['points'] as List? ?? const []).cast<String>()],
      kind = json['kind'] as String? ?? 'Manifesto',
      title = json['title'] as String?,
      summary = json['summary'] as String?,
      pdf = json['pdf'] as String?,
      website = json['website'] as String?,
      sections = [
        for (final s in json['sections'] as List? ?? const [])
          (
            title: (s as Map)['title'] as String,
            points: [...(s['points'] as List).cast<String>()],
          ),
      ];
}

/// What a poll gives one party, as a range: seats, or a share of the vote.
typedef PollSeats = ({String party, num low, num high});

/// Who voters in a poll would have as chief minister.
typedef PollLeader = ({String name, String party, num pct, String? photo});

/// One agency's forecast of the house.
class Poll {
  final String agency;
  final String? publishedOn, url;

  /// The provider's logo, where the data carries one; else the app's own.
  final String? logo;
  final int? sample;

  /// Seats in the house, which the bars are measured against.
  final int? house;

  /// What a reader should know before trusting the figures.
  final String? note;
  final List<PollSeats> seats;

  /// Each party's seats, where [seats] are of alliances.
  final List<PollSeats> partySeats;

  /// Share of the vote, per cent.
  final List<PollSeats> shares;
  final List<PollLeader> leaders;

  /// How people were asked, and the error the provider allows, per cent.
  final String? method;
  final num? marginOfError;

  /// Set where this is a site's own estimate, not a survey of voters.
  final String? kind;

  /// What the page ranks: seats, or the vote where no seats were published.
  List<PollSeats> get figures => seats.isEmpty ? shares : seats;
  bool get voteOnly => seats.isEmpty && shares.isNotEmpty;

  Poll.fromJson(Map<String, dynamic> json)
    : agency = json['agency'] as String,
      publishedOn = json['publishedOn'] as String?,
      url = json['url'] as String?,
      logo = json['logo'] as String?,
      sample = (json['sample'] as num?)?.toInt(),
      house = (json['house'] as num?)?.toInt(),
      note = json['note'] as String?,
      method = json['method'] as String?,
      kind = json['kind'] as String?,
      marginOfError = json['marginOfError'] as num?,
      seats = [
        for (final s in json['seats'] as List? ?? const [])
          (
            party: (s as Map)['party'] as String,
            low: (s['low'] as num).toInt(),
            high: (s['high'] as num? ?? s['low'] as num).toInt(),
          ),
      ],
      partySeats = [
        for (final s in json['partySeats'] as List? ?? const [])
          (
            party: (s as Map)['party'] as String,
            low: (s['low'] as num).toInt(),
            high: (s['high'] as num? ?? s['low'] as num).toInt(),
          ),
      ],
      shares = [
        for (final s in json['voteShare'] as List? ?? const [])
          (
            party: (s as Map)['party'] as String,
            low: s['pct'] as num,
            high: s['high'] as num? ?? s['pct'] as num,
          ),
      ],
      leaders = [
        for (final s in json['leaders'] as List? ?? const [])
          (
            name: (s as Map)['name'] as String,
            party: s['party'] as String,
            pct: s['pct'] as num,
            photo: (s['photo'] ?? s['image']) as String?,
          ),
      ];
}

typedef KeyIssues = ({List<String> items, String source, String? url});

/// The coming election's manifestos and polls, published in the same file as
/// the state's past results. All of it is empty until something is added.
class ElectionOutlook {
  final List<Manifesto> manifestos;

  /// Opinion polls, taken before the vote.
  final List<Poll> before;

  /// Exit polls, taken as people leave the booth.
  final List<Poll> after;

  /// What reporting names as the election's issues, and who reported it.
  final KeyIssues? issues;

  /// Party marks by name, where the data carries them; they win over the
  /// app's own and the past results'.
  final Map<String, String> partyLogos;

  /// The picture across the head of the manifestos page; the event's own where
  /// the data has none.
  final String? heroImage;

  /// The parties the manifestos page lists, in order, where they are chosen
  /// by hand and not by the last result.
  final List<String> manifestoParties;

  /// The parties an alliance is marked by, by the alliance's name: "INDIA" is
  /// drawn as the marks of the parties listed under it.
  final Map<String, List<String>> alliances;

  /// The colour each party or alliance is known by, as 0xAARRGGBB, by name.
  final Map<String, int> partyColors;

  /// The polls page's own palette, which wins there over [partyColors].
  final Map<String, int> pollColors;

  /// The order the manifestos page lists parties in, where it picks them by
  /// the last result. A party not named goes after those that are.
  final List<String> partyOrder;

  /// How the state's page words and arranges itself.
  final ElectionTemplate template;

  const ElectionOutlook({
    this.issues,
    this.partyLogos = const {},
    this.heroImage,
    this.manifestoParties = const [],
    this.alliances = const {},
    this.partyColors = const {},
    this.pollColors = const {},
    this.partyOrder = const [],
    this.template = const ElectionTemplate(),
    this.manifestos = const [],
    this.before = const [],
    this.after = const [],
  });

  /// Colours written "#RRGGBB", by name; one that is not is left out.
  static Map<String, int> _colors(Object? map) => {
    for (final e in (map as Map? ?? const {}).entries)
      if (e.value is String &&
          RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(e.value as String))
        '${e.key}':
            0xFF000000 | int.parse((e.value as String).substring(1), radix: 16),
  };

  static ElectionOutlook parse(String body) {
    final file = jsonDecode(body) as Map;
    List<T> list<T>(String key, T Function(Map<String, dynamic>) read) => [
      for (final item in file[key] as List? ?? const [])
        read(item as Map<String, dynamic>),
    ];
    return ElectionOutlook(
      partyLogos: {
        for (final e in (file['partyLogos'] as Map? ?? const {}).entries)
          if (e.value is String) '${e.key}': e.value as String,
      },
      heroImage: file['heroImage'] as String?,
      manifestoParties: [
        for (final p in file['manifestoParties'] as List? ?? const [])
          if (p is String) p,
      ],
      template: ElectionTemplate.fromJson(file['template']),
      partyColors: _colors(file['partyColors']),
      pollColors: _colors(file['pollColors']),
      partyOrder: [
        for (final p in file['partyOrder'] as List? ?? const [])
          if (p is String) p,
      ],
      alliances: {
        for (final e in (file['alliances'] as Map? ?? const {}).entries)
          if (e.value is List)
            '${e.key}': [
              for (final m in e.value as List)
                if (m is String) m,
            ],
      },
      issues: switch (file['keyIssues']) {
        {'items': final List items, 'source': final String source} && final m =>
          (
            items: items.cast<String>(),
            source: source,
            url: m['url'] as String?,
          ),
        _ => null,
      },
      manifestos: list('manifestos', Manifesto.fromJson),
      before: [
        ...list('opinionPolls', Poll.fromJson),
        ...list('voteSharePolls', Poll.fromJson),
        // Apart, so that app versions without [Poll.kind] never show an
        // estimate as a survey.
        ...list('estimates', Poll.fromJson),
      ],
      after: list('exitPolls', Poll.fromJson),
    );
  }

  /// Reads the file; tests replace it.
  static Future<ElectionOutlook> Function(String url) load = fetch;

  static Future<ElectionOutlook> fetch(String url) async {
    final response = await http
        .get(Uri.parse(url))
        .timeout(const Duration(seconds: 20));
    if (response.statusCode != 200) {
      throw http.ClientException('Outlook: ${response.statusCode}');
    }
    return parse(utf8.decode(response.bodyBytes));
  }
}

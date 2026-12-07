import 'dart:convert';

import 'package:http/http.dart' as http;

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

/// The seats a poll gives one party, as a range.
typedef PollSeats = ({String party, int low, int high});

/// One agency's forecast of the house.
class Poll {
  final String agency;
  final String? publishedOn, url;
  final int? sample;

  /// Seats in the house, which the bars are measured against.
  final int? house;

  /// What a reader should know before trusting the figures.
  final String? note;
  final List<PollSeats> seats;

  Poll.fromJson(Map<String, dynamic> json)
    : agency = json['agency'] as String,
      publishedOn = json['publishedOn'] as String?,
      url = json['url'] as String?,
      sample = (json['sample'] as num?)?.toInt(),
      house = (json['house'] as num?)?.toInt(),
      note = json['note'] as String?,
      seats = [
        for (final s in json['seats'] as List)
          (
            party: (s as Map)['party'] as String,
            low: (s['low'] as num).toInt(),
            high: (s['high'] as num? ?? s['low'] as num).toInt(),
          ),
      ];
}

/// The coming election's manifestos and polls, published in the same file as
/// the state's past results. All of it is empty until something is added.
class ElectionOutlook {
  final List<Manifesto> manifestos;

  /// Opinion polls, taken before the vote.
  final List<Poll> before;

  /// Exit polls, taken as people leave the booth.
  final List<Poll> after;

  const ElectionOutlook({
    this.manifestos = const [],
    this.before = const [],
    this.after = const [],
  });

  static ElectionOutlook parse(String body) {
    final file = jsonDecode(body) as Map;
    List<T> list<T>(String key, T Function(Map<String, dynamic>) read) => [
      for (final item in file[key] as List? ?? const [])
        read(item as Map<String, dynamic>),
    ];
    return ElectionOutlook(
      manifestos: list('manifestos', Manifesto.fromJson),
      before: list('opinionPolls', Poll.fromJson),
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

import 'dart:convert';

import 'package:http/http.dart' as http;

/// A party's seats in one election.
class PartySeats {
  final String code, name, abbreviation;
  final String? logoUrl;

  /// The party's colours in words, as the party list records them.
  final String? colors;
  final int seats;

  PartySeats.fromJson(Map<String, dynamic> json)
    : code = json['code'] as String,
      name = json['name'] as String,
      abbreviation = json['abbreviation'] as String,
      logoUrl = json['logoUrl'] as String?,
      colors = json['colors'] as String?,
      seats = (json['seats'] as num).toInt();
}

/// One past assembly election: who won what, and who then governed.
class ElectionResult {
  final int year, totalSeats, majority;
  final String largestParty, governmentParty;
  final String chiefMinister;
  final String? photoUrl, photoCredit;

  /// The file of how each seat went.
  final String? seatsUrl;

  /// The constituency outlines the election was fought on, where known.
  final String? mapUrl;

  /// Most seats first.
  final List<PartySeats> parties;

  ElectionResult.fromJson(Map<String, dynamic> json)
    : year = (json['year'] as num).toInt(),
      totalSeats = (json['totalSeats'] as num).toInt(),
      majority = (json['majority'] as num).toInt(),
      largestParty = json['largestParty'] as String,
      seatsUrl = json['seatsUrl'] as String?,
      mapUrl = json['mapUrl'] as String?,
      governmentParty = json['governmentParty'] as String,
      chiefMinister = (json['chiefMinister'] as Map)['name'] as String,
      photoUrl = (json['chiefMinister'] as Map)['photoUrl'] as String?,
      photoCredit = (json['chiefMinister'] as Map)['photoCredit'] as String?,
      parties = [
        for (final p in json['parties'] as List)
          PartySeats.fromJson(p as Map<String, dynamic>),
      ];

  PartySeats? party(String code) =>
      parties.where((p) => p.code == code).firstOrNull;

  /// Newest first. The elections before 2007 are listed apart, where app
  /// versions made for four years alone do not look.
  static List<ElectionResult> parse(String body) {
    final file = jsonDecode(body) as Map;
    return [
      for (final e in [
        ...file['elections'] as List,
        ...file['earlierElections'] as List? ?? const [],
      ])
        ElectionResult.fromJson(e as Map<String, dynamic>),
    ]..sort((a, b) => b.year.compareTo(a.year));
  }

  /// Reads a results file; tests replace it.
  static Future<List<ElectionResult>> Function(String url) load = fetch;

  static Future<List<ElectionResult>> fetch(String url) async {
    final response = await http
        .get(Uri.parse(url))
        .timeout(const Duration(seconds: 20));
    if (response.statusCode != 200) {
      throw http.ClientException('Results: ${response.statusCode}');
    }
    return parse(utf8.decode(response.bodyBytes));
  }
}

import 'dart:convert';

import 'package:http/http.dart' as http;

/// How one constituency went. What the record lacks is null.
class Seat {
  final int number;
  final String name, winner;
  final String? district, party, runnerUp, runnerParty;
  final int? votes, runnerVotes, margin;
  final double? turnout, share, runnerShare;

  Seat.fromJson(Map<String, dynamic> json)
    : number = (json['number'] as num).toInt(),
      name = json['name'] as String,
      winner = json['winner'] as String,
      district = json['district'] as String?,
      party = json['party'] as String?,
      runnerUp = json['runnerUp'] as String?,
      runnerParty = json['runnerParty'] as String?,
      votes = (json['votes'] as num?)?.toInt(),
      runnerVotes = (json['runnerVotes'] as num?)?.toInt(),
      margin = (json['margin'] as num?)?.toInt(),
      turnout = (json['turnout'] as num?)?.toDouble(),
      share = (json['share'] as num?)?.toDouble(),
      runnerShare = (json['runnerShare'] as num?)?.toDouble();
}

/// A party as a seat file names it.
typedef SeatParty = ({String name, String? logoUrl, String? colors});

/// Every seat of one election.
class ElectionSeats {
  final int year;
  final List<Seat> seats;
  final Map<String, SeatParty> parties;

  const ElectionSeats(this.year, this.seats, this.parties);

  static ElectionSeats parse(String body) {
    final json = jsonDecode(body) as Map<String, dynamic>;
    return ElectionSeats(
      (json['year'] as num).toInt(),
      [
        for (final s in json['seats'] as List)
          Seat.fromJson(s as Map<String, dynamic>),
      ],
      {
        for (final e in (json['parties'] as Map<String, dynamic>).entries)
          e.key: (
            name: (e.value as Map)['name'] as String? ?? e.key,
            logoUrl: (e.value as Map)['logoUrl'] as String?,
            colors: (e.value as Map)['colors'] as String?,
          ),
      },
    );
  }

  /// Reads a seats file; tests replace it.
  static Future<ElectionSeats> Function(String url) load = fetch;

  static Future<ElectionSeats> fetch(String url) async {
    final response = await http
        .get(Uri.parse(url))
        .timeout(const Duration(seconds: 20));
    if (response.statusCode != 200) {
      throw http.ClientException('Seats: ${response.statusCode}');
    }
    return parse(utf8.decode(response.bodyBytes));
  }
}

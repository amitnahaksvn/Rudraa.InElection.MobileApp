/// The most recent assembly election in a single state: the leading party (the
/// single party that won the most seats) plus the full party-wise breakdown.
/// Mirrors the `/api/StateGovernments` response.
class StateGovernment {
  final String stateCode;
  final String stateName;
  final int electionYear;
  final String electionName;
  final int? totalAssemblySeats;

  final String? rulingPartyCode;
  final String? rulingPartyName;
  final String? rulingPartyAbbreviation;
  final String? rulingPartyColors;
  final int rulingPartySeatsWon;
  final double? rulingPartyVoteSharePercent;

  final List<StatePartyResult> results;

  const StateGovernment({
    required this.stateCode,
    required this.stateName,
    required this.electionYear,
    required this.electionName,
    this.totalAssemblySeats,
    this.rulingPartyCode,
    this.rulingPartyName,
    this.rulingPartyAbbreviation,
    this.rulingPartyColors,
    required this.rulingPartySeatsWon,
    this.rulingPartyVoteSharePercent,
    this.results = const [],
  });

  factory StateGovernment.fromJson(Map<String, dynamic> json) =>
      StateGovernment(
        stateCode: json['stateCode'] as String,
        stateName: json['stateName'] as String,
        electionYear: json['electionYear'] as int,
        electionName: json['electionName'] as String? ?? '',
        totalAssemblySeats: json['totalAssemblySeats'] as int?,
        rulingPartyCode: json['rulingPartyCode'] as String?,
        rulingPartyName: json['rulingPartyName'] as String?,
        rulingPartyAbbreviation: json['rulingPartyAbbreviation'] as String?,
        rulingPartyColors: json['rulingPartyColors'] as String?,
        rulingPartySeatsWon: json['rulingPartySeatsWon'] as int? ?? 0,
        rulingPartyVoteSharePercent:
            (json['rulingPartyVoteSharePercent'] as num?)?.toDouble(),
        results:
            (json['results'] as List<dynamic>?)
                ?.map(
                  (e) => StatePartyResult.fromJson(e as Map<String, dynamic>),
                )
                .toList() ??
            const [],
      );

  String get rulingLabel =>
      rulingPartyAbbreviation ?? rulingPartyCode ?? rulingPartyName ?? '—';
}

class StatePartyResult {
  final String? partyCode;
  final String partyName;
  final String? abbreviation;
  final String? colors;
  final String? logoImageUrl;
  final int seatsWon;
  final int? seatsContested;
  final double? voteSharePercent;

  const StatePartyResult({
    this.partyCode,
    required this.partyName,
    this.abbreviation,
    this.colors,
    this.logoImageUrl,
    required this.seatsWon,
    this.seatsContested,
    this.voteSharePercent,
  });

  factory StatePartyResult.fromJson(Map<String, dynamic> json) =>
      StatePartyResult(
        partyCode: json['partyCode'] as String?,
        partyName: json['partyName'] as String,
        abbreviation: json['abbreviation'] as String?,
        colors: json['colors'] as String?,
        logoImageUrl: json['logoImageUrl'] as String?,
        seatsWon: json['seatsWon'] as int? ?? 0,
        seatsContested: json['seatsContested'] as int?,
        voteSharePercent: (json['voteSharePercent'] as num?)?.toDouble(),
      );

  String get label => abbreviation ?? partyCode ?? partyName;
}

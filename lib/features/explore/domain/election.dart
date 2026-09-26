class ElectionRecord {
  final int id, year, candidateCount;
  final String name, type, status;
  final String? stateName;
  final DateTime? electionDate;
  final List<ElectionPartyResult> results;
  const ElectionRecord({
    required this.id,
    required this.year,
    required this.name,
    required this.type,
    required this.status,
    required this.candidateCount,
    this.stateName,
    this.electionDate,
    this.results = const [],
  });

  /// The API also labels parliamentary by-elections as LokSabha.
  bool get isGeneralElection =>
      type == 'LokSabha' &&
      !RegExp(
        r'\bbye?[\s‐‑–-]*elections?\b',
        caseSensitive: false,
      ).hasMatch(name);

  factory ElectionRecord.fromJson(Map<String, dynamic> j) => ElectionRecord(
    id: j['id'] as int,
    year: j['year'] as int,
    name: j['name'] as String,
    type: j['type'] as String,
    status: j['status'] as String,
    candidateCount: j['candidateCount'] as int? ?? 0,
    stateName: j['stateName'] as String?,
    electionDate: DateTime.tryParse(j['electionDate'] as String? ?? ''),
    results: (j['results'] as List? ?? [])
        .map((r) => ElectionPartyResult.fromJson(r as Map<String, dynamic>))
        .toList(),
  );
}

class ElectionPartyResult {
  final String partyName;
  final String? partyCode, partyColors;
  final int seatsWon;
  final double? voteSharePercent;
  const ElectionPartyResult({
    required this.partyName,
    this.partyCode,
    this.partyColors,
    required this.seatsWon,
    this.voteSharePercent,
  });
  factory ElectionPartyResult.fromJson(Map<String, dynamic> j) =>
      ElectionPartyResult(
        partyName: j['partyName'] as String,
        partyCode: j['partyCode'] as String?,
        partyColors: j['partyColors'] as String?,
        seatsWon: j['seatsWon'] as int,
        voteSharePercent: (j['voteSharePercent'] as num?)?.toDouble(),
      );
}

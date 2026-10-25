import '../../../../core/localization/app_localizations.dart';
/// One person in the all-elections candidate list, with every contest they
/// fought — so a leader who stood three times is one card, not three.
/// Mirrors the API `CandidatePersonDto`.
class CandidatePerson {
  final int personId;
  final String personName;
  final String? photoImageUrl;
  final int? popularityScore;

  /// Party and seat of their latest contest — what the card leads with.
  final int? partyId;
  final String? partyCode;
  final String? partyName;
  final String? partyColors;
  final bool contestingAsIndependent;
  final String constituencyName;
  final String? stateName;

  /// Every contest, newest first.
  final List<CandidatePersonContest> contests;

  const CandidatePerson({
    required this.personId,
    required this.personName,
    this.photoImageUrl,
    this.popularityScore,
    this.partyId,
    this.partyCode,
    this.partyName,
    this.partyColors,
    this.contestingAsIndependent = false,
    required this.constituencyName,
    this.stateName,
    this.contests = const [],
  });

  /// The party label to show, falling back to "Independent" when there's no party.
  String get partyLabel =>
      contestingAsIndependent || partyName == null
      ? tr('Independent')
      : partyName!;

  factory CandidatePerson.fromJson(
    Map<String, dynamic> json,
  ) => CandidatePerson(
    personId: json['personId'] as int,
    personName: json['personName'] as String? ?? '',
    photoImageUrl: json['photoImageUrl'] as String?,
    popularityScore: (json['popularityScore'] as num?)?.toInt(),
    partyId: json['partyId'] as int?,
    partyCode: json['partyCode'] as String?,
    partyName: json['partyName'] as String?,
    partyColors: json['partyColors'] as String?,
    contestingAsIndependent: json['contestingAsIndependent'] as bool? ?? false,
    constituencyName: json['constituencyName'] as String? ?? '',
    stateName: json['stateName'] as String?,
    contests: (json['contests'] as List<dynamic>? ?? const [])
        .map((j) => CandidatePersonContest.fromJson(j as Map<String, dynamic>))
        .toList(),
  );
}

/// One contest in a person's election history.
class CandidatePersonContest {
  /// The candidature id — what [CandidateDetail] is fetched by.
  final int id;
  final int electionId;
  final String electionName;
  final int electionYear;
  final String electionType;
  final String? partyCode;
  final String constituencyName;
  final String? stateName;
  final String result;
  final bool isWinner;

  /// Pending criminal cases declared. `null` means no source stated a number,
  /// which is not the same as none.
  final int? criminalCaseCount;
  final double? totalAssets;

  const CandidatePersonContest({
    required this.id,
    required this.electionId,
    required this.electionName,
    required this.electionYear,
    required this.electionType,
    this.partyCode,
    required this.constituencyName,
    this.stateName,
    required this.result,
    this.isWinner = false,
    this.criminalCaseCount,
    this.totalAssets,
  });

  factory CandidatePersonContest.fromJson(Map<String, dynamic> json) =>
      CandidatePersonContest(
        id: json['id'] as int,
        electionId: json['electionId'] as int? ?? 0,
        electionName: json['electionName'] as String? ?? '',
        electionYear: json['electionYear'] as int? ?? 0,
        electionType: json['electionType'] as String? ?? '',
        partyCode: json['partyCode'] as String?,
        constituencyName: json['constituencyName'] as String? ?? '',
        stateName: json['stateName'] as String?,
        result: json['result'] as String? ?? 'Pending',
        isWinner: json['isWinner'] as bool? ?? false,
        criminalCaseCount: json['criminalCaseCount'] as int?,
        totalAssets: (json['totalAssets'] as num?)?.toDouble(),
      );
}

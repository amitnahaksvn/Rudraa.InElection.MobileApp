import '../../../../core/localization/app_localizations.dart';

/// A compact candidature row (search results, a person's electoral history) that
/// drills into the full [CandidateDetail]. Mirrors the API `CandidateSummaryDto`.
class CandidateSummary {
  final int id;
  final int personId;
  final String personName;
  final String? photoImageUrl;

  /// The person's popularity as stored by the API, which orders the list by
  /// it: views of their Wikipedia article over twelve months. `null` means it
  /// was never measured.
  final int? popularityScore;

  final int? partyId;
  final String? partyCode;
  final String? partyName;
  final String? partyColors;
  final bool contestingAsIndependent;

  final int electionId;
  final String electionName;
  final int electionYear;
  final String electionType;

  final int constituencyId;
  final String constituencyName;
  final String? stateName;

  final String result;
  final bool isWinner;
  final int? votesReceived;
  final double? voteSharePercent;
  final int? ageAtNomination;

  /// Pending criminal cases the candidate declared. `null` means no source stated a number,
  /// which is not the same as none — see [criminalCaseLabel].
  final int? criminalCaseCount;
  final double? totalAssets;

  const CandidateSummary({
    required this.id,
    required this.personId,
    required this.personName,
    this.photoImageUrl,
    this.popularityScore,
    this.partyId,
    this.partyCode,
    this.partyName,
    this.partyColors,
    this.contestingAsIndependent = false,
    required this.electionId,
    required this.electionName,
    required this.electionYear,
    required this.electionType,
    required this.constituencyId,
    required this.constituencyName,
    this.stateName,
    required this.result,
    this.isWinner = false,
    this.votesReceived,
    this.voteSharePercent,
    this.ageAtNomination,
    this.criminalCaseCount,
    this.totalAssets,
  });

  /// The party label to show, falling back to "Independent" when there's no party.
  String get partyLabel => contestingAsIndependent || partyName == null
      ? tr('Independent')
      : partyName!;

  factory CandidateSummary.fromJson(Map<String, dynamic> json) =>
      CandidateSummary(
        id: json['id'] as int,
        personId: json['personId'] as int,
        personName: json['personName'] as String? ?? '',
        photoImageUrl: json['photoImageUrl'] as String?,
        popularityScore: (json['popularityScore'] as num?)?.toInt(),
        partyId: json['partyId'] as int?,
        partyCode: json['partyCode'] as String?,
        partyName: json['partyName'] as String?,
        partyColors: json['partyColors'] as String?,
        contestingAsIndependent:
            json['contestingAsIndependent'] as bool? ?? false,
        electionId: json['electionId'] as int? ?? 0,
        electionName: json['electionName'] as String? ?? '',
        electionYear: json['electionYear'] as int? ?? 0,
        electionType: json['electionType'] as String? ?? '',
        constituencyId: json['constituencyId'] as int? ?? 0,
        constituencyName: json['constituencyName'] as String? ?? '',
        stateName: json['stateName'] as String?,
        result: json['result'] as String? ?? 'Pending',
        isWinner: json['isWinner'] as bool? ?? false,
        votesReceived: (json['votesReceived'] as num?)?.toInt(),
        voteSharePercent: (json['voteSharePercent'] as num?)?.toDouble(),
        ageAtNomination: json['ageAtNomination'] as int?,
        criminalCaseCount: json['criminalCaseCount'] as int?,
        totalAssets: (json['totalAssets'] as num?)?.toDouble(),
      );
}

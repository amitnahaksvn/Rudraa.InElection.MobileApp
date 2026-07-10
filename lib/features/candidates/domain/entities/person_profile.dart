import 'candidate_summary.dart';

/// A person's public profile: biography, party-leadership roles (which link back
/// to party pages) and their full electoral history. Mirrors the API
/// `PersonProfileDto`.
class PersonProfile {
  final int id;
  final String fullName;
  final String slug;
  final String? gender;
  final DateTime? dateOfBirth;
  final DateTime? dateOfDeath;
  final String? bio;
  final String? photoImageUrl;
  final String? wikipediaUrl;
  final bool active;
  final int contestsCount;
  final int winsCount;
  final List<PersonLeadershipRole> leadershipRoles;
  final List<CandidateSummary> contests;

  const PersonProfile({
    required this.id,
    required this.fullName,
    required this.slug,
    this.gender,
    this.dateOfBirth,
    this.dateOfDeath,
    this.bio,
    this.photoImageUrl,
    this.wikipediaUrl,
    this.active = true,
    this.contestsCount = 0,
    this.winsCount = 0,
    this.leadershipRoles = const [],
    this.contests = const [],
  });

  factory PersonProfile.fromJson(Map<String, dynamic> json) => PersonProfile(
        id: json['id'] as int,
        fullName: json['fullName'] as String? ?? '',
        slug: json['slug'] as String? ?? '',
        gender: json['gender'] as String?,
        dateOfBirth: json['dateOfBirth'] != null
            ? DateTime.tryParse(json['dateOfBirth'] as String)
            : null,
        dateOfDeath: json['dateOfDeath'] != null
            ? DateTime.tryParse(json['dateOfDeath'] as String)
            : null,
        bio: json['bio'] as String?,
        photoImageUrl: json['photoImageUrl'] as String?,
        wikipediaUrl: json['wikipediaUrl'] as String?,
        active: json['active'] as bool? ?? true,
        contestsCount: json['contestsCount'] as int? ?? 0,
        winsCount: json['winsCount'] as int? ?? 0,
        leadershipRoles: (json['leadershipRoles'] as List<dynamic>?)
                ?.map((e) =>
                    PersonLeadershipRole.fromJson(e as Map<String, dynamic>))
                .toList() ??
            const [],
        contests: (json['contests'] as List<dynamic>?)
                ?.map((e) => CandidateSummary.fromJson(e as Map<String, dynamic>))
                .toList() ??
            const [],
      );
}

class PersonLeadershipRole {
  final int partyId;
  final String? partyCode;
  final String partyName;
  final String? partyColors;
  final String role;
  final bool isCurrent;
  final int? startYear;
  final int? endYear;
  final String? stateName;

  const PersonLeadershipRole({
    required this.partyId,
    this.partyCode,
    required this.partyName,
    this.partyColors,
    required this.role,
    this.isCurrent = false,
    this.startYear,
    this.endYear,
    this.stateName,
  });

  factory PersonLeadershipRole.fromJson(Map<String, dynamic> json) =>
      PersonLeadershipRole(
        partyId: json['partyId'] as int? ?? 0,
        partyCode: json['partyCode'] as String?,
        partyName: json['partyName'] as String? ?? '',
        partyColors: json['partyColors'] as String?,
        role: json['role'] as String? ?? '',
        isCurrent: json['isCurrent'] as bool? ?? false,
        startYear: json['startYear'] as int?,
        endYear: json['endYear'] as int?,
        stateName: json['stateName'] as String?,
      );

  String get yearsLabel {
    if (startYear == null) return isCurrent ? 'Current' : '';
    final end = isCurrent ? 'present' : (endYear?.toString() ?? '');
    return end.isEmpty ? '$startYear' : '$startYear – $end';
  }
}

// Government scheme domain models, mirroring the backend `/api/Schemes`
// responses.

class Scheme {
  final int id;
  final String name;
  final String? shortName;
  final String level; // national | state
  final String? stateCode;
  final String? stateName;
  final String? department;
  final String category;
  final String? description;
  final List<String> benefits;
  final String? eligibilitySummary;
  final List<String> eligibilityCriteria;
  final List<String> documentsRequired;
  final String? howToApply;
  final String? applyUrl;
  final int? launchYear;
  final DateTime? launchDate;

  const Scheme({
    required this.id,
    required this.name,
    this.shortName,
    required this.level,
    this.stateCode,
    this.stateName,
    this.department,
    required this.category,
    this.description,
    this.benefits = const [],
    this.eligibilitySummary,
    this.eligibilityCriteria = const [],
    this.documentsRequired = const [],
    this.howToApply,
    this.applyUrl,
    this.launchYear,
    this.launchDate,
  });

  String get displayName => shortName ?? name;

  static List<String> _strList(dynamic v) =>
      (v as List<dynamic>?)?.map((e) => e.toString()).toList() ?? const [];

  factory Scheme.fromJson(Map<String, dynamic> json) => Scheme(
    id: json['id'] as int? ?? 0,
    name: json['name'] as String? ?? '',
    shortName: json['shortName'] as String?,
    level: json['level'] as String? ?? 'national',
    stateCode: json['stateCode'] as String?,
    stateName: json['stateName'] as String?,
    department: json['department'] as String?,
    category: json['category'] as String? ?? 'General',
    description: json['description'] as String?,
    benefits: _strList(json['benefits']),
    eligibilitySummary: json['eligibilitySummary'] as String?,
    eligibilityCriteria: _strList(json['eligibilityCriteria']),
    documentsRequired: _strList(json['documentsRequired']),
    howToApply: json['howToApply'] as String?,
    applyUrl: json['applyUrl'] as String?,
    launchYear: json['launchYear'] as int?,
    launchDate: DateTime.tryParse(json['launchDate'] as String? ?? ''),
  );
}

/// The answers a citizen supplies to the eligibility engine.
class EligibilityAnswers {
  final bool? isBpl;
  final int? age;
  final double? annualIncome;
  final String? gender; // male | female
  final String? occupation;
  final String? stateCode;

  const EligibilityAnswers({
    this.age,
    this.isBpl,
    this.annualIncome,
    this.gender,
    this.occupation,
    this.stateCode,
  });

  Map<String, dynamic> toJson() => {
    'age': age,
    'isBpl': isBpl,
    'includeNotEligible': true,
    'annualIncome': annualIncome,
    'gender': gender,
    'occupation': occupation,
    'stateCode': stateCode,
  };
}

class SchemeEligibility {
  final Scheme scheme;
  final String verdict; // eligible | maybe | not_eligible
  final List<String> reasons;

  const SchemeEligibility({
    required this.scheme,
    required this.verdict,
    this.reasons = const [],
  });

  factory SchemeEligibility.fromJson(Map<String, dynamic> json) =>
      SchemeEligibility(
        scheme: Scheme.fromJson(json['scheme'] as Map<String, dynamic>),
        verdict: json['verdict'] as String? ?? 'maybe',
        reasons: Scheme._strList(json['reasons']),
      );
}

class EligibilityResult {
  final int matchedCount;
  final List<SchemeEligibility> results;

  const EligibilityResult({
    required this.matchedCount,
    this.results = const [],
  });

  factory EligibilityResult.fromJson(Map<String, dynamic> json) =>
      EligibilityResult(
        matchedCount: json['matchedCount'] as int? ?? 0,
        results:
            (json['results'] as List<dynamic>?)
                ?.map(
                  (e) => SchemeEligibility.fromJson(e as Map<String, dynamic>),
                )
                .toList() ??
            const [],
      );
}

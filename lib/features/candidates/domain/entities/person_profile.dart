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

  /// The 2–3 line card bio, composed server-side from individually cited fields.
  final String? bioShort;
  final String? photoCredit;
  final String? birthPlace;
  final String? educationSummary;
  final String? professionSummary;
  final String? officialWebsite;

  /// The office held right now — the card's designation line.
  final OfficeTerm? currentOffice;

  final List<OfficeTerm> officeTerms;
  final List<PersonPartyAffiliation> partyAffiliations;
  final List<PersonActivity> activities;
  final List<PersonTimelineNode> timeline;
  final List<PersonContact> contacts;
  final List<PersonSocialHandle> socialHandles;
  final List<PersonAchievement> achievements;
  final List<PersonNewsMention> newsMentions;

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
    this.bioShort,
    this.photoCredit,
    this.birthPlace,
    this.educationSummary,
    this.professionSummary,
    this.officialWebsite,
    this.currentOffice,
    this.officeTerms = const [],
    this.partyAffiliations = const [],
    this.activities = const [],
    this.timeline = const [],
    this.contacts = const [],
    this.socialHandles = const [],
    this.achievements = const [],
    this.newsMentions = const [],
  });

  /// Prefer the composed short bio for the card; fall back to long-form prose.
  String? get displayBio =>
      (bioShort != null && bioShort!.trim().isNotEmpty) ? bioShort : bio;

  /// Timeline grouped by year, newest first — the requested year-wise view.
  List<({int year, List<PersonTimelineNode> nodes})> get timelineByYear {
    final byYear = <int, List<PersonTimelineNode>>{};
    for (final n in timeline) {
      byYear.putIfAbsent(n.year, () => []).add(n);
    }
    final years = byYear.keys.toList()..sort((a, b) => b.compareTo(a));
    return years.map((y) => (year: y, nodes: byYear[y]!)).toList();
  }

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
        bioShort: json['bioShort'] as String?,
        photoCredit: json['photoCredit'] as String?,
        birthPlace: json['birthPlace'] as String?,
        educationSummary: json['educationSummary'] as String?,
        professionSummary: json['professionSummary'] as String?,
        officialWebsite: json['officialWebsite'] as String?,
        currentOffice: json['currentOffice'] != null
            ? OfficeTerm.fromJson(json['currentOffice'] as Map<String, dynamic>)
            : null,
        officeTerms: _list(json['officeTerms'], OfficeTerm.fromJson),
        partyAffiliations:
            _list(json['partyAffiliations'], PersonPartyAffiliation.fromJson),
        activities: _list(json['activities'], PersonActivity.fromJson),
        timeline: _list(json['timeline'], PersonTimelineNode.fromJson),
        contacts: _list(json['contacts'], PersonContact.fromJson),
        socialHandles: _list(json['socialHandles'], PersonSocialHandle.fromJson),
        achievements: _list(json['achievements'], PersonAchievement.fromJson),
        newsMentions: _list(json['newsMentions'], PersonNewsMention.fromJson),
      );
}

List<T> _list<T>(dynamic raw, T Function(Map<String, dynamic>) parse) =>
    (raw as List<dynamic>?)
        ?.map((e) => parse(e as Map<String, dynamic>))
        .toList() ??
    const [];

DateTime? _date(dynamic v) =>
    v == null ? null : DateTime.tryParse(v as String);

/// One public office held for a period. [isVerified] and [sourceCount] are carried
/// through from the API so the UI can be honest about how well-sourced a row is
/// instead of presenting everything as equally certain.
class OfficeTerm {
  final int id;
  final String officeName;
  final String officeShortLabel;
  final String? house;
  final String? portfolio;
  final int? partyId;
  final String? partyCode;
  final String? partyName;
  final String? partyColors;
  final int? constituencyId;
  final String? constituencyName;
  final String? stateName;
  final String? localBodyName;
  final int? termNumber;
  final DateTime? startDate;
  final DateTime? endDate;
  final bool isCurrent;
  final bool isVerified;
  final double? dataConfidence;
  final String? sourceName;
  final int sourceCount;

  const OfficeTerm({
    required this.id,
    required this.officeName,
    required this.officeShortLabel,
    this.house,
    this.portfolio,
    this.partyId,
    this.partyCode,
    this.partyName,
    this.partyColors,
    this.constituencyId,
    this.constituencyName,
    this.stateName,
    this.localBodyName,
    this.termNumber,
    this.startDate,
    this.endDate,
    this.isCurrent = false,
    this.isVerified = false,
    this.dataConfidence,
    this.sourceName,
    this.sourceCount = 0,
  });

  factory OfficeTerm.fromJson(Map<String, dynamic> json) => OfficeTerm(
        id: json['id'] as int? ?? 0,
        officeName: json['officeName'] as String? ?? '',
        officeShortLabel: json['officeShortLabel'] as String? ?? '',
        house: json['house'] as String?,
        portfolio: json['portfolio'] as String?,
        partyId: json['partyId'] as int?,
        partyCode: json['partyCode'] as String?,
        partyName: json['partyName'] as String?,
        partyColors: json['partyColors'] as String?,
        constituencyId: json['constituencyId'] as int?,
        constituencyName: json['constituencyName'] as String?,
        stateName: json['stateName'] as String?,
        localBodyName: json['localBodyName'] as String?,
        termNumber: json['termNumber'] as int?,
        startDate: _date(json['startDate']),
        endDate: _date(json['endDate']),
        isCurrent: json['isCurrent'] as bool? ?? false,
        isVerified: json['isVerified'] as bool? ?? false,
        dataConfidence: (json['dataConfidence'] as num?)?.toDouble(),
        sourceName: json['sourceName'] as String?,
        sourceCount: json['sourceCount'] as int? ?? 0,
      );

  /// "MP · Varanasi, Uttar Pradesh" — the designation line.
  String get designationLine {
    final where = constituencyName ?? localBodyName;
    final parts = <String>[
      officeShortLabel.isNotEmpty ? officeShortLabel : officeName,
      if (where != null && where.isNotEmpty)
        stateName != null ? '$where, $stateName' : where,
    ];
    return parts.join(' · ');
  }

  String? get termLabel {
    if (termNumber == null) return null;
    const words = {
      1: 'First', 2: 'Second', 3: 'Third', 4: 'Fourth', 5: 'Fifth',
      6: 'Sixth', 7: 'Seventh', 8: 'Eighth', 9: 'Ninth', 10: 'Tenth',
    };
    final w = words[termNumber!];
    return w == null ? 'Term $termNumber' : '$w term';
  }
}

class PersonPartyAffiliation {
  final int partyId;
  final String? partyCode;
  final String partyName;
  final String? partyColors;
  final DateTime? startDate;
  final DateTime? endDate;
  final bool isCurrent;
  final String? changeReason;

  const PersonPartyAffiliation({
    required this.partyId,
    required this.partyName,
    this.partyCode,
    this.partyColors,
    this.startDate,
    this.endDate,
    this.isCurrent = false,
    this.changeReason,
  });

  factory PersonPartyAffiliation.fromJson(Map<String, dynamic> json) =>
      PersonPartyAffiliation(
        partyId: json['partyId'] as int? ?? 0,
        partyCode: json['partyCode'] as String?,
        partyName: json['partyName'] as String? ?? '',
        partyColors: json['partyColors'] as String?,
        startDate: _date(json['startDate']),
        endDate: _date(json['endDate']),
        isCurrent: json['isCurrent'] as bool? ?? false,
        changeReason: json['changeReason'] as String?,
      );
}

class PersonActivity {
  final String activityType;
  final String title;
  final String? description;
  final DateTime? activityDate;
  final String? sessionName;
  final double? metricValue;
  final String? metricUnit;
  final String? sourceName;
  final String? sourceUrl;
  final bool isVerified;

  const PersonActivity({
    required this.activityType,
    required this.title,
    this.description,
    this.activityDate,
    this.sessionName,
    this.metricValue,
    this.metricUnit,
    this.sourceName,
    this.sourceUrl,
    this.isVerified = false,
  });

  factory PersonActivity.fromJson(Map<String, dynamic> json) => PersonActivity(
        activityType: json['activityType'] as String? ?? '',
        title: json['title'] as String? ?? '',
        description: json['description'] as String?,
        activityDate: _date(json['activityDate']),
        sessionName: json['sessionName'] as String?,
        metricValue: (json['metricValue'] as num?)?.toDouble(),
        metricUnit: json['metricUnit'] as String?,
        sourceName: json['sourceName'] as String?,
        sourceUrl: json['sourceUrl'] as String?,
        isVerified: json['isVerified'] as bool? ?? false,
      );

  /// Per-session rows carry a session name in the title; headline rows do not.
  bool get isSessionBreakdown => title.contains('—');

  String get valueLabel {
    if (metricValue == null) return '—';
    final v = metricValue!;
    final n = v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
    return metricUnit == 'percent' ? '$n%' : n;
  }
}

/// A timeline node plus its children — the requested nested timeline.
class PersonTimelineNode {
  final int id;
  final String eventType;
  final String title;
  final String? description;
  final int year;
  final int? endYear;
  final DateTime? eventDate;
  final String? sourceName;
  final String? sourceUrl;
  final bool isVerified;
  final List<PersonTimelineNode> children;

  const PersonTimelineNode({
    required this.id,
    required this.eventType,
    required this.title,
    required this.year,
    this.description,
    this.endYear,
    this.eventDate,
    this.sourceName,
    this.sourceUrl,
    this.isVerified = false,
    this.children = const [],
  });

  factory PersonTimelineNode.fromJson(Map<String, dynamic> json) =>
      PersonTimelineNode(
        id: json['id'] as int? ?? 0,
        eventType: json['eventType'] as String? ?? '',
        title: json['title'] as String? ?? '',
        description: json['description'] as String?,
        year: json['year'] as int? ?? 0,
        endYear: json['endYear'] as int?,
        eventDate: _date(json['eventDate']),
        sourceName: json['sourceName'] as String?,
        sourceUrl: json['sourceUrl'] as String?,
        isVerified: json['isVerified'] as bool? ?? false,
        children: _list(json['children'], PersonTimelineNode.fromJson),
      );
}

class PersonContact {
  final String kind;
  final String? label;
  final String value;
  final String? sourceName;
  final bool isVerified;

  const PersonContact({
    required this.kind,
    required this.value,
    this.label,
    this.sourceName,
    this.isVerified = false,
  });

  factory PersonContact.fromJson(Map<String, dynamic> json) => PersonContact(
        kind: json['kind'] as String? ?? '',
        label: json['label'] as String?,
        value: json['value'] as String? ?? '',
        sourceName: json['sourceName'] as String?,
        isVerified: json['isVerified'] as bool? ?? false,
      );
}

class PersonSocialHandle {
  final String platform;
  final String handle;
  final String? url;
  final bool isOfficial;
  final bool isPlatformVerified;
  final int? followerCount;

  const PersonSocialHandle({
    required this.platform,
    required this.handle,
    this.url,
    this.isOfficial = false,
    this.isPlatformVerified = false,
    this.followerCount,
  });

  factory PersonSocialHandle.fromJson(Map<String, dynamic> json) =>
      PersonSocialHandle(
        platform: json['platform'] as String? ?? '',
        handle: json['handle'] as String? ?? '',
        url: json['url'] as String?,
        isOfficial: json['isOfficial'] as bool? ?? false,
        isPlatformVerified: json['isPlatformVerified'] as bool? ?? false,
        followerCount: (json['followerCount'] as num?)?.toInt(),
      );
}

class PersonAchievement {
  final String category;
  final String title;
  final String? description;
  final int? year;
  final double? amountInr;
  final String? sourceName;
  final String sourceUrl;
  final bool isVerified;

  const PersonAchievement({
    required this.category,
    required this.title,
    required this.sourceUrl,
    this.description,
    this.year,
    this.amountInr,
    this.sourceName,
    this.isVerified = false,
  });

  factory PersonAchievement.fromJson(Map<String, dynamic> json) =>
      PersonAchievement(
        category: json['category'] as String? ?? '',
        title: json['title'] as String? ?? '',
        description: json['description'] as String?,
        year: json['year'] as int?,
        amountInr: (json['amountInr'] as num?)?.toDouble(),
        sourceName: json['sourceName'] as String?,
        sourceUrl: json['sourceUrl'] as String? ?? '',
        isVerified: json['isVerified'] as bool? ?? false,
      );
}

class PersonNewsMention {
  final String headline;
  final String? summary;
  final String? publisher;
  final String articleUrl;
  final DateTime? publishedAt;
  final String? imageUrl;

  const PersonNewsMention({
    required this.headline,
    required this.articleUrl,
    this.summary,
    this.publisher,
    this.publishedAt,
    this.imageUrl,
  });

  factory PersonNewsMention.fromJson(Map<String, dynamic> json) =>
      PersonNewsMention(
        headline: json['headline'] as String? ?? '',
        summary: json['summary'] as String?,
        publisher: json['publisher'] as String?,
        articleUrl: json['articleUrl'] as String? ?? '',
        publishedAt: _date(json['publishedAt']),
        imageUrl: json['imageUrl'] as String?,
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

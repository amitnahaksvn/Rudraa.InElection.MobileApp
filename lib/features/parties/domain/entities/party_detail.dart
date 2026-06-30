class PartyDetail {
  final int id;
  final String partyCode;
  final String name;
  final String? shortName;
  final String? abbreviation;
  final String? translation;
  final String? partyType;
  final String? recognitionStatus;
  final int? foundedYear;
  final DateTime? foundedDate;
  final String? headquarters;
  final String? politicalPosition;
  final String? ideologySummary;
  final String? description;
  final String? foundingStory;
  final String? currentPresident;
  final String? currentGeneralSecretary;
  final String? currentParliamentaryLeader;
  final String? logoImageUrl;
  final String? coverImageUrl;
  final String? electionSymbolImageUrl;
  final String? partyFlagImageUrl;
  final int? lokSabhaSeatsCurrentCount;
  final int? rajyaSabhaSeatsCurrentCount;
  final double? totalMembersMillion;
  final String? officialWebsite;
  final String? wikipediaUrl;
  final String? twitterHandle;
  final String? facebookHandle;
  final String? colors;
  final String? electionSymbolName;
  final bool active;

  final List<String> ideologies;
  final List<PartyLeader> leaders;
  final List<PartyCoalitionItem> coalitions;
  final List<StatePresence> statePresences;
  final List<StateSeat> stateSeats;
  final List<TimelineEvent> timeline;
  final List<ElectionResult> electionHistory;

  const PartyDetail({
    required this.id,
    required this.partyCode,
    required this.name,
    this.shortName,
    this.abbreviation,
    this.translation,
    this.partyType,
    this.recognitionStatus,
    this.foundedYear,
    this.foundedDate,
    this.headquarters,
    this.politicalPosition,
    this.ideologySummary,
    this.description,
    this.foundingStory,
    this.currentPresident,
    this.currentGeneralSecretary,
    this.currentParliamentaryLeader,
    this.logoImageUrl,
    this.coverImageUrl,
    this.electionSymbolImageUrl,
    this.partyFlagImageUrl,
    this.lokSabhaSeatsCurrentCount,
    this.rajyaSabhaSeatsCurrentCount,
    this.totalMembersMillion,
    this.officialWebsite,
    this.wikipediaUrl,
    this.twitterHandle,
    this.facebookHandle,
    this.colors,
    this.electionSymbolName,
    required this.active,
    this.ideologies = const [],
    this.leaders = const [],
    this.coalitions = const [],
    this.statePresences = const [],
    this.stateSeats = const [],
    this.timeline = const [],
    this.electionHistory = const [],
  });

  String get displayName => shortName ?? abbreviation ?? name;
  String get abbr => (abbreviation ?? partyCode).toUpperCase();

  factory PartyDetail.fromJson(Map<String, dynamic> json) => PartyDetail(
        id: json['id'] as int,
        partyCode: json['partyCode'] as String,
        name: json['name'] as String,
        shortName: json['shortName'] as String?,
        abbreviation: json['abbreviation'] as String?,
        translation: json['translation'] as String?,
        partyType: json['partyType'] as String?,
        recognitionStatus: json['recognitionStatus'] as String?,
        foundedYear: json['foundedYear'] as int?,
        foundedDate: json['foundedDate'] != null
            ? DateTime.tryParse(json['foundedDate'] as String)
            : null,
        headquarters: json['headquarters'] as String?,
        politicalPosition: json['politicalPosition'] as String?,
        ideologySummary: json['ideologySummary'] as String?,
        description: json['description'] as String?,
        foundingStory: json['foundingStory'] as String?,
        currentPresident: json['currentPresident'] as String?,
        currentGeneralSecretary: json['currentGeneralSecretary'] as String?,
        currentParliamentaryLeader: json['currentParliamentaryLeader'] as String?,
        logoImageUrl: json['logoImageUrl'] as String?,
        coverImageUrl: json['coverImageUrl'] as String?,
        electionSymbolImageUrl: json['electionSymbolImageUrl'] as String?,
        partyFlagImageUrl: json['partyFlagImageUrl'] as String?,
        lokSabhaSeatsCurrentCount: json['lokSabhaSeatsCurrentCount'] as int?,
        rajyaSabhaSeatsCurrentCount: json['rajyaSabhaSeatsCurrentCount'] as int?,
        totalMembersMillion: (json['totalMembersMillion'] as num?)?.toDouble(),
        officialWebsite: json['officialWebsite'] as String?,
        wikipediaUrl: json['wikipediaUrl'] as String?,
        twitterHandle: json['twitterHandle'] as String?,
        facebookHandle: json['facebookHandle'] as String?,
        colors: json['colors'] as String?,
        electionSymbolName: json['electionSymbolName'] as String?,
        active: json['active'] as bool? ?? true,
        ideologies: (json['ideologies'] as List<dynamic>?)
                ?.map((e) => e as String)
                .toList() ??
            [],
        leaders: (json['leaders'] as List<dynamic>?)
                ?.map((e) => PartyLeader.fromJson(e as Map<String, dynamic>))
                .toList() ??
            [],
        coalitions: (json['coalitions'] as List<dynamic>?)
                ?.map((e) => PartyCoalitionItem.fromJson(e as Map<String, dynamic>))
                .toList() ??
            [],
        statePresences: (json['statePresences'] as List<dynamic>?)
                ?.map((e) => StatePresence.fromJson(e as Map<String, dynamic>))
                .toList() ??
            [],
        stateSeats: (json['stateSeats'] as List<dynamic>?)
                ?.map((e) => StateSeat.fromJson(e as Map<String, dynamic>))
                .toList() ??
            [],
        timeline: (json['timeline'] as List<dynamic>?)
                ?.map((e) => TimelineEvent.fromJson(e as Map<String, dynamic>))
                .toList() ??
            [],
        electionHistory: (json['electionHistory'] as List<dynamic>?)
                ?.map((e) => ElectionResult.fromJson(e as Map<String, dynamic>))
                .toList() ??
            [],
      );
}

class PartyLeader {
  final int personId;
  final String fullName;
  final String? photoImageUrl;
  final String? wikipediaUrl;
  final String role;
  final String tenure;
  final bool isCurrent;
  final int? startYear;
  final int? endYear;
  final int displayOrder;

  const PartyLeader({
    required this.personId,
    required this.fullName,
    this.photoImageUrl,
    this.wikipediaUrl,
    required this.role,
    required this.tenure,
    required this.isCurrent,
    this.startYear,
    this.endYear,
    required this.displayOrder,
  });

  factory PartyLeader.fromJson(Map<String, dynamic> json) => PartyLeader(
        personId: json['personId'] as int,
        fullName: json['fullName'] as String,
        photoImageUrl: json['photoImageUrl'] as String?,
        wikipediaUrl: json['wikipediaUrl'] as String?,
        role: json['role'] as String,
        tenure: json['tenure'] as String,
        isCurrent: json['isCurrent'] as bool? ?? false,
        startYear: json['startYear'] as int?,
        endYear: json['endYear'] as int?,
        displayOrder: json['displayOrder'] as int? ?? 0,
      );

  String get initials {
    final parts = fullName.trim().split(' ');
    if (parts.length >= 2) return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    return fullName.substring(0, fullName.length.clamp(0, 2)).toUpperCase();
  }
}

class PartyCoalitionItem {
  final String coalitionName;
  final String? abbreviation;
  final String role;
  final bool isCurrent;
  final int? startYear;

  const PartyCoalitionItem({
    required this.coalitionName,
    this.abbreviation,
    required this.role,
    required this.isCurrent,
    this.startYear,
  });

  factory PartyCoalitionItem.fromJson(Map<String, dynamic> json) =>
      PartyCoalitionItem(
        coalitionName: json['coalitionName'] as String,
        abbreviation: json['abbreviation'] as String?,
        role: json['role'] as String,
        isCurrent: json['isCurrent'] as bool? ?? false,
        startYear: json['startYear'] as int?,
      );
}

class StatePresence {
  final String stateCode;
  final String stateName;
  final bool isKeyState;
  final bool formsGovernment;
  final String? governmentRole;

  const StatePresence({
    required this.stateCode,
    required this.stateName,
    required this.isKeyState,
    required this.formsGovernment,
    this.governmentRole,
  });

  factory StatePresence.fromJson(Map<String, dynamic> json) => StatePresence(
        stateCode: json['stateCode'] as String,
        stateName: json['stateName'] as String,
        isKeyState: json['isKeyState'] as bool? ?? false,
        formsGovernment: json['formsGovernment'] as bool? ?? false,
        governmentRole: json['governmentRole'] as String?,
      );
}

class StateSeat {
  final String stateCode;
  final String stateName;
  final String house;
  final int electionYear;
  final int seatsWon;
  final int? seatsContested;
  final double? voteSharePercent;

  const StateSeat({
    required this.stateCode,
    required this.stateName,
    required this.house,
    required this.electionYear,
    required this.seatsWon,
    this.seatsContested,
    this.voteSharePercent,
  });

  factory StateSeat.fromJson(Map<String, dynamic> json) => StateSeat(
        stateCode: json['stateCode'] as String,
        stateName: json['stateName'] as String,
        house: json['house'] as String,
        electionYear: json['electionYear'] as int,
        seatsWon: json['seatsWon'] as int,
        seatsContested: json['seatsContested'] as int?,
        voteSharePercent: (json['voteSharePercent'] as num?)?.toDouble(),
      );
}

class TimelineEvent {
  final String eventType;
  final String title;
  final String? description;
  final int? year;
  final String? yearRange;
  final int displayOrder;

  const TimelineEvent({
    required this.eventType,
    required this.title,
    this.description,
    this.year,
    this.yearRange,
    required this.displayOrder,
  });

  factory TimelineEvent.fromJson(Map<String, dynamic> json) => TimelineEvent(
        eventType: json['eventType'] as String,
        title: json['title'] as String,
        description: json['description'] as String?,
        year: json['year'] as int?,
        yearRange: json['yearRange'] as String?,
        displayOrder: json['displayOrder'] as int? ?? 0,
      );
}

class ElectionResult {
  final int year;
  final String electionName;
  final int seatsWon;
  final int? seatsContested;
  final double? voteSharePercent;

  const ElectionResult({
    required this.year,
    required this.electionName,
    required this.seatsWon,
    this.seatsContested,
    this.voteSharePercent,
  });

  factory ElectionResult.fromJson(Map<String, dynamic> json) => ElectionResult(
        year: json['year'] as int,
        electionName: json['electionName'] as String,
        seatsWon: json['seatsWon'] as int,
        seatsContested: json['seatsContested'] as int?,
        voteSharePercent: (json['voteSharePercent'] as num?)?.toDouble(),
      );
}

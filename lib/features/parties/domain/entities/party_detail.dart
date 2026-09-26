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
  final String? formationPlace;
  final String? previousName;
  final String? slogan;
  final String? currentPresident;
  final String? currentGeneralSecretary;
  final String? currentParliamentaryLeader;
  final String? youthWing;
  final String? studentWing;
  final String? womenWing;
  final String? labourWing;
  final String? logoImageUrl;
  final String? coverImageUrl;
  final String? electionSymbolImageUrl;
  final String? partyFlagImageUrl;
  final String? flagDescription;
  final int? lokSabhaSeatsCurrentCount;
  final int? rajyaSabhaSeatsCurrentCount;
  final double? totalMembersMillion;
  final String? officialWebsite;
  final String? wikipediaUrl;
  final String? twitterHandle;
  final String? facebookHandle;
  final String? instagramHandle;
  final String? colors;
  final String? electionSymbolName;
  final bool active;
  final bool isRulingAtCentre;

  final List<String> ideologies;
  final PartyLeadershipHighlights? leadershipHighlights;
  final List<PartyLeader> leaders;
  final List<PartyCoalitionItem> coalitions;
  final List<StatePresence> statePresences;
  final List<StateSeat> stateSeats;
  final List<TimelineEvent> timeline;
  final List<ElectionResult> electionHistory;
  final List<PartyFounderItem> founders;
  final List<PartyOffice> offices;
  final List<PartySymbolItem> symbols;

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
    this.formationPlace,
    this.previousName,
    this.slogan,
    this.currentPresident,
    this.currentGeneralSecretary,
    this.currentParliamentaryLeader,
    this.youthWing,
    this.studentWing,
    this.womenWing,
    this.labourWing,
    this.logoImageUrl,
    this.coverImageUrl,
    this.electionSymbolImageUrl,
    this.partyFlagImageUrl,
    this.flagDescription,
    this.lokSabhaSeatsCurrentCount,
    this.rajyaSabhaSeatsCurrentCount,
    this.totalMembersMillion,
    this.officialWebsite,
    this.wikipediaUrl,
    this.twitterHandle,
    this.facebookHandle,
    this.instagramHandle,
    this.colors,
    this.electionSymbolName,
    required this.active,
    this.isRulingAtCentre = false,
    this.ideologies = const [],
    this.leadershipHighlights,
    this.leaders = const [],
    this.coalitions = const [],
    this.statePresences = const [],
    this.stateSeats = const [],
    this.timeline = const [],
    this.electionHistory = const [],
    this.founders = const [],
    this.offices = const [],
    this.symbols = const [],
  });

  String get displayName => shortName ?? abbreviation ?? name;
  String get abbr => (abbreviation ?? partyCode).toUpperCase();

  factory PartyDetail.fromJson(Map<String, dynamic> json) => PartyDetail(
        id: json['id'] as int,
        partyCode: json['partyCode'] as String? ?? '',
        name: json['name'] as String? ?? '',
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
        formationPlace: json['formationPlace'] as String?,
        previousName: json['previousName'] as String?,
        slogan: json['slogan'] as String?,
        currentPresident: json['currentPresident'] as String?,
        currentGeneralSecretary: json['currentGeneralSecretary'] as String?,
        currentParliamentaryLeader: json['currentParliamentaryLeader'] as String?,
        youthWing: json['youthWing'] as String?,
        studentWing: json['studentWing'] as String?,
        womenWing: json['womenWing'] as String?,
        labourWing: json['labourWing'] as String?,
        logoImageUrl: json['logoImageUrl'] as String?,
        coverImageUrl: json['coverImageUrl'] as String?,
        electionSymbolImageUrl: json['electionSymbolImageUrl'] as String?,
        partyFlagImageUrl: json['partyFlagImageUrl'] as String?,
        flagDescription: json['flagDescription'] as String?,
        lokSabhaSeatsCurrentCount: json['lokSabhaSeatsCurrentCount'] as int?,
        rajyaSabhaSeatsCurrentCount: json['rajyaSabhaSeatsCurrentCount'] as int?,
        totalMembersMillion: (json['totalMembersMillion'] as num?)?.toDouble(),
        officialWebsite: json['officialWebsite'] as String?,
        wikipediaUrl: json['wikipediaUrl'] as String?,
        twitterHandle: json['twitterHandle'] as String?,
        facebookHandle: json['facebookHandle'] as String?,
        instagramHandle: json['instagramHandle'] as String?,
        colors: json['colors'] as String?,
        electionSymbolName: json['electionSymbolName'] as String?,
        active: json['active'] as bool? ?? true,
        isRulingAtCentre: json['isRulingAtCentre'] as bool? ?? false,
        ideologies: (json['ideologies'] as List<dynamic>?)
                ?.map((e) => e as String)
                .toList() ??
            [],
        leadershipHighlights: json['leadershipHighlights'] != null
            ? PartyLeadershipHighlights.fromJson(
                json['leadershipHighlights'] as Map<String, dynamic>)
            : null,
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
        founders: (json['founders'] as List<dynamic>?)
                ?.map((e) => PartyFounderItem.fromJson(e as Map<String, dynamic>))
                .toList() ??
            [],
        offices: (json['offices'] as List<dynamic>?)
                ?.map((e) => PartyOffice.fromJson(e as Map<String, dynamic>))
                .toList() ??
            [],
        symbols: (json['symbols'] as List<dynamic>?)
                ?.map((e) => PartySymbolItem.fromJson(e as Map<String, dynamic>))
                .toList() ??
            [],
      );

  /// The four party wings, paired with a human label, skipping any that are empty.
  List<({String label, String name})> get wings => [
        if (youthWing != null && youthWing!.trim().isNotEmpty)
          (label: 'Youth wing', name: youthWing!),
        if (studentWing != null && studentWing!.trim().isNotEmpty)
          (label: 'Student wing', name: studentWing!),
        if (womenWing != null && womenWing!.trim().isNotEmpty)
          (label: 'Women wing', name: womenWing!),
        if (labourWing != null && labourWing!.trim().isNotEmpty)
          (label: 'Labour wing', name: labourWing!),
      ];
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
  final String? stateCode;
  final String? stateName;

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
    this.stateCode,
    this.stateName,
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
        stateCode: json['stateCode'] as String?,
        stateName: json['stateName'] as String?,
      );

  String get initials {
    final parts = fullName.trim().split(' ');
    if (parts.length >= 2) return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    return fullName.substring(0, fullName.length.clamp(0, 2)).toUpperCase();
  }
}

/// Compact leadership highlights for the Overview tab — the current holder of
/// each headline role, distinct from the full historical roster in [PartyLeader].
class PartyLeadershipHighlights {
  final PartyLeader? partyChief;
  final PartyLeader? lokSabhaLeader;
  final PartyLeader? rajyaSabhaLeader;
  final List<PartyLeader> stateAssemblyLeaders;
  final PartyLeader? treasurer;

  const PartyLeadershipHighlights({
    this.partyChief,
    this.lokSabhaLeader,
    this.rajyaSabhaLeader,
    this.stateAssemblyLeaders = const [],
    this.treasurer,
  });

  factory PartyLeadershipHighlights.fromJson(Map<String, dynamic> json) =>
      PartyLeadershipHighlights(
        partyChief: json['partyChief'] != null
            ? PartyLeader.fromJson(json['partyChief'] as Map<String, dynamic>)
            : null,
        lokSabhaLeader: json['lokSabhaLeader'] != null
            ? PartyLeader.fromJson(json['lokSabhaLeader'] as Map<String, dynamic>)
            : null,
        rajyaSabhaLeader: json['rajyaSabhaLeader'] != null
            ? PartyLeader.fromJson(json['rajyaSabhaLeader'] as Map<String, dynamic>)
            : null,
        stateAssemblyLeaders: (json['stateAssemblyLeaders'] as List<dynamic>?)
                ?.map((e) => PartyLeader.fromJson(e as Map<String, dynamic>))
                .toList() ??
            [],
        treasurer: json['treasurer'] != null
            ? PartyLeader.fromJson(json['treasurer'] as Map<String, dynamic>)
            : null,
      );

  bool get isEmpty =>
      partyChief == null &&
      lokSabhaLeader == null &&
      rajyaSabhaLeader == null &&
      stateAssemblyLeaders.isEmpty &&
      treasurer == null;
}

class PartyCoalitionItem {
  final String coalitionName;
  final String? abbreviation;
  final String role;
  final bool isCurrent;
  final int? startYear;
  final int? endYear;

  const PartyCoalitionItem({
    required this.coalitionName,
    this.abbreviation,
    required this.role,
    required this.isCurrent,
    this.startYear,
    this.endYear,
  });

  factory PartyCoalitionItem.fromJson(Map<String, dynamic> json) =>
      PartyCoalitionItem(
        coalitionName: json['coalitionName'] as String,
        abbreviation: json['abbreviation'] as String?,
        role: json['role'] as String,
        isCurrent: json['isCurrent'] as bool? ?? false,
        startYear: json['startYear'] as int?,
        endYear: json['endYear'] as int?,
      );

  /// Human-readable date range, e.g. "2014 – present" or "2004 – 2009".
  String get dateRangeLabel {
    if (startYear == null) return isCurrent ? 'Current' : '';
    final end = isCurrent ? 'present' : (endYear?.toString() ?? '');
    return end.isEmpty ? '$startYear' : '$startYear – $end';
  }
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

class PartyFounderItem {
  final String founderName;
  final String? role;
  final bool isPrimaryFounder;
  final String? remarks;

  const PartyFounderItem({
    required this.founderName,
    this.role,
    required this.isPrimaryFounder,
    this.remarks,
  });

  factory PartyFounderItem.fromJson(Map<String, dynamic> json) =>
      PartyFounderItem(
        founderName: json['founderName'] as String,
        role: json['role'] as String?,
        isPrimaryFounder: json['isPrimaryFounder'] as bool? ?? false,
        remarks: json['remarks'] as String?,
      );

  String get initials {
    final parts = founderName.trim().split(' ');
    if (parts.length >= 2) return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    return founderName.substring(0, founderName.length.clamp(0, 2)).toUpperCase();
  }
}

class PartyOffice {
  final String? addressType;
  final String? officeName;
  final String? addressLine1;
  final String? addressLine2;
  final String? villageArea;
  final String? city;
  final String? district;
  final String? stateName;
  final String? countryName;
  final String? postalCode;
  final double? latitude;
  final double? longitude;
  final String? googleMapUrl;
  final String? phoneNumber;
  final String? email;
  final bool isCurrent;

  const PartyOffice({
    this.addressType,
    this.officeName,
    this.addressLine1,
    this.addressLine2,
    this.villageArea,
    this.city,
    this.district,
    this.stateName,
    this.countryName,
    this.postalCode,
    this.latitude,
    this.longitude,
    this.googleMapUrl,
    this.phoneNumber,
    this.email,
    required this.isCurrent,
  });

  factory PartyOffice.fromJson(Map<String, dynamic> json) => PartyOffice(
        addressType: json['addressType'] as String?,
        officeName: json['officeName'] as String?,
        addressLine1: json['addressLine1'] as String?,
        addressLine2: json['addressLine2'] as String?,
        villageArea: json['villageArea'] as String?,
        city: json['city'] as String?,
        district: json['district'] as String?,
        stateName: json['stateName'] as String?,
        countryName: json['countryName'] as String?,
        postalCode: json['postalCode'] as String?,
        latitude: (json['latitude'] as num?)?.toDouble(),
        longitude: (json['longitude'] as num?)?.toDouble(),
        googleMapUrl: json['googleMapUrl'] as String?,
        phoneNumber: json['phoneNumber'] as String?,
        email: json['email'] as String?,
        isCurrent: json['isCurrent'] as bool? ?? false,
      );

  /// Single-line, human-readable address built from the populated parts.
  String get formattedAddress {
    final parts = <String>[
      if (addressLine1 != null && addressLine1!.trim().isNotEmpty) addressLine1!,
      if (addressLine2 != null && addressLine2!.trim().isNotEmpty) addressLine2!,
      if (villageArea != null && villageArea!.trim().isNotEmpty) villageArea!,
      if (city != null && city!.trim().isNotEmpty) city!,
      if (district != null && district!.trim().isNotEmpty) district!,
      if (stateName != null && stateName!.trim().isNotEmpty) stateName!,
      if (postalCode != null && postalCode!.trim().isNotEmpty) postalCode!,
      if (countryName != null && countryName!.trim().isNotEmpty) countryName!,
    ];
    return parts.join(', ');
  }
}

class PartySymbolItem {
  final String symbolName;
  final String? imageUrl;
  final int? fromYear;
  final int? toYear;
  final bool active;

  const PartySymbolItem({
    required this.symbolName,
    this.imageUrl,
    this.fromYear,
    this.toYear,
    required this.active,
  });

  factory PartySymbolItem.fromJson(Map<String, dynamic> json) => PartySymbolItem(
        symbolName: json['symbolName'] as String,
        imageUrl: json['imageUrl'] as String?,
        fromYear: json['fromYear'] as int?,
        toYear: json['toYear'] as int?,
        active: json['active'] as bool? ?? false,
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

/// Neutral relevance ranking: current service, senior role, editorial order,
/// recent tenure, then a stable identifier. Names do not determine prominence.
int comparePartyLeaders(PartyLeader a, PartyLeader b) {
  if (a.isCurrent != b.isCurrent) return a.isCurrent ? -1 : 1;
  int rank(String role) => switch (role.toLowerCase().replaceAll(
    RegExp(r'[^a-z]'),
    '',
  )) {
    'president' || 'partychief' || 'nationalpresident' || 'chairperson' => 0,
    'primeminister' => 1,
    'parliamentaryleader' || 'loksabhaleader' || 'rajyasabhaleader' => 2,
    'chiefminister' => 3,
    'generalsecretary' || 'nationalsecretary' => 4,
    'founder' => 5,
    _ => 6,
  };
  var result = rank(a.role).compareTo(rank(b.role));
  if (result != 0) return result;
  result = (a.displayOrder > 0 ? a.displayOrder : 1000000).compareTo(
    b.displayOrder > 0 ? b.displayOrder : 1000000,
  );
  if (result != 0) return result;
  result = (b.startYear ?? 0).compareTo(a.startYear ?? 0);
  return result != 0 ? result : a.personId.compareTo(b.personId);
}

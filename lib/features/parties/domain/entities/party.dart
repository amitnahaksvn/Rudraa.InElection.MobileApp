class Party {
  final int id;
  final String partyCode;
  final String name;
  final String? shortName;
  final String? abbreviation;
  final String? partyType;
  final String? recognitionStatus;
  final String? politicalPosition;
  final String? ideologySummary;
  final String? description;
  final String? colors;
  final String? electionSymbolName;
  final String? currentPresident;
  final String? officialWebsite;
  final String? slogan;
  final String? formationPlace;
  final DateTime? foundedDate;
  final bool active;

  // Image URLs (populated after Wikimedia enrichment)
  final String? logoImageUrl;
  final String? coverImageUrl;
  final String? electionSymbolImageUrl;
  final String? partyFlagImageUrl;

  // New scalar fields
  final int? lokSabhaSeatsCurrentCount;
  final int? rajyaSabhaSeatsCurrentCount;
  final String? twitterHandle;
  final String? translation;
  final String? instagramHandle;
  final bool isRulingAtCentre;

  const Party({
    required this.id,
    required this.partyCode,
    required this.name,
    this.shortName,
    this.abbreviation,
    this.partyType,
    this.recognitionStatus,
    this.politicalPosition,
    this.ideologySummary,
    this.description,
    this.colors,
    this.electionSymbolName,
    this.currentPresident,
    this.officialWebsite,
    this.slogan,
    this.formationPlace,
    this.foundedDate,
    required this.active,
    this.logoImageUrl,
    this.coverImageUrl,
    this.electionSymbolImageUrl,
    this.partyFlagImageUrl,
    this.lokSabhaSeatsCurrentCount,
    this.rajyaSabhaSeatsCurrentCount,
    this.twitterHandle,
    this.translation,
    this.instagramHandle,
    this.isRulingAtCentre = false,
  });

  factory Party.fromJson(Map<String, dynamic> json) => Party(
        id: json['id'] as int,
        // Some parties come back with a null partyCode; tolerate it instead of
        // throwing (a single bad record used to fail the whole list parse).
        partyCode: json['partyCode'] as String? ?? '',
        name: json['name'] as String? ?? '',
        shortName: json['shortName'] as String?,
        abbreviation: json['abbreviation'] as String?,
        partyType: json['partyType'] as String?,
        recognitionStatus: json['recognitionStatus'] as String?,
        politicalPosition: json['politicalPosition'] as String?,
        ideologySummary: json['ideologySummary'] as String?,
        description: json['description'] as String?,
        colors: json['colors'] as String?,
        electionSymbolName: json['electionSymbolName'] as String?,
        currentPresident: json['currentPresident'] as String?,
        officialWebsite: json['officialWebsite'] as String?,
        slogan: json['slogan'] as String?,
        formationPlace: json['formationPlace'] as String?,
        foundedDate: json['foundedDate'] != null
            ? DateTime.tryParse(json['foundedDate'] as String)
            : null,
        active: json['active'] as bool? ?? true,
        logoImageUrl: json['logoImageUrl'] as String?,
        coverImageUrl: json['coverImageUrl'] as String?,
        electionSymbolImageUrl: json['electionSymbolImageUrl'] as String?,
        partyFlagImageUrl: json['partyFlagImageUrl'] as String?,
        lokSabhaSeatsCurrentCount: json['lokSabhaSeatsCurrentCount'] as int?,
        rajyaSabhaSeatsCurrentCount: json['rajyaSabhaSeatsCurrentCount'] as int?,
        twitterHandle: json['twitterHandle'] as String?,
        translation: json['translation'] as String?,
        instagramHandle: json['instagramHandle'] as String?,
        isRulingAtCentre: json['isRulingAtCentre'] as bool? ?? false,
      );

  String get displayName => shortName ?? abbreviation ?? name;
}

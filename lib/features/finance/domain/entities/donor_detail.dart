/// A contributor's profile: identity, per-party contribution breakdown, recorded
/// donations and purchased electoral bonds. Mirrors the API `DonorDetailDto`.
class DonorDetail {
  final int id;
  final String name;
  final String kind;
  final String? industrySector;
  final String? city;
  final String? stateName;
  final String? wikipediaUrl;
  final String? notes;

  final double totalDonationsInr;
  final double totalBondValueInr;
  final int partiesFundedCount;
  final int donationsCount;
  final int bondsCount;

  final List<DonorPartyBreakdown> partyBreakdown;
  final List<DonorDonation> donations;
  final List<DonorBond> electoralBonds;

  const DonorDetail({
    required this.id,
    required this.name,
    required this.kind,
    this.industrySector,
    this.city,
    this.stateName,
    this.wikipediaUrl,
    this.notes,
    this.totalDonationsInr = 0,
    this.totalBondValueInr = 0,
    this.partiesFundedCount = 0,
    this.donationsCount = 0,
    this.bondsCount = 0,
    this.partyBreakdown = const [],
    this.donations = const [],
    this.electoralBonds = const [],
  });

  factory DonorDetail.fromJson(Map<String, dynamic> json) {
    List<T> list<T>(String key, T Function(Map<String, dynamic>) f) =>
        (json[key] as List<dynamic>?)
            ?.map((e) => f(e as Map<String, dynamic>))
            .toList() ??
        const [];
    return DonorDetail(
      id: json['id'] as int,
      name: json['name'] as String? ?? '',
      kind: json['kind'] as String? ?? '',
      industrySector: json['industrySector'] as String?,
      city: json['city'] as String?,
      stateName: json['stateName'] as String?,
      wikipediaUrl: json['wikipediaUrl'] as String?,
      notes: json['notes'] as String?,
      totalDonationsInr: (json['totalDonationsInr'] as num?)?.toDouble() ?? 0,
      totalBondValueInr: (json['totalBondValueInr'] as num?)?.toDouble() ?? 0,
      partiesFundedCount: json['partiesFundedCount'] as int? ?? 0,
      donationsCount: json['donationsCount'] as int? ?? 0,
      bondsCount: json['bondsCount'] as int? ?? 0,
      partyBreakdown: list('partyBreakdown', DonorPartyBreakdown.fromJson),
      donations: list('donations', DonorDonation.fromJson),
      electoralBonds: list('electoralBonds', DonorBond.fromJson),
    );
  }
}

class DonorPartyBreakdown {
  final int partyId;
  final String? partyCode;
  final String partyName;
  final String? partyColors;
  final double totalInr;
  final int contributions;

  const DonorPartyBreakdown({
    required this.partyId,
    this.partyCode,
    required this.partyName,
    this.partyColors,
    required this.totalInr,
    this.contributions = 0,
  });

  factory DonorPartyBreakdown.fromJson(Map<String, dynamic> json) =>
      DonorPartyBreakdown(
        partyId: json['partyId'] as int? ?? 0,
        partyCode: json['partyCode'] as String?,
        partyName: json['partyName'] as String? ?? '',
        partyColors: json['partyColors'] as String?,
        totalInr: (json['totalInr'] as num?)?.toDouble() ?? 0,
        contributions: json['contributions'] as int? ?? 0,
      );
}

class DonorDonation {
  final String? sourceUrl;
  final int partyId;
  final String? partyCode;
  final String partyName;
  final String? partyColors;
  final double amountInr;
  final DateTime? donationDate;
  final String? financialYear;
  final String mode;

  const DonorDonation({
    this.sourceUrl,
    required this.partyId,
    this.partyCode,
    required this.partyName,
    this.partyColors,
    required this.amountInr,
    this.donationDate,
    this.financialYear,
    required this.mode,
  });

  factory DonorDonation.fromJson(Map<String, dynamic> json) => DonorDonation(
    sourceUrl: json['sourceUrl'] as String?,
    partyId: json['partyId'] as int? ?? 0,
    partyCode: json['partyCode'] as String?,
    partyName: json['partyName'] as String? ?? '',
    partyColors: json['partyColors'] as String?,
    amountInr: (json['amountInr'] as num?)?.toDouble() ?? 0,
    donationDate: json['donationDate'] != null
        ? DateTime.tryParse(json['donationDate'] as String)
        : null,
    financialYear: json['financialYear'] as String?,
    mode: json['mode'] as String? ?? '',
  );
}

class DonorBond {
  final String? sourceUrl;
  final String? bondReferenceNo;
  final int? partyId;
  final String? partyCode;
  final String? partyName;
  final String? partyColors;
  final double denominationInr;
  final DateTime? purchaseDate;
  final DateTime? encashmentDate;

  const DonorBond({
    this.sourceUrl,
    this.bondReferenceNo,
    this.partyId,
    this.partyCode,
    this.partyName,
    this.partyColors,
    required this.denominationInr,
    this.purchaseDate,
    this.encashmentDate,
  });

  factory DonorBond.fromJson(Map<String, dynamic> json) => DonorBond(
    sourceUrl: json['sourceUrl'] as String?,
    bondReferenceNo: json['bondReferenceNo'] as String?,
    partyId: json['partyId'] as int?,
    partyCode: json['partyCode'] as String?,
    partyName: json['partyName'] as String?,
    partyColors: json['partyColors'] as String?,
    denominationInr: (json['denominationInr'] as num?)?.toDouble() ?? 0,
    purchaseDate: json['purchaseDate'] != null
        ? DateTime.tryParse(json['purchaseDate'] as String)
        : null,
    encashmentDate: json['encashmentDate'] != null
        ? DateTime.tryParse(json['encashmentDate'] as String)
        : null,
  );
}

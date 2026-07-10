/// A party's money trail — annual financial reports, top donors, recorded
/// donations and encashed electoral bonds. Mirrors the API `PartyFinanceDto`.
class PartyFinance {
  final int partyId;
  final String partyCode;
  final String partyName;
  final String? partyColors;

  final double totalDonationsInr;
  final double totalBondValueInr;
  final int donationsCount;
  final int bondsCount;
  final int reportsCount;

  final List<PartyFinancialReport> financialReports;
  final List<TopDonor> topDonors;
  final List<PartyDonation> donations;
  final List<PartyBond> electoralBonds;

  const PartyFinance({
    required this.partyId,
    required this.partyCode,
    required this.partyName,
    this.partyColors,
    this.totalDonationsInr = 0,
    this.totalBondValueInr = 0,
    this.donationsCount = 0,
    this.bondsCount = 0,
    this.reportsCount = 0,
    this.financialReports = const [],
    this.topDonors = const [],
    this.donations = const [],
    this.electoralBonds = const [],
  });

  bool get isEmpty =>
      financialReports.isEmpty &&
      donations.isEmpty &&
      electoralBonds.isEmpty &&
      topDonors.isEmpty;

  factory PartyFinance.fromJson(Map<String, dynamic> json) {
    List<T> list<T>(String key, T Function(Map<String, dynamic>) f) =>
        (json[key] as List<dynamic>?)
            ?.map((e) => f(e as Map<String, dynamic>))
            .toList() ??
        const [];
    return PartyFinance(
      partyId: json['partyId'] as int? ?? 0,
      partyCode: json['partyCode'] as String? ?? '',
      partyName: json['partyName'] as String? ?? '',
      partyColors: json['partyColors'] as String?,
      totalDonationsInr: (json['totalDonationsInr'] as num?)?.toDouble() ?? 0,
      totalBondValueInr: (json['totalBondValueInr'] as num?)?.toDouble() ?? 0,
      donationsCount: json['donationsCount'] as int? ?? 0,
      bondsCount: json['bondsCount'] as int? ?? 0,
      reportsCount: json['reportsCount'] as int? ?? 0,
      financialReports: list('financialReports', PartyFinancialReport.fromJson),
      topDonors: list('topDonors', TopDonor.fromJson),
      donations: list('donations', PartyDonation.fromJson),
      electoralBonds: list('electoralBonds', PartyBond.fromJson),
    );
  }
}

class PartyFinancialReport {
  final String financialYear;
  final double? totalIncomeInr;
  final double? totalExpenditureInr;
  final double? electoralBondIncomeInr;
  final double? donationsIncomeInr;
  final double? otherIncomeInr;
  final String? sourceName;
  final String? sourceUrl;

  const PartyFinancialReport({
    required this.financialYear,
    this.totalIncomeInr,
    this.totalExpenditureInr,
    this.electoralBondIncomeInr,
    this.donationsIncomeInr,
    this.otherIncomeInr,
    this.sourceName,
    this.sourceUrl,
  });

  factory PartyFinancialReport.fromJson(Map<String, dynamic> json) =>
      PartyFinancialReport(
        financialYear: json['financialYear'] as String? ?? '',
        totalIncomeInr: (json['totalIncomeInr'] as num?)?.toDouble(),
        totalExpenditureInr: (json['totalExpenditureInr'] as num?)?.toDouble(),
        electoralBondIncomeInr:
            (json['electoralBondIncomeInr'] as num?)?.toDouble(),
        donationsIncomeInr: (json['donationsIncomeInr'] as num?)?.toDouble(),
        otherIncomeInr: (json['otherIncomeInr'] as num?)?.toDouble(),
        sourceName: json['sourceName'] as String?,
        sourceUrl: json['sourceUrl'] as String?,
      );
}

class TopDonor {
  final int? donorId;
  final String donorName;
  final double totalInr;
  final int contributions;

  const TopDonor({
    this.donorId,
    required this.donorName,
    required this.totalInr,
    this.contributions = 0,
  });

  factory TopDonor.fromJson(Map<String, dynamic> json) => TopDonor(
        donorId: json['donorId'] as int?,
        donorName: json['donorName'] as String? ?? 'Undisclosed',
        totalInr: (json['totalInr'] as num?)?.toDouble() ?? 0,
        contributions: json['contributions'] as int? ?? 0,
      );
}

class PartyDonation {
  final int? donorId;
  final String donorName;
  final double amountInr;
  final DateTime? donationDate;
  final String? financialYear;
  final String mode;
  final String? sourceUrl;

  const PartyDonation({
    this.donorId,
    required this.donorName,
    required this.amountInr,
    this.donationDate,
    this.financialYear,
    required this.mode,
    this.sourceUrl,
  });

  factory PartyDonation.fromJson(Map<String, dynamic> json) => PartyDonation(
        donorId: json['donorId'] as int?,
        donorName: json['donorName'] as String? ?? 'Undisclosed',
        amountInr: (json['amountInr'] as num?)?.toDouble() ?? 0,
        donationDate: json['donationDate'] != null
            ? DateTime.tryParse(json['donationDate'] as String)
            : null,
        financialYear: json['financialYear'] as String?,
        mode: json['mode'] as String? ?? '',
        sourceUrl: json['sourceUrl'] as String?,
      );
}

class PartyBond {
  final String? bondReferenceNo;
  final int? donorId;
  final String? donorName;
  final double denominationInr;
  final DateTime? purchaseDate;
  final DateTime? encashmentDate;
  final String? issuingBranch;

  const PartyBond({
    this.bondReferenceNo,
    this.donorId,
    this.donorName,
    required this.denominationInr,
    this.purchaseDate,
    this.encashmentDate,
    this.issuingBranch,
  });

  factory PartyBond.fromJson(Map<String, dynamic> json) => PartyBond(
        bondReferenceNo: json['bondReferenceNo'] as String?,
        donorId: json['donorId'] as int?,
        donorName: json['donorName'] as String?,
        denominationInr: (json['denominationInr'] as num?)?.toDouble() ?? 0,
        purchaseDate: json['purchaseDate'] != null
            ? DateTime.tryParse(json['purchaseDate'] as String)
            : null,
        encashmentDate: json['encashmentDate'] != null
            ? DateTime.tryParse(json['encashmentDate'] as String)
            : null,
        issuingBranch: json['issuingBranch'] as String?,
      );
}

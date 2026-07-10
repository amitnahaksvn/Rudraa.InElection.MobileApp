/// The full candidature profile — identity, contest result, affidavit provenance,
/// criminal record, itemised finances, income, education, expenses and public
/// contacts. Mirrors the API `CandidateDetailDto`.
class CandidateDetail {
  final int id;
  final int? ageAtNomination;
  final String? aliasName;
  final String? candidateSerialNo;
  final String? symbolName;
  final String? occupation;
  final String? sourceUrl;
  final String? notes;

  final int personId;
  final String personName;
  final String? gender;
  final DateTime? dateOfBirth;
  final String? bio;
  final String? photoImageUrl;
  final String? wikipediaUrl;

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
  final String? constituencyType;
  final String? stateName;
  final String? districtName;

  final String result;
  final bool isWinner;
  final bool isSittingMember;
  final bool isReContesting;
  final int? votesReceived;
  final double? voteSharePercent;
  final int? rankPosition;
  final int? marginVotes;

  final int criminalCaseCount;
  final int seriousCriminalCaseCount;
  final double? totalAssets;
  final double? totalLiabilities;
  final double? netWorth;
  final String? highestEducation;

  final Affidavit? affidavit;
  final FinancialDeclaration? financials;
  final List<CriminalCase> criminalCases;
  final List<IncomeRecord> incomeRecords;
  final List<EducationRecord> education;
  final List<ElectionExpense> expenses;
  final List<CandidateContact> contacts;

  const CandidateDetail({
    required this.id,
    this.ageAtNomination,
    this.aliasName,
    this.candidateSerialNo,
    this.symbolName,
    this.occupation,
    this.sourceUrl,
    this.notes,
    required this.personId,
    required this.personName,
    this.gender,
    this.dateOfBirth,
    this.bio,
    this.photoImageUrl,
    this.wikipediaUrl,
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
    this.constituencyType,
    this.stateName,
    this.districtName,
    required this.result,
    this.isWinner = false,
    this.isSittingMember = false,
    this.isReContesting = false,
    this.votesReceived,
    this.voteSharePercent,
    this.rankPosition,
    this.marginVotes,
    this.criminalCaseCount = 0,
    this.seriousCriminalCaseCount = 0,
    this.totalAssets,
    this.totalLiabilities,
    this.netWorth,
    this.highestEducation,
    this.affidavit,
    this.financials,
    this.criminalCases = const [],
    this.incomeRecords = const [],
    this.education = const [],
    this.expenses = const [],
    this.contacts = const [],
  });

  String get partyLabel =>
      contestingAsIndependent || partyName == null ? 'Independent' : partyName!;

  bool get hasCriminalRecord => criminalCaseCount > 0;

  factory CandidateDetail.fromJson(Map<String, dynamic> json) {
    List<T> list<T>(String key, T Function(Map<String, dynamic>) f) =>
        (json[key] as List<dynamic>?)
            ?.map((e) => f(e as Map<String, dynamic>))
            .toList() ??
        const [];

    return CandidateDetail(
      id: json['id'] as int,
      ageAtNomination: json['ageAtNomination'] as int?,
      aliasName: json['aliasName'] as String?,
      candidateSerialNo: json['candidateSerialNo'] as String?,
      symbolName: json['symbolName'] as String?,
      occupation: json['occupation'] as String?,
      sourceUrl: json['sourceUrl'] as String?,
      notes: json['notes'] as String?,
      personId: json['personId'] as int,
      personName: json['personName'] as String? ?? '',
      gender: json['gender'] as String?,
      dateOfBirth: _date(json['dateOfBirth']),
      bio: json['bio'] as String?,
      photoImageUrl: json['photoImageUrl'] as String?,
      wikipediaUrl: json['wikipediaUrl'] as String?,
      partyId: json['partyId'] as int?,
      partyCode: json['partyCode'] as String?,
      partyName: json['partyName'] as String?,
      partyColors: json['partyColors'] as String?,
      contestingAsIndependent: json['contestingAsIndependent'] as bool? ?? false,
      electionId: json['electionId'] as int? ?? 0,
      electionName: json['electionName'] as String? ?? '',
      electionYear: json['electionYear'] as int? ?? 0,
      electionType: json['electionType'] as String? ?? '',
      constituencyId: json['constituencyId'] as int? ?? 0,
      constituencyName: json['constituencyName'] as String? ?? '',
      constituencyType: json['constituencyType'] as String?,
      stateName: json['stateName'] as String?,
      districtName: json['districtName'] as String?,
      result: json['result'] as String? ?? 'Pending',
      isWinner: json['isWinner'] as bool? ?? false,
      isSittingMember: json['isSittingMember'] as bool? ?? false,
      isReContesting: json['isReContesting'] as bool? ?? false,
      votesReceived: (json['votesReceived'] as num?)?.toInt(),
      voteSharePercent: (json['voteSharePercent'] as num?)?.toDouble(),
      rankPosition: json['rankPosition'] as int?,
      marginVotes: (json['marginVotes'] as num?)?.toInt(),
      criminalCaseCount: json['criminalCaseCount'] as int? ?? 0,
      seriousCriminalCaseCount: json['seriousCriminalCaseCount'] as int? ?? 0,
      totalAssets: (json['totalAssets'] as num?)?.toDouble(),
      totalLiabilities: (json['totalLiabilities'] as num?)?.toDouble(),
      netWorth: (json['netWorth'] as num?)?.toDouble(),
      highestEducation: json['highestEducation'] as String?,
      affidavit: json['affidavit'] != null
          ? Affidavit.fromJson(json['affidavit'] as Map<String, dynamic>)
          : null,
      financials: json['financials'] != null
          ? FinancialDeclaration.fromJson(json['financials'] as Map<String, dynamic>)
          : null,
      criminalCases: list('criminalCases', CriminalCase.fromJson),
      incomeRecords: list('incomeRecords', IncomeRecord.fromJson),
      education: list('education', EducationRecord.fromJson),
      expenses: list('expenses', ElectionExpense.fromJson),
      contacts: list('contacts', CandidateContact.fromJson),
    );
  }
}

DateTime? _date(dynamic v) =>
    v is String && v.isNotEmpty ? DateTime.tryParse(v) : null;

class Affidavit {
  final String? affidavitType;
  final DateTime? filingDate;
  final DateTime? declarationDate;
  final String? placeOfFiling;
  final String? originalPdfUrl;
  final String? readablePdfUrl;
  final String? sourceName;
  final String? sourceUrl;
  final bool isVerified;
  final DateTime? verifiedOn;
  final double? dataConfidence;
  final String? notes;

  const Affidavit({
    this.affidavitType,
    this.filingDate,
    this.declarationDate,
    this.placeOfFiling,
    this.originalPdfUrl,
    this.readablePdfUrl,
    this.sourceName,
    this.sourceUrl,
    this.isVerified = false,
    this.verifiedOn,
    this.dataConfidence,
    this.notes,
  });

  factory Affidavit.fromJson(Map<String, dynamic> json) => Affidavit(
        affidavitType: json['affidavitType'] as String?,
        filingDate: _date(json['filingDate']),
        declarationDate: _date(json['declarationDate']),
        placeOfFiling: json['placeOfFiling'] as String?,
        originalPdfUrl: json['originalPdfUrl'] as String?,
        readablePdfUrl: json['readablePdfUrl'] as String?,
        sourceName: json['sourceName'] as String?,
        sourceUrl: json['sourceUrl'] as String?,
        isVerified: json['isVerified'] as bool? ?? false,
        verifiedOn: _date(json['verifiedOn']),
        dataConfidence: (json['dataConfidence'] as num?)?.toDouble(),
        notes: json['notes'] as String?,
      );
}

class CriminalCase {
  final int id;
  final String? caseNumber;
  final String? courtName;
  final String? firNumber;
  final DateTime? firDate;
  final String? policeStation;
  final String status;
  final bool isSerious;
  final bool chargesFramed;
  final DateTime? convictionDate;
  final String? sentenceDetails;
  final String? appealDetails;
  final String? description;
  final List<CriminalCharge> charges;

  const CriminalCase({
    required this.id,
    this.caseNumber,
    this.courtName,
    this.firNumber,
    this.firDate,
    this.policeStation,
    required this.status,
    this.isSerious = false,
    this.chargesFramed = false,
    this.convictionDate,
    this.sentenceDetails,
    this.appealDetails,
    this.description,
    this.charges = const [],
  });

  factory CriminalCase.fromJson(Map<String, dynamic> json) => CriminalCase(
        id: json['id'] as int? ?? 0,
        caseNumber: json['caseNumber'] as String?,
        courtName: json['courtName'] as String?,
        firNumber: json['firNumber'] as String?,
        firDate: _date(json['firDate']),
        policeStation: json['policeStation'] as String?,
        status: json['status'] as String? ?? '',
        isSerious: json['isSerious'] as bool? ?? false,
        chargesFramed: json['chargesFramed'] as bool? ?? false,
        convictionDate: _date(json['convictionDate']),
        sentenceDetails: json['sentenceDetails'] as String?,
        appealDetails: json['appealDetails'] as String?,
        description: json['description'] as String?,
        charges: (json['charges'] as List<dynamic>?)
                ?.map((e) => CriminalCharge.fromJson(e as Map<String, dynamic>))
                .toList() ??
            const [],
      );
}

class CriminalCharge {
  final String statute;
  final String sectionCode;
  final String? title;
  final String? description;
  final bool isSerious;
  final bool chargeFramed;
  final int? maxPunishmentYears;

  const CriminalCharge({
    required this.statute,
    required this.sectionCode,
    this.title,
    this.description,
    this.isSerious = false,
    this.chargeFramed = false,
    this.maxPunishmentYears,
  });

  factory CriminalCharge.fromJson(Map<String, dynamic> json) => CriminalCharge(
        statute: json['statute'] as String? ?? '',
        sectionCode: json['sectionCode'] as String? ?? '',
        title: json['title'] as String?,
        description: json['description'] as String?,
        isSerious: json['isSerious'] as bool? ?? false,
        chargeFramed: json['chargeFramed'] as bool? ?? false,
        maxPunishmentYears: json['maxPunishmentYears'] as int?,
      );

  /// e.g. "IPC 302" — the human charge label.
  String get label => '$statute $sectionCode';
}

class FinancialDeclaration {
  final String currency;
  final DateTime? asOnDate;
  final double? totalAssets;
  final double? movableAssets;
  final double? immovableAssets;
  final double? selfAssets;
  final double? spouseAssets;
  final double? dependentAssets;
  final double? hufAssets;
  final double? totalLiabilities;
  final double? netWorth;
  final String? sourceUrl;
  final List<AssetItem> assets;
  final List<LiabilityItem> liabilities;

  const FinancialDeclaration({
    this.currency = 'INR',
    this.asOnDate,
    this.totalAssets,
    this.movableAssets,
    this.immovableAssets,
    this.selfAssets,
    this.spouseAssets,
    this.dependentAssets,
    this.hufAssets,
    this.totalLiabilities,
    this.netWorth,
    this.sourceUrl,
    this.assets = const [],
    this.liabilities = const [],
  });

  factory FinancialDeclaration.fromJson(Map<String, dynamic> json) =>
      FinancialDeclaration(
        currency: json['currency'] as String? ?? 'INR',
        asOnDate: _date(json['asOnDate']),
        totalAssets: (json['totalAssets'] as num?)?.toDouble(),
        movableAssets: (json['movableAssets'] as num?)?.toDouble(),
        immovableAssets: (json['immovableAssets'] as num?)?.toDouble(),
        selfAssets: (json['selfAssets'] as num?)?.toDouble(),
        spouseAssets: (json['spouseAssets'] as num?)?.toDouble(),
        dependentAssets: (json['dependentAssets'] as num?)?.toDouble(),
        hufAssets: (json['hufAssets'] as num?)?.toDouble(),
        totalLiabilities: (json['totalLiabilities'] as num?)?.toDouble(),
        netWorth: (json['netWorth'] as num?)?.toDouble(),
        sourceUrl: json['sourceUrl'] as String?,
        assets: (json['assets'] as List<dynamic>?)
                ?.map((e) => AssetItem.fromJson(e as Map<String, dynamic>))
                .toList() ??
            const [],
        liabilities: (json['liabilities'] as List<dynamic>?)
                ?.map((e) => LiabilityItem.fromJson(e as Map<String, dynamic>))
                .toList() ??
            const [],
      );
}

class AssetItem {
  final String owner;
  final String kind;
  final String? category;
  final String? description;
  final double valueInr;
  final String? stateName;
  final String? locationText;
  final String? remarks;

  const AssetItem({
    required this.owner,
    required this.kind,
    this.category,
    this.description,
    required this.valueInr,
    this.stateName,
    this.locationText,
    this.remarks,
  });

  factory AssetItem.fromJson(Map<String, dynamic> json) => AssetItem(
        owner: json['owner'] as String? ?? '',
        kind: json['kind'] as String? ?? '',
        category: json['category'] as String?,
        description: json['description'] as String?,
        valueInr: (json['valueInr'] as num?)?.toDouble() ?? 0,
        stateName: json['stateName'] as String?,
        locationText: json['locationText'] as String?,
        remarks: json['remarks'] as String?,
      );
}

class LiabilityItem {
  final String owner;
  final String kind;
  final String? creditorName;
  final double amountInr;
  final String? remarks;

  const LiabilityItem({
    required this.owner,
    required this.kind,
    this.creditorName,
    required this.amountInr,
    this.remarks,
  });

  factory LiabilityItem.fromJson(Map<String, dynamic> json) => LiabilityItem(
        owner: json['owner'] as String? ?? '',
        kind: json['kind'] as String? ?? '',
        creditorName: json['creditorName'] as String?,
        amountInr: (json['amountInr'] as num?)?.toDouble() ?? 0,
        remarks: json['remarks'] as String?,
      );
}

class IncomeRecord {
  final String owner;
  final String? assessmentYear;
  final String? financialYear;
  final bool panQuoted;
  final bool itrFiled;
  final double? totalIncomeInr;
  final String? incomeSource;
  final String? remarks;

  const IncomeRecord({
    required this.owner,
    this.assessmentYear,
    this.financialYear,
    this.panQuoted = false,
    this.itrFiled = false,
    this.totalIncomeInr,
    this.incomeSource,
    this.remarks,
  });

  factory IncomeRecord.fromJson(Map<String, dynamic> json) => IncomeRecord(
        owner: json['owner'] as String? ?? '',
        assessmentYear: json['assessmentYear'] as String?,
        financialYear: json['financialYear'] as String?,
        panQuoted: json['panQuoted'] as bool? ?? false,
        itrFiled: json['itrFiled'] as bool? ?? false,
        totalIncomeInr: (json['totalIncomeInr'] as num?)?.toDouble(),
        incomeSource: json['incomeSource'] as String?,
        remarks: json['remarks'] as String?,
      );
}

class EducationRecord {
  final String level;
  final int levelRank;
  final String? details;
  final String? institution;
  final int? yearCompleted;

  const EducationRecord({
    required this.level,
    this.levelRank = 0,
    this.details,
    this.institution,
    this.yearCompleted,
  });

  factory EducationRecord.fromJson(Map<String, dynamic> json) => EducationRecord(
        level: json['level'] as String? ?? '',
        levelRank: json['levelRank'] as int? ?? 0,
        details: json['details'] as String?,
        institution: json['institution'] as String?,
        yearCompleted: json['yearCompleted'] as int?,
      );
}

class ElectionExpense {
  final double? expenseLimitInr;
  final double? declaredExpenseInr;
  final String? source;
  final String? remarks;

  const ElectionExpense({
    this.expenseLimitInr,
    this.declaredExpenseInr,
    this.source,
    this.remarks,
  });

  factory ElectionExpense.fromJson(Map<String, dynamic> json) => ElectionExpense(
        expenseLimitInr: (json['expenseLimitInr'] as num?)?.toDouble(),
        declaredExpenseInr: (json['declaredExpenseInr'] as num?)?.toDouble(),
        source: json['source'] as String?,
        remarks: json['remarks'] as String?,
      );
}

class CandidateContact {
  final String kind;
  final String value;
  final String? source;

  const CandidateContact({required this.kind, required this.value, this.source});

  factory CandidateContact.fromJson(Map<String, dynamic> json) => CandidateContact(
        kind: json['kind'] as String? ?? '',
        value: json['value'] as String? ?? '',
        source: json['source'] as String?,
      );
}

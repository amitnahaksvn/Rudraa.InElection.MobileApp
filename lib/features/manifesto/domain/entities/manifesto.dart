// Manifesto tracking domain models.
//
// A [Manifesto] belongs to a party at a given level (national or a specific
// state) and election year. It bundles the [Promise]s that party made, each
// with a live [PromiseStatus] and progress percentage, plus citizen
// [ManifestoQuestion]s directed at the party.

enum ManifestoLevel { national, state }

enum PromiseStatus { notStarted, inProgress, completed, stalled, broken }

extension PromiseStatusX on PromiseStatus {
  String get wire {
    switch (this) {
      case PromiseStatus.notStarted:
        return 'not_started';
      case PromiseStatus.inProgress:
        return 'in_progress';
      case PromiseStatus.completed:
        return 'completed';
      case PromiseStatus.stalled:
        return 'stalled';
      case PromiseStatus.broken:
        return 'broken';
    }
  }

  String get l10nKey {
    switch (this) {
      case PromiseStatus.notStarted:
        return 'manifesto.status.notStarted';
      case PromiseStatus.inProgress:
        return 'manifesto.status.inProgress';
      case PromiseStatus.completed:
        return 'manifesto.status.completed';
      case PromiseStatus.stalled:
        return 'manifesto.status.stalled';
      case PromiseStatus.broken:
        return 'manifesto.status.broken';
    }
  }

  static PromiseStatus fromWire(String? s) {
    switch (s) {
      case 'completed':
        return PromiseStatus.completed;
      case 'in_progress':
        return PromiseStatus.inProgress;
      case 'stalled':
        return PromiseStatus.stalled;
      case 'broken':
        return PromiseStatus.broken;
      default:
        return PromiseStatus.notStarted;
    }
  }
}

class Promise {
  final int id;
  final String title;
  final String? description;
  final String category;
  final PromiseStatus status;
  final int progressPercent;
  final int? targetYear;
  final String? source;
  final bool highlighted;

  const Promise({
    required this.id,
    required this.title,
    this.description,
    required this.category,
    required this.status,
    required this.progressPercent,
    this.targetYear,
    this.source,
    this.highlighted = false,
  });

  factory Promise.fromJson(Map<String, dynamic> json) => Promise(
    id: json['id'] as int? ?? 0,
    title: json['title'] as String? ?? '',
    description: json['description'] as String?,
    category: json['category'] as String? ?? 'General',
    status: PromiseStatusX.fromWire(json['status'] as String?),
    progressPercent: ((json['progressPercent'] as num?)?.round() ?? 0).clamp(
      0,
      100,
    ),
    targetYear: json['targetYear'] as int?,
    source: json['source'] as String?,
    highlighted: json['highlighted'] as bool? ?? false,
  );
}

class ManifestoQuestion {
  final int id;
  final String question;
  final String? askedBy;
  final int upvotes;
  final String? answer;

  const ManifestoQuestion({
    required this.id,
    required this.question,
    this.askedBy,
    this.upvotes = 0,
    this.answer,
  });

  factory ManifestoQuestion.fromJson(Map<String, dynamic> json) =>
      ManifestoQuestion(
        id: json['id'] as int? ?? 0,
        question: json['question'] as String? ?? '',
        askedBy: json['askedBy'] as String?,
        upvotes: json['upvotes'] as int? ?? 0,
        answer: json['answer'] as String?,
      );
}

class Manifesto {
  final int id;
  final String partyCode;
  final String partyName;
  final String? partyAbbreviation;
  final String? partyColors;
  final ManifestoLevel level;
  final String? stateCode;
  final String? stateName;
  final int electionYear;
  final String title;
  final String? summary, documentUrl, sourceUrl;
  final DateTime? releaseDate;
  final List<Promise> promises;
  final List<ManifestoQuestion> questions;

  const Manifesto({
    required this.id,
    required this.partyCode,
    required this.partyName,
    this.partyAbbreviation,
    this.partyColors,
    required this.level,
    this.stateCode,
    this.stateName,
    required this.electionYear,
    required this.title,
    this.summary,
    this.documentUrl,
    this.sourceUrl,
    this.releaseDate,
    this.promises = const [],
    this.questions = const [],
  });

  int get total => promises.length;
  int get completed =>
      promises.where((p) => p.status == PromiseStatus.completed).length;
  int get inProgress =>
      promises.where((p) => p.status == PromiseStatus.inProgress).length;

  /// Weighted overall progress across all tracked promises (0–100).
  int get overallProgress {
    if (promises.isEmpty) return 0;
    final sum = promises.fold<int>(0, (a, p) => a + p.progressPercent);
    return (sum / promises.length).round();
  }

  factory Manifesto.fromJson(Map<String, dynamic> json) => Manifesto(
    id: json['id'] as int? ?? 0,
    partyCode: json['partyCode'] as String? ?? '',
    partyName: json['partyName'] as String? ?? '',
    partyAbbreviation: json['partyAbbreviation'] as String?,
    partyColors: json['partyColors'] as String?,
    level: (json['level'] as String?) == 'state'
        ? ManifestoLevel.state
        : ManifestoLevel.national,
    stateCode: json['stateCode'] as String?,
    stateName: json['stateName'] as String?,
    electionYear: json['electionYear'] as int? ?? 0,
    title: json['title'] as String? ?? '',
    summary: json['summary'] as String?,
    documentUrl: json['documentUrl'] as String?,
    sourceUrl: json['sourceUrl'] as String?,
    releaseDate: DateTime.tryParse(json['releaseDate'] as String? ?? ''),
    promises:
        (json['promises'] as List<dynamic>?)
            ?.map((e) => Promise.fromJson(e as Map<String, dynamic>))
            .toList() ??
        const [],
    questions:
        (json['questions'] as List<dynamic>?)
            ?.map((e) => ManifestoQuestion.fromJson(e as Map<String, dynamic>))
            .toList() ??
        const [],
  );
}

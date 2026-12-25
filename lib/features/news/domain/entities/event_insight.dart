/// Who acted, what happened, why and at whom, for one story - written by the
/// pipeline from the story's own article, and sent by the API only when it is
/// switched on. Every part is optional; an insight with nothing in it is null.
class EventInsight {
  final String? what;

  /// Only a reason the article itself gives; null when it gives none.
  final String? why;
  final String? target;
  final List<EventInsightPerson> people;

  const EventInsight({
    this.what,
    this.why,
    this.target,
    this.people = const [],
  });

  bool get isEmpty =>
      what == null && why == null && target == null && people.isEmpty;

  static EventInsight? fromJson(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    String? text(String key) {
      final v = json[key];
      return v is String && v.trim().isNotEmpty ? v.trim() : null;
    }

    final insight = EventInsight(
      what: text('what'),
      why: text('why'),
      target: text('target'),
      people: [
        for (final p in json['people'] as List? ?? const [])
          if (p is Map<String, dynamic> &&
              p['name'] is String &&
              (p['name'] as String).trim().isNotEmpty)
            EventInsightPerson.fromJson(p),
      ],
    );
    return insight.isEmpty ? null : insight;
  }

  Map<String, dynamic> toJson() => {
    if (what != null) 'what': what,
    if (why != null) 'why': why,
    if (target != null) 'target': target,
    if (people.isNotEmpty) 'people': [for (final p in people) p.toJson()],
  };
}

/// A person in the story and their part in it. [personId] is set only when
/// the API matched the name to exactly one leader in its directory.
class EventInsightPerson {
  final String name;

  /// `actor`, `target` or `mentioned`.
  final String role;
  final String? office;
  final String? party;
  final int? personId;
  final String? photoUrl;

  const EventInsightPerson({
    required this.name,
    this.role = 'mentioned',
    this.office,
    this.party,
    this.personId,
    this.photoUrl,
  });

  factory EventInsightPerson.fromJson(Map<String, dynamic> json) =>
      EventInsightPerson(
        name: (json['name'] as String).trim(),
        role: json['role'] as String? ?? 'mentioned',
        office: json['office'] as String?,
        party: json['party'] as String?,
        personId: (json['personId'] as num?)?.toInt(),
        photoUrl: json['photoUrl'] as String?,
      );

  Map<String, dynamic> toJson() => {
    'name': name,
    'role': role,
    if (office != null) 'office': office,
    if (party != null) 'party': party,
    if (personId != null) 'personId': personId,
    if (photoUrl != null) 'photoUrl': photoUrl,
  };
}

import 'india_geo.dart';

/// India's states and union territories as they stood at each Lok Sabha
/// election, drawn from today's outlines.
///
/// A state later split in two is drawn as its parts joined; a territory not
/// yet part of India is left out. From 1957 this matches the map of the time.
/// 1951 came before the 1956 reorganisation, whose Part B states (Hyderabad,
/// Saurashtra, Madhya Bharat and others) cut across today's borders; that
/// year is shown by its nearest whole states.
///
/// Names are the ones results use for that year, so a result names the unit
/// it colours.
class _Merge {
  final String name;
  final List<String> members;

  /// The last election year in which the members were one unit.
  final int until;

  /// The first election year the unit existed, for units formed later.
  final int from;
  const _Merge(this.name, this.members, {this.until = 9999, this.from = 0});
}

const _merges = <_Merge>[
  // Ladakh became a UT on 31 Oct 2019, after that year's election.
  _Merge('Jammu and Kashmir', ['Jammu and Kashmir', 'Ladakh'], until: 2019),
  // Dadra & Nagar Haveli and Daman & Diu merged in January 2020.
  _Merge('Dadra and Nagar Haveli and Daman and Diu', [
    'Dadra and Nagar Haveli',
    'Daman and Diu',
  ], from: 2020),
  // Andhra Pradesh, formed in 1956, included Telangana until June 2014. The
  // 2014 election, weeks before the split, is recorded for the two states
  // separately, so they are drawn apart from that year. In 1951 its parts
  // lay in Madras and Hyderabad.
  _Merge(
    'Andhra Pradesh',
    ['Andhra Pradesh', 'Telangana'],
    until: 2009,
    from: 1957,
  ),
  // Chhattisgarh, Jharkhand and Uttarakhand formed in November 2000.
  _Merge('Madhya Pradesh', ['Madhya Pradesh', 'Chhattisgarh'], until: 1999),
  _Merge('Bihar', ['Bihar', 'Jharkhand'], until: 1999),
  _Merge('Uttar Pradesh', ['Uttar Pradesh', 'Uttaranchal'], until: 1999),
  // Goa became a state in May 1987; Daman & Diu a UT of its own.
  _Merge(
    'Goa, Daman and Diu',
    ['Goa', 'Daman and Diu'],
    until: 1984,
    from: 1962,
  ),
  // Meghalaya, Mizoram and Arunachal (NEFA) left Assam in January 1972;
  // Nagaland became a state in 1963.
  _Merge('Assam', [
    'Assam',
    'Meghalaya',
    'Mizoram',
    'Arunachal Pradesh',
    'Nagaland',
  ], until: 1962),
  _Merge(
    'Assam',
    ['Assam', 'Meghalaya', 'Mizoram', 'Arunachal Pradesh'],
    until: 1971,
    from: 1967,
  ),
  // Haryana and Chandigarh left Punjab in November 1966.
  _Merge('Punjab', ['Punjab', 'Haryana', 'Chandigarh'], until: 1962),
  // Bombay State split into Maharashtra and Gujarat in May 1960.
  _Merge('Bombay', ['Maharashtra', 'Gujarat'], until: 1957),
  // 1951, before the 1956 reorganisation (nearest whole states).
  _Merge('Madras', ['Tamil Nadu', 'Andhra Pradesh'], until: 1951),
  _Merge('Hyderabad', ['Telangana'], until: 1951),
  _Merge('Travancore-Cochin', ['Kerala'], until: 1951),
  _Merge('Mysore', ['Karnataka'], until: 1951),
];

/// Places not yet part of India, by the last election they missed.
const _absentUntil = {
  // Sikkim joined India in May 1975.
  'Sikkim': 1971,
  // Goa, Daman and Diu joined in December 1961.
  'Goa': 1957,
  'Daman and Diu': 1957,
  // Dadra and Nagar Haveli was merged into India in August 1961.
  'Dadra and Nagar Haveli': 1957,
  // Puducherry passed to India in November 1954.
  'Puducherry': 1951,
};

/// [current] redrawn as India's states stood at the [year] election.
List<StateShape> statesForElection(List<StateShape> current, int year) {
  final byName = {for (final s in current) s.name: s};
  final used = <String>{};
  final result = <StateShape>[];

  for (final m in _merges) {
    if (year > m.until || year < m.from) continue;
    final parts = [
      for (final n in m.members)
        if (byName[n] != null && !used.contains(n)) byName[n]!,
    ];
    if (parts.isEmpty) continue;
    used.addAll(parts.map((p) => p.name));
    result.add(
      parts.length == 1
          ? StateShape(m.name, parts.first.rings)
          : StateShape(
              m.name,
              [for (final p in parts) ...p.rings],
              members: [for (final p in parts) p.rings],
            ),
    );
  }
  for (final s in current) {
    if (used.contains(s.name)) continue;
    final absent = _absentUntil[s.name];
    if (absent != null && year <= absent) continue;
    result.add(s);
  }
  return result;
}

/// Where a state's result is recorded when it has none under its own name:
/// Dadra and Nagar Haveli and Daman and Diu were separate territories until
/// 2020, but results are kept under the merged territory's name.
String? resultFallbackFor(String normName) => const {
  'dadraandnagarhaveli': 'dadraandnagarhavelianddamananddiu',
  'damananddiu': 'dadraandnagarhavelianddamananddiu',
}[normName];

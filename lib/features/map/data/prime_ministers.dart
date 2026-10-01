/// India's Prime Ministers, from the public record: every term, with the
/// party the Prime Minister led and a portrait.
///
/// Bundled until the API serves this. The portraits ship in
/// assets/prime_ministers/, downloaded from freely licensed Wikimedia Commons
/// files and credited in the map's "How to read this map" sheet.
class PrimeMinisterTerm {
  final String name;
  final String party;

  /// The party's usual abbreviation, for tight spaces.
  final String partyShort;
  final DateTime start;

  /// Null while in office.
  final DateTime? end;

  /// An acting (interim) Prime Minister, shown in lists but never as the head
  /// of a Lok Sabha's government.
  final bool acting;

  /// Bundled portrait, an asset path.
  final String photo;

  const PrimeMinisterTerm({
    required this.name,
    required this.party,
    required this.partyShort,
    required this.start,
    this.end,
    this.acting = false,
    required this.photo,
  });

  bool overlaps(DateTime from, DateTime? to) {
    final termEnd = end ?? DateTime(9999);
    final windowEnd = to ?? DateTime(9999);
    return start.isBefore(windowEnd) && termEnd.isAfter(from);
  }
}

final primeMinisterTerms = <PrimeMinisterTerm>[
  PrimeMinisterTerm(
    name: 'Jawaharlal Nehru',
    party: 'Indian National Congress',
    partyShort: 'INC',
    start: DateTime(1947, 8, 15),
    end: DateTime(1964, 5, 27),
    photo: 'assets/prime_ministers/jawaharlal_nehru.jpg',
  ),
  PrimeMinisterTerm(
    name: 'Gulzarilal Nanda',
    party: 'Indian National Congress',
    partyShort: 'INC',
    start: DateTime(1964, 5, 27),
    end: DateTime(1964, 6, 9),
    acting: true,
    photo: 'assets/prime_ministers/gulzarilal_nanda.jpg',
  ),
  PrimeMinisterTerm(
    name: 'Lal Bahadur Shastri',
    party: 'Indian National Congress',
    partyShort: 'INC',
    start: DateTime(1964, 6, 9),
    end: DateTime(1966, 1, 11),
    photo: 'assets/prime_ministers/lal_bahadur_shastri.jpg',
  ),
  PrimeMinisterTerm(
    name: 'Gulzarilal Nanda',
    party: 'Indian National Congress',
    partyShort: 'INC',
    start: DateTime(1966, 1, 11),
    end: DateTime(1966, 1, 24),
    acting: true,
    photo: 'assets/prime_ministers/gulzarilal_nanda.jpg',
  ),
  PrimeMinisterTerm(
    name: 'Indira Gandhi',
    party: 'Indian National Congress',
    partyShort: 'INC',
    start: DateTime(1966, 1, 24),
    end: DateTime(1977, 3, 24),
    photo: 'assets/prime_ministers/indira_gandhi.png',
  ),
  PrimeMinisterTerm(
    name: 'Morarji Desai',
    party: 'Janata Party',
    partyShort: 'JP',
    start: DateTime(1977, 3, 24),
    end: DateTime(1979, 7, 28),
    photo: 'assets/prime_ministers/morarji_desai.jpg',
  ),
  PrimeMinisterTerm(
    name: 'Charan Singh',
    party: 'Janata Party (Secular)',
    partyShort: 'JP(S)',
    start: DateTime(1979, 7, 28),
    end: DateTime(1980, 1, 14),
    photo: 'assets/prime_ministers/charan_singh.jpg',
  ),
  PrimeMinisterTerm(
    name: 'Indira Gandhi',
    party: 'Indian National Congress (I)',
    partyShort: 'INC(I)',
    start: DateTime(1980, 1, 14),
    end: DateTime(1984, 10, 31),
    photo: 'assets/prime_ministers/indira_gandhi.png',
  ),
  PrimeMinisterTerm(
    name: 'Rajiv Gandhi',
    party: 'Indian National Congress (I)',
    partyShort: 'INC(I)',
    start: DateTime(1984, 10, 31),
    end: DateTime(1989, 12, 2),
    photo: 'assets/prime_ministers/rajiv_gandhi.jpg',
  ),
  PrimeMinisterTerm(
    name: 'V. P. Singh',
    party: 'Janata Dal',
    partyShort: 'JD',
    start: DateTime(1989, 12, 2),
    end: DateTime(1990, 11, 10),
    photo: 'assets/prime_ministers/v_p_singh.jpg',
  ),
  PrimeMinisterTerm(
    name: 'Chandra Shekhar',
    party: 'Samajwadi Janata Party (Rashtriya)',
    partyShort: 'SJP(R)',
    start: DateTime(1990, 11, 10),
    end: DateTime(1991, 6, 21),
    photo: 'assets/prime_ministers/chandra_shekhar.jpg',
  ),
  PrimeMinisterTerm(
    name: 'P. V. Narasimha Rao',
    party: 'Indian National Congress (I)',
    partyShort: 'INC(I)',
    start: DateTime(1991, 6, 21),
    end: DateTime(1996, 5, 16),
    photo: 'assets/prime_ministers/p_v_narasimha_rao.jpg',
  ),
  PrimeMinisterTerm(
    name: 'Atal Bihari Vajpayee',
    party: 'Bharatiya Janata Party',
    partyShort: 'BJP',
    start: DateTime(1996, 5, 16),
    end: DateTime(1996, 6, 1),
    photo: 'assets/prime_ministers/atal_bihari_vajpayee.jpg',
  ),
  PrimeMinisterTerm(
    name: 'H. D. Deve Gowda',
    party: 'Janata Dal',
    partyShort: 'JD',
    start: DateTime(1996, 6, 1),
    end: DateTime(1997, 4, 21),
    photo: 'assets/prime_ministers/h_d_deve_gowda.jpg',
  ),
  PrimeMinisterTerm(
    name: 'I. K. Gujral',
    party: 'Janata Dal',
    partyShort: 'JD',
    start: DateTime(1997, 4, 21),
    end: DateTime(1998, 3, 19),
    photo: 'assets/prime_ministers/i_k_gujral.jpg',
  ),
  PrimeMinisterTerm(
    name: 'Atal Bihari Vajpayee',
    party: 'Bharatiya Janata Party',
    partyShort: 'BJP',
    start: DateTime(1998, 3, 19),
    end: DateTime(2004, 5, 22),
    photo: 'assets/prime_ministers/atal_bihari_vajpayee.jpg',
  ),
  PrimeMinisterTerm(
    name: 'Manmohan Singh',
    party: 'Indian National Congress',
    partyShort: 'INC',
    start: DateTime(2004, 5, 22),
    end: DateTime(2014, 5, 26),
    photo: 'assets/prime_ministers/manmohan_singh.jpg',
  ),
  PrimeMinisterTerm(
    name: 'Narendra Modi',
    party: 'Bharatiya Janata Party',
    partyShort: 'BJP',
    start: DateTime(2014, 5, 26),
    photo: 'assets/prime_ministers/narendra_modi.jpg',
  ),
];

/// The illustration above the timeline: Prime Ministers and Parliament House.
const timelineBanner = 'assets/prime_ministers/timeline_banner.jpg';

/// The Prime Ministers who served during the Lok Sabha an election returned,
/// in order. [electionDate] starts the window and [nextElectionDate] ends it;
/// both move three weeks on, past polling and counting, so the outgoing
/// caretaker government isn't counted for the new house.
List<PrimeMinisterTerm> primeMinistersFor(
  DateTime electionDate,
  DateTime? nextElectionDate,
) {
  const settle = Duration(days: 20);
  final from = electionDate.add(settle);
  final to = nextElectionDate?.add(settle);
  return [
    for (final t in primeMinisterTerms)
      if (t.overlaps(from, to)) t,
  ];
}

/// The Prime Ministers listed for each Lok Sabha, by its election year, in
/// the order they are shown: name and the year that term began. [lead] is the
/// position of the Prime Minister the election returned, shown on the year
/// card; where the list opens with the outgoing Prime Minister, that is the
/// second name.
const _byLokSabha = <int, ({List<(String, int)> pms, int lead})>{
  1951: (pms: [('Jawaharlal Nehru', 1947)], lead: 0),
  1957: (pms: [('Jawaharlal Nehru', 1947)], lead: 0),
  1962: (
    pms: [
      ('Jawaharlal Nehru', 1947),
      ('Lal Bahadur Shastri', 1964),
      ('Gulzarilal Nanda', 1964),
    ],
    lead: 0,
  ),
  1967: (pms: [('Indira Gandhi', 1966)], lead: 0),
  1971: (pms: [('Indira Gandhi', 1966)], lead: 0),
  1977: (pms: [('Morarji Desai', 1977), ('Charan Singh', 1979)], lead: 0),
  1980: (pms: [('Indira Gandhi', 1980)], lead: 0),
  1984: (pms: [('Rajiv Gandhi', 1984)], lead: 0),
  1989: (
    pms: [
      ('Rajiv Gandhi', 1984),
      ('V. P. Singh', 1989),
      ('Chandra Shekhar', 1990),
    ],
    lead: 1,
  ),
  1991: (
    pms: [('Chandra Shekhar', 1990), ('P. V. Narasimha Rao', 1991)],
    lead: 1,
  ),
  1996: (
    pms: [
      ('P. V. Narasimha Rao', 1991),
      ('Atal Bihari Vajpayee', 1996),
      ('H. D. Deve Gowda', 1996),
      ('I. K. Gujral', 1997),
    ],
    lead: 1,
  ),
  1998: (pms: [('Atal Bihari Vajpayee', 1998)], lead: 0),
  1999: (pms: [('Atal Bihari Vajpayee', 1998)], lead: 0),
  2004: (
    pms: [('Atal Bihari Vajpayee', 1998), ('Manmohan Singh', 2004)],
    lead: 1,
  ),
  2009: (pms: [('Manmohan Singh', 2004)], lead: 0),
  2014: (pms: [('Manmohan Singh', 2004), ('Narendra Modi', 2014)], lead: 1),
  2019: (pms: [('Narendra Modi', 2014)], lead: 0),
  2024: (pms: [('Narendra Modi', 2014)], lead: 0),
};

PrimeMinisterTerm? _term(String name, int startYear) {
  for (final t in primeMinisterTerms) {
    if (t.name == name && t.start.year == startYear) return t;
  }
  return null;
}

/// The Prime Ministers to list for the Lok Sabha elected in [year], in
/// order; empty for a year not yet recorded here.
List<PrimeMinisterTerm> primeMinistersOfLokSabha(int year) => [
  for (final (name, start) in _byLokSabha[year]?.pms ?? const <(String, int)>[])
    ?_term(name, start),
];

/// The Prime Minister the [year] election returned, for the year card.
PrimeMinisterTerm? leadPrimeMinister(int year) {
  final entry = _byLokSabha[year];
  if (entry == null) return null;
  final (name, start) = entry.pms[entry.lead];
  return _term(name, start);
}

/// Portraits for particular elections, where one was chosen for that year.
/// Otherwise a Prime Minister's usual portrait is used.
const _electionPortraits = {
  2004: 'assets/prime_ministers/manmohan_singh_2004.jpg',
  2009: 'assets/prime_ministers/manmohan_singh_2009.jpg',
  2014: 'assets/prime_ministers/narendra_modi_2014.jpg',
  2019: 'assets/prime_ministers/narendra_modi_2019.jpg',
  2024: 'assets/prime_ministers/narendra_modi_2024.jpg',
};

/// The portrait to show for [term] in the election of [year].
String portraitFor(PrimeMinisterTerm term, int year) {
  final chosen = _electionPortraits[year];
  // Only when the chosen portrait is of this Prime Minister.
  if (chosen != null &&
      chosen.contains(term.photo.split('/').last.split('.').first)) {
    return chosen;
  }
  return term.photo;
}

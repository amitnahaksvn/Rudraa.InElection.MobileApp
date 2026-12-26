import 'election_results.dart';
import 'pulse_event.dart';

/// A party as the Political Landscape page shows it: its short name, its part
/// in the contest, and the face on its card (an address, or a bundled asset).
typedef LandscapeParty = ({String party, String role, String? photo});

/// Who is in a state's contest, in words. The server has no record of this
/// yet, so what is written here stands in for it; an event whose
/// `details.landscape` is set is shown by that instead, with no app update:
///
/// ```json
/// "landscape": {
///   "leaders": [{"party": "BJP", "role": "Ruling party", "photo": "https://…"}],
///   "others": [{"party": "BSP", "role": "Regional presence"}],
///   "points": ["BJP aims to retain power for a third term."]
/// }
/// ```
///
/// Only what can be checked is written here. Figures, promises and polls are
/// never made up: those come from the election's file alone.
class ElectionLandscape {
  /// The line about the election on the cover.
  final String? about;

  /// The three on the large cards, and those under them.
  final List<LandscapeParty> leaders, others;

  /// The Big Picture.
  final List<String> points;

  const ElectionLandscape({
    this.about,
    this.leaders = const [],
    this.others = const [],
    this.points = const [],
  });

  /// The server's, else the one written here, else one read off the last
  /// result, so that a new state's election needs nothing added.
  factory ElectionLandscape.of(PulseEvent event, {ElectionResult? last}) {
    final written = _written[event.incidentId];
    final about = switch (event.details['about']) {
      final String text when text.trim().isNotEmpty => text.trim(),
      _ => written?.about ?? event.tagline,
    };
    final given = switch (event.details['landscape']) {
      final Map map => map,
      _ => const {},
    };
    final leaders = _parties(given['leaders']);
    if (leaders.isEmpty && written == null) {
      return ElectionLandscape(
        about: about,
        leaders: _fromResult(last).take(3).toList(),
        others: _fromResult(last).skip(3).take(3).toList(),
      );
    }
    final others = _parties(given['others']);
    final points = [
      if (given['points'] case final List list)
        for (final p in list)
          if (p is String && p.trim().isNotEmpty) p.trim(),
    ];
    return ElectionLandscape(
      about: about,
      leaders: leaders.isEmpty ? written!.leaders : leaders,
      others: others.isEmpty ? written?.others ?? const [] : others,
      points: points.isEmpty ? written?.points ?? const [] : points,
    );
  }

  static List<LandscapeParty> _parties(Object? raw) => [
    if (raw is List)
      for (final p in raw)
        if (p case {'party': final String party})
          (
            party: party,
            role: p['role'] is String ? p['role'] as String : '',
            photo: p['photo'] is String ? p['photo'] as String : null,
          ),
  ];

  static List<LandscapeParty> _fromResult(ElectionResult? last) {
    if (last == null) return const [];
    final rival = last.parties
        .where((p) => p.code != last.governmentParty)
        .firstOrNull;
    return [
      for (final p in last.parties)
        (
          party: p.abbreviation,
          role: p.code == last.governmentParty
              ? 'Ruling party'
              : p == rival
              ? 'Main challenger'
              : 'In the contest',
          photo: null,
        ),
    ];
  }
}

const _commons = 'https://upload.wikimedia.org/wikipedia/commons';
const _people =
    'https://civiximages.blob.core.windows.net/images/PoliticalLeader';
const _rahul = '$_commons/thumb/9/91/Rahul_Gandhi.png/500px-Rahul_Gandhi.png';

/// By the election's id. The portraits are those of the app's own people
/// records.
const _written = <String, ElectionLandscape>{
  // Uttar Pradesh
  '6aa6ab90ae38b6b1a37bce07': ElectionLandscape(
    about:
        'India’s largest state goes to polls again, in a key battle that can '
        'shape the national political landscape.',
    leaders: [
      (
        party: 'BJP',
        role: 'Ruling party',
        photo: 'assets/prime_ministers/narendra_modi_2024.jpg',
      ),
      (
        party: 'SP',
        role: 'Main challenger',
        photo:
            'https://sansad.in/getFile/dms/fetch/f1f8ac05-8c70-4ee6-9d89-e0fb3e3c9c11?source=dsp2',
      ),
      (party: 'Congress', role: 'Key player', photo: _rahul),
    ],
    others: [
      (party: 'BSP', role: 'Regional presence', photo: null),
      (party: 'ASP(KR)', role: 'Vote share in select regions', photo: null),
      (party: 'Others', role: 'RLD, SBSP and more', photo: null),
    ],
    points: [
      'BJP aims to retain power for a third term.',
      'SP looks to expand its 2022 performance.',
      'Congress and BSP seek to regain relevance.',
      'Regional and caste factors can be decisive.',
    ],
  ),
  // Punjab
  '6aa815e8e729634f9fcb754a': ElectionLandscape(
    about:
        'Punjab votes on whether AAP keeps the state it swept in 2022, with '
        'Congress and the Akali Dal seeking a return.',
    leaders: [
      (party: 'AAP', role: 'Ruling party', photo: '$_people/bhagwant-mann.jpg'),
      (party: 'Congress', role: 'Main challenger', photo: _rahul),
      (
        party: 'SAD',
        role: 'Regional force',
        photo: '$_commons/4/4e/Sukhbir_Singh_Badal_%28cropped%29.jpg',
      ),
    ],
    others: [
      (party: 'BJP', role: 'Allied with SAD', photo: null),
      (party: 'BSP', role: 'One seat in 2022', photo: null),
      (party: 'Others', role: 'WPD, SAD(A) and more', photo: null),
    ],
    points: [
      'AAP seeks a second straight term.',
      'Congress looks to recover from its 2022 loss.',
      'SAD and BJP are allies again.',
      'Drugs, jobs and law and order lead voter concerns.',
    ],
  ),
  // Uttarakhand
  '6aa7a8dee729634f9fcb6d11': ElectionLandscape(
    about:
        'The hill state returns to the ballot, with BJP and Congress again '
        'the two main rivals for its 70 seats.',
    leaders: [
      (
        party: 'BJP',
        role: 'Ruling party',
        photo: '$_people/pushkar-singh-dhami.jpg',
      ),
      (party: 'Congress', role: 'Main challenger', photo: _rahul),
      (party: 'BSP', role: 'Two seats in 2022', photo: '$_people/mayawati.jpg'),
    ],
    others: [
      (party: 'AAP', role: 'Contesting all 70 seats', photo: null),
      (party: 'UKD', role: 'Regional party', photo: null),
      (party: 'Others', role: 'AIMIM and more', photo: null),
    ],
    points: [
      'BJP aims for a third straight term.',
      'Congress looks to overturn its 2022 defeat.',
      'AAP and UKD hope to widen the contest.',
      'Jobs, inflation and services lead voter concerns.',
    ],
  ),
  // Manipur
  '6ad4fdab5e10090d3c6db8ae': ElectionLandscape(
    about:
        'Manipur chooses a new Assembly, with peace and the return of '
        'displaced families at the centre of the vote.',
    leaders: [
      (
        party: 'BJP',
        role: 'Ruling party',
        photo:
            '$_commons/thumb/f/fc/YumnamKhemchandSingh_%28cropped%29.webp/500px-YumnamKhemchandSingh_%28cropped%29.webp',
      ),
      (
        party: 'Congress',
        role: 'Main challenger',
        photo:
            '$_commons/thumb/4/42/Okram_Ibobi_Singh_Official.jpg/500px-Okram_Ibobi_Singh_Official.jpg',
      ),
      (
        party: 'NPP',
        role: 'Seven seats in 2022',
        photo:
            '$_commons/thumb/0/04/Conrad_Sangma_%28cropped%29.jpg/500px-Conrad_Sangma_%28cropped%29.jpg',
      ),
    ],
    others: [
      (party: 'NPF', role: 'Five seats in 2022', photo: null),
      (party: 'KPA', role: 'Two seats in 2022', photo: null),
      (party: 'Others', role: 'JD(U), PRP and CPI', photo: null),
    ],
    points: [
      'BJP aims to retain power for a third term.',
      'Congress seeks a return after a decade out of power.',
      'Peace and rehabilitation are the central issues.',
      'Hill and valley seats can vote on different concerns.',
    ],
  ),
  // Goa
  '6a9ffc57066dccc65fc97baf': ElectionLandscape(
    about:
        'India’s smallest state by area picks its next government, where 21 of 40 '
        'seats decide who governs.',
    leaders: [
      (party: 'BJP', role: 'Ruling party', photo: '$_people/pramod-sawant.jpg'),
      (party: 'Congress', role: 'Main challenger', photo: _rahul),
      (
        party: 'AAP',
        role: 'Key player',
        photo: '$_commons/8/81/Arvind_Kejriwal_2022_Official_Portrait.jpg',
      ),
    ],
    others: [
      (party: 'MGP', role: 'BJP ally', photo: null),
      (party: 'GFP', role: 'Regional party', photo: null),
      (party: 'Others', role: 'RGP, AITC and more', photo: null),
    ],
    points: [
      'BJP aims to extend its run in power.',
      'Congress seeks allies for a joint challenge.',
      'AAP looks to add to its two seats of 2022.',
      'Environment, jobs and inflation lead voter concerns.',
    ],
  ),
};

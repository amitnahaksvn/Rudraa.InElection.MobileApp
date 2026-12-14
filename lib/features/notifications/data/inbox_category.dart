import 'notification_inbox.dart';

/// A subject the inbox can be narrowed to. The server files every story under
/// "News", so the subjects are read from the story's own tags and headline.
enum InboxCategory {
  elections,
  politics,
  parliament,
  policy,
  courts,
  economy,
  world,
  defence,
  sports,
  technology,
}

/// What gives each subject away: [words] as whole words of the English headline
/// or the storyline's name, [tags] as parts of a tag, which the server writes
/// run together ("upelection2027").
const Map<InboxCategory, ({String words, List<String> tags})> _signs = {
  InboxCategory.elections: (
    words:
        r'elections?|bypolls?|polls?|polling|voters?|electoral|ballot|'
        r'candidates?|seat[- ]sharing|alliance|manifesto',
    tags: ['election', 'bypoll', 'electoral', 'voter'],
  ),
  InboxCategory.politics: (
    words:
        r'BJP|Congress|Samajwadi|AAP|TMC|DMK|opposition|chief minister|CM|'
        r'MLAs?|MPs?|party|ministers?',
    tags: [
      'bjp',
      'congress',
      'samajwadi',
      'modi',
      'amitshah',
      'rahulgandhi',
      'yadav',
      'adityanath',
      'politics',
    ],
  ),
  InboxCategory.parliament: (
    words:
        r'Parliament|Lok Sabha|Rajya Sabha|assembly session|bill|'
        r'delimitation',
    tags: ['parliament', 'loksabha', 'rajyasabha', 'bill', 'delimitation'],
  ),
  InboxCategory.policy: (
    words:
        r'policy|scheme|yojana|cabinet|mandate[sd]?|guidelines?|reforms?|'
        r'reservation|civil code|rules?|ban',
    tags: ['scheme', 'yojana', 'policy', 'reservation', 'civilcode'],
  ),
  InboxCategory.courts: (
    words: r'courts?|verdict|judge|CJI|bail|petition|tribunal',
    tags: ['court', 'verdict', 'judiciary'],
  ),
  InboxCategory.economy: (
    words:
        r'GDP|econom\w+|inflation|RBI|trade|tariffs?|markets?|budget|rupee|'
        r'tax(es)?|GST|invest\w*|growth|exports?|jobs|FDI|CEPA',
    tags: [
      'econom',
      'inflation',
      'trade',
      'tariff',
      'gdp',
      'budget',
      'rbi',
      'growth',
      'cepa',
    ],
  ),
  InboxCategory.world: (
    words:
        r'Trump|US|China|Chinese|Russia|Putin|Israel\w*|Iran|Pakistan|Canada|'
        r'Carney|G20|BRICS|UN|global|foreign|Ukraine|Gaza',
    tags: [
      'trump',
      'china',
      'russia',
      'putin',
      'israel',
      'canada',
      'pakistan',
      'g20',
      'xijinping',
      'global',
    ],
  ),
  InboxCategory.defence: (
    words:
        r'defen[cs]e|army|navy|air force|military|drones?|missiles?|troops|'
        r'terror\w*|soldiers?',
    tags: ['defence', 'defense', 'army', 'navy', 'military', 'terror', 'drone'],
  ),
  InboxCategory.sports: (
    words:
        r'cricket|IPL|BCCI|ODI|T20I?|wickets?|innings|tournament|medals?|'
        r'olympics?|football|hockey|Asia Cup|World Cup',
    tags: ['cricket', 'ipl', 'bcci', 'kohli', 'indvs', 'olympic', 'hockey'],
  ),
  InboxCategory.technology: (
    words:
        r'AI|tech\w*|Microsoft|Google|ISRO|satellite|cyber\w*|digital|'
        r'software|semiconductor|battery|batteries|EV',
    tags: ['microsoft', 'google', 'isro', 'tech', 'cyber', 'digital', 'space'],
  ),
};

final Map<InboxCategory, RegExp> _words = {
  for (final e in _signs.entries)
    // Capitals matter for the short names: "US" is a country, "us" is not.
    e.key: RegExp('\\b(?:${e.value.words})\\b'),
};

final Map<InboxCategory, RegExp> _anyCase = {
  for (final e in _signs.entries)
    e.key: RegExp(
      '\\b(?:${e.value.words.split('|').where((w) => w == w.toLowerCase()).join('|')})\\b',
      caseSensitive: false,
    ),
};

/// The subjects [item] belongs to; a story can have several, or none. A summary
/// covers them all, so it is filed under none of them.
Set<InboxCategory> inboxCategories(InboxItem item) {
  if (item.kind == InboxKind.summary) return const {};
  final article = item.article;
  final text = [
    item.title,
    ?article?.incidentName,
    ?item.storyName,
  ].join(' \n ');
  final tags = [
    for (final tag in article?.tags ?? const <String>[]) tag.toLowerCase(),
  ];
  return {
    for (final e in _signs.entries)
      if (_words[e.key]!.hasMatch(text) ||
          _anyCase[e.key]!.hasMatch(text) ||
          tags.any((t) => e.value.tags.any(t.contains)))
        e.key,
  };
}

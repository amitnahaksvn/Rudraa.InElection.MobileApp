part of 'pulse_template.dart';

/// The one template for every topic under Sports: Teams, Fixtures and Key
/// Highlights.
class SportsTemplate extends PulseTemplate {
  const SportsTemplate({
    super.key,
    required super.event,
    required super.dates,
    required super.news,
    super.onRetry,
    required super.onOpen,
    required super.onSeeAll,
  });

  @override
  State<SportsTemplate> createState() => _SportsTemplateState();
}

class _SportsTemplateState extends _PulseTemplateState<SportsTemplate> {
  @override
  ({String label, IconData icon}) get _badge =>
      (label: _text('chip') ?? tr('SPORTS'), icon: Icons.emoji_events_rounded);

  @override
  List<_Row> _fallbackTiles() {
    final teams = _list('participants').length;
    return [
      if (teams > 0)
        (
          icon: Icons.groups_rounded,
          title: '$teams',
          sub: tr('Teams'),
          image: null,
        ),
      (
        icon: Icons.sports_cricket_rounded,
        title: tr('T20'),
        sub: tr('Format'),
        image: null,
      ),
      (
        icon: Icons.calendar_month_rounded,
        title: tr('Fixtures'),
        sub: tr('Awaited'),
        image: null,
      ),
    ];
  }

  @override
  (IconData, String, int) get _onward =>
      (Icons.calendar_month_rounded, tr('Fixtures'), 2);

  @override
  String get _highlightsTitle => tr('Season Highlights');

  @override
  String get _thirdTab => tr('Results');

  @override
  String get _momentsTitle => tr('Season Milestones');

  @override
  Widget _page2(List<NewsArticle> news, SessionInfo session) =>
      _teamsPage(news);

  @override
  Widget _page3(List<NewsArticle> news, SessionInfo session) =>
      _fixturesPage(news);

  @override
  Widget _page4(List<NewsArticle> news, SessionInfo session) =>
      _sportsHighlightsPage(news);

  List<String> get _teamNames {
    final names = [
      for (final p in _list('participants'))
        if ('${p['name'] ?? ''}'.isNotEmpty) '${p['name']}',
    ];
    if (names.isNotEmpty) return names;
    if (event.name.toUpperCase().contains('IPL')) {
      return const [
        'CSK',
        'MI',
        'RCB',
        'KKR',
        'DC',
        'RR',
        'SRH',
        'PBKS',
        'GT',
        'LSG',
      ];
    }
    return const [];
  }

  Widget _teamsPage(List<NewsArticle> news) {
    final teams = _teamNames;
    const colours = [
      Color(0xFFF5C518),
      Color(0xFF2E7CD6),
      Color(0xFFD61F2C),
      Color(0xFF7B4FA6),
      Color(0xFF2E5FA3),
      Color(0xFFE56AA1),
      Color(0xFFF07D1A),
      Color(0xFFC8102E),
      Color(0xFF9AA5B1),
      Color(0xFF19B3A6),
    ];
    return _page(
      title: tr('Teams'),
      subtitle: teams.isEmpty
          ? tr('Teams will be listed once they are confirmed.')
          : trf('The {n} franchises set for {name}.', {
              'n': '${teams.length}',
              'name': event.name,
            }),
      children: [
        Expanded(
          child: teams.isEmpty
              ? _rows([
                  (
                    icon: Icons.groups_rounded,
                    title: tr('Teams awaited'),
                    sub: tr('The line-up will be published by the organisers.'),
                    image: null,
                  ),
                ])
              : GridView.count(
                  crossAxisCount: 5,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 0.72,
                  physics: const NeverScrollableScrollPhysics(),
                  children: [
                    for (final (i, team) in teams.take(15).indexed)
                      Container(
                        decoration: _box(),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.shield_rounded,
                              color: colours[i % colours.length],
                              size: 34,
                            ),
                            const SizedBox(height: 7),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                ),
                                child: Text(
                                  team,
                                  style: _sans(14, weight: FontWeight.w800),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
        ),
        const SizedBox(height: 14),
        _section(tr('Team News'), onSeeAll: widget.onSeeAll),
        SizedBox(height: _storyH, child: _storyCard(news, null, 1)),
      ],
    );
  }

  Widget _fixturesPage(List<NewsArticle> news) {
    final tab = _tabAt[2] ?? 0;
    final agenda = [
      for (final a in _agendaRows())
        if (!_past(a.sub)) a,
    ];
    final rows = agenda.isNotEmpty
        ? agenda.take(3).toList()
        : <_Row>[
            (
              icon: Icons.calendar_month_rounded,
              title: tr('Fixtures awaited'),
              sub: tr('They will be listed once announced.'),
              image: null,
            ),
          ];
    return _page(
      title: tr('Fixtures'),
      subtitle: trf('Match schedules for {name} will be announced soon.', {
        'name': event.name,
      }),
      children: [
        _tabs(2, [tr('Upcoming'), tr('Results')]),
        const SizedBox(height: 12),
        Expanded(
          flex: 3,
          child: tab == 1
              ? _slots([
                  (
                    icon: Icons.emoji_events_rounded,
                    title: tr('No results yet'),
                    sub: tr('Results will appear once matches begin.'),
                    image: null,
                  ),
                ])
              : _slots(rows, onTap: () => _go(4)),
        ),
        const SizedBox(height: 12),
        Container(
          decoration: _box(),
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              const Icon(Icons.info_outline_rounded, color: _cyan, size: 24),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  tr(
                    'Full schedule is not yet confirmed and will be published by the organisers.',
                  ),
                  style: _sans(13, color: _soft),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _section(tr('Related Coverage'), onSeeAll: widget.onSeeAll),
        SizedBox(height: _storyH, child: _storyCard(news, null, 2)),
      ],
    );
  }

  Widget _sportsHighlightsPage(List<NewsArticle> news) {
    final points = _strings('outcomes').isNotEmpty
        ? _strings('outcomes')
        : _momentTexts(news);
    return _page(
      title: tr('Key Highlights'),
      subtitle: trf(
        'Squads, standings and the big talking points for {name}.',
        {'name': event.name},
      ),
      children: [
        SizedBox(
          height: _compact ? 150 : 182,
          child: Column(
            children: [
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _row((
                        icon: Icons.groups_rounded,
                        title: tr('Squads'),
                        sub: tr('Team line-ups and key updates.'),
                        image: null,
                      ), onTap: () => _go(1)),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _row((
                        icon: Icons.star_rounded,
                        title: tr('Player Watch'),
                        sub: tr('Players to follow this season.'),
                        image: null,
                      ), onTap: () => _go(4)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: _row((
                  icon: Icons.emoji_events_rounded,
                  title: tr('Standings'),
                  sub: tr('Will be updated once matches begin.'),
                  image: null,
                ), onTap: () => _go(2)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Expanded(child: _checkBox(tr('Key Points'), points)),
        const SizedBox(height: 14),
        _section(tr('Related Coverage'), onSeeAll: widget.onSeeAll),
        SizedBox(height: _storyH, child: _storyCard(news, null, 3)),
      ],
    );
  }
}

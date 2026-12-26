part of 'pulse_template.dart';

/// The one template for every topic under Festivals: The Significance, Important
/// Dates and Visitor Information.
class FestivalsTemplate extends PulseTemplate {
  const FestivalsTemplate({
    super.key,
    required super.event,
    required super.dates,
    required super.news,
    super.onRetry,
    required super.onOpen,
    required super.onSeeAll,
  });

  @override
  State<FestivalsTemplate> createState() => _FestivalsTemplateState();
}

class _FestivalsTemplateState extends _PulseTemplateState<FestivalsTemplate> {
  @override
  ({String label, IconData icon}) get _badge => (
    label: _text('chip') ?? tr('Festival'),
    icon: Icons.temple_hindu_rounded,
  );

  @override
  List<_Row> _fallbackTiles() => [
    for (final f in _focusRows()) f,
    (
      icon: Icons.groups_rounded,
      title: tr('Pilgrimage'),
      sub: null,
      image: null,
    ),
    (icon: Icons.waves_rounded, title: tr('Tradition'), sub: null, image: null),
    (
      icon: Icons.calendar_month_rounded,
      title: tr('Dates'),
      sub: tr('Awaited'),
      image: null,
    ),
  ];

  @override
  (IconData, String, int) get _onward =>
      (Icons.calendar_month_rounded, tr('Important Dates'), 2);

  @override
  String get _highlightsTitle => tr('Festival Highlights');

  @override
  String get _thirdTab => tr('Preparations');

  @override
  String get _momentsTitle => tr('Key Preparation Milestones');

  @override
  Widget _page2(List<NewsArticle> news, SessionInfo session) =>
      _significancePage(news);

  @override
  Widget _page3(List<NewsArticle> news, SessionInfo session) =>
      _importantDatesPage(news);

  @override
  Widget _page4(List<NewsArticle> news, SessionInfo session) =>
      _visitorPage(news);

  Widget _significancePage(List<NewsArticle> news) {
    final why = _text('why') ?? _about;
    final didYouKnow = _text('didYouKnow');
    return _page(
      title: tr('The Significance'),
      subtitle: trf(
        'The spiritual, cultural and historical importance of {name}.',
        {'name': event.name},
      ),
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(15),
          child: _photo(_image, height: 176),
        ),
        const SizedBox(height: 14),
        _section(
          _venue.isEmpty
              ? tr('Why it matters')
              : trf('Why {place}?', {'place': _venue.split(',').first}),
        ),
        Text(
          why.isEmpty
              ? tr('A gathering of deep cultural and spiritual significance.')
              : why,
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: _sans(14, color: _soft, height: 1.45),
        ),
        const SizedBox(height: 14),
        _section(tr('Traditions')),
        Text(
          tr(
            'Sacred rituals, prayers, discourses and centuries-old religious traditions.',
          ),
          maxLines: 3,
          style: _sans(14, color: _soft, height: 1.45),
        ),
        const SizedBox(height: 14),
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              color: _cardHi,
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: _cyan),
            ),
            padding: const EdgeInsets.all(15),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.lightbulb_rounded,
                            color: _cyan,
                            size: 19,
                          ),
                          const SizedBox(width: 7),
                          Text(
                            tr('Did You Know?'),
                            style: _sans(15, weight: FontWeight.w800),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        didYouKnow ??
                            tr(
                              'This gathering returns in a cycle held roughly once every 12 years.',
                            ),
                        maxLines: 4,
                        overflow: TextOverflow.ellipsis,
                        style: _sans(13, color: _soft, height: 1.4),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.public_rounded, color: _edge, size: 72),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _importantDatesPage(List<NewsArticle> news) {
    final agenda = _agendaRows();
    final phases = agenda.isNotEmpty
        ? [
            for (final a in agenda.take(3))
              (Icons.calendar_month_rounded, a.title, a.sub ?? tr('Awaited')),
          ]
        : [
            (
              Icons.calendar_month_rounded,
              tr('Opening'),
              tr('Ceremonial commencement of the Mela.'),
            ),
            (
              Icons.waves_rounded,
              tr('Main bathing days'),
              tr('Key Shahi Snan (sacred bathing) days.'),
            ),
            (
              Icons.flag_rounded,
              tr('Conclusion'),
              tr('Formal closing of the Mela.'),
            ),
          ];
    return _page(
      title: tr('Important Dates'),
      subtitle: trf('Key phases of {name}. Dates are Awaited.', {
        'name': event.name,
      }),
      children: [
        Expanded(
          child: Column(
            children: [
              for (final (i, phase) in phases.indexed)
                Expanded(
                  child: IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Column(
                          children: [
                            Container(
                              width: 12,
                              height: 12,
                              margin: const EdgeInsets.only(top: 20),
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                color: _cyan,
                              ),
                            ),
                            if (i < phases.length - 1)
                              Expanded(
                                child: Container(width: 2, color: _cyan),
                              ),
                          ],
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Container(
                            decoration: _box(),
                            margin: EdgeInsets.only(
                              bottom: i < phases.length - 1 ? 10 : 0,
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 15,
                              vertical: 12,
                            ),
                            child: Row(
                              children: [
                                Icon(phase.$1, color: _cyan, size: 27),
                                const SizedBox(width: 13),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        phase.$2,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: _sans(
                                          16,
                                          weight: FontWeight.w800,
                                        ),
                                      ),
                                      Text(
                                        phase.$3,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: _sans(12.5, color: _soft),
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(color: _cyan),
                                  ),
                                  child: Text(
                                    agenda.isEmpty
                                        ? tr('Awaited')
                                        : (widget.dates.isEmpty
                                              ? tr('Awaited')
                                              : widget.dates),
                                    style: _sans(
                                      11,
                                      color: _cyan,
                                      weight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _section(tr('Preparations Update'), onSeeAll: widget.onSeeAll),
        SizedBox(height: _storyH, child: _storyCard(news, null, 1)),
      ],
    );
  }

  Widget _visitorPage(List<NewsArticle> news) {
    final guidance = _text('learnMoreUrl');
    return _page(
      title: tr('Visitor Information'),
      subtitle: tr('Useful guidance for pilgrims and visitors.'),
      children: [
        Expanded(
          flex: 3,
          child: _rows([
            (
              icon: Icons.train_rounded,
              title: tr('Travel'),
              sub: tr('How to reach by road, rail and air.'),
              image: null,
            ),
            (
              icon: Icons.shield_rounded,
              title: tr('Official advisories'),
              sub: tr('Updates and safety guidance from authorities.'),
              image: null,
            ),
            (
              icon: Icons.accessible_rounded,
              title: tr('Accessibility & facilities'),
              sub: tr(
                'Information on facilities, crowd management and assistance.',
              ),
              image: null,
            ),
          ], onTap: () => _go(4)),
        ),
        const SizedBox(height: 12),
        InkWell(
          onTap: guidance == null ? () => _go(4) : () => _openUrl(guidance),
          borderRadius: BorderRadius.circular(15),
          child: Container(
            decoration: BoxDecoration(
              color: _cardHi,
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: _cyan),
            ),
            padding: const EdgeInsets.all(15),
            child: Row(
              children: [
                const Icon(Icons.link_rounded, color: _cyan, size: 27),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tr('Official guidance'),
                        style: _sans(15.5, weight: FontWeight.w800),
                      ),
                      Text(
                        tr('Visit the official portal for information.'),
                        style: _sans(12.5, color: _soft),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.open_in_new_rounded, color: _cyan, size: 20),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        _section(tr('Related news'), onSeeAll: widget.onSeeAll),
        SizedBox(height: _storyH, child: _storyCard(news, null, 2)),
      ],
    );
  }
}

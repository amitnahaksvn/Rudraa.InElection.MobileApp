part of 'pulse_template.dart';

/// The one template for every topic under Conflicts: Background, Human Impact and
/// Diplomacy & Outlook.
class ConflictsTemplate extends PulseTemplate {
  const ConflictsTemplate({
    super.key,
    required super.event,
    required super.dates,
    required super.news,
    super.onRetry,
    required super.onOpen,
    required super.onSeeAll,
  });

  @override
  State<ConflictsTemplate> createState() => _ConflictsTemplateState();
}

class _ConflictsTemplateState extends _PulseTemplateState<ConflictsTemplate> {
  @override
  ({String label, IconData icon}) get _badge =>
      (label: _text('chip') ?? tr('Conflict'), icon: Icons.public_rounded);

  @override
  List<_Row> _fallbackTiles() => [
    (
      icon: Icons.groups_rounded,
      title: tr('Civilian'),
      sub: tr('Impacts'),
      image: null,
    ),
    (
      icon: Icons.handshake_rounded,
      title: tr('Diplomacy'),
      sub: tr('Highlights'),
      image: null,
    ),
    (
      icon: Icons.public_rounded,
      title: tr('Global'),
      sub: tr('Response'),
      image: null,
    ),
  ];

  @override
  (IconData, String, int) get _onward =>
      (Icons.newspaper_rounded, tr('Latest Developments'), 4);

  @override
  String get _highlightsTitle => tr('At a Glance');

  @override
  String get _thirdTab => tr('Diplomacy');

  @override
  String get _momentsTitle => tr('Key Developments');

  @override
  Widget _page2(List<NewsArticle> news, SessionInfo session) =>
      _backgroundPage(news);

  @override
  Widget _page3(List<NewsArticle> news, SessionInfo session) =>
      _humanImpactPage(news);

  @override
  Widget _page4(List<NewsArticle> news, SessionInfo session) =>
      _diplomacyPage(news);

  Widget _humanImpactPage(List<NewsArticle> news) {
    final rows = <_Row>[
      (
        icon: Icons.groups_rounded,
        title: tr('Displacement'),
        sub: tr('Many people have been forced to leave their homes.'),
        image: null,
      ),
      (
        icon: Icons.medical_services_rounded,
        title: tr('Essential Services'),
        sub: tr('Ongoing pressure on housing, healthcare and daily services.'),
        image: null,
      ),
      (
        icon: Icons.inventory_2_rounded,
        title: tr('Aid Access'),
        sub: tr(
          'Humanitarian support is reaching affected communities, with ongoing needs.',
        ),
        image: null,
      ),
    ];
    return _page(
      title: tr('Human Impact'),
      subtitle: tr('The people and communities most affected by the conflict.'),
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(15),
          child: _photo(
            news.isNotEmpty ? news.first.cardImageUrl ?? _image : _image,
            height: _compact ? 118 : 156,
          ),
        ),
        const SizedBox(height: 12),
        Expanded(child: _rows(rows, onTap: () => _go(4))),
        const SizedBox(height: 14),
        _section(tr('Related News'), onSeeAll: widget.onSeeAll),
        SizedBox(height: _storyH, child: _storyCard(news, null, 2)),
      ],
    );
  }

  Widget _diplomacyPage(List<NewsArticle> news) {
    final rows = <_Row>[
      (
        icon: Icons.forum_rounded,
        title: tr('Negotiations'),
        sub: tr('Ongoing diplomatic discussions aimed at reducing tensions.'),
        image: null,
      ),
      (
        icon: Icons.public_rounded,
        title: tr('International Response'),
        sub: tr(
          'A broad global response, including diplomatic, economic and humanitarian efforts.',
        ),
        image: null,
      ),
      (
        icon: Icons.volunteer_activism_rounded,
        title: tr('Humanitarian Efforts'),
        sub: tr(
          'Continued support for affected people through aid, services and international coordination.',
        ),
        image: null,
      ),
      (
        icon: Icons.help_outline_rounded,
        title: tr('Unresolved Questions'),
        sub: tr(
          'Key issues remain, including conditions for a durable and lasting resolution.',
        ),
        image: null,
      ),
    ];
    return _page(
      title: tr('Diplomacy & Outlook'),
      subtitle: tr(
        'International efforts, current focus and key questions ahead.',
      ),
      children: [
        Expanded(flex: 4, child: _rows(rows, onTap: () => _go(4))),
        const SizedBox(height: 12),
        Container(
          decoration: BoxDecoration(
            color: _cardHi,
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: _cyan),
          ),
          padding: const EdgeInsets.all(15),
          child: Row(
            children: [
              const Icon(Icons.notifications_rounded, color: _cyan, size: 28),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tr('Follow Verified Updates'),
                      style: _sans(15.5, weight: FontWeight.w800),
                    ),
                    Text(
                      tr(
                        'Stay informed with trusted, verified coverage on diplomacy, humanitarian efforts and key developments.',
                      ),
                      maxLines: 3,
                      style: _sans(12.5, color: _soft),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

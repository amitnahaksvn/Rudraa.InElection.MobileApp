part of 'pulse_template.dart';

/// The one template for every topic under Diplomacy, a visit and a trade deal
/// alike: Background, Key Points and Outcomes & Impact.
class DiplomacyTemplate extends PulseTemplate {
  const DiplomacyTemplate({
    super.key,
    required super.event,
    required super.dates,
    required super.news,
    super.onRetry,
    required super.onOpen,
    required super.onSeeAll,
  });

  @override
  State<DiplomacyTemplate> createState() => _DiplomacyTemplateState();
}

class _DiplomacyTemplateState extends _PulseTemplateState<DiplomacyTemplate> {
  @override
  ({String label, IconData icon}) get _badge => (
    label: _text('chip') ?? _text('category') ?? tr('Briefing'),
    icon: Icons.handshake_rounded,
  );

  @override
  List<_Row> _fallbackTiles() => [
    for (final f in _focusRows()) f,
    (
      icon: Icons.savings_rounded,
      title: tr('Trade'),
      sub: tr('dialogue'),
      image: null,
    ),
    (icon: Icons.groups_rounded, title: tr('Meetings'), sub: null, image: null),
  ];

  @override
  (IconData, String, int) get _onward =>
      (Icons.history_rounded, tr('Background'), 1);

  @override
  String get _highlightsTitle => tr('At a Glance');

  @override
  Widget _page2(List<NewsArticle> news, SessionInfo session) =>
      _backgroundPage(news);

  @override
  Widget _page3(List<NewsArticle> news, SessionInfo session) =>
      _keyPointsPage(news);

  @override
  Widget _page4(List<NewsArticle> news, SessionInfo session) =>
      _outcomesPage(news);

  Widget _keyPointsPage(List<NewsArticle> news) {
    final points = _strings('outcomes').isNotEmpty
        ? _strings('outcomes')
        : _momentTexts(news);
    return _page(
      title: tr('Key Points'),
      subtitle: trf('The main points of {name}.', {'name': event.name}),
      children: [
        Expanded(
          flex: 2,
          child: _checkBox(
            tr('Key Points'),
            points.isEmpty ? [_about] : points,
          ),
        ),
        const SizedBox(height: 14),
        _section(tr('Related News'), onSeeAll: widget.onSeeAll),
        SizedBox(height: _storyH, child: _storyCard(news, null, 1)),
        const SizedBox(height: 10),
        SizedBox(height: _storyH, child: _storyCard(news, null, 2)),
      ],
    );
  }
}

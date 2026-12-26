part of 'pulse_template.dart';

/// The one template for every topic under Government (a parliament session, the
/// Budget, the census): Agenda, Key Issues and Decisions & Progress.
class GovernmentTemplate extends PulseTemplate {
  const GovernmentTemplate({
    super.key,
    required super.event,
    required super.dates,
    required super.news,
    super.onRetry,
    required super.onOpen,
    required super.onSeeAll,
  });

  @override
  State<GovernmentTemplate> createState() => _GovernmentTemplateState();
}

class _GovernmentTemplateState extends _PulseTemplateState<GovernmentTemplate> {
  @override
  ({String label, IconData icon}) get _badge => (
    label: _text('chip') ?? _text('category') ?? tr('BRIEFING'),
    icon: Icons.account_balance_rounded,
  );

  @override
  List<_Row> _fallbackTiles() => _focusRows();

  @override
  (IconData, String, int) get _onward =>
      (Icons.calendar_month_rounded, tr('Key Dates'), 1);

  @override
  String get _highlightsTitle => tr('At a Glance');

  @override
  Widget _page2(List<NewsArticle> news, SessionInfo session) =>
      _agendaPage(news, session);

  @override
  Widget _page3(List<NewsArticle> news, SessionInfo session) =>
      _keyIssuesPage(news, session);

  @override
  Widget _page4(List<NewsArticle> news, SessionInfo session) =>
      _decisionsPage(news, session);

  // The words here suit a parliament session, the Budget and the census
  // alike; what is particular to one comes only from its record.

  /// How many rows one screen holds.
  int get _fits => _compact ? 3 : 4;

  /// What has already happened, newest first. A moment still to come is in
  /// the Agenda.
  List<({String date, String text})> _done(List<NewsArticle> news) {
    final today = DateTime.now();
    return [
      for (final m in pulseMoments(event, news, limit: null).list)
        if (!(_day(m.date)?.isAfter(today) ?? false)) m,
    ];
  }

  Widget _agendaPage(List<NewsArticle> news, SessionInfo session) {
    final dates = <_Row>[
      for (final a in _nextDates(session.bills.isEmpty ? _fits : 3))
        (icon: a.icon, title: a.sub ?? '', sub: a.title, image: null),
    ];
    final bills = <_Row>[
      for (final b in session.bills)
        (
          icon: Icons.description_rounded,
          title: b.name,
          sub: b.status,
          image: null,
        ),
    ];
    return _page(
      title: tr('Agenda'),
      subtitle: trf('What is scheduled for {name}.', {'name': event.name}),
      children: [
        _section(tr('Key Dates')),
        Expanded(
          flex: 3,
          child: _slots(
            dates.isEmpty
                ? [
                    (
                      icon: Icons.calendar_month_rounded,
                      title: tr('Dates awaited'),
                      sub: tr('They will be listed once announced.'),
                      image: null,
                    ),
                  ]
                : dates,
            onTap: () => _go(4),
          ),
        ),
        if (bills.isNotEmpty) ...[
          const SizedBox(height: 14),
          _section(tr('Bills')),
          Expanded(flex: 2, child: _slots(bills.take(2).toList(), slots: 2)),
        ],
        const SizedBox(height: 12),
        SizedBox(height: _storyH, child: _storyCard(news, null, 1)),
      ],
    );
  }

  Widget _keyIssuesPage(List<NewsArticle> news, SessionInfo session) {
    final issues = <_Row>[
      for (final h in session.highlights)
        (
          icon: Icons.description_rounded,
          title: h.title,
          sub: h.detail,
          image: null,
        ),
      if (session.highlights.isEmpty) ..._focusRows(),
    ];
    return _page(
      title: tr('Key Issues'),
      subtitle: trf('The main subjects in focus in {name}.', {
        'name': event.name,
      }),
      children: [
        Expanded(
          flex: 3,
          child: _slots(
            issues.isEmpty
                ? [
                    (
                      icon: Icons.track_changes_rounded,
                      title: tr('Issues awaited'),
                      sub: tr('They will be listed once confirmed.'),
                      image: null,
                    ),
                  ]
                : issues.take(_fits).toList(),
            onTap: () => _go(4),
          ),
        ),
        if (session.watch.isNotEmpty) ...[
          const SizedBox(height: 14),
          Expanded(
            flex: 2,
            child: _checkBox(tr('What to Watch'), session.watch),
          ),
        ],
        const SizedBox(height: 14),
        _section(tr('Related News'), onSeeAll: widget.onSeeAll),
        SizedBox(height: _storyH, child: _storyCard(news, null, 2)),
      ],
    );
  }

  Widget _decisionsPage(List<NewsArticle> news, SessionInfo session) {
    final done = _done(news);
    final docsUrl =
        session.scheduleUrl ?? session.watchUrl ?? _text('learnMoreUrl');
    return _page(
      title: tr('Decisions & Progress'),
      subtitle: trf('What has happened so far in {name}.', {
        'name': event.name,
      }),
      children: [
        Expanded(
          child: _slots(
            done.isEmpty
                ? [
                    (
                      icon: Icons.schedule_rounded,
                      title: tr('No decisions yet'),
                      sub: tr(
                        'Updates will appear here as they are confirmed.',
                      ),
                      image: null,
                    ),
                  ]
                : [
                    for (final m in done.take(_compact ? 3 : 4))
                      (
                        icon: Icons.check_circle_rounded,
                        title: m.date,
                        sub: m.text,
                        image: null,
                      ),
                  ],
            onTap: () => _go(4),
          ),
        ),
        if (docsUrl != null) ...[
          const SizedBox(height: 12),
          SizedBox(
            height: _storyH,
            child: _row((
              icon: Icons.folder_open_rounded,
              title: tr('Official Documents'),
              sub: tr('Open the official page.'),
              image: null,
            ), onTap: () => _openUrl(docsUrl)),
          ),
        ],
        const SizedBox(height: 12),
        SizedBox(height: _storyH, child: _storyCard(news, null, 3)),
      ],
    );
  }
}

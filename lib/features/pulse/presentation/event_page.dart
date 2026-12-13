import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../news/domain/entities/news_article.dart';
import '../../news/presentation/pages/story_pager_page.dart';
import '../../news/presentation/widgets/story_timeline_sheet.dart';
import '../data/pulse_event.dart';
import 'pulse_parts.dart';
import 'summit_view.dart';
import '../../../core/localization/app_localizations.dart';

// The page of one major event: its hero, key highlights, agenda, key
// participants and latest developments. It is one page, drawn to a design 850
// wide and scaled to the phone's screen, in the same parts as the summit.
//
// What it shows comes from the event record and its `details` object. Nothing
// stands in for what is missing: a section the record has nothing for is left
// out.
//   venue         where it happens
//   heroImage     the picture over the hero (else the event's own image)
//   highlights    [{icon, value, label}]   icon: people, globe, leaf,
//                 handshake, flag, calendar, trophy, star, institution
//   focus         [{icon, label}]
//   agenda        [{date, text}]   the dates, timeline or fixtures
//   moments       [{date, text}]   what has happened, where there is no agenda
//   participants  [{name, flag}]   flag is the country's flag emoji; sports
//                 teams have no flag
//   moreParticipants  how many more are not shown
//   hidden        ids of stories tagged to the event that are not about it
//
// The templates ([EventLayout]) differ in which of these they show, in what
// order and under what heading.

/// summit: a summit, drawn by [SummitView]. tour: a visit, or a type with no
/// template of its own. briefing: a government calendar (a parliament
/// session, the Budget, the census). conflict: a war. festival: a pilgrimage
/// or gathering. sports: a tournament.
enum EventLayout { summit, tour, briefing, conflict, festival, sports }

/// Which template a type uses.
EventLayout eventLayout(String? type) => switch (type) {
  'Summit' => EventLayout.summit,
  'ParliamentSession' || 'UnionBudget' || 'Briefing' => EventLayout.briefing,
  'Conflict' => EventLayout.conflict,
  'Festival' => EventLayout.festival,
  'Sports' => EventLayout.sports,
  _ => EventLayout.tour,
};

const _design = 850.0;

const _icons = <String, IconData>{
  'growth': Icons.bar_chart_rounded,
  'coins': Icons.savings_rounded,
  'infra': Icons.engineering_rounded,
  'target': Icons.track_changes_rounded,
  'doc': Icons.description_rounded,
  'people': Icons.groups_rounded,
  'globe': Icons.public_rounded,
  'leaf': Icons.eco_rounded,
  'handshake': Icons.handshake_rounded,
  'institution': Icons.account_balance_rounded,
  'flag': Icons.flag_rounded,
  'calendar': Icons.calendar_month_rounded,
  'trophy': Icons.emoji_events_rounded,
  'star': Icons.star_rounded,
};

class EventPage extends StatefulWidget {
  final PulseEvent event;

  /// The template; the event's type decides where none is given.
  final EventLayout? layout;
  const EventPage({super.key, required this.event, this.layout});

  @override
  State<EventPage> createState() => _EventPageState();
}

class _EventPageState extends State<EventPage> {
  late PulseEvent event = widget.event;

  EventLayout get _layout => widget.layout ?? eventLayout(event.type);

  Map<String, dynamic> get _d => event.details;

  /// The event's stories, without those its record says do not belong here.
  late final Future<List<NewsArticle>> _news = PulseEvent.news(event.incidentId)
      .then((stories) {
        final raw = _d['hidden'];
        final hidden = {if (raw is List) ...raw.map((id) => '$id')};
        return [
          for (final story in stories)
            if (!hidden.contains(story.id)) story,
        ];
      });

  /// A list from the record, empty where it has none.
  List<Map<String, dynamic>> _list(String key) {
    final raw = _d[key];
    return [
      if (raw is List)
        for (final e in raw)
          if (e is Map) Map<String, dynamic>.from(e),
    ];
  }

  /// How high the moments box is: it takes the room the rest of the page
  /// leaves, between these.
  double _box = _leastBox;
  static const double _leastBox = 220, _mostBox = 760;

  /// The box as it was last laid out. Its height is read from the screen, not
  /// from [_box], which may already hold the next one.
  final _boxKey = GlobalKey();

  /// The template's sections, in order; one with nothing to show is left out.
  /// Nothing here repeats the header: it already gives the name, the line under
  /// it, the dates and the place.
  List<Widget> _sections() {
    final highlights = _list('highlights').isEmpty ? null : _highlights();
    final agenda = _list('agenda').isEmpty ? null : _agendaCard();
    // What has happened. A briefing or conflict page lists what is still ahead
    // among them, so they take the place of its dates.
    final moments = _momentsBox();
    final recorded = pulseMoments(event, const []).list.isNotEmpty;
    return switch (_layout) {
      // Drawn by [SummitView], not from these sections.
      EventLayout.summit => const [],
      EventLayout.tour => [?highlights, _updates(), ?agenda, moments],
      EventLayout.briefing => [
        ?highlights,
        if (_list('focus').isNotEmpty) _focusCard(),
        _updates(),
        if (!recorded) ?agenda,
        moments,
      ],
      EventLayout.conflict => [
        ?highlights,
        _updates(),
        if (!recorded) ?agenda,
        moments,
      ],
      EventLayout.festival => [?highlights, ?agenda, _updates(), moments],
      EventLayout.sports => [
        ?highlights,
        if (_list('participants').isNotEmpty) _participants(),
        ?agenda,
        _updates(),
        moments,
      ],
    };
  }

  void _story() => showStoryTimeline(
    context,
    NewsArticle(
      id: event.incidentId,
      incidentId: event.incidentId,
      incidentName: event.name,
      title: event.name,
      summary: event.tagline ?? '',
      source: '',
      url: '',
      category: 'News',
    ),
  );

  String get _dates {
    DateTime? p(String? s) => s == null ? null : DateTime.tryParse(s);
    final a = p(event.actualStartDate);
    final b = p(event.actualEndDate);
    if (a != null && b != null && b.isAfter(a)) {
      if (a.year != b.year) {
        return '${DateFormat('MMM d, y').format(a)} – '
            '${DateFormat('MMM d, y').format(b)}';
      }
      return a.month == b.month
          ? '${DateFormat('MMM d').format(a)}–${b.day}, ${b.year}'
          : '${DateFormat('MMM d').format(a)} – '
                '${DateFormat('MMM d, y').format(b)}';
    }
    if (a != null) return DateFormat('MMM d, y').format(a);
    // An expected date is a day (2027-02-01), a month (2027-02) or words.
    final e = event.expectedDate ?? '';
    if (e.length == 10 && p(e) != null) {
      return DateFormat('MMM d, y').format(p(e)!);
    }
    final m = e.length == 7 ? p('$e-01') : null;
    return m == null ? e : DateFormat('MMM y').format(m);
  }

  /// Points per design pixel on this screen.
  double _s = 0.46;
  final _pageKey = GlobalKey();

  /// The canvas's width. While a page is up it only ever grows: a width that
  /// could go back would resize the page over and over.
  double _width = _design;
  double _aspect = 0, _room = 0;

  /// Whether the page has found its size. It is not drawn before that, so it
  /// never shows at one size and then jumps to another.
  bool _settled = false;
  int _measured = 0;

  String get _shownDates => _d['tentative'] == true
      ? trf('Tentative {dates}', {'dates': _dates})
      : _dates;

  void _open(List<NewsArticle> news, int i) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => StoryPagerPage(
        events: news,
        initialIndex: i,
        incidentId: event.incidentId,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    if (_layout == EventLayout.summit) return _summit();
    final pad = MediaQuery.viewPaddingOf(context);
    return Scaffold(
      backgroundColor: pulseGround,
      body: LayoutBuilder(
        builder: (context, room) {
          // The whole page is one design canvas, scaled to fit the screen, so
          // it never scrolls and looks the same on every phone.
          // Where even the smallest moments box does not fit, the canvas is
          // widened, so the page still fills the screen both ways.
          final aspect = room.maxWidth / room.maxHeight;
          if ((aspect - _aspect).abs() > 0.001) {
            _aspect = aspect;
            _width = _design;
          }
          final width = _width;
          _s = room.maxWidth / width;
          _room = room.maxHeight / _s;
          WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
          return NotificationListener<SizeChangedLayoutNotification>(
            // The page grows when its fonts arrive; measure again then.
            onNotification: (_) {
              WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
              return false;
            },
            child: Opacity(
              opacity: _settled ? 1 : 0,
              child: FittedBox(
                fit: BoxFit.contain,
                alignment: Alignment.topCenter,
                child: SizedBox(
                  width: width,
                  // The canvas is already sized to the screen.
                  child: MediaQuery.withNoTextScaling(
                    child: SizeChangedLayoutNotifier(
                      child: Column(
                        key: _pageKey,
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          PulseHero(
                            event: event,
                            dates: _shownDates,
                            inset: pad.top / _s,
                            scale: _s,
                          ),
                          Padding(
                            padding: EdgeInsets.fromLTRB(
                              20,
                              0,
                              20,
                              pad.bottom / _s + 10,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              spacing: 14,
                              children: _sections(),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _summit() => SummitView(
    event: event,
    dates: _shownDates,
    news: _news,
    onSeeAll: _story,
    onOpen: _open,
  );

  void _measure() {
    final h = _pageKey.currentContext?.size?.height;
    if (!mounted || h == null) return;
    // The page without its box, which does not depend on the box's height.
    final drawn = _boxKey.currentContext?.size?.height;
    final rest = h - (drawn ?? 0);
    final needed = rest + (drawn == null ? 0 : _leastBox);
    final width = (_aspect * needed).clamp(_design, _design * 1.3);
    final box = (_room - rest).clamp(_leastBox, _mostBox);
    // A page is never left hidden: it is shown after a few tries at most.
    final changed =
        width > _width + 1 || (drawn != null && (box - _box).abs() > 1);
    final show = !_settled && (!changed || ++_measured > 6);
    if (changed || show) {
      setState(() {
        if (width > _width) _width = width;
        if (drawn != null) _box = box;
        if (show) _settled = true;
      });
    }
  }

  // ------------------------------------------------------------ the sections

  /// A heading over its content.
  Widget _section(String title, Widget child, {bool boxed = true}) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      pulseTitle(title),
      boxed ? pulseBox(padding: const EdgeInsets.all(18), child: child) : child,
    ],
  );

  /// Small tiles side by side, one height.
  Widget _tiles(List<Widget> tiles) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        for (final tile in tiles)
          Expanded(
            child: Container(
              padding: const EdgeInsets.fromLTRB(6, 10, 6, 12),
              decoration: BoxDecoration(
                color: pulseCard,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: pulseEdge, width: 1.5),
              ),
              child: tile,
            ),
          ),
      ],
    ),
  );

  Widget _icon(Object? name) =>
      Icon(_icons[name] ?? Icons.star_rounded, color: pulseCyan, size: 38);

  Widget _highlights() => _section(
    tr('Key Highlights'),
    boxed: false,
    _tiles([
      for (final h in _list('highlights').take(4))
        Column(
          children: [
            _icon(h['icon']),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '${h['value'] ?? ''}',
                style: pulseSans(28, weight: FontWeight.w800, height: 1.2),
              ),
            ),
            if (h['label'] != null)
              Text(
                '${h['label']}',
                maxLines: 2,
                textAlign: TextAlign.center,
                style: pulseSans(17, color: pulseSoft, height: 1.25),
              ),
          ],
        ),
    ]),
  );

  Widget _focusCard() => _section(
    tr('Key Focus Areas'),
    boxed: false,
    _tiles([
      for (final f in _list('focus').take(4))
        Column(
          children: [
            _icon(f['icon']),
            const SizedBox(height: 4),
            Text(
              '${f['label']}',
              maxLines: 3,
              textAlign: TextAlign.center,
              style: pulseSans(17, height: 1.25),
            ),
          ],
        ),
    ]),
  );

  Widget _agendaCard() {
    final rows = _list('agenda');
    return _section(
      switch (_layout) {
        EventLayout.conflict => tr('Timeline'),
        EventLayout.tour => tr('Event Agenda'),
        _ => tr('Key Dates'),
      },
      Column(
        children: [
          for (final (i, r) in rows.indexed)
            IntrinsicHeight(
              child: pulseTimelineRow(
                (date: '${r['date']}', text: '${r['text']}'),
                newest: '',
                last: i == rows.length - 1,
                badge: 160,
                lines: 2,
                gap: i < rows.length - 1 ? 14 : 0,
              ),
            ),
        ],
      ),
    );
  }

  /// Countries or teams.
  Widget _participants() {
    final more = (_d['moreParticipants'] as num?)?.toInt() ?? 0;
    return _section(
      tr('Teams'),
      boxed: false,
      Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          for (final p in _list('participants')) pulseChip(p),
          if (more > 0)
            pulseChip({
              'name': trf('+{n} more', {'n': '$more'}),
            }),
        ],
      ),
    );
  }

  /// Every moment on record, or else what the stories tell; only this box
  /// scrolls. Nothing where there is nothing to list.
  Widget _momentsBox() => FutureBuilder<List<NewsArticle>>(
    future: _news,
    builder: (context, snap) {
      final (:title, list: moments) = pulseMoments(
        event,
        snap.data ?? const [],
        limit: null,
      );
      if (moments.isEmpty) return const SizedBox.shrink();
      return _section(
        title,
        boxed: false,
        SizedBox(
          key: _boxKey,
          height: _box,
          child: pulseBox(
            padding: const EdgeInsets.fromLTRB(18, 14, 14, 6),
            child: SingleChildScrollView(
              child: Column(
                children: [
                  for (final (i, m) in moments.indexed)
                    IntrinsicHeight(
                      child: pulseTimelineRow(
                        m,
                        newest: moments.first.date,
                        last: i == moments.length - 1,
                        badge: 130,
                        badgeHeight: 36,
                        dateSize: 19,
                        textSize: 24,
                        lines: null,
                        gap: i < moments.length - 1 ? 18 : 8,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );

  Widget _updates() => FutureBuilder<List<NewsArticle>>(
    future: _news,
    builder: (context, snap) =>
        PulseStories(snap: snap, onOpen: _open, onSeeAll: _story),
  );
}

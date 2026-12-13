import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../../news/domain/entities/news_article.dart';
import '../../news/presentation/pages/story_pager_page.dart';
import '../../news/presentation/widgets/story_timeline_sheet.dart';
import '../data/pulse_event.dart';
import 'pulse_parts.dart';
import 'summit_view.dart';

// The page of one major event: its hero, key highlights, agenda, key
// participants and latest developments. It is one page, drawn to a design 850
// wide and scaled to the phone's screen, in the same parts as the summit.
//
// What it shows comes from the event record and its `details` object. Nothing
// stands in for what is missing: a section the record has nothing for is left
// out.
//   category      what the "About the" heading calls it
//   venue         where it happens
//   heroImage     the picture over the hero (else the event's own image)
//   about         a few lines on what it is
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

String _typeLabel(String? type) => switch (type) {
  'StateElection' => 'Election',
  'ParliamentSession' => 'Parliament Session',
  'UnionBudget' => 'Union Budget',
  'Summit' => 'Global Summit',
  'Tour' => 'Tour',
  'Conflict' => 'Conflict',
  'Festival' => 'Festival',
  'Sports' => 'Sports',
  _ => 'Event',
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

  @override
  void initState() {
    super.initState();
    // The page's own file in storage fills in what the server lacks for this
    // event: its picture and details.
    PulseEvent.majorFile()
        .then((all) {
          final f = all.where((e) => e.incidentId == event.incidentId);
          if (!mounted || f.isEmpty) return;
          final a = f.first;
          setState(
            () => event = PulseEvent(
              incidentId: event.incidentId,
              name: event.name,
              status: event.status,
              type: event.type,
              tagline: event.tagline ?? a.tagline,
              expectedDate: event.expectedDate ?? a.expectedDate,
              actualStartDate: event.actualStartDate ?? a.actualStartDate,
              actualEndDate: event.actualEndDate ?? a.actualEndDate,
              imageUrl: event.imageUrl ?? a.imageUrl,
              imageCredit: event.imageCredit ?? a.imageCredit,
              developments: event.developments,
              details: event.details.isNotEmpty ? event.details : a.details,
              seats: event.seats,
              election: event.election,
              session: event.session,
            ),
          );
        })
        .catchError((_) {});
  }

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
  bool _saved = false;
  bool _following = false;

  String? _text(String key) {
    final v = _d[key];
    return v is String && v.trim().isNotEmpty ? v.trim() : null;
  }

  /// A list from the record, empty where it has none.
  List<Map<String, dynamic>> _list(String key) {
    final raw = _d[key];
    return [
      if (raw is List)
        for (final e in raw)
          if (e is Map) Map<String, dynamic>.from(e),
    ];
  }

  /// The template's sections, in order; one with nothing to show is left out.
  List<Widget> _sections() {
    final highlights = _list('highlights').isEmpty ? null : _highlights();
    final about = _text('about') == null ? null : _aboutCard();
    final agenda = _list('agenda').isEmpty ? null : _agendaCard();
    final people = _list('participants').isEmpty ? null : _participants();
    // What has already happened, as far as the screen has room for it.
    final earlier = _earlier();
    return switch (_layout) {
      // Drawn by [SummitView], not from these sections.
      EventLayout.summit => const [],
      EventLayout.tour => [
        ?highlights,
        ?about,
        _updates(),
        ?agenda,
        ?people,
        earlier,
      ],
      EventLayout.briefing => [
        ?highlights,
        ?about,
        if (_list('focus').isNotEmpty) _focusCard(),
        _updates(),
        ?agenda,
        earlier,
        _followBar(),
      ],
      EventLayout.conflict => [
        ?about,
        _updates(),
        ?agenda,
        ?people,
        earlier,
        _followBar(),
      ],
      EventLayout.festival => [
        ?highlights,
        ?agenda,
        ?about,
        _updates(),
        earlier,
      ],
      EventLayout.sports => [
        ?highlights,
        ?people,
        ?agenda,
        ?about,
        _updates(),
        earlier,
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
  double? _natural;

  /// How many lines of older stories fit under the rest of the page.
  int _rows = 0;
  double _room = 0;

  void _share() {
    final venue = _text('venue');
    SharePlus.instance.share(
      ShareParams(text: [event.name, _dates, ?venue].join(' · ')),
    );
  }

  String get _shownDates =>
      _d['tentative'] == true ? 'Tentative $_dates' : _dates;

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
          // The canvas is as wide as the screen's shape asks for, given how
          // tall the page turns out, so it fills the screen both ways.
          final width = _natural == null
              ? _design
              : (room.maxWidth / room.maxHeight * _natural!).clamp(
                  _design,
                  _design * 1.3,
                );
          _s = room.maxWidth / width;
          _room = room.maxHeight / (room.maxWidth / _design);
          WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
          return NotificationListener<SizeChangedLayoutNotification>(
            // The page grows when its fonts arrive; measure again then.
            onNotification: (_) {
              WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
              return false;
            },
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
                          saved: _saved,
                          onSave: () => setState(() => _saved = !_saved),
                          onShare: _share,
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
          );
        },
      ),
    );
  }

  Widget _summit() => SummitView(
    event: event,
    dates: _shownDates,
    news: _news,
    saved: _saved,
    onSeeAll: _story,
    onSave: () => setState(() => _saved = !_saved),
    onShare: _share,
    onOpen: _open,
  );

  void _measure() {
    final h = _pageKey.currentContext?.size?.height;
    if (!mounted || h == null) return;
    // A row is 42 high, and the box around them about 90; fewer than three are
    // not worth the box.
    final spare = _room - h;
    var rows = _rows == 0
        ? ((spare - 90) / 42).floor()
        : _rows + (spare / 42).floor();
    rows = rows < 3 ? 0 : (rows > 10 ? 10 : rows);
    if (rows != _rows || (h - (_natural ?? 0)).abs() > 3) {
      setState(() {
        _rows = rows;
        _natural = h;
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
    'Key Highlights',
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
    'Key Focus Areas',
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

  Widget _aboutCard() => _section(switch (_layout) {
    EventLayout.conflict => 'What is Happening',
    EventLayout.sports => 'About the Tournament',
    _ => 'About the ${_text('category') ?? _typeLabel(event.type)}',
  }, Text(_text('about') ?? '', style: pulseSans(20, height: 1.45)));

  Widget _agendaCard() {
    final rows = _list('agenda');
    return _section(
      switch (_layout) {
        EventLayout.conflict => 'Timeline',
        EventLayout.tour => 'Event Agenda',
        _ => 'Key Dates',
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
      switch (_layout) {
        EventLayout.conflict => 'Parties Involved',
        EventLayout.sports => 'Teams',
        _ => 'Key Participants',
      },
      boxed: false,
      Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          for (final p in _list('participants')) pulseChip(p),
          if (more > 0) pulseChip({'name': '+$more more'}),
        ],
      ),
    );
  }

  /// What has happened, as a timeline; nothing where there is nothing to list.
  Widget _earlier() => FutureBuilder<List<NewsArticle>>(
    future: _news,
    builder: (context, snap) {
      final (:title, list: moments) = pulseMoments(
        event,
        snap.data ?? const [],
      );
      if (moments.isEmpty || _rows == 0) return const SizedBox.shrink();
      final shown = moments.take(_rows).toList();
      return pulseBox(
        padding: const EdgeInsets.fromLTRB(20, 12, 14, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            pulseTitle(
              title,
              onSeeAll: () =>
                  showPulseMoments(context, title, moments, onSeeAll: _story),
            ),
            for (final (i, m) in shown.indexed)
              SizedBox(
                height: 42,
                child: pulseTimelineRow(
                  m,
                  newest: moments.first.date,
                  last: i == shown.length - 1,
                ),
              ),
          ],
        ),
      );
    },
  );

  Widget _updates() => FutureBuilder<List<NewsArticle>>(
    future: _news,
    builder: (context, snap) =>
        PulseStories(snap: snap, onOpen: _open, onSeeAll: _story),
  );

  Widget _followBar() => pulseBox(
    padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
    child: Row(
      children: [
        const Icon(Icons.notifications_rounded, color: pulseCyan, size: 44),
        const SizedBox(width: 18),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Follow for Live Updates',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: pulseSans(22, weight: FontWeight.w800),
              ),
              Text(
                'Get notified about key announcements',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: pulseSans(17, color: pulseSoft),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        InkWell(
          onTap: () => setState(() => _following = !_following),
          borderRadius: BorderRadius.circular(999),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              color: _following ? Colors.transparent : pulseCyan,
              border: Border.all(color: pulseCyan, width: 1.5),
            ),
            child: Text(
              _following ? 'On' : 'Turn On',
              style: pulseSans(
                21,
                color: _following ? pulseCyan : const Color(0xFF04212C),
                weight: FontWeight.w800,
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

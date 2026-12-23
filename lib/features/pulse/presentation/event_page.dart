import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/widgets/app_back_button.dart';
import '../../../core/widgets/civic_widgets.dart';
import '../../../core/widgets/loading_photo.dart';
import '../../news/data/story_follows.dart';
import '../../news/domain/entities/news_article.dart';
import '../../news/presentation/pages/story_pager_page.dart';
import '../../news/presentation/widgets/follow_story_button.dart';
import '../../news/presentation/widgets/story_timeline_sheet.dart';
import '../data/pulse_event.dart';
import 'pulse_editorial_theme.dart';
import 'pulse_embed.dart';
import 'pulse_event_pages.dart';
import 'pulse_parts.dart';
import 'pulse_photo.dart';
import 'summit_view.dart';

/// summit: a summit, drawn by [SummitView]. tour: a visit, or a type with no
/// template of its own. briefing: a government calendar (a parliament
/// session, the Budget, the census, trade deal). conflict: a war. festival: a
/// pilgrimage or gathering. sports: a tournament.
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
  'chip': Icons.memory_rounded,
  'bolt': Icons.bolt_rounded,
};

/// Bespoke, true-scale editorial page for every non-election Pulse event.
///
/// Each [EventLayout] gets its own visual identity and reading hierarchy so a
/// war briefing, a sacred pilgrimage, the Union Budget, a cricket tournament,
/// and a multi-nation diplomatic visit all feel purpose-built, concise, and
/// inviting to read.
///
/// Inside the vertical For You feed ([PulseEmbed.of] is true), renders a
/// lightweight, zero-inner-scroll "Pulse Snapshot" card with an instant hook
/// and a direct CTA to open the full dossier.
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
  bool _showAllMoments = false;
  bool _expandSacredCalendar = false;
  int _selectedTourStop = 0;

  EventLayout get _layout => widget.layout ?? eventLayout(event.type);
  Map<String, dynamic> get _d => event.details;

  late Future<List<NewsArticle>> _news = _loadNews();

  void _retryNews() => setState(() {
    _news = _loadNews();
  });

  Future<List<NewsArticle>> _loadNews() =>
      PulseEvent.news(event.incidentId).then((stories) {
        final raw = _d['hidden'];
        final hidden = {if (raw is List) ...raw.map((id) => '$id')};
        return [
          for (final story in stories)
            if (!hidden.contains(story.id)) story,
        ];
      });

  String? _text(String key) {
    final v = _d[key];
    return v is String && v.trim().isNotEmpty ? v.trim() : null;
  }

  List<Map<String, dynamic>> _list(String key) {
    final raw = _d[key];
    return [
      if (raw is List)
        for (final e in raw)
          if (e is Map) Map<String, dynamic>.from(e),
    ];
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

  void _open(List<NewsArticle> news, int i) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => StoryPagerPage(
        events: news,
        initialIndex: i,
        incidentId: event.incidentId,
      ),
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
    final e = event.expectedDate ?? '';
    if (e.length == 10 && p(e) != null) {
      return DateFormat('MMM d, y').format(p(e)!);
    }
    final m = e.length == 7 ? p('$e-01') : null;
    return m == null ? e : DateFormat('MMM y').format(m);
  }

  String get _shownDates => _d['tentative'] == true && _dates.isNotEmpty
      ? trf('Tentative {dates}', {'dates': _dates})
      : _dates;

  List<({String name, String flag})> get _participants {
    final fromDb = [
      for (final p in _list('participants'))
        if (p['name'] != null)
          (name: '${p['name']}', flag: '${p['flag'] ?? ''}'),
    ];
    if (fromDb.isNotEmpty) return fromDb;
    return PulseEditorialFallback.forEvent(event).participants;
  }

  List<({String icon, String label})> get _focusItems {
    final fromDb = [
      for (final f in _list('focus'))
        if (f['label'] != null)
          (icon: '${f['icon'] ?? 'star'}', label: '${f['label']}'),
    ];
    if (fromDb.isNotEmpty) return fromDb;
    return [
      for (final label in PulseEditorialFallback.forEvent(event).focus)
        (icon: 'star', label: label),
    ];
  }

  List<PulseMoment> get _agendaRows => [
    for (final row in _list('agenda'))
      if (row['text'] != null)
        (date: '${row['date'] ?? ''}', text: '${row['text']}'),
  ];

  /// Picks the next upcoming agenda or future moment item for "Up Next" /
  /// "Next Sacred Date" banners without showing stale past dates when newer
  /// dates exist.
  PulseMoment? _nextUpcoming(List<PulseMoment> agenda) {
    if (agenda.isEmpty) return null;
    final today = DateUtils.dateOnly(DateTime.now());
    for (final row in agenda) {
      final parsed = _parseLooseDate(row.date);
      if (parsed == null || !parsed.isBefore(today)) return row;
    }
    return agenda.last;
  }

  static DateTime? _parseLooseDate(String raw) {
    final s = raw.trim();
    if (s.isEmpty) return null;
    const months = 'janfebmaraprmayjunjulaugsepoctnovdec';
    int? monthOf(String name) {
      if (name.length < 3) return null;
      final at = months.indexOf(name.substring(0, 3).toLowerCase());
      return at < 0 || at % 3 != 0 ? null : at ~/ 3 + 1;
    }

    final dmy = RegExp(r'^(\d{1,2})\s+([A-Za-z]{3,})\s+(\d{4})$').firstMatch(s);
    if (dmy != null) {
      final m = monthOf(dmy[2]!);
      if (m != null) {
        return DateTime(int.parse(dmy[3]!), m, int.parse(dmy[1]!));
      }
    }
    final mdy = RegExp(
      r'^([A-Za-z]{3,})\s+(\d{1,2})(?:[–-]\d{1,2})?,?\s+(\d{4})$',
    ).firstMatch(s);
    if (mdy != null) {
      final m = monthOf(mdy[1]!);
      if (m != null) {
        return DateTime(int.parse(mdy[3]!), m, int.parse(mdy[2]!));
      }
    }
    final my = RegExp(r'^([A-Za-z]{3,})\s+(\d{4})$').firstMatch(s);
    if (my != null) {
      final m = monthOf(my[1]!);
      if (m != null) return DateTime(int.parse(my[2]!), m, 15);
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    pulseTone(context);
    if (_layout == EventLayout.summit || event.pages.isNotEmpty) {
      return SummitView(
        event: event,
        dates: _shownDates,
        news: _news,
        onRetry: _retryNews,
        onSeeAll: _story,
        onOpen: _open,
      );
    }

    final theme = PulseTheme.of(context, event);

    // Inside the vertical For You feed: show a clean, zero-scroll-fighting
    // Pulse Snapshot Card so readers immediately get hooked without clutter.
    if (PulseEmbed.of(context)) {
      return _inFeedSnapshot(context, theme);
    }

    final c = civicColors(context);
    final pad = MediaQuery.viewPaddingOf(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: c.bg,
        body: FutureBuilder<List<NewsArticle>>(
          future: _news,
          builder: (context, snap) => ListView(
            padding: EdgeInsets.only(bottom: pad.bottom + 28),
            children: [
              _hero(context, theme, pad.top),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: _sectionsForLayout(context, snap, theme),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------------ Hero
  Widget _hero(BuildContext context, PulseTheme theme, double topInset) {
    final image = _text('heroImage') ?? event.imageUrl ?? event.picture;
    final venue = _text('venue');
    final name = event.name.trim();
    final year = RegExp(r'\s(\d{4})$').firstMatch(name);
    final head = year == null ? name : name.substring(0, year.start);
    final isLive =
        event.status == 'Ongoing' ||
        event.status == 'Extended' ||
        event.status == 'Suspended';
    final isEnded = event.status == 'Ended';

    final statusText = switch (_layout) {
      EventLayout.conflict =>
        isLive ? tr('Active Situation') : tr(event.status),
      EventLayout.festival => isLive ? tr('Season Open') : tr(event.status),
      EventLayout.sports => isLive ? tr('Live Tournament') : theme.kicker,
      _ =>
        isEnded
            ? tr('Concluded')
            : isLive
            ? tr('Ongoing')
            : theme.kicker,
    };

    final showPartiesInHero =
        _layout == EventLayout.conflict && _participants.isNotEmpty;

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(26)),
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: theme.heroGradient,
          ),
        ),
        child: Stack(
          children: [
            if (image.startsWith('http'))
              Positioned.fill(
                left: 110,
                child: ShaderMask(
                  blendMode: BlendMode.dstIn,
                  shaderCallback: (r) => const LinearGradient(
                    colors: [Colors.transparent, Colors.black],
                    stops: [0.0, 0.55],
                  ).createShader(r),
                  child: Opacity(
                    opacity: 0.42,
                    child: PulsePhoto(
                      imageUrl: image,
                      fit: BoxFit.cover,
                      alignment: Alignment.topCenter,
                      errorWidget: (_, _, _) => const SizedBox.shrink(),
                    ),
                  ),
                ),
              ),
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0x8803141F),
                      Colors.transparent,
                      Color(0xCC03141F),
                    ],
                    stops: [0.0, 0.4, 1.0],
                  ),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(16, topInset + 10, 16, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (!PulseEmbed.of(context))
                        const AppBackButton(onPhoto: true),
                      const Spacer(),
                      ValueListenableBuilder(
                        valueListenable: StoryFollows.follows,
                        builder: (context, _, _) {
                          final on = StoryFollows.isFollowing(event.incidentId);
                          return _followChip(context, on, theme);
                        },
                      ),
                      const SizedBox(width: 8),
                      Builder(
                        builder: (btnCtx) => _circleBtn(
                          Icons.ios_share_rounded,
                          tr('Share'),
                          () => sharePulse(btnCtx, [
                            event.name,
                            _shownDates,
                            venue,
                          ], incidentId: event.incidentId),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  pulseEdStatusPill(
                    statusText,
                    color: theme.accent,
                    background: theme.heroPillBg,
                    textColor: theme.heroPillText,
                    dot: isLive,
                  ),
                  const SizedBox(height: 10),
                  Text.rich(
                    TextSpan(
                      text: head,
                      children: [
                        if (year != null)
                          TextSpan(
                            text: ' ${year.group(1)}',
                            style: TextStyle(color: theme.heroPillText),
                          ),
                      ],
                    ),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: pulseEdSerif(26, color: Colors.white, height: 1.12),
                  ),
                  if ((event.tagline ?? '').trim().isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      event.tagline!.trim(),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: pulseEdSans(
                        13.5,
                        color: Colors.white.withValues(alpha: 0.88),
                        height: 1.4,
                      ),
                    ),
                  ],
                  if (_shownDates.isNotEmpty || venue != null) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 14,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (_shownDates.isNotEmpty)
                          _metaItem(Icons.calendar_month_rounded, _shownDates),
                        if (venue != null)
                          _metaItem(Icons.location_on_rounded, venue),
                      ],
                    ),
                  ],
                  if (showPartiesInHero) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          '${tr('Parties')}:',
                          style: pulseEdSans(
                            11,
                            color: Colors.white70,
                            weight: FontWeight.w700,
                          ),
                        ),
                        for (final p in _participants)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 3.5,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.2),
                              ),
                            ),
                            child: Text(
                              p.flag.isEmpty ? p.name : '${p.flag} ${p.name}',
                              style: pulseEdSans(
                                11.5,
                                color: Colors.white,
                                weight: FontWeight.w600,
                                height: 1.1,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _metaItem(IconData icon, String text) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 14, color: Colors.white70),
      const SizedBox(width: 5),
      Flexible(
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: pulseEdSans(12, color: Colors.white.withValues(alpha: 0.86)),
        ),
      ),
    ],
  );

  Widget _followChip(BuildContext context, bool on, PulseTheme theme) =>
      Semantics(
        button: true,
        label: on ? tr('Unfollow this story') : tr('Follow this story'),
        child: Material(
          key: FollowStoryButton.buttonKey,
          color: on ? theme.accent : const Color(0x66000000),
          shape: StadiumBorder(
            side: BorderSide(
              color: on ? theme.accent : Colors.white30,
              width: 1,
            ),
          ),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: () => toggleFollow(context, pulseArticle(event)),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    on
                        ? Icons.notifications_active_rounded
                        : Icons.notifications_none_rounded,
                    size: 16,
                    color: on ? theme.onAccent : Colors.white,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    on ? tr('Following') : tr('Follow'),
                    style: pulseEdSans(
                      12,
                      color: on ? theme.onAccent : Colors.white,
                      weight: FontWeight.w700,
                      height: 1.1,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

  Widget _circleBtn(IconData icon, String label, VoidCallback onTap) => Tooltip(
    message: label,
    child: Material(
      color: const Color(0x66000000),
      shape: const CircleBorder(side: BorderSide(color: Colors.white24)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox.square(
          dimension: 38,
          child: Icon(icon, size: 18, color: Colors.white),
        ),
      ),
    ),
  );

  // ------------------------------------------------ Bespoke Choreography
  List<Widget> _sectionsForLayout(
    BuildContext context,
    AsyncSnapshot<List<NewsArticle>> snap,
    PulseTheme theme,
  ) {
    final stories = snap.data ?? const <NewsArticle>[];
    final out = <Widget>[];
    void add(Widget? w) {
      if (w == null) return;
      if (out.isNotEmpty) out.add(const SizedBox(height: 18));
      out.add(w);
    }

    switch (_layout) {
      case EventLayout.briefing:
        add(_contextCard(context, tr('In 10 Seconds'), theme.accent));
        add(
          _upNextBanner(context, tr('Up Next'), theme.accent, theme.onAccent),
        );
        add(_asymmetricStats(context, theme));
        add(_focusChipsSection(context, tr('On The Table'), theme));
        add(_storiesSection(context, snap, tr('Latest Developments'), theme));
        add(_momentsSection(context, stories, theme));
      case EventLayout.conflict:
        add(_flashpointCard(context, stories, theme));
        add(_compactStatStrip(context, theme));
        add(_contextCard(context, tr('Context'), theme.accent, subtle: true));
        add(_storiesSection(context, snap, tr('Latest Dispatches'), theme));
        add(_conflictTimelineSection(context, stories, theme));
      case EventLayout.festival:
        add(_nextSacredCard(context, theme));
        add(_twoByTwoUtilityGrid(context, tr('Pilgrim Essentials'), theme));
        add(_contextCard(context, tr('About The Gathering'), theme.accent));
        add(_storiesSection(context, snap, tr('Ground Updates'), theme));
        add(_momentsSection(context, stories, theme));
      case EventLayout.sports:
        add(
          _upNextBanner(
            context,
            tr('Next Big Event'),
            theme.accent,
            theme.onAccent,
          ),
        );
        add(_sportsBuzzSection(context, stories, theme));
        add(_compactStatStrip(context, theme));
        add(_franchisesStrip(context, theme));
        add(_storiesSection(context, snap, tr('Latest Sports News'), theme));
        add(_roadmapSection(context, theme));
      case EventLayout.tour:
        add(_tourRouteSection(context, theme));
        add(_twoByTwoUtilityGrid(context, tr('Deals & Deliverables'), theme));
        add(_contextCard(context, tr('Trip Overview'), theme.accent));
        add(
          _storiesSection(context, snap, tr('Dispatches From The Tour'), theme),
        );
        add(_momentsSection(context, stories, theme));
      case EventLayout.summit:
        break;
    }
    return out;
  }

  // ------------------------------------------------ Shared & Domain Blocks

  Widget? _contextCard(
    BuildContext context,
    String heading,
    Color accent, {
    bool subtle = false,
  }) {
    final hook = PulseEditorialFallback.hookFor(event);
    if (hook == null || hook.isEmpty) return null;
    // Avoid duplicating the hero tagline verbatim if it's the only text.
    if (hook == event.tagline?.trim()) return null;
    final c = civicColors(context);
    return pulseEdCard(
      context,
      leftAccent: subtle ? null : accent,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            heading.toUpperCase(),
            style: pulseEdSans(
              10.5,
              color: subtle ? c.inkSoft : accent,
              weight: FontWeight.w800,
              letterSpacing: 0.8,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 5),
          Text(hook, style: pulseEdSans(13.5, color: c.ink, height: 1.44)),
        ],
      ),
    );
  }

  Widget? _upNextBanner(
    BuildContext context,
    String tag,
    Color accent,
    Color onAccent,
  ) {
    final next = _nextUpcoming(_agendaRows);
    if (next == null) return null;
    final c = civicColors(context);
    return pulseEdCard(
      context,
      background: accent.withValues(alpha: 0.11),
      borderColor: accent.withValues(alpha: 0.38),
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: accent,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  tag.toUpperCase(),
                  style: pulseEdSans(
                    9,
                    color: onAccent,
                    weight: FontWeight.w800,
                    letterSpacing: 0.5,
                    height: 1.0,
                  ),
                ),
                if (next.date.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    next.date,
                    style: pulseEdSans(
                      11.5,
                      color: onAccent,
                      weight: FontWeight.w800,
                      height: 1.1,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              next.text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: pulseEdSans(
                13.5,
                color: c.ink,
                weight: FontWeight.w700,
                height: 1.3,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Briefing asymmetric stats: 1 standout Hero Stat + compact row of remaining.
  Widget? _asymmetricStats(BuildContext context, PulseTheme theme) {
    final items = _list(
      'highlights',
    ).where((h) => h['value'] != null).take(4).toList();
    if (items.isEmpty) return null;
    final c = civicColors(context);
    final lead = items.first;
    final rest = items.skip(1).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        pulseEdSectionHeader(
          context,
          tr('By The Numbers'),
          accent: theme.accent,
        ),
        pulseEdCard(
          context,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${lead['value']}',
                      style: pulseEdSans(
                        24,
                        color: theme.accent,
                        weight: FontWeight.w800,
                        height: 1.1,
                      ),
                    ),
                    if (lead['label'] != null) ...[
                      const SizedBox(height: 3),
                      Text(
                        '${lead['label']}',
                        style: pulseEdSans(
                          12.5,
                          color: c.inkSoft,
                          height: 1.25,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: theme.accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  _icons[lead['icon']] ?? theme.icon,
                  color: theme.accent,
                  size: 22,
                ),
              ),
            ],
          ),
        ),
        if (rest.isNotEmpty) ...[
          const SizedBox(height: 8),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, st) in rest.indexed) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(
                    child: pulseEdCard(
                      context,
                      padding: const EdgeInsets.all(11),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              '${st['value']}',
                              style: pulseEdSans(
                                15.5,
                                color: c.ink,
                                weight: FontWeight.w800,
                                height: 1.15,
                              ),
                            ),
                          ),
                          if (st['label'] != null) ...[
                            const SizedBox(height: 3),
                            Text(
                              '${st['label']}',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: pulseEdSans(
                                11,
                                color: c.inkSoft,
                                height: 1.22,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget? _focusChipsSection(
    BuildContext context,
    String title,
    PulseTheme theme,
  ) {
    final items = _focusItems;
    if (items.isEmpty) return null;
    final c = civicColors(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        pulseEdSectionHeader(context, title, accent: theme.accent),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final f in items.take(6))
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: c.border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _icons[f.icon] ?? Icons.label_important_rounded,
                      size: 14,
                      color: theme.accent,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        f.label,
                        style: pulseEdSans(
                          12.5,
                          color: c.ink,
                          weight: FontWeight.w600,
                          height: 1.2,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }

  /// Conflict Flashpoint banner pulling the newest critical moment.
  Widget? _flashpointCard(
    BuildContext context,
    List<NewsArticle> stories,
    PulseTheme theme,
  ) {
    final (:list, title: _) = pulseMoments(event, stories, limit: 3);
    final leadText = list.isNotEmpty
        ? list.first.text
        : PulseEditorialFallback.hookFor(event);
    if (leadText == null || leadText.isEmpty) return null;
    final c = civicColors(context);
    final dateTag = list.isNotEmpty && list.first.date.isNotEmpty
        ? ' · ${list.first.date}'
        : '';

    return pulseEdCard(
      context,
      background: theme.accent.withValues(alpha: 0.1),
      borderColor: theme.accent.withValues(alpha: 0.36),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.bolt_rounded, size: 15, color: theme.accent),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  '${tr('CURRENT FLASHPOINT')}$dateTag'.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: pulseEdSans(
                    10.5,
                    color: theme.accent,
                    weight: FontWeight.w800,
                    letterSpacing: 0.7,
                    height: 1.1,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            leadText,
            style: pulseEdSans(
              14,
              color: c.ink,
              weight: FontWeight.w700,
              height: 1.38,
            ),
          ),
        ],
      ),
    );
  }

  /// Compact 1-row stat strip used by Conflict & Sports.
  Widget? _compactStatStrip(BuildContext context, PulseTheme theme) {
    final items = _list(
      'highlights',
    ).where((h) => h['value'] != null).take(4).toList();
    if (items.isEmpty) return null;
    final c = civicColors(context);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, h) in items.indexed) ...[
            if (i > 0) const SizedBox(width: 7),
            Expanded(
              child: pulseEdCard(
                context,
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 10,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        '${h['value']}',
                        style: pulseEdSans(
                          15,
                          color: theme.accent,
                          weight: FontWeight.w800,
                          height: 1.15,
                        ),
                      ),
                    ),
                    if (h['label'] != null) ...[
                      const SizedBox(height: 3),
                      Text(
                        '${h['label']}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: pulseEdSans(10.5, color: c.inkSoft, height: 1.2),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Clean 2×2 utility cards used by Festival ("Pilgrim Essentials") and
  /// Tour ("Deals & Deliverables").
  Widget? _twoByTwoUtilityGrid(
    BuildContext context,
    String title,
    PulseTheme theme,
  ) {
    final items = _list(
      'highlights',
    ).where((h) => h['value'] != null).take(4).toList();
    if (items.isEmpty) return null;
    final c = civicColors(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        pulseEdSectionHeader(context, title, accent: theme.accent),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 2.15,
          children: [
            for (final h in items)
              pulseEdCard(
                context,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: theme.accent.withValues(alpha: 0.13),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        _icons[h['icon']] ?? theme.icon,
                        color: theme.accent,
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              '${h['value']}',
                              style: pulseEdSans(
                                15.5,
                                color: c.ink,
                                weight: FontWeight.w800,
                                height: 1.15,
                              ),
                            ),
                          ),
                          if (h['label'] != null)
                            Text(
                              '${h['label']}',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: pulseEdSans(
                                11,
                                color: c.inkSoft,
                                height: 1.2,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }

  /// Festival "Next Sacred Date" hero card with inline expandable full calendar.
  Widget? _nextSacredCard(BuildContext context, PulseTheme theme) {
    final cal = _agendaRows;
    if (cal.isEmpty) return null;
    final next = _nextUpcoming(cal)!;
    final c = civicColors(context);
    final today = DateUtils.dateOnly(DateTime.now());

    return pulseEdCard(
      context,
      background: theme.accent.withValues(alpha: 0.11),
      borderColor: theme.accent.withValues(alpha: 0.4),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                tr('NEXT SACRED DATE').toUpperCase(),
                style: pulseEdSans(
                  10.5,
                  color: theme.accent,
                  weight: FontWeight.w800,
                  letterSpacing: 0.8,
                ),
              ),
              const Spacer(),
              if (next.date.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: theme.accent,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    next.date,
                    style: pulseEdSans(
                      11,
                      color: theme.onAccent,
                      weight: FontWeight.w800,
                      height: 1.1,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(next.text, style: pulseEdSerif(18, color: c.ink, height: 1.2)),
          if (cal.length > 1) ...[
            const SizedBox(height: 10),
            InkWell(
              onTap: () => setState(
                () => _expandSacredCalendar = !_expandSacredCalendar,
              ),
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _expandSacredCalendar
                          ? tr('Hide sacred calendar')
                          : '${tr('View full sacred calendar')} (${cal.length})',
                      style: pulseEdSans(
                        12,
                        color: theme.accent,
                        weight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      _expandSacredCalendar
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.keyboard_arrow_down_rounded,
                      size: 16,
                      color: theme.accent,
                    ),
                  ],
                ),
              ),
            ),
            if (_expandSacredCalendar) ...[
              const SizedBox(height: 10),
              Divider(color: theme.accent.withValues(alpha: 0.25), height: 1),
              const SizedBox(height: 10),
              for (final (i, item) in cal.indexed) ...[
                if (i > 0) const SizedBox(height: 8),
                Builder(
                  builder: (_) {
                    final dt = _parseLooseDate(item.date);
                    final past = dt != null && dt.isBefore(today);
                    final isCurrent = item == next;
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            item.text,
                            style:
                                pulseEdSans(
                                  12.5,
                                  color: past ? c.inkFaint : c.ink,
                                  weight: isCurrent
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                ).copyWith(
                                  decoration: past
                                      ? TextDecoration.lineThrough
                                      : null,
                                ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          item.date,
                          style: pulseEdSans(
                            11.5,
                            color: isCurrent ? theme.accent : c.inkSoft,
                            weight: FontWeight.w700,
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ],
            ],
          ],
        ],
      ),
    );
  }

  /// Sports "Big Moves & Buzz" headline cards promoted from newest moments.
  Widget? _sportsBuzzSection(
    BuildContext context,
    List<NewsArticle> stories,
    PulseTheme theme,
  ) {
    final (:list, title: _) = pulseMoments(event, stories, limit: 6);
    if (list.isEmpty) return null;
    final c = civicColors(context);
    final top = list.take(3).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        pulseEdSectionHeader(
          context,
          tr('Big Moves & Buzz'),
          accent: theme.secondary,
        ),
        for (final (i, m) in top.indexed) ...[
          if (i > 0) const SizedBox(height: 8),
          pulseEdCard(
            context,
            leftAccent: i == 0 ? theme.secondary : theme.accent,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    m.text,
                    style: pulseEdSans(
                      13.5,
                      color: c.ink,
                      weight: FontWeight.w700,
                      height: 1.32,
                    ),
                  ),
                ),
                if (m.date.isNotEmpty) ...[
                  const SizedBox(width: 10),
                  Text(
                    m.date,
                    style: pulseEdSans(
                      11,
                      color: c.inkFaint,
                      weight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  /// Sports horizontal scrolling Franchise / Teams pills (compact, zero bloat).
  Widget? _franchisesStrip(BuildContext context, PulseTheme theme) {
    final c = civicColors(context);
    final fromDb = _participants;
    final fallbackFranchises = PulseEditorialFallback.forEvent(
      event,
    ).franchises;
    if (fromDb.isEmpty && fallbackFranchises.isEmpty) return null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        pulseEdSectionHeader(
          context,
          '${tr('Teams')} · ${fromDb.isNotEmpty ? fromDb.length : fallbackFranchises.length}',
          accent: theme.accent,
        ),
        SizedBox(
          height: 36,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            itemCount: fromDb.isNotEmpty
                ? fromDb.length
                : fallbackFranchises.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (_, i) {
              if (fromDb.isNotEmpty) {
                final team = fromDb[i];
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: c.surface,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: c.border),
                  ),
                  child: Text(
                    team.flag.isEmpty ? team.name : '${team.flag} ${team.name}',
                    style: pulseEdSans(
                      12,
                      color: c.ink,
                      weight: FontWeight.w700,
                    ),
                  ),
                );
              }
              final team = fallbackFranchises[i];
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: c.border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: team.color,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      team.code,
                      style: pulseEdSans(
                        12,
                        color: c.ink,
                        weight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  /// Sports compact season roadmap from `Details.agenda`.
  Widget? _roadmapSection(BuildContext context, PulseTheme theme) {
    final agenda = _agendaRows;
    if (agenda.isEmpty) return null;
    final c = civicColors(context);
    final today = DateUtils.dateOnly(DateTime.now());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        pulseEdSectionHeader(
          context,
          tr('Season Roadmap'),
          accent: theme.accent,
        ),
        pulseEdCard(
          context,
          padding: const EdgeInsets.all(14),
          child: Column(
            children: [
              for (final (i, item) in agenda.indexed) ...[
                if (i > 0) const SizedBox(height: 10),
                Builder(
                  builder: (_) {
                    final dt = _parseLooseDate(item.date);
                    final done = dt != null && dt.isBefore(today);
                    return Row(
                      children: [
                        Icon(
                          done
                              ? Icons.check_circle_rounded
                              : Icons.radio_button_unchecked_rounded,
                          size: 16,
                          color: done ? c.inkFaint : theme.accent,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            item.text,
                            style: pulseEdSans(
                              13,
                              color: done ? c.inkSoft : c.ink,
                              weight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          item.date,
                          style: pulseEdSans(
                            11.5,
                            color: done ? c.inkFaint : theme.accent,
                            weight: FontWeight.w700,
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  /// Tour interactive multi-stop itinerary stepper built from `agenda` +
  /// `participants`.
  Widget? _tourRouteSection(BuildContext context, PulseTheme theme) {
    final agenda = _agendaRows;
    final countries = _participants;
    if (agenda.isEmpty && countries.isEmpty) return null;

    final stops = <({String flag, String label, String date, String detail})>[];
    if (agenda.isNotEmpty) {
      for (final (i, row) in agenda.indexed) {
        final flag = i < countries.length ? countries[i].flag : '📍';
        final colon = row.text.indexOf(':');
        final shortLabel = colon > 0 && colon < 22
            ? row.text.substring(0, colon).trim()
            : (i < countries.length ? countries[i].name : 'Stop ${i + 1}');
        final detail = colon > 0
            ? row.text.substring(colon + 1).trim()
            : row.text;
        stops.add((
          flag: flag,
          label: shortLabel,
          date: row.date,
          detail: detail,
        ));
      }
    } else {
      for (final p in countries) {
        stops.add((
          flag: p.flag.isEmpty ? '🌍' : p.flag,
          label: p.name,
          date: '',
          detail: '${event.name} — ${p.name}',
        ));
      }
    }

    if (_selectedTourStop >= stops.length) _selectedTourStop = 0;
    final current = stops[_selectedTourStop];
    final c = civicColors(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        pulseEdSectionHeader(
          context,
          tr('Tour Route · Tap Any Stop'),
          accent: theme.accent,
        ),
        SizedBox(
          height: 68,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            itemCount: stops.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (_, i) {
              final st = stops[i];
              final selected = i == _selectedTourStop;
              return Material(
                color: selected
                    ? theme.accent.withValues(alpha: 0.16)
                    : c.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(
                    color: selected ? theme.accent : c.border,
                    width: selected ? 1.5 : 1,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => setState(() => _selectedTourStop = i),
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 84),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          st.flag,
                          style: const TextStyle(fontSize: 16, height: 1.0),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          st.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: pulseEdSans(
                            11.5,
                            color: c.ink,
                            weight: FontWeight.w800,
                            height: 1.1,
                          ),
                        ),
                        if (st.date.isNotEmpty)
                          Text(
                            st.date,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: pulseEdSans(
                              10,
                              color: selected ? theme.accent : c.inkSoft,
                              weight: FontWeight.w700,
                              height: 1.15,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 10),
        pulseEdCard(
          context,
          leftAccent: theme.accent,
          padding: const EdgeInsets.all(13),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    '${current.flag} ${current.label}',
                    style: pulseEdSans(
                      13,
                      color: c.ink,
                      weight: FontWeight.w800,
                    ),
                  ),
                  const Spacer(),
                  if (current.date.isNotEmpty)
                    Text(
                      current.date,
                      style: pulseEdSans(
                        11.5,
                        color: theme.accent,
                        weight: FontWeight.w700,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 5),
              Text(
                current.detail,
                style: pulseEdSans(13.5, color: c.inkSoft, height: 1.4),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Horizontal readable story cards (compact 206px tall).
  Widget _storiesSection(
    BuildContext context,
    AsyncSnapshot<List<NewsArticle>> snap,
    String title,
    PulseTheme theme,
  ) {
    final c = civicColors(context);
    final all = snap.data ?? const <NewsArticle>[];
    final ordered = [
      ...all.where(PulseEvent.isKey),
      ...all.where((a) => !PulseEvent.isKey(a)),
    ].take(10).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        pulseEdSectionHeader(
          context,
          title,
          accent: theme.accent,
          actionLabel: ordered.isEmpty ? null : tr('See All'),
          onAction: ordered.isEmpty ? null : _story,
        ),
        if (snap.connectionState != ConnectionState.done)
          SizedBox(
            height: 190,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: 3,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (_, _) => ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: SizedBox(
                  width: 230,
                  child: PhotoLoading(ground: c.surface2),
                ),
              ),
            ),
          )
        else if (snap.hasError)
          Center(
            child: TextButton(
              onPressed: _retryNews,
              child: Text(
                tr('Could not load the stories. Try again'),
                style: pulseEdSans(13, color: theme.accent),
              ),
            ),
          )
        else if (ordered.isEmpty)
          pulseEdCard(
            context,
            padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 14),
            child: Text(
              tr('No updates yet.'),
              textAlign: TextAlign.center,
              style: pulseEdSans(13, color: c.inkSoft),
            ),
          )
        else
          SizedBox(
            height: 206,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              itemCount: ordered.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, i) =>
                  _storyCard(context, ordered, i, theme),
            ),
          ),
      ],
    );
  }

  Widget _storyCard(
    BuildContext context,
    List<NewsArticle> list,
    int i,
    PulseTheme theme,
  ) {
    final c = civicColors(context);
    final a = list[i];
    final image = a.imageUrl ?? a.thumbnailUrl;
    final when = a.displayTime;
    final key = PulseEvent.isKey(a);
    final blank = ColoredBox(
      color: c.surface2,
      child: Center(
        child: Icon(Icons.newspaper_rounded, color: c.inkFaint, size: 28),
      ),
    );
    return SizedBox(
      width: 236,
      child: pulseEdCard(
        context,
        padding: EdgeInsets.zero,
        onTap: () => _open(list, i),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 102,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  image == null
                      ? blank
                      : CachedNetworkImage(
                          imageUrl: image,
                          fit: BoxFit.cover,
                          memCacheWidth: 600,
                          errorWidget: (_, _, _) => blank,
                        ),
                  if (key)
                    Positioned(
                      left: 8,
                      top: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2.5,
                        ),
                        decoration: BoxDecoration(
                          color: theme.accent,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          tr('Top Story').toUpperCase(),
                          style: pulseEdSans(
                            9.5,
                            color: theme.onAccent,
                            weight: FontWeight.w800,
                            height: 1.1,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      a.title,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: pulseEdSans(
                        13,
                        color: c.ink,
                        weight: FontWeight.w700,
                        height: 1.28,
                      ),
                    ),
                    Text(
                      [
                        if (a.source.isNotEmpty) a.source,
                        if (when != null)
                          DateFormat('d MMM').format(when.toLocal()),
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: pulseEdSans(11, color: c.inkSoft),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Conflict tiered timeline separating WATCH (future) · LATEST · ORIGIN.
  Widget? _conflictTimelineSection(
    BuildContext context,
    List<NewsArticle> stories,
    PulseTheme theme,
  ) {
    final (:title, list: moments) = pulseMoments(event, stories, limit: null);
    if (moments.isEmpty) return null;
    final c = civicColors(context);
    final today = DateUtils.dateOnly(DateTime.now());
    const cap = 5;
    final visible = _showAllMoments ? moments : moments.take(cap).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        pulseEdSectionHeader(
          context,
          tr('Escalation & Watch Timeline'),
          accent: theme.accent,
        ),
        pulseEdCard(
          context,
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (i, m) in visible.indexed) ...[
                if (i > 0) const SizedBox(height: 12),
                Builder(
                  builder: (_) {
                    final dt = _parseLooseDate(m.date);
                    final isFuture = dt != null && dt.isAfter(today);
                    final isOld =
                        dt != null && today.difference(dt).inDays > 180;
                    final tierColor = isFuture
                        ? theme.secondary
                        : isOld
                        ? c.inkFaint
                        : theme.accent;
                    final tierLabel = isFuture
                        ? tr('WATCH')
                        : isOld
                        ? tr('ORIGIN')
                        : tr('LATEST');
                    return IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SizedBox(
                            width: 72,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  tierLabel,
                                  style: pulseEdSans(
                                    9.5,
                                    color: tierColor,
                                    weight: FontWeight.w800,
                                    letterSpacing: 0.6,
                                    height: 1.1,
                                  ),
                                ),
                                Text(
                                  m.date.isEmpty ? '—' : m.date,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: pulseEdSans(
                                    11,
                                    color: c.inkSoft,
                                    weight: FontWeight.w700,
                                    height: 1.25,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            width: 2,
                            margin: const EdgeInsets.symmetric(horizontal: 10),
                            color: tierColor,
                          ),
                          Expanded(
                            child: Text(
                              m.text,
                              style: pulseEdSans(
                                13.5,
                                color: c.ink,
                                height: 1.38,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ],
              if (moments.length > cap) ...[
                const SizedBox(height: 12),
                InkWell(
                  onTap: () =>
                      setState(() => _showAllMoments = !_showAllMoments),
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Text(
                      _showAllMoments
                          ? tr('Show less')
                          : '${tr('Show all')} ${moments.length} ${tr('moments')} →',
                      style: pulseEdSans(
                        12.5,
                        color: theme.accent,
                        weight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  /// Standard clean expandable timeline (shows 5 by default so pages never feel bulky).
  Widget? _momentsSection(
    BuildContext context,
    List<NewsArticle> stories,
    PulseTheme theme,
  ) {
    final (:title, list: rawMoments) = pulseMoments(
      event,
      stories,
      limit: null,
    );
    // Avoid repeating agenda rows that already appear in dedicated Sacred
    // Calendar, Tour Route, or Up Next banners.
    final shownAgenda = <String>{
      if (_layout == EventLayout.festival || _layout == EventLayout.tour)
        for (final row in _agendaRows) row.text,
      if (_layout == EventLayout.briefing)
        if (_nextUpcoming(_agendaRows) case final next?) next.text,
    };
    final moments = [
      for (final m in rawMoments)
        if (!shownAgenda.contains(m.text)) m,
    ];
    if (moments.isEmpty) return null;
    final c = civicColors(context);
    const cap = 5;
    final visible = _showAllMoments ? moments : moments.take(cap).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        pulseEdSectionHeader(context, title, accent: theme.accent),
        pulseEdCard(
          context,
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (i, m) in visible.indexed) ...[
                if (i > 0) const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 68,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: theme.accent.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(7),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        m.date.isEmpty ? '—' : m.date,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: pulseEdSans(
                          10.5,
                          color: theme.accent,
                          weight: FontWeight.w800,
                          height: 1.1,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        m.text,
                        style: pulseEdSans(13.5, color: c.ink, height: 1.38),
                      ),
                    ),
                  ],
                ),
              ],
              if (moments.length > cap) ...[
                const SizedBox(height: 12),
                InkWell(
                  onTap: () =>
                      setState(() => _showAllMoments = !_showAllMoments),
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Text(
                      _showAllMoments
                          ? tr('Show less')
                          : '${tr('Show all')} ${moments.length} ${tr('moments')} →',
                      style: pulseEdSans(
                        12.5,
                        color: theme.accent,
                        weight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  // --------------------------------------------------- In-Feed Snapshot Card

  /// Clean, zero-scroll-fighting 1-screen Pulse Snapshot rendered inside the
  /// vertical For You feed (`FeedPulsePage`), keeping `EventPage` in the tree.
  Widget _inFeedSnapshot(BuildContext context, PulseTheme theme) {
    final c = civicColors(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final pad = MediaQuery.viewPaddingOf(context);
    final hook = PulseEditorialFallback.hookFor(event);
    final highlights = _list(
      'highlights',
    ).where((h) => h['value'] != null).toList();
    final heroStat = highlights.isNotEmpty ? highlights.first : null;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: c.bg,
        body: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                theme.heroGradient.first.withValues(alpha: dark ? 0.92 : 0.14),
                c.bg,
              ],
              stops: const [0.0, 0.48],
            ),
          ),
          child: Padding(
            padding: EdgeInsets.fromLTRB(18, pad.top + 18, 18, pad.bottom + 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    pulseEdStatusPill(
                      'PULSE · ${theme.kicker}',
                      color: theme.accent,
                      dot: event.status == 'Ongoing',
                    ),
                    const Spacer(),
                    if (_shownDates.isNotEmpty)
                      Flexible(
                        child: Text(
                          _shownDates,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: pulseEdSans(
                            11.5,
                            color: c.inkSoft,
                            weight: FontWeight.w600,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  event.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: pulseEdSerif(28, color: c.ink, height: 1.12),
                ),
                if (hook != null && hook.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    hook,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: pulseEdSans(14, color: c.inkSoft, height: 1.44),
                  ),
                ],
                if (heroStat != null) ...[
                  const SizedBox(height: 14),
                  pulseEdCard(
                    context,
                    leftAccent: theme.accent,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    child: Row(
                      children: [
                        Text(
                          '${heroStat['value']}',
                          style: pulseEdSans(
                            24,
                            color: theme.accent,
                            weight: FontWeight.w800,
                            height: 1.1,
                          ),
                        ),
                        if (heroStat['label'] != null) ...[
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              '${heroStat['label']}',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: pulseEdSans(
                                13,
                                color: c.ink,
                                weight: FontWeight.w600,
                                height: 1.3,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                Expanded(
                  child: FutureBuilder<List<NewsArticle>>(
                    future: _news,
                    builder: (context, snap) {
                      final items = (snap.data ?? const <NewsArticle>[])
                          .take(2)
                          .toList();
                      if (items.isEmpty) {
                        final focus = _focusItems.take(4).toList();
                        if (focus.isEmpty) return const SizedBox.shrink();
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              tr('WHAT TO WATCH').toUpperCase(),
                              style: pulseEdSans(
                                10.5,
                                color: c.inkSoft,
                                weight: FontWeight.w800,
                                letterSpacing: 0.7,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 7,
                              runSpacing: 7,
                              children: [
                                for (final f in focus)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 7,
                                    ),
                                    decoration: BoxDecoration(
                                      color: c.surface,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(color: c.border),
                                    ),
                                    child: Text(
                                      f.label,
                                      style: pulseEdSans(
                                        12,
                                        color: c.ink,
                                        weight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        );
                      }
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            tr('LATEST ON THIS PULSE').toUpperCase(),
                            style: pulseEdSans(
                              10.5,
                              color: c.inkSoft,
                              weight: FontWeight.w800,
                              letterSpacing: 0.7,
                            ),
                          ),
                          const SizedBox(height: 8),
                          for (final (i, a) in items.indexed) ...[
                            if (i > 0) const SizedBox(height: 8),
                            pulseEdCard(
                              context,
                              padding: const EdgeInsets.all(12),
                              onTap: () => _open(items, i),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    a.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: pulseEdSans(
                                      13.5,
                                      color: c.ink,
                                      weight: FontWeight.w700,
                                      height: 1.3,
                                    ),
                                  ),
                                  if (a.source.isNotEmpty) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      a.source,
                                      style: pulseEdSans(11, color: c.inkFaint),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ],
                      );
                    },
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton(
                        onPressed: () => openPulseEvent(context, event),
                        style: FilledButton.styleFrom(
                          backgroundColor: theme.accent,
                          foregroundColor: theme.onAccent,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: Text(
                          '${tr('Open Full Brief')} →',
                          style: pulseEdSans(
                            13.5,
                            color: theme.onAccent,
                            weight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ValueListenableBuilder(
                      valueListenable: StoryFollows.follows,
                      builder: (context, _, _) {
                        final on = StoryFollows.isFollowing(event.incidentId);
                        return OutlinedButton(
                          key: FollowStoryButton.buttonKey,
                          onPressed: () =>
                              toggleFollow(context, pulseArticle(event)),
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(
                              color: on ? theme.accent : c.border,
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 14,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: Icon(
                            on
                                ? Icons.notifications_active_rounded
                                : Icons.notifications_none_rounded,
                            size: 19,
                            color: on ? theme.accent : c.ink,
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

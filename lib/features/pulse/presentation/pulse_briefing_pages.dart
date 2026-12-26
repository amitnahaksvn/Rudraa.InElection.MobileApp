import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/script_fonts.dart';
import '../../../core/widgets/app_back_button.dart';
import '../../../core/widgets/loading_photo.dart';
import '../../map/data/india_geo.dart';
import '../../news/data/story_follows.dart';
import '../../news/domain/entities/news_article.dart';
import '../../news/presentation/widgets/follow_story_button.dart';
import '../data/event_briefing.dart';
import '../data/pulse_event.dart';
import 'event_page.dart' show EventLayout;
import 'pulse_embed.dart';
import 'pulse_parts.dart'
    show PulseMoment, pulseArticle, pulseMomentDay, pulseMoments, sharePulse;
import 'pulse_photo.dart';

part 'pulse_government_pages.dart';

// The Pulse briefing: every topic is five swipeable pages, one screen each, in
// the dark navy and cyan of the state elections, the same in light and dark.
//
//   1  Cover: the badge, the name over its picture, the line about it, its
//      figures, and the top story.
//   2-4  The topic's own pages:
//        parliament, Budget, census   pulse_government_pages.dart
//        a government calendar        Agenda, Key Issues, Decisions & Progress
//        a war          Background, Human Impact, Diplomacy & Outlook
//        a tournament   Teams, Fixtures, Key Highlights
//        a festival     The Significance, Important Dates, Visitor Information
//        a visit        Itinerary, Key Meetings, Outcomes & Impact
//        a summit       Focus Areas, Who's There, Outcomes & Impact
//   5  The Story So Far: the latest stories, the key points, the key moments.
//
// What is shown is the event's record and its news; what the record does not
// say comes from [EventBriefing]. Where nothing is known yet — fixtures, a date
// — the page says "Awaited", and a stand-in story is labelled Illustrative.

const _bg = Color(0xFF03101F);
const _card = Color(0xFF071C30);
const _edge = Color(0xFF1B4A66);
const _cyan = Color(0xFF16D9E8);
const _soft = Color(0xFFB9CBD8);
const _faint = Color(0xFF7E97A6);

/// The grid the pages are drawn on: this wide, and at least this tall below
/// the status bar. A shorter screen shrinks the whole page together.
const double _wide = 390, _tall = 664;

/// Kept clear at the head for the buttons, and at the foot for the dots.
const double _head = 46, _foot = 34;

/// The storage frames some pictures with a blurred band at the head and the
/// foot. A large picture is drawn this much larger, so the bands fall outside.
const double _bleed = 1.18;

/// The height of a story's card, and between the parts of a page.
const double _storyH = 86, _gap = 14;

TextStyle _sans(
  double size, {
  Color color = Colors.white,
  FontWeight weight = FontWeight.w500,
  double height = 1.25,
}) => GoogleFonts.inter(
  color: color,
  fontSize: size,
  fontWeight: weight,
  height: height,
);

BoxDecoration _box({double radius = 14, bool lit = false}) => BoxDecoration(
  color: _card.withValues(alpha: 0.85),
  borderRadius: BorderRadius.circular(radius),
  border: Border.all(color: lit ? _cyan.withValues(alpha: 0.8) : _edge),
);

const _icons = <String, IconData>{
  'balance': Icons.balance_rounded,
  'book': Icons.menu_book_rounded,
  'campaign': Icons.campaign_rounded,
  'hourglass': Icons.hourglass_bottom_rounded,
  'layers': Icons.layers_rounded,
  'refresh': Icons.sync_rounded,
  'wallet': Icons.account_balance_wallet_rounded,
  'bell': Icons.notifications_rounded,
  'access': Icons.accessible_forward_rounded,
  'binoculars': Icons.travel_explore_rounded,
  'bolt': Icons.bolt_rounded,
  'box': Icons.inventory_2_outlined,
  'calendar': Icons.calendar_month_rounded,
  'care': Icons.volunteer_activism_rounded,
  'check': Icons.check_rounded,
  'checklist': Icons.checklist_rounded,
  'chip': Icons.memory_rounded,
  'coins': Icons.savings_rounded,
  'doc': Icons.description_outlined,
  'edit': Icons.draw_rounded,
  'flag': Icons.flag_rounded,
  'folder': Icons.folder_open_rounded,
  'food': Icons.restaurant_rounded,
  'forum': Icons.forum_rounded,
  'globe': Icons.public_rounded,
  'growth': Icons.bar_chart_rounded,
  'handshake': Icons.handshake_rounded,
  'heart': Icons.favorite_rounded,
  'home': Icons.home_work_rounded,
  'info': Icons.info_outline_rounded,
  'infra': Icons.engineering_rounded,
  'institution': Icons.account_balance_rounded,
  'leaf': Icons.eco_rounded,
  'link': Icons.link_rounded,
  'medical': Icons.medical_services_rounded,
  'mic': Icons.mic_rounded,
  'people': Icons.groups_rounded,
  'pin': Icons.location_on_rounded,
  'question': Icons.help_outline_rounded,
  'shield': Icons.verified_user_outlined,
  'ship': Icons.directions_boat_rounded,
  'south': Icons.south_america_rounded,
  'star': Icons.star_rounded,
  'target': Icons.track_changes_rounded,
  'train': Icons.train_rounded,
  'travel': Icons.flight_rounded,
  'trophy': Icons.emoji_events_rounded,
};

IconData _icon(String name) => _icons[name] ?? Icons.star_rounded;

class PulseBriefingPages extends StatefulWidget {
  final PulseEvent event;
  final EventLayout layout;

  /// The dates as the page words them ("Dec 21–30, 2026").
  final String dates;
  final Future<List<NewsArticle>> news;
  final VoidCallback? onRetry;
  final void Function(List<NewsArticle> news, int index) onOpen;
  final VoidCallback onSeeAll;

  const PulseBriefingPages({
    super.key,
    required this.event,
    required this.layout,
    required this.dates,
    required this.news,
    this.onRetry,
    required this.onOpen,
    required this.onSeeAll,
  });

  @override
  State<PulseBriefingPages> createState() => _PulseBriefingPagesState();
}

class _PulseBriefingPagesState extends State<PulseBriefingPages> {
  final _pages = PageController();
  int _at = 0;

  /// How much the grid is shrunk or grown on this screen.
  double _scale = 1;

  /// The chosen tab of each tabbed page, by page number.
  final _tabAt = <int, int>{};

  /// A parliament session's own file, where it has one.
  late final Future<SessionInfo?> _session = widget.event.isParliament
      ? SessionInfo.file(widget.event.incidentId)
      : Future.value(null);

  /// The stories, those about the topic first, and how they stand.
  List<NewsArticle> _news = const [];
  bool _loading = true, _failed = false;
  SessionInfo _info = const SessionInfo();

  late EventBriefing _brief;

  PulseEvent get event => widget.event;
  EventLayout get layout => widget.layout;
  Map<String, dynamic> get _d => event.details;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _go(int page) => _pages.animateToPage(
    page,
    duration: const Duration(milliseconds: 300),
    curve: Curves.easeOut,
  );

  // ------------------------------------------------------------- the record

  static String? _wordsOf(Object? value) =>
      value is String && value.trim().isNotEmpty
      ? value.replaceAll('\n', ' ').trim()
      : null;

  String? _text(String key) => _wordsOf(_d[key]);

  static List<Map<String, dynamic>> _maps(Object? raw) => [
    if (raw is List)
      for (final e in raw)
        if (e is Map) Map<String, dynamic>.from(e),
  ];

  List<Map<String, dynamic>> _list(String key) => _maps(_d[key]);

  List<String> _strings(String key) => [
    if (_d[key] case final List<dynamic> raw)
      for (final e in raw)
        if (e is String && e.trim().isNotEmpty) e.trim(),
  ];

  /// Part of the longer account a summit's record carries (`details.story`).
  Object? _story(String part, String key) => switch (_d['story']) {
    final Map<dynamic, dynamic> story => switch (story[part]) {
      final Map<dynamic, dynamic> found => found[key],
      _ => null,
    },
    _ => null,
  };

  List<BriefItem> _items(Object? raw) => [
    for (final m in _maps(raw)) BriefItem.fromJson(m),
  ];

  String get _image => _text('heroImage') ?? event.imageUrl ?? event.picture;

  String get _about =>
      (_text('about') ?? event.tagline ?? '').replaceAll('\n', ' ').trim();

  String get _venue =>
      _text('venue') ??
      (layout == EventLayout.conflict
          ? [
              for (final p in _list('participants')) '${p['name'] ?? ''}',
            ].where((n) => n.isNotEmpty).join(' · ')
          : _government == _Government.census
          ? tr('India')
          : '');

  /// The name without the year it ends in, and that year.
  (String, String?) get _name {
    final name = event.name.trim();
    final year = RegExp(r'\s(\d{4})$').firstMatch(name);
    return year == null
        ? (name, null)
        : (name.substring(0, year.start), year.group(1));
  }

  /// Which of the government template's three this is, where it is one.
  _Government? get _government => layout != EventLayout.briefing
      ? null
      : event.isParliament
      ? _Government.parliament
      : event.type == 'UnionBudget'
      ? _Government.budget
      : EventBriefing.isCensus(event)
      ? _Government.census
      : null;

  bool get _isVisit =>
      layout == EventLayout.tour &&
      RegExp(
        r'visit|tour',
        caseSensitive: false,
      ).hasMatch('${event.type ?? ''} ${event.name}');

  /// The figures, each with its caption.
  List<BriefItem> get _figures => [
    for (final h in _list('highlights'))
      BriefItem(
        '${h['icon'] ?? 'star'}',
        '${h['value'] ?? h['title'] ?? ''}',
        '${h['label'] ?? h['sub'] ?? ''}',
      ),
  ];

  static final _today = DateUtils.dateOnly(DateTime.now());

  /// Words written while a thing was still to come. Its day passing does not
  /// tell that it happened.
  static final _wasDue = RegExp(
    r'\bdue\b|expected|tentative|scheduled|likely',
    caseSensitive: false,
  );

  /// What has happened, newest first, and what is ahead, soonest first.
  ({List<PulseMoment> past, List<PulseMoment> ahead}) get _moments {
    final past = <PulseMoment>[], ahead = <PulseMoment>[];
    final told = [
      for (final m in _maps(_story('timeline', 'items')))
        (date: '${m['date'] ?? ''}', text: '${m['text'] ?? ''}'),
    ];
    for (final m
        in told.isNotEmpty ? told : pulseMoments(event, _news, limit: 8).list) {
      if (m.text.trim().isEmpty) continue;
      final day = pulseMomentDay(event, m.date);
      if (day != null && day.isAfter(_today)) {
        ahead.add(m);
      } else if (!_wasDue.hasMatch(m.text)) {
        past.add(m);
      }
    }
    return (past: past, ahead: ahead.reversed.toList());
  }

  /// The recorded dates, in order.
  List<({String date, String text, DateTime? day})> get _agenda => [
    for (final a in _list('agenda'))
      if (_wordsOf(a['text'] ?? a['title']) case final text?)
        (
          date: '${a['date'] ?? ''}',
          text: text,
          day: pulseMomentDay(event, '${a['date'] ?? ''}'),
        ),
  ];

  // ------------------------------------------------------------ the stories

  static bool _isAbout(NewsArticle a, String? words) =>
      words != null && RegExp(words, caseSensitive: false).hasMatch(a.title);

  /// The stories with those about the topic itself first: its feed also holds
  /// some that only mention it.
  List<NewsArticle> _sorted(List<NewsArticle> news) => [
    ...news.where((a) => _isAbout(a, _match)),
    ...news.where((a) => !_isAbout(a, _match)),
  ];

  /// The words of a title that make a story one about the topic itself.
  String get _match =>
      _brief.line('match') ?? RegExp.escape(event.name.trim().split(' ').first);

  /// A different story for each page: the first about [words] that no page
  /// before it shows, else the first left over.
  int _pick(int page) {
    final wanted = [
      null,
      ...switch (layout) {
        EventLayout.briefing => const [
          'session|agenda|schedule|date|consult|enumerat|talks',
          'issue|opposition|demand|bill|caste|tariff|tax',
          'bill|pass|approve|report|final|sign|data',
        ],
        EventLayout.conflict => const [
          'attack|strike|troops|war|forces',
          'civilian|kill|home|refugee|aid|power',
          'talks|peace|ceasefire',
        ],
        EventLayout.sports => const [
          'team|captain|franchise|squad',
          'fixture|schedule|match|venue|opener',
          'auction|trade|player|injur',
        ],
        EventLayout.festival => const [
          'temple|ritual|pooja|snan|bath|priest',
          'prepar|works|plan|review|ready|crore',
          'train|traffic|police|crowd|facilit|camp',
        ],
        EventLayout.summit => const [
          'energy|growth|trade|AI\\b|debt',
          'president|minister|meet|leaders',
          'declaration|agree|outcome|deal',
        ],
        EventLayout.tour => const [
          'arrive|visit|diaspora|welcome',
          'meet|talks|leaders',
          'agreement|pact|deal|trade',
        ],
      },
    ];
    // Those about the topic itself come first in the list.
    final own = _news.where((a) => _isAbout(a, _match)).length;
    final taken = <int>{};
    for (var p = 0; p <= page; p++) {
      final words = wanted[p];
      final left = [
        for (var i = 0; i < _news.length; i++)
          if (!taken.contains(i)) i,
      ];
      if (left.isEmpty) return -1;
      final found = left.firstWhere(
        (i) => words != null && i < own && _isAbout(_news[i], words),
        orElse: () => left.first,
      );
      if (p == page) return found;
      taken.add(found);
    }
    return -1;
  }

  // ------------------------------------------------------------------ build

  @override
  Widget build(BuildContext context) {
    _brief = EventBriefing.of(event);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: _bg,
        body: FutureBuilder<SessionInfo?>(
          future: _session,
          builder: (context, session) => FutureBuilder<List<NewsArticle>>(
            future: widget.news,
            builder: (context, snap) {
              _info = session.data ?? event.session;
              _loading = snap.connectionState != ConnectionState.done;
              _failed = !_loading && snap.hasError;
              _news = _sorted(snap.data ?? const []);
              return _grid(context);
            },
          ),
        ),
      ),
    );
  }

  Widget _grid(BuildContext context) {
    final pad = MediaQuery.viewPaddingOf(context);
    // Where the reader has made text larger, the page grows with it and
    // scrolls; at the ordinary sizes it is exactly one screen.
    final asked = MediaQuery.textScalerOf(context).scale(16) / 16;
    final larger = asked <= 1.15 ? 1.0 : math.min(asked, 1.5);
    return Padding(
      padding: EdgeInsets.only(bottom: pad.bottom),
      child: LayoutBuilder(
        builder: (context, room) {
          final scale = math.min(
            room.maxWidth / _wide,
            (room.maxHeight - pad.top) / _tall,
          );
          _scale = scale;
          final size = Size(room.maxWidth / scale, room.maxHeight / scale);
          final inset = pad.top / scale;
          Widget page(Widget child) {
            if (larger == 1) return child;
            final wide = size.width / larger, tall = _tall + inset;
            return SingleChildScrollView(
              child: SizedBox(
                width: size.width,
                height: math.max(size.height, tall * larger),
                child: FittedBox(
                  child: SizedBox(
                    width: wide,
                    height: math.max(size.height / larger, tall),
                    child: child,
                  ),
                ),
              ),
            );
          }

          final pages = [
            _cover(inset, size),
            for (final body in [_page2(), _page3(), _page4(), _storySoFar()])
              Padding(
                padding: EdgeInsets.fromLTRB(14, inset + _head, 14, _foot),
                child: body,
              ),
          ];
          return SizedBox.fromSize(
            size: room.biggest,
            child: FittedBox(
              child: SizedBox.fromSize(
                size: size,
                // The grid fixes every size, so text size is not applied twice.
                child: MediaQuery.withNoTextScaling(
                  child: Stack(
                    children: [
                      PageView(
                        controller: _pages,
                        onPageChanged: (p) => setState(() => _at = p),
                        children: [for (final p in pages) page(p)],
                      ),
                      Positioned(
                        left: 4,
                        right: 8,
                        top: inset,
                        height: _head,
                        child: _topBar(),
                      ),
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        height: _foot,
                        child: _dots(pages.length),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _topBar() => Row(
    children: [
      if (!PulseEmbed.of(context)) AppBackButton(onPhoto: true, scale: _scale),
      const Spacer(),
      ValueListenableBuilder(
        valueListenable: StoryFollows.follows,
        builder: (context, _, _) {
          final on = StoryFollows.isFollowing(event.incidentId);
          return IconButton(
            key: FollowStoryButton.buttonKey,
            icon: Icon(
              on
                  ? Icons.notifications_active_rounded
                  : Icons.notifications_none_rounded,
              size: 25,
            ),
            color: on ? _cyan : Colors.white,
            tooltip: on ? tr('Unfollow this story') : tr('Follow this story'),
            onPressed: () => toggleFollow(context, pulseArticle(event)),
          );
        },
      ),
      // Its own context, so the sheet knows where the button is.
      Builder(
        builder: (context) => IconButton(
          icon: const Icon(Icons.ios_share_rounded, size: 23),
          color: Colors.white,
          tooltip: tr('Share'),
          onPressed: () => sharePulse(context, [
            event.name,
            widget.dates,
            _venue.isEmpty ? null : _venue,
          ], incidentId: event.incidentId),
        ),
      ),
    ],
  );

  Widget _dots(int count) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      for (var i = 0; i < count; i++)
        Semantics(
          button: true,
          selected: i == _at,
          label: '${i + 1}/$count',
          child: GestureDetector(
            key: ValueKey('pulse-dot-$i'),
            behavior: HitTestBehavior.opaque,
            onTap: () => _go(i),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 10),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: i == _at ? 12 : 9,
                height: 9,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(5),
                  color: i == _at ? _cyan : _faint.withValues(alpha: 0.5),
                ),
              ),
            ),
          ),
        ),
    ],
  );

  // --------------------------------------------------------------- the parts

  Widget _bar(double height) => Container(
    width: 4,
    height: height,
    decoration: BoxDecoration(
      color: _cyan,
      borderRadius: BorderRadius.circular(2),
    ),
  );

  Widget _page(String title, String line, List<Widget> children) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(6, 0, 6, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _bar(26),
                const SizedBox(width: 11),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      title,
                      style: _sans(25, weight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 5),
            Text(
              line,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: _sans(13.5, color: _soft, height: 1.3),
            ),
          ],
        ),
      ),
      ...children,
      const SizedBox(height: 4),
    ],
  );

  Widget _section(String title, {bool all = false}) => Padding(
    padding: const EdgeInsets.only(bottom: 9),
    child: Row(
      children: [
        _bar(17),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _sans(16, weight: FontWeight.w700),
          ),
        ),
        if (all)
          InkWell(
            onTap: widget.onSeeAll,
            borderRadius: BorderRadius.circular(12),
            child: Row(
              children: [
                Text(
                  tr('View All'),
                  style: _sans(13, color: _cyan, weight: FontWeight.w700),
                ),
                const Icon(Icons.chevron_right_rounded, color: _cyan, size: 20),
              ],
            ),
          ),
      ],
    ),
  );

  /// A card that can be tapped, with its light over the card's own colour.
  Widget _tap({
    required Widget child,
    VoidCallback? onTap,
    bool lit = false,
    double radius = 14,
    bool? selected,
    String? label,
  }) => Semantics(
    button: onTap != null,
    selected: selected,
    label: label,
    child: Material(
      type: MaterialType.transparency,
      child: Ink(
        decoration: _box(radius: radius, lit: lit),
        child: InkWell(
          borderRadius: BorderRadius.circular(radius),
          onTap: onTap,
          child: child,
        ),
      ),
    ),
  );

  static const _chevron = Icon(
    Icons.chevron_right_rounded,
    color: _soft,
    size: 23,
  );

  /// A picture from the network or the app; its topic's sign where there is
  /// none to be had.
  Widget _photo(
    String? source, {
    String icon = 'globe',
    Alignment alignment = Alignment.center,
  }) {
    Widget blank() => DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0F3A5C), Color(0xFF06182A)],
        ),
      ),
      child: Center(child: Icon(_icon(icon), color: _cyan, size: 32)),
    );
    if (source == null) return blank();
    if (source.startsWith('assets/')) {
      return Image.asset(source, fit: BoxFit.cover, alignment: alignment);
    }
    if (!source.startsWith('http')) return blank();
    return PulsePhoto(
      imageUrl: source,
      fit: BoxFit.cover,
      alignment: alignment,
      placeholder: (_, _) => const ColoredBox(color: _card),
      errorWidget: (_, _, _) => blank(),
    );
  }

  /// [text] in as many whole lines as there is room for, so that none is cut
  /// through the middle.
  Widget _fill(
    String text,
    TextStyle style, {
    int most = 4,
    TextAlign? align,
  }) => LayoutBuilder(
    builder: (context, room) => Text(
      text,
      maxLines: room.maxHeight.isFinite
          ? (room.maxHeight / (style.fontSize! * style.height!)).floor().clamp(
              1,
              most,
            )
          : most,
      overflow: TextOverflow.ellipsis,
      textAlign: align,
      style: style,
    ),
  );

  /// An item as a row: its sign or its picture, its title, the line under it.
  Widget _row(
    BriefItem item, {
    bool photo = false,
    bool lit = false,
    VoidCallback? onTap,
    Widget? end,
    int lines = 1,
  }) => _tap(
    lit: lit,
    onTap: onTap ?? () => _open(item),
    child: Row(
      children: [
        if (photo)
          Padding(
            padding: const EdgeInsets.all(5),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                width: 108,
                height: double.infinity,
                child: _photo(item.image, icon: item.icon),
              ),
            ),
          )
        else
          SizedBox(
            width: 60,
            child: Icon(_icon(item.icon), color: _cyan, size: 31),
          ),
        if (photo) const SizedBox(width: 9),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr(item.title),
                  maxLines: lines,
                  overflow: TextOverflow.ellipsis,
                  style: _sans(15.5, weight: FontWeight.w700, height: 1.2),
                ),
                if (item.text.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Flexible(
                    child: _fill(
                      tr(item.text),
                      _sans(12.5, color: _soft, height: 1.25),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(width: 4),
        end ?? _chevron,
        const SizedBox(width: 7),
      ],
    ),
  );

  Widget _rows(List<Widget> rows, {double gap = 9}) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: gap,
    children: [for (final row in rows) Expanded(child: row)],
  );

  Widget _tabs(int page, List<String> labels, {int initial = 0}) {
    final at = _tabAt[page] ?? initial;
    return SizedBox(
      height: 38,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 7,
        children: [
          for (final (i, label) in labels.indexed)
            Expanded(
              child: Semantics(
                button: true,
                selected: i == at,
                child: Material(
                  type: MaterialType.transparency,
                  child: Ink(
                    decoration: BoxDecoration(
                      color: i == at ? _cyan : _card,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: i == at ? _cyan : _edge),
                    ),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: () => setState(() => _tabAt[page] = i),
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              label,
                              style: _sans(
                                13.5,
                                color: i == at ? _bg : Colors.white,
                                weight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// A small tile: a sign over a figure or a word, and its caption.
  Widget _tile(BriefItem item, {VoidCallback? onTap}) => _tap(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(_icon(item.icon), color: _cyan, size: 24),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              tr(item.title),
              style: _sans(
                item.text.isEmpty ? 13 : 16,
                weight: FontWeight.w700,
                height: 1.2,
              ),
            ),
          ),
          if (item.text.isNotEmpty)
            Flexible(
              child: _fill(
                tr(item.text),
                _sans(
                  item.text.length > 30 ? 10.5 : 11.5,
                  color: _soft,
                  height: 1.2,
                ),
                most: 2,
                align: TextAlign.center,
              ),
            ),
        ],
      ),
    ),
  );

  Widget _tiles(List<BriefItem> items, {double height = 92, int? to}) =>
      SizedBox(
        height: height,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 9,
          children: [
            for (final item in items.take(3))
              Expanded(
                child: _tile(
                  item,
                  onTap: to == null ? () => _open(item) : () => _go(to),
                ),
              ),
          ],
        ),
      );

  /// A picture with its name over the foot of it.
  Widget _captioned(BriefItem item, {double size = 13.5, Alignment? at}) =>
      Semantics(
        button: true,
        child: GestureDetector(
          onTap: () => _open(item),
          child: Container(
            foregroundDecoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: _edge),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _photo(
                    item.image,
                    icon: item.icon,
                    alignment: at ?? Alignment.center,
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0x0003101F), Color(0xF003101F)],
                        stops: [0.4, 0.92],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 8,
                    right: 8,
                    bottom: 8,
                    child: Column(
                      children: [
                        Text(
                          tr(item.title),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: _sans(
                            size,
                            weight: FontWeight.w700,
                            height: 1.2,
                          ),
                        ),
                        if (item.text.isNotEmpty && at != null)
                          Text(
                            tr(item.text),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: _sans(12, color: _soft),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

  /// A story's card, or what stands in for one.
  Widget _storyCard(int index, {bool boxed = true}) {
    if (_failed) {
      return _tap(
        onTap: widget.onRetry,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              tr('Could not load the stories. Try again'),
              textAlign: TextAlign.center,
              style: _sans(13.5, color: _cyan, weight: FontWeight.w700),
            ),
          ),
        ),
      );
    }
    if (_loading) {
      return Semantics(
        label: tr('Loading stories'),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: const PhotoLoading(ground: _card),
        ),
      );
    }
    final story = index >= 0 && index < _news.length ? _news[index] : null;
    final at = story?.displayTime;
    final body = Row(
      children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: boxed ? 5 : 0, vertical: 5),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(
              width: 116,
              height: double.infinity,
              child: switch (story?.cardImageUrl) {
                final url? when url.isNotEmpty => LoadingPhoto(
                  url: url,
                  fit: BoxFit.cover,
                  memCacheWidth: 400,
                  ground: _card,
                  errorBuilder: (_) => _photo(_image),
                ),
                _ => _photo(_image),
              },
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  story == null
                      ? tr('Illustrative')
                      : [
                          story.source.isEmpty ? tr('Latest') : story.source,
                          if (at != null)
                            DateFormat('d MMM').format(at.toLocal()),
                        ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _sans(11.5, color: _cyan, weight: FontWeight.w600),
                ),
                const SizedBox(height: 2),
                Flexible(
                  child: _fill(
                    story?.title ??
                        trf('What to expect from {name}', {'name': event.name}),
                    _sans(14, weight: FontWeight.w700, height: 1.22),
                    most: 3,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 4),
        _chevron,
        SizedBox(width: boxed ? 7 : 2),
      ],
    );
    final open = story == null
        ? widget.onSeeAll
        : () => widget.onOpen(_news, index);
    return boxed
        ? _tap(onTap: open, child: body)
        : InkWell(onTap: open, child: body);
  }

  Widget _pageStory(int page) =>
      SizedBox(height: _storyH, child: _storyCard(_pick(page)));

  /// Lines with a tick each, sharing the height between them.
  Widget _ticks(List<String> lines) => Column(
    children: [
      for (final (i, line) in lines.indexed) ...[
        if (i > 0) const Divider(height: 1, thickness: 0.7, color: _edge),
        Expanded(
          child: Row(
            children: [
              const Icon(Icons.check_circle_rounded, color: _cyan, size: 21),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  tr(line),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: _sans(13.5, height: 1.25),
                ),
              ),
            ],
          ),
        ),
      ],
    ],
  );

  /// Dates down a line of their own, each beside its box.
  Widget _timeline(List<Widget> boxes) => Column(
    children: [
      for (final (i, box) in boxes.indexed)
        Expanded(
          child: Row(
            children: [
              SizedBox(
                width: 24,
                child: Column(
                  children: [
                    Expanded(
                      child: Container(width: 2, color: i == 0 ? null : _cyan),
                    ),
                    const Icon(Icons.circle, size: 12, color: _cyan),
                    Expanded(
                      child: Container(
                        width: 2,
                        color: i == boxes.length - 1 ? null : _cyan,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4.5),
                  child: box,
                ),
              ),
            ],
          ),
        ),
    ],
  );

  // ---------------------------------------------------------- an item opened

  Future<void> _visit(String url) async {
    final uri = Uri.tryParse(url);
    if (uri != null) await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  /// All there is on an item: its picture, its words, its points, and the
  /// stories about it.
  void _open(BriefItem item) {
    final found = [
      for (final (i, a) in _news.indexed)
        if (_isAbout(a, item.about)) i,
    ].take(4).toList();
    // The record's own moments on it, beside the stories.
    final told = [
      if (item.about case final words? when words.isNotEmpty)
        for (final m in _moments.past)
          if (RegExp(words, caseSensitive: false).hasMatch(m.text)) m,
    ].take(4).toList();
    final credit = briefingCredits[item.image];
    final crest = item.image?.contains('/crest_') ?? false;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _card,
      showDragHandle: true,
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.86,
        maxWidth: 640,
      ),
      builder: (sheet) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (item.image != null && !crest) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: AspectRatio(
                    aspectRatio: 16 / 9,
                    child: _photo(
                      item.image,
                      icon: item.icon,
                      alignment: const Alignment(0, -0.6),
                    ),
                  ),
                ),
                if (credit != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 5),
                    child: Text(
                      trf('Photo: {credit}', {'credit': credit}),
                      style: _sans(11, color: _faint),
                    ),
                  ),
                const SizedBox(height: 14),
              ],
              Row(
                children: [
                  if (crest)
                    Image.asset(item.image!, width: 44)
                  else
                    Icon(_icon(item.icon), color: _cyan, size: 28),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      tr(item.title),
                      style: _sans(20, weight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
              for (final words in [
                if (item.text.isNotEmpty) item.text,
                ?item.detail,
              ])
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(
                    tr(words),
                    style: _sans(15, color: _soft, height: 1.45),
                  ),
                ),
              for (final point in item.points)
                Padding(
                  padding: const EdgeInsets.only(top: 11),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.check_circle_rounded,
                        color: _cyan,
                        size: 20,
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Text(tr(point), style: _sans(14.5, height: 1.4)),
                      ),
                    ],
                  ),
                ),
              if (told.isNotEmpty) ...[
                const SizedBox(height: 20),
                _section(tr('What has happened')),
                for (final m in told)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 9, left: 12),
                    child: Text.rich(
                      TextSpan(
                        text: m.date.isEmpty ? '' : '${m.date}  ',
                        style: _sans(13, color: _cyan, height: 1.4),
                        children: [
                          TextSpan(
                            text: m.text,
                            style: const TextStyle(color: Colors.white),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
              if (item.url case final url?)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: _cyan,
                      foregroundColor: _bg,
                    ),
                    onPressed: () => _visit(url),
                    icon: const Icon(Icons.open_in_new_rounded, size: 18),
                    label: Text(tr('Open the official site')),
                  ),
                ),
              if (found.isNotEmpty) ...[
                const SizedBox(height: 20),
                _section(tr('Related News')),
                for (final i in found)
                  SizedBox(height: _storyH, child: _storyCard(i, boxed: false)),
              ],
              TextButton(
                onPressed: () {
                  Navigator.of(sheet).pop();
                  widget.onSeeAll();
                },
                child: Text(
                  tr('See the full story'),
                  style: _sans(14, color: _cyan, weight: FontWeight.w700),
                ),
              ),
              if (crest)
                Text(
                  tr(
                    'Crest drawn for the app from game-icons.net (CC BY 3.0), not the team’s logo',
                  ),
                  textAlign: TextAlign.center,
                  style: _sans(11, color: _faint),
                ),
            ],
          ),
        ),
      ),
    );
  }

  // --------------------------------------------------------------- 1  cover

  (String, IconData) get _badge => switch (layout) {
    _ when _government != null || event.tab == 'Government' => (
      _text('chip') ?? tr('GOVERNMENT'),
      Icons.account_balance_rounded,
    ),
    EventLayout.briefing => (
      _text('chip') ?? tr('BRIEFING'),
      Icons.account_balance_rounded,
    ),
    EventLayout.conflict => (
      _text('chip') ?? tr('Conflict'),
      Icons.public_rounded,
    ),
    EventLayout.sports => (
      _text('chip') ?? tr('SPORTS'),
      Icons.emoji_events_rounded,
    ),
    EventLayout.festival => (
      _text('chip') ?? tr('Festival'),
      Icons.temple_hindu_rounded,
    ),
    EventLayout.summit => (
      _text('chip') ?? _text('category') ?? tr('Summit'),
      Icons.groups_rounded,
    ),
    EventLayout.tour => (
      _text('chip') ?? _text('category') ?? tr('Briefing'),
      _isVisit ? Icons.flight_rounded : Icons.article_rounded,
    ),
  };

  /// The three figures of the cover: the record's, made up with what holds for
  /// the type.
  List<BriefItem> get _coverTiles {
    final teams = _teams.length;
    if (layout == EventLayout.sports && teams > 0) {
      return [
        BriefItem('people', '$teams', tr('Teams')),
        BriefItem('trophy', tr('T20'), tr('Format')),
        BriefItem('calendar', tr('Fixtures'), tr('Awaited')),
      ];
    }
    return [
      ..._figures,
      if (event.isParliament) ...[
        BriefItem('institution', tr('Lok Sabha'), tr('(Lower House)')),
        BriefItem('institution', tr('Rajya Sabha'), tr('(Upper House)')),
        BriefItem('doc', tr('Parliament'), tr('Business')),
      ],
      if (_list('participants').length + _list('guests').length case final n
          when n > 2 && layout == EventLayout.summit)
        BriefItem('people', '$n', tr('Countries')),
      if (event.developments > 0)
        BriefItem('doc', '${event.developments}', tr('Developments')),
      if (event.status.isNotEmpty)
        BriefItem('calendar', tr(event.status), tr('Status')),
    ].take(3).toList();
  }

  /// The way on from the cover: what the topic is, or its next page.
  Widget _onward() {
    final about = switch (_story('cover', 'about')) {
      final Map<dynamic, dynamic> found => BriefItem.fromJson(found),
      _ => _brief('whatIs').firstOrNull,
    };
    if (about != null) {
      return SizedBox(
        height: 70,
        child: _row(
          BriefItem(
            'info',
            about.title,
            about.text,
            detail: about.detail,
            image: about.image,
            points: about.points,
          ),
          lit: true,
        ),
      );
    }
    final (icon, label, page) = switch (layout) {
      EventLayout.briefing => ('calendar', tr('Important Dates'), 1),
      EventLayout.sports => ('calendar', tr('Fixtures'), 2),
      EventLayout.festival => ('calendar', tr('Important Dates'), 2),
      EventLayout.summit => ('target', tr('Focus Areas'), 1),
      EventLayout.tour when _isVisit => ('travel', tr('Itinerary'), 1),
      _ => ('calendar', tr('Background'), 1),
    };
    return SizedBox(
      height: 48,
      child: _row(BriefItem(icon, label, ''), onTap: () => _go(page)),
    );
  }

  Widget _cover(double inset, Size size) {
    final (head, year) = _name;
    final (label, sign) = _badge;
    final visit = _isVisit;
    final since = _brief.line('since');
    final dates = widget.dates.isEmpty && since != null
        ? tr(since)
        : widget.dates;
    final facts = [
      if (dates.isNotEmpty) (Icons.calendar_month_rounded, dates),
      if (_venue.isNotEmpty) (Icons.location_on_rounded, _venue),
    ];
    // Side by side where both fit, else one under the other.
    final long = facts.fold<int>(0, (n, f) => n + f.$2.length) > 35;
    Widget fact((IconData, String) f) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(f.$1, color: _cyan, size: 18),
        const SizedBox(width: 7),
        Flexible(
          child: Text(
            f.$2,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _sans(13.5, weight: FontWeight.w600),
          ),
        ),
      ],
    );
    return Stack(
      children: [
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          height: size.height * (visit ? 0.42 : 0.46),
          child: ClipRect(
            child: Stack(
              fit: StackFit.expand,
              children: [
                Transform.scale(
                  scale: _bleed,
                  child: _photo(switch (_story('cover', 'image')) {
                    final String url => url,
                    _ => _image,
                  }, alignment: const Alignment(0, -0.3)),
                ),
                // Darker to the left and the foot, where the name lies.
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Color(visit ? 0x5503101F : 0xD903101F),
                        const Color(0x0003101F),
                      ],
                      stops: const [0, 0.8],
                    ),
                  ),
                ),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0xA003101F),
                        Color(0x0003101F),
                        Color(0x3303101F),
                        _bg,
                      ],
                      stops: [0, 0.28, 0.6, 1],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(14, inset + _head, 14, _foot),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.bottomLeft,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.bottomLeft,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: _bg.withValues(alpha: 0.6),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: _cyan),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(sign, color: _cyan, size: 17),
                                const SizedBox(width: 7),
                                Text(
                                  label,
                                  style: _sans(
                                    12.5,
                                    color: _cyan,
                                    weight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 9),
                          ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: visit ? 340 : 270,
                            ),
                            child: Text.rich(
                              TextSpan(
                                text: head,
                                children: [
                                  if (year != null)
                                    TextSpan(
                                      text: head.length < 7
                                          ? '\n$year'
                                          : ' $year',
                                      style: const TextStyle(color: _cyan),
                                    ),
                                ],
                              ),
                              maxLines: 4,
                              overflow: TextOverflow.ellipsis,
                              style:
                                  _sans(
                                    head.length < 7
                                        ? 46
                                        : visit
                                        ? 30
                                        : 35,
                                    weight: FontWeight.w800,
                                    height: 1.08,
                                  ).copyWith(
                                    shadows: const [
                                      Shadow(
                                        color: Color(0x99000000),
                                        blurRadius: 16,
                                      ),
                                    ],
                                  ),
                            ),
                          ),
                          if (_brief.line('line') case final line?)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                tr(line),
                                style: _sans(17, weight: FontWeight.w700),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 11),
              if (facts.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: long || facts.length == 1
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 4,
                          children: [for (final f in facts) fact(f)],
                        )
                      : Row(
                          children: [
                            Flexible(child: fact(facts[0])),
                            Container(
                              width: 1,
                              height: 17,
                              margin: const EdgeInsets.symmetric(
                                horizontal: 13,
                              ),
                              color: _faint,
                            ),
                            Flexible(child: fact(facts[1])),
                          ],
                        ),
                ),
              if (_about.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(6, 9, 6, 0),
                  child: Text(
                    _about,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: _sans(13.5, height: 1.38),
                  ),
                ),
              const SizedBox(height: _gap),
              if (_brief('cover').length >= 2) ...[
                for (final (i, item) in _brief('cover').take(2).indexed)
                  Padding(
                    padding: EdgeInsets.only(bottom: i == 0 ? 9 : _gap),
                    child: SizedBox(
                      height: 74,
                      child: _row(item, onTap: () => _go(i + 2)),
                    ),
                  ),
              ] else ...[
                if (switch (layout) {
                      _ when event.isParliament => tr('Session Highlights'),
                      _ when _government == _Government.budget => tr(
                        'Budget Highlights',
                      ),
                      _ when _government != null => tr('Highlights'),
                      EventLayout.summit => tr('Summit Highlights'),
                      EventLayout.tour when visit => tr('Visit Highlights'),
                      _ => null,
                    }
                    case final title?)
                  _section(title),
                _tiles(_coverTiles, to: 1),
                const SizedBox(height: 10),
                if (_government case final kind?) ...[
                  const SizedBox(height: 4),
                  _section(switch (kind) {
                    _Government.parliament => tr('Session Roadmap'),
                    _Government.budget => tr('Budget Roadmap'),
                    _Government.census => tr('Roadmap'),
                  }),
                  _roadmap(),
                ] else
                  _onward(),
                const SizedBox(height: _gap),
              ],
              if (_government == null &&
                  (size.height > 740 || _brief('cover').length >= 2))
                _section(switch (layout) {
                  EventLayout.sports => tr('In Focus'),
                  _ => tr('Latest News'),
                }, all: true),
              SizedBox(height: _storyH, child: _storyCard(_pick(0))),
              const SizedBox(height: 4),
            ],
          ),
        ),
      ],
    );
  }

  // ------------------------------------------------------------ pages 2 to 4

  Widget _page2() => switch (layout) {
    _ when _government != null => _governmentPage(_government!, 1),
    EventLayout.briefing => _agendaPage(),
    EventLayout.conflict => _backgroundPage(),
    EventLayout.sports => _teamsPage(),
    EventLayout.festival => _significancePage(),
    EventLayout.summit => _focusPage(),
    EventLayout.tour => _isVisit ? _itineraryPage() : _backgroundPage(),
  };

  Widget _page3() => switch (layout) {
    _ when _government != null => _governmentPage(_government!, 2),
    EventLayout.briefing => _keyIssuesPage(),
    EventLayout.conflict => _humanImpactPage(),
    EventLayout.sports => _fixturesPage(),
    EventLayout.festival => _datesPage(),
    EventLayout.summit => _whosTherePage(),
    EventLayout.tour => _isVisit ? _meetingsPage() : _keyPointsPage(),
  };

  Widget _page4() => switch (layout) {
    _ when _government != null => _governmentPage(_government!, 3),
    EventLayout.briefing => _decisionsPage(),
    EventLayout.conflict => _diplomacyPage(),
    EventLayout.sports => _highlightsPage(),
    EventLayout.festival => _visitorPage(),
    EventLayout.summit || EventLayout.tour => _outcomesPage(),
  };

  // Parliament, the Budget, the census --------------------------------------

  Widget _agendaPage() {
    final business = _brief('business').isNotEmpty
        ? _brief('business')
        : _focus;
    final past = _agenda.where((a) => !(a.day?.isAfter(_today) ?? true));
    final ahead = _agenda.where((a) => a.day?.isAfter(_today) ?? true);
    // The last step taken, and what follows it.
    final schedule = [
      if (past.isNotEmpty) past.last,
      ...ahead,
    ].take(3).toList();
    return _page(
      tr('Agenda'),
      tr(_brief.line('subtitle2') ?? 'What is planned, and when.'),
      [
        Expanded(
          child: _rows([for (final item in business.take(3)) _row(item)]),
        ),
        const SizedBox(height: _gap),
        _section(tr('Indicative Schedule')),
        Container(
          height: 40.0 * math.max(schedule.length, 1) + 8,
          decoration: _box(),
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
          child: schedule.isEmpty
              ? _dateLine(
                  widget.dates.isEmpty ? tr('Awaited') : widget.dates,
                  tr('Dates will be listed once they are confirmed.'),
                )
              : Column(
                  children: [
                    for (final (i, a) in schedule.indexed) ...[
                      if (i > 0)
                        const Divider(height: 1, thickness: 0.7, color: _edge),
                      Expanded(child: _dateLine(a.date, a.text)),
                    ],
                  ],
                ),
        ),
        const SizedBox(height: _gap),
        _pageStory(1),
      ],
    );
  }

  Widget _dateLine(String date, String text) => Row(
    children: [
      const Icon(Icons.calendar_month_rounded, color: _cyan, size: 20),
      const SizedBox(width: 10),
      SizedBox(
        width: 88,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(date, style: _sans(12.5, weight: FontWeight.w700)),
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: Text(
          text,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: _sans(12.5, color: _soft, height: 1.2),
        ),
      ),
    ],
  );

  /// What the record says the topic is centred on.
  List<BriefItem> get _focus => _items(_d['focus']);

  Widget _keyIssuesPage() {
    final issues = _brief('issues').isNotEmpty ? _brief('issues') : _focus;
    final points = _brief('points').isNotEmpty
        ? [for (final p in _brief('points')) p.title]
        : [for (final f in _focus) f.title];
    return _page(
      tr('Key Issues'),
      tr(
        _brief.line('subtitle3') ?? 'The subjects that matter most this time.',
      ),
      [
        Expanded(
          child: _rows([
            for (final item in issues.take(3)) _row(item, photo: true),
          ]),
        ),
        const SizedBox(height: _gap),
        if (points.isNotEmpty) ...[
          _section(tr('Key Discussion Points')),
          SizedBox(
            height: 36.0 * math.min(points.length, 3),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: _ticks(points.take(3).toList()),
            ),
          ),
          const SizedBox(height: _gap),
        ],
        _pageStory(2),
      ],
    );
  }

  /// Steps one after another, each with a line on what happens in it.
  Widget _process(List<BriefItem> steps) => Container(
    height: 138,
    decoration: _box(),
    padding: const EdgeInsets.fromLTRB(8, 12, 8, 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (i, step) in steps.indexed) ...[
          if (i > 0)
            const Padding(
              padding: EdgeInsets.only(top: 14),
              child: Icon(
                Icons.arrow_forward_rounded,
                color: Colors.white,
                size: 22,
              ),
            ),
          Expanded(
            child: Column(
              children: [
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: _cyan, width: 1.8),
                  ),
                  child: Icon(_icon(step.icon), color: _cyan, size: 26),
                ),
                const SizedBox(height: 7),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    tr(step.title),
                    style: _sans(13.5, weight: FontWeight.w700),
                  ),
                ),
                const SizedBox(height: 2),
                Flexible(
                  child: Text(
                    tr(step.text),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: _sans(11.5, color: _soft, height: 1.2),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    ),
  );

  Widget _decisionsPage() {
    final steps = _brief('process').take(3).toList();
    final how = _brief('howTo').firstOrNull;
    final ahead = _moments.ahead;
    final more = [
      for (final item in _brief('more').take(2))
        item.icon == 'binoculars'
            ? BriefItem(
                item.icon,
                item.title,
                item.text,
                about: _brief.line('match'),
                points: [
                  for (final m in ahead.take(4))
                    m.date.isEmpty ? m.text : '${m.date}: ${m.text}',
                ],
              )
            : BriefItem(
                item.icon,
                item.title,
                item.text,
                detail: item.detail,
                image: item.image,
                url: _text('learnMoreUrl') ?? item.url,
              ),
    ];
    return _page(
      tr('Decisions & Progress'),
      tr(
        _brief.line('subtitle4') ??
            'How it is decided, and how far it has come.',
      ),
      [
        if (steps.isNotEmpty) ...[
          _section(
            tr(_brief.line('processTitle') ?? 'Bill Progress: General Process'),
          ),
          _process(steps),
          const SizedBox(height: _gap),
        ],
        Expanded(
          child: _rows([
            for (final item in more) _row(item),
            if (how != null) _row(how, photo: true, lines: 2),
          ]),
        ),
        const SizedBox(height: _gap),
        _pageStory(3),
      ],
    );
  }

  // A war -------------------------------------------------------------------

  Widget _backgroundPage() {
    final sides = _list('participants').take(3).toList();
    final past = _moments.past;
    final given = [
      for (final t in _brief('timeline')) (date: t.title, text: t.text),
    ];
    final before = given.isNotEmpty ? given : past.reversed.take(2).toList();
    final latest = past.firstOrNull;
    final steps = [
      ...before,
      if (latest != null && !before.contains(latest))
        (
          date: [
            tr('Current Developments'),
            if (latest.date.isNotEmpty) latest.date,
          ].join(' · '),
          text: latest.text,
        ),
      if (before.isEmpty && latest == null)
        (
          date: tr('Current Developments'),
          text: tr('Updates will appear here as they are confirmed.'),
        ),
    ].take(4).toList();
    return _page(
      tr('Background'),
      trf('Key context and major developments in {name}.', {
        'name': event.name,
      }),
      [
        if (sides.isNotEmpty) ...[
          SizedBox(
            height: 58,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 9,
              children: [
                for (final side in sides)
                  Expanded(
                    child: DecoratedBox(
                      decoration: _box(),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(
                            children: [
                              _flag(side, 32),
                              const SizedBox(width: 10),
                              Text(
                                '${side['name'] ?? ''}',
                                style: _sans(17, weight: FontWeight.w700),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: _gap),
        ],
        _section(tr('Key Developments: A Brief Timeline')),
        Expanded(
          child: _timeline([
            for (final step in steps)
              Container(
                decoration: _box(),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 7,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      tr(step.date),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _sans(15.5, weight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Flexible(
                      child: _fill(
                        tr(step.text),
                        _sans(13, color: _soft, height: 1.3),
                      ),
                    ),
                  ],
                ),
              ),
          ]),
        ),
        const SizedBox(height: _gap),
        _section(tr('Related News'), all: true),
        _pageStory(1),
      ],
    );
  }

  /// A country's flag as a disc, from its two letters.
  Widget _flag(Map<String, dynamic> side, double size) => Container(
    width: size,
    height: size,
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: _card,
      border: Border.all(color: Colors.white38),
    ),
    child: switch (_flagUrl(side)) {
      final url? => PulsePhoto(
        imageUrl: url,
        fit: BoxFit.cover,
        placeholder: (_, _) => _emoji(side, size),
        errorWidget: (_, _, _) => _emoji(side, size),
      ),
      null => _emoji(side, size),
    },
  );

  Widget _emoji(Map<String, dynamic> side, double size) => FittedBox(
    fit: BoxFit.cover,
    child: Text('${side['flag'] ?? ''}', style: TextStyle(fontSize: size)),
  );

  /// The flag's picture: the record's, else the storage's own by its letters.
  static String? _flagUrl(Map<String, dynamic> side) {
    if (side['image'] case final String url when url.isNotEmpty) return url;
    final runes = '${side['flag'] ?? ''}'.runes.toList();
    if (runes.length != 2 || runes.any((r) => r < 0x1F1E6 || r > 0x1F1FF)) {
      return null;
    }
    final code = String.fromCharCodes([
      for (final r in runes) r - 0x1F1E6 + 0x61,
    ]);
    return 'https://civiximages.blob.core.windows.net/images/PulsePage/flags/$code.png';
  }

  Widget _humanImpactPage() => _page(
    tr('Human Impact'),
    tr('The people and communities most affected by the conflict.'),
    [
      SizedBox(
        height: 138,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: _photo(_image, alignment: const Alignment(0, -0.2)),
        ),
      ),
      const SizedBox(height: 10),
      Expanded(
        child: _rows([for (final item in _brief('impact').take(3)) _row(item)]),
      ),
      const SizedBox(height: _gap),
      _section(tr('Related News'), all: true),
      _pageStory(2),
    ],
  );

  Widget _diplomacyPage() => _page(
    tr('Diplomacy & Outlook'),
    tr('International efforts, current focus and key questions ahead.'),
    [
      Expanded(
        child: _rows([
          for (final item in _brief('diplomacy').take(4)) _row(item),
        ]),
      ),
      const SizedBox(height: _gap),
      SizedBox(
        height: 100,
        child: ValueListenableBuilder(
          valueListenable: StoryFollows.follows,
          builder: (context, _, _) {
            final on = StoryFollows.isFollowing(event.incidentId);
            return _row(
              BriefItem(
                'bell',
                on ? tr('Following') : tr('Follow Verified Updates'),
                tr(
                  'Stay informed with trusted, verified coverage on diplomacy, humanitarian efforts and key developments.',
                ),
              ),
              lit: true,
              onTap: () => toggleFollow(context, pulseArticle(event)),
              end: Icon(
                on
                    ? Icons.notifications_active_rounded
                    : Icons.notification_add_outlined,
                color: _cyan,
                size: 27,
              ),
            );
          },
        ),
      ),
      const SizedBox(height: _gap),
      _pageStory(3),
    ],
  );

  // A tournament ------------------------------------------------------------

  bool get _isIpl => event.name.toUpperCase().contains('IPL');

  List<BriefItem> get _teams {
    final given = _list('participants');
    if (given.isEmpty) return _isIpl ? iplTeams : const [];
    return [
      for (final p in given)
        iplTeams.firstWhere(
          (t) => _isIpl && (t.title == p['name'] || t.text == p['name']),
          orElse: () => BriefItem(
            'shield',
            '${p['name'] ?? ''}',
            '',
            image: p['image'] as String?,
            about: RegExp.escape('${p['name'] ?? ''}'),
          ),
        ),
    ];
  }

  Widget _teamsPage() {
    final teams = _teams;
    final figures = _figures;
    return _page(
      tr('Teams'),
      teams.isEmpty
          ? tr('Teams will be listed once they are confirmed.')
          : trf('The {n} franchises set for {name}.', {
              'n': '${teams.length}',
              'name': event.name,
            }),
      [
        Expanded(
          child: teams.isEmpty
              ? Align(
                  alignment: Alignment.topCenter,
                  child: SizedBox(
                    height: 84,
                    child: _row(
                      const BriefItem(
                        'people',
                        'Teams awaited',
                        'The line-up will be published by the organisers.',
                      ),
                    ),
                  ),
                )
              : _rows([
                  for (var row = 0; row < math.min(teams.length, 15); row += 5)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 8,
                      children: [
                        for (var i = row; i < row + 5; i++)
                          Expanded(
                            child: i < teams.length
                                ? _team(teams[i])
                                : const SizedBox.shrink(),
                          ),
                      ],
                    ),
                ]),
        ),
        if (figures.isNotEmpty) ...[
          const SizedBox(height: _gap),
          _section(tr('Auction & Squads')),
          _tiles(figures.skip(figures.length > 3 ? 1 : 0).toList(), to: 3),
        ],
        const SizedBox(height: _gap),
        _section(tr('Team News'), all: true),
        _pageStory(1),
      ],
    );
  }

  Widget _team(BriefItem team) => _tap(
    label: team.text.isEmpty ? null : team.text,
    onTap: () => _open(team),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 8),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Flexible(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 62),
              child: switch (team.image) {
                final asset? when asset.startsWith('assets/') => Image.asset(
                  asset,
                  fit: BoxFit.contain,
                ),
                final url? => PulsePhoto(
                  imageUrl: url,
                  fit: BoxFit.contain,
                  errorWidget: (_, _, _) => _blankCrest,
                ),
                null => _blankCrest,
              },
            ),
          ),
          const SizedBox(height: 7),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(team.title, style: _sans(14, weight: FontWeight.w800)),
          ),
        ],
      ),
    ),
  );

  static const _blankCrest = Icon(Icons.shield_rounded, color: _cyan, size: 44);

  Widget _fixturesPage() {
    final results = (_tabAt[2] ?? 0) == 1;
    final started = _agenda.where(
      (a) => a.day != null && !a.day!.isAfter(_today),
    );
    final ahead = _agenda.where((a) => a.day?.isAfter(_today) ?? false);
    final awaited = tr('Date: Awaited');
    final rows = results
        ? [
            BriefItem(
              'trophy',
              tr('No results yet'),
              tr('Results will appear once matches begin.'),
              image: null,
            ),
            // What the season has settled so far.
            for (final a in started.toList().reversed.take(2))
              BriefItem('check', a.text, a.date),
          ]
        : [
            for (final a in ahead.take(2))
              BriefItem('calendar', a.text, a.date),
            BriefItem('flag', tr('Opening match'), awaited),
            BriefItem('calendar', tr('League stage'), awaited),
            BriefItem('trophy', tr('Playoffs and final'), awaited),
          ];
    return _page(
      tr('Fixtures'),
      trf('Match schedules for {name} will be announced soon.', {
        'name': event.name,
      }),
      [
        _tabs(2, [tr('Upcoming'), tr('Results')]),
        const SizedBox(height: 10),
        Expanded(
          child: _rows([
            for (final item in rows.take(3))
              _row(
                BriefItem(
                  item.icon,
                  item.title,
                  item.text,
                  about: 'fixture|schedule|match|venue|auction',
                ),
                lines: 2,
              ),
          ]),
        ),
        const SizedBox(height: 10),
        Container(
          height: 62,
          decoration: _box(lit: true),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            children: [
              const Icon(Icons.info_outline_rounded, color: _cyan, size: 28),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  tr(
                    'Full schedule is not yet confirmed and will be published by the organisers.',
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: _sans(13, height: 1.3),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: _gap),
        _section(tr('Related Coverage'), all: true),
        _pageStory(2),
      ],
    );
  }

  Widget _highlightsPage() {
    final items = _brief('highlights');
    final points = [
      for (final m in _moments.past.take(3)) m.text,
      if (_moments.past.isEmpty) ...[
        'Format: T20 tournament.',
        'Squad news: Updates from teams.',
        'Players to watch: Key names to follow.',
      ],
    ];
    return _page(
      tr('Key Highlights'),
      trf('Squads, standings and the big talking points for {name}.', {
        'name': event.name,
      }),
      [
        if (items.length >= 3) ...[
          SizedBox(
            height: 84,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 9,
              children: [
                for (final item in items.take(2))
                  Expanded(
                    child: _tap(
                      onTap: () => _open(item),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(11, 8, 5, 8),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(_icon(item.icon), color: _cyan, size: 23),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      tr(item.title),
                                      style: _sans(
                                        15.5,
                                        weight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                                _chevron,
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              tr(item.text),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: _sans(12.5, color: _soft, height: 1.2),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 9),
          SizedBox(height: 66, child: _row(items[2])),
          const SizedBox(height: _gap),
        ],
        _section(tr('Key Points')),
        Expanded(
          child: Container(
            decoration: _box(),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: _ticks(points),
          ),
        ),
        const SizedBox(height: _gap),
        _section(tr('Related Coverage'), all: true),
        _pageStory(3),
      ],
    );
  }

  // A festival --------------------------------------------------------------

  Widget _significancePage() {
    final fact = _text('didYouKnow') ?? _brief.line('fact');
    final why = _text('why') ?? _brief.line('why');
    final photo = _brief('photo').firstOrNull;
    Widget words(String title, String text) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _section(title),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Text(
            tr(text),
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
            style: _sans(13.5, height: 1.4),
          ),
        ),
        const SizedBox(height: _gap),
      ],
    );
    return _page(
      tr('The Significance'),
      trf('The spiritual, cultural and historical importance of {name}.', {
        'name': _name.$1,
      }),
      [
        Expanded(
          child: Semantics(
            button: photo != null,
            child: GestureDetector(
              onTap: photo == null ? null : () => _open(photo),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: photo?.image != null
                    ? _photo(photo!.image)
                    : Transform.scale(scale: _bleed, child: _photo(_image)),
              ),
            ),
          ),
        ),
        const SizedBox(height: _gap),
        words(
          tr(_brief.line('whyTitle') ?? 'Why it matters'),
          why ??
              (_about.isEmpty
                  ? 'A gathering of deep cultural and spiritual significance.'
                  : _about),
        ),
        words(
          tr('Traditions'),
          _brief.line('traditions') ??
              'Sacred rituals, prayers, discourses and centuries-old religious traditions.',
        ),
        Container(
          decoration: _box(lit: true),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              Positioned(
                right: 8,
                top: 0,
                bottom: 0,
                child: Icon(
                  Icons.public_rounded,
                  color: _cyan.withValues(alpha: 0.22),
                  size: 76,
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 11, 78, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.lightbulb_rounded,
                          color: _cyan,
                          size: 24,
                        ),
                        const SizedBox(width: 10),
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              tr('Did You Know?'),
                              style: _sans(
                                16.5,
                                color: _cyan,
                                weight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      fact == null
                          ? tr(
                              'Tap the bell to be told when the dates and arrangements change.',
                            )
                          : tr(fact),
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                      style: _sans(13, height: 1.35),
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

  Widget _datesPage() {
    var dates = _agenda;
    // Room for five: the latest step taken stays, and what is ahead.
    if (dates.length > 5) {
      final done = dates.where((a) => !(a.day?.isAfter(_today) ?? true)).length;
      dates = dates.sublist(math.min(math.max(done - 1, 0), dates.length - 5));
      dates = dates.take(5).toList();
    }
    final next = dates.indexWhere((a) => a.day?.isAfter(_today) ?? false);
    final tentative = _d['tentative'] == true;
    final rows = dates.isEmpty
        ? [
            (
              'calendar',
              tr('Opening'),
              tr('Ceremonial commencement.'),
              tr('Awaited'),
              false,
            ),
            (
              'star',
              tr('Main bathing days'),
              tr('The key days of the gathering.'),
              tr('Awaited'),
              false,
            ),
            (
              'flag',
              tr('Conclusion'),
              tr('Formal closing.'),
              tr('Awaited'),
              false,
            ),
          ]
        : [
            for (final (i, a) in dates.indexed)
              (
                !(a.day?.isAfter(_today) ?? true)
                    ? 'check'
                    : i == dates.length - 1 && _agenda.last == a
                    ? 'flag'
                    : 'calendar',
                a.text,
                a.day == null
                    ? ''
                    : !a.day!.isAfter(_today)
                    ? ''
                    : switch (a.day!.difference(_today).inDays) {
                        1 => tr('Tomorrow'),
                        final n => trf('In {n} days', {'n': '$n'}),
                      },
                a.date,
                i == next,
              ),
          ];
    return _page(
      tr('Important Dates'),
      dates.isEmpty
          ? trf('Key phases of {name}. Dates are awaited.', {
              'name': event.name,
            })
          : tentative
          ? trf('Key phases of {name}. Dates are not official yet.', {
              'name': event.name,
            })
          : trf('Key phases of {name}.', {'name': event.name}),
      [
        Expanded(
          child: _timeline([
            for (final (icon, title, line, date, lit) in rows)
              Container(
                decoration: _box(lit: lit),
                padding: const EdgeInsets.fromLTRB(12, 5, 10, 5),
                child: Row(
                  children: [
                    Icon(_icon(icon), color: _cyan, size: 27),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Flexible(
                            child: _fill(
                              title,
                              _sans(14, weight: FontWeight.w700, height: 1.2),
                              most: line.isEmpty ? 3 : 2,
                            ),
                          ),
                          if (line.isNotEmpty)
                            Text(
                              line,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: _sans(12, color: _soft),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      constraints: const BoxConstraints(maxWidth: 116),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: _cyan),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          date,
                          style: _sans(
                            12,
                            color: _cyan,
                            weight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ]),
        ),
        const SizedBox(height: _gap),
        _section(tr('Preparations Update'), all: true),
        _pageStory(2),
      ],
    );
  }

  Widget _visitorPage() {
    final own = _text('learnMoreUrl');
    final guide = _brief('guidance').firstOrNull;
    final url = own ?? guide?.url;
    return _page(
      tr('Visitor Information'),
      trf('Useful guidance for pilgrims and visitors to {name}.', {
        'name': _name.$1,
      }),
      [
        Expanded(
          child: _rows([
            for (final item in _brief('visitor').take(3)) _row(item),
          ]),
        ),
        if (url != null) ...[
          const SizedBox(height: _gap),
          SizedBox(
            height: 78,
            child: _row(
              BriefItem(
                'link',
                'Official guidance',
                guide?.text ?? 'Visit the official portal for information.',
              ),
              lit: true,
              onTap: () => _visit(url),
              end: const Icon(
                Icons.open_in_new_rounded,
                color: _cyan,
                size: 23,
              ),
            ),
          ),
        ],
        const SizedBox(height: _gap),
        _section(tr('Related News'), all: true),
        _pageStory(3),
      ],
    );
  }

  // A visit, a summit -------------------------------------------------------

  Widget _itineraryPage() {
    final given = _brief('stops');
    final cities = [
      for (final c in _venue.split(RegExp(r'\s*(?:,|&|\band\b)\s*')))
        if (c.trim().isNotEmpty) c.trim(),
    ];
    final stops = given.isNotEmpty
        ? given
        : _agenda.isNotEmpty
        ? [
            for (final a in _agenda)
              BriefItem('pin', a.text, a.date, image: _image),
          ]
        : cities.isNotEmpty
        ? [
            for (final c in cities)
              BriefItem(
                'pin',
                c,
                tr('Meetings and engagements.'),
                image: _image,
              ),
          ]
        : [
            BriefItem(
              'travel',
              tr('Engagements awaited'),
              tr('The visit plan will be published once confirmed.'),
              image: _image,
            ),
          ];
    return _page(
      tr('Itinerary'),
      _venue.isEmpty
          ? tr('Visit plan with key engagements and meetings.')
          : trf(
              'Visit plan across {venue} with key engagements and meetings.',
              {'venue': _venue},
            ),
      [
        if (cities.length >= 2) ...[
          Container(
            height: 66,
            decoration: _box(),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Transform.rotate(
                  angle: math.pi / 4,
                  child: const Icon(
                    Icons.flight_rounded,
                    color: _cyan,
                    size: 32,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Stack(
                    children: [
                      Positioned(
                        left: 50,
                        right: 50,
                        top: 21,
                        child: Container(height: 2.5, color: _cyan),
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          for (final city in cities.take(3))
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 70),
                              child: Column(
                                children: [
                                  const SizedBox(height: 14),
                                  const Icon(
                                    Icons.radio_button_checked_rounded,
                                    color: _cyan,
                                    size: 17,
                                  ),
                                  const SizedBox(height: 3),
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      city,
                                      style: _sans(14, weight: FontWeight.w700),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: _gap),
        ],
        _section(tr('Itinerary Agenda')),
        Expanded(
          child: _rows([
            for (final stop in stops.take(2)) _row(stop, photo: true, lines: 2),
          ]),
        ),
        if (_brief('moments').isNotEmpty) ...[
          const SizedBox(height: _gap),
          _section(tr('Key Moments')),
          _tiles(_brief('moments'), height: 72),
        ],
        const SizedBox(height: _gap),
        _pageStory(1),
      ],
    );
  }

  Widget _meetingsPage() {
    final leaders = _brief('leaders').isNotEmpty
        ? _brief('leaders')
        : [
            for (final p in _list('participants'))
              BriefItem(
                'people',
                '${p['name'] ?? ''}',
                '${p['role'] ?? ''}',
                image: _flagUrl(p),
              ),
          ];
    final focus = _brief('focus').isNotEmpty ? _brief('focus') : _focus;
    final points = _strings('outcomes').isNotEmpty
        ? _strings('outcomes')
        : [for (final m in _moments.past.skip(1)) m.text];
    return _page(
      tr('Key Meetings'),
      tr('High-level discussions to advance the partnership.'),
      [
        if (leaders.isNotEmpty) ...[
          Expanded(
            flex: 11,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 9,
              children: [
                for (final p in leaders.take(2))
                  Expanded(
                    child: _captioned(p, size: 15.5, at: Alignment.topCenter),
                  ),
              ],
            ),
          ),
          const SizedBox(height: _gap),
        ],
        if (focus.isNotEmpty) ...[
          _section(tr('Focus Areas')),
          SizedBox(
            height: 92,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 9,
              children: [
                for (final f in focus.take(3)) Expanded(child: _captioned(f)),
              ],
            ),
          ),
          const SizedBox(height: _gap),
        ],
        _section(tr('Key Points from Meetings')),
        Expanded(
          flex: 9,
          child: Container(
            decoration: _box(),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
            child: _ticks(
              points.isEmpty
                  ? [tr('Updates will appear here as they are confirmed.')]
                  : points.take(3).toList(),
            ),
          ),
        ),
      ],
    );
  }

  Widget _outcomesPage() {
    final story = _items(_story('changed', 'items'));
    final said = _strings('outcomes');
    final outcomes = story.isNotEmpty
        ? story
        : _brief('outcomes').isNotEmpty
        ? _brief('outcomes')
        : [
            for (final (i, text) in said.indexed)
              BriefItem(
                const ['forum', 'handshake', 'checklist'][i % 3],
                text,
                '',
              ),
          ];
    final means = switch (_story('changed', 'means')) {
      final Map<dynamic, dynamic> found => _items(found['items']),
      _ => _brief('means'),
    };
    return _page(
      tr('Outcomes & Impact'),
      event.status == 'Ended'
          ? tr('What was decided, and what it changes.')
          : tr('Key discussions, possible agreements and the expected impact.'),
      [
        Expanded(
          child: outcomes.isEmpty
              ? Align(
                  alignment: Alignment.topCenter,
                  child: SizedBox(
                    height: 84,
                    child: _row(
                      const BriefItem(
                        'checklist',
                        'Outcomes awaited',
                        'Updates will appear here as they are confirmed.',
                      ),
                    ),
                  ),
                )
              : _rows([
                  for (final item in outcomes.take(story.isEmpty ? 3 : 4))
                    _row(item, lines: item.text.isEmpty ? 3 : 1),
                ]),
        ),
        if (means.isNotEmpty) ...[
          const SizedBox(height: _gap),
          _section(tr('Impact')),
          _tiles(means.take(means.length == 2 ? 2 : 3).toList(), height: 96),
        ],
        const SizedBox(height: _gap),
        _pageStory(3),
      ],
    );
  }

  Widget _focusPage() {
    final inside = _items(_story('inside', 'focus'));
    final focus = inside.isNotEmpty ? inside : _focus;
    final pictured = inside.isNotEmpty;
    return _page(
      tr('Focus Areas'),
      trf('What {name} is centred on.', {'name': event.name}),
      [
        Expanded(
          child: focus.isEmpty
              ? _photo(_image)
              : pictured
              ? _rows([
                  for (var row = 0; row < math.min(focus.length, 6); row += 2)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 9,
                      children: [
                        for (var i = row; i < row + 2; i++)
                          Expanded(
                            child: i < focus.length
                                ? _captioned(focus[i], size: 14.5)
                                : const SizedBox.shrink(),
                          ),
                      ],
                    ),
                ])
              : _rows([for (final f in focus.take(5)) _row(f)]),
        ),
        const SizedBox(height: _gap),
        _section(tr('Related News'), all: true),
        _pageStory(1),
      ],
    );
  }

  Widget _whosTherePage() {
    final members = _list('participants'), guests = _list('guests');
    Widget flags(List<Map<String, dynamic>> all) => LayoutBuilder(
      builder: (context, room) {
        const across = 5;
        final down = (all.length / across).ceil();
        final height = math.min(room.maxHeight / down, 62.0);
        return Column(
          children: [
            for (var row = 0; row < down; row++)
              SizedBox(
                height: height,
                child: Row(
                  children: [
                    for (var i = row * across; i < (row + 1) * across; i++)
                      Expanded(
                        child: i < all.length
                            ? Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  _flag(all[i], math.min(height * 0.52, 30)),
                                  const SizedBox(height: 2),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 2,
                                    ),
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        '${all[i]['name'] ?? ''}',
                                        style: _sans(11, height: 1.15),
                                      ),
                                    ),
                                  ),
                                ],
                              )
                            : const SizedBox.shrink(),
                      ),
                  ],
                ),
              ),
          ],
        );
      },
    );
    int down(List<Object?> all) => math.max((all.length / 5).ceil(), 1);
    return _page(
      tr('Who’s There'),
      trf('Participants and guests at {name}.', {'name': event.name}),
      [
        if (members.isEmpty && guests.isEmpty)
          Expanded(
            child: Align(
              alignment: Alignment.topCenter,
              child: SizedBox(
                height: 84,
                child: _row(
                  const BriefItem(
                    'people',
                    'Participants awaited',
                    'Updates will appear here as they are confirmed.',
                  ),
                ),
              ),
            ),
          ),
        for (final (title, all) in [
          (tr('Participants'), members),
          (tr('Guests'), guests),
        ])
          if (all.isNotEmpty) ...[
            _section('$title (${all.length})'),
            Expanded(
              flex: down(all),
              child: Container(
                decoration: _box(),
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: flags(all),
              ),
            ),
            const SizedBox(height: _gap),
          ],
        _pageStory(2),
      ],
    );
  }

  /// A topic with no template of its own: what is known, point by point.
  Widget _keyPointsPage() {
    final points = [
      ..._strings('outcomes'),
      for (final f in _focus) f.title,
      for (final m in _moments.past) m.text,
    ];
    return _page(
      tr('Key Points'),
      trf('What to know about {name}.', {'name': event.name}),
      [
        Expanded(
          child: Container(
            decoration: _box(),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: _ticks(
              points.isEmpty
                  ? [tr('Updates will appear here as they are confirmed.')]
                  : points.take(6).toList(),
            ),
          ),
        ),
        const SizedBox(height: _gap),
        _section(tr('Related News'), all: true),
        _pageStory(2),
      ],
    );
  }

  // ---------------------------------------------------- 5  the story so far

  Widget _storySoFar() {
    final tab = _tabAt[4] ?? 0;
    final (third, words, milestones) = switch (layout) {
      _ when _government == _Government.budget => (
        tr('Announcements'),
        'announce|propos|plan|expected|may|consider',
        tr('Key Points & Milestones'),
      ),
      _ when _government == _Government.census => (
        tr('Milestones'),
        '',
        tr('Key Points & Milestones'),
      ),
      EventLayout.briefing => (
        tr('Outcomes'),
        'pass|approve|clear|decision|report|announce|notif',
        tr('Key Moments'),
      ),
      EventLayout.conflict => (
        tr('Diplomacy'),
        'talks|peace|ceasefire|diplom|envoy|sanction|deal',
        tr('Key Developments'),
      ),
      EventLayout.sports => (
        tr('Results'),
        'won|win|beat|result|sold|bought|auction',
        tr('Season Milestones'),
      ),
      EventLayout.festival => (
        tr('Preparations'),
        'prepar|works|plan|review|crore|train|police|ready|road',
        tr('Key Milestones'),
      ),
      EventLayout.summit => (
        tr('Outcomes'),
        'declaration|agree|outcome|deal|adopt|pledge',
        tr('Key Moments'),
      ),
      EventLayout.tour => (
        tr('Outcomes'),
        'agreement|pact|deal|sign|outcome|trade',
        _isVisit ? tr('Visit Timeline') : tr('Key Moments'),
      ),
    };
    final (:past, :ahead) = _moments;
    // The last things that happened, and the next that will.
    final shown = <(PulseMoment, bool)>[
      if (ahead.firstOrNull case final next?) (next, false),
      for (final m in past.take(ahead.isEmpty ? 3 : 2)) (m, true),
    ].take(event.isParliament ? 2 : 3).toList();
    final found = tab == 2
        ? [
            for (final (i, a) in _news.indexed)
              if (_isAbout(a, words)) i,
          ]
        : [for (var i = 0; i < _news.length; i++) i];
    final points = [
      for (final item in _items(_story('changed', 'items')))
        '${item.title}: ${item.text}',
      ..._strings('outcomes'),
      for (final f in _figures) '${f.title} · ${f.text}',
      for (final m in past) m.text,
    ];
    // Where the third tab is the milestones themselves, not the stories.
    final done = [
      if (words.isEmpty)
        for (final m in past) m.date.isEmpty ? m.text : '${m.date}: ${m.text}',
    ];
    return _page(
      tr('The Story So Far'),
      trf('Latest updates and key points from {name}.', {'name': event.name}),
      [
        _tabs(4, [tr('Latest'), tr('Key Points'), third]),
        const SizedBox(height: 8),
        Expanded(
          child: tab == 1 && points.isNotEmpty || tab == 2 && done.isNotEmpty
              ? Container(
                  decoration: _box(),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: _ticks((tab == 1 ? points : done).take(5).toList()),
                )
              : tab == 2 && found.isEmpty && !_loading && !_failed
              ? Center(
                  child: Text(
                    tr('Updates will appear here as they are confirmed.'),
                    textAlign: TextAlign.center,
                    style: _sans(14, color: _soft),
                  ),
                )
              : LayoutBuilder(
                  builder: (context, room) {
                    final fit = (room.maxHeight / 82).floor().clamp(1, 6);
                    final count = _news.isEmpty
                        ? 1
                        : math.min(fit, found.length);
                    final height = math.min(room.maxHeight / fit, 110.0);
                    return Column(
                      children: [
                        for (var i = 0; i < count; i++) ...[
                          if (i > 0)
                            const Divider(
                              height: 1,
                              thickness: 0.7,
                              color: _edge,
                            ),
                          SizedBox(
                            height: height - (i > 0 ? 1 : 0),
                            child: _storyCard(
                              found.isEmpty ? -1 : found[i],
                              boxed: false,
                            ),
                          ),
                        ],
                      ],
                    );
                  },
                ),
        ),
        const SizedBox(height: 10),
        _section(milestones, all: true),
        if (_brief('milestones').isNotEmpty)
          _milestones()
        else
          Container(
            height: 52.0 * math.max(shown.length, 1) + 6,
            decoration: _box(lit: true),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
            child: shown.isEmpty
                ? _ticks([
                    tr('Updates will appear here as they are confirmed.'),
                  ])
                : Column(
                    children: [
                      for (final (i, (m, done)) in shown.indexed) ...[
                        if (i > 0)
                          const Divider(
                            height: 1,
                            thickness: 0.7,
                            color: _edge,
                          ),
                        Expanded(
                          child: Row(
                            children: [
                              Icon(
                                done
                                    ? Icons.check_circle_rounded
                                    : Icons.schedule_rounded,
                                color: _cyan,
                                size: 22,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      m.text,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: _sans(
                                        13,
                                        weight: FontWeight.w600,
                                        height: 1.18,
                                      ),
                                    ),
                                    if (m.date.isNotEmpty)
                                      Text(
                                        done
                                            ? m.date
                                            : trf('Next: {date}', {
                                                'date': m.date,
                                              }),
                                        style: _sans(11.5, color: _soft),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
          ),
        if (event.isParliament) ...[const SizedBox(height: 9), _official()],
      ],
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/localization/app_localizations.dart';
import '../../news/data/story_follows.dart';
import '../../news/domain/entities/news_article.dart';
import '../../news/presentation/widgets/follow_story_button.dart';
import '../data/pulse_event.dart';
import 'event_page.dart' show EventLayout;
import 'pulse_embed.dart';
import 'pulse_parts.dart' show pulseArticle, pulseMoments, sharePulse;
import 'pulse_photo.dart';

// The Pulse briefing design: every topic is five swipeable pages, one screen
// each, in the dark navy and cyan of the reference screens Amit supplied.
//
//   1  Cover: category badge, name over its picture, dates and place, the
//      line about it, three highlight tiles, the top story, one way on.
//   2-4  The topic's own pages, by template: a parliament session gets
//      Agenda, Key Issues and Decisions & Progress; a conflict Background,
//      Human Impact and Diplomacy & Outlook; a tournament Teams, Fixtures
//      and Key Highlights; a festival The Significance, Important Dates and
//      Visitor Information; a visit Itinerary, Key Meetings and Outcomes &
//      Impact; a summit Focus Areas, Who's There and Outcomes & Impact.
//   5  The Story So Far: tabs, the latest stories, and the key moments.
//
// Everything shown comes from the event's record (its `details`, its session
// file where it has one) and its news. Where the record has nothing yet —
// fixtures or dates not announced — the page says "Awaited" rather than
// inventing one, and a stand-in story card is labelled Illustrative. The
// news is folded into these pages; it never replaces them.

const _bg = Color(0xFF04121E);
const _card = Color(0xFF071E2E);
const _cardHi = Color(0xFF0A2839);
const _edge = Color(0xFF17506B);
const _cyan = Color(0xFF19D3E6);
const _soft = Color(0xFFA9C0CC);
const _faint = Color(0xFF7E97A6);

TextStyle _sans(
  double size, {
  Color color = Colors.white,
  FontWeight weight = FontWeight.w500,
  double height = 1.3,
}) => GoogleFonts.inter(
  color: color,
  fontSize: size,
  fontWeight: weight,
  height: height,
);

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
  'heart': Icons.favorite_rounded,
  'shield': Icons.shield_rounded,
  'travel': Icons.flight_rounded,
  'pin': Icons.location_on_rounded,
};

/// One row of a briefing page: an icon, a title and a line under it, or a
/// picture where the record has one.
typedef _Row = ({IconData icon, String title, String? sub, String? image});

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
  final _controller = PageController();
  int _at = 0;

  /// The chosen tab of each tabbed page, by page number.
  final _tabAt = <int, int>{};

  /// A parliament session's own file, where it has one.
  late final Future<SessionInfo?> _session = widget.event.isParliament
      ? SessionInfo.file(widget.event.incidentId)
      : Future.value(null);

  PulseEvent get event => widget.event;
  EventLayout get layout => widget.layout;

  /// Short phones get the same pages drawn tighter, so every page still
  /// fits one screen.
  bool get _compact => MediaQuery.sizeOf(context).height < 720;
  double get _storyH => _compact ? 70 : 92;
  Map<String, dynamic> get _d => event.details;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _go(int page) => _controller.animateToPage(
    page,
    duration: const Duration(milliseconds: 300),
    curve: Curves.easeOut,
  );

  // ------------------------------------------------------------- the record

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

  List<String> _strings(String key) {
    final raw = _d[key];
    return [
      if (raw is List)
        for (final e in raw)
          if ('$e'.trim().isNotEmpty) '$e'.trim(),
    ];
  }

  String get _image => _text('heroImage') ?? event.imageUrl ?? event.picture;

  String get _about =>
      (_text('about') ?? event.tagline ?? '').replaceAll('\n', ' ').trim();

  String get _venue => _text('venue') ?? '';

  bool get _isVisit =>
      layout == EventLayout.tour &&
      RegExp(
        r'visit|tour',
        caseSensitive: false,
      ).hasMatch('${event.type ?? ''} ${event.name}');

  List<_Row> _highlightRows() => [
    for (final h in _list('highlights'))
      (
        icon: _icons[h['icon']] ?? Icons.star_rounded,
        title: '${h['value'] ?? h['title'] ?? ''}',
        sub: '${h['label'] ?? h['sub'] ?? ''}',
        image: h['image'] as String?,
      ),
  ];

  List<_Row> _focusRows() => [
    for (final f in _list('focus'))
      (
        icon: _icons[f['icon']] ?? Icons.track_changes_rounded,
        title: '${f['label'] ?? f['title'] ?? ''}',
        sub: (f['detail'] ?? f['sub']) as String?,
        image: f['image'] as String?,
      ),
  ];

  List<_Row> _agendaRows() => [
    for (final a in _list('agenda'))
      (
        icon: Icons.calendar_month_rounded,
        title: '${a['text'] ?? a['title'] ?? ''}',
        sub: '${a['date'] ?? ''}',
        image: a['image'] as String?,
      ),
  ];

  List<String> _momentTexts(List<NewsArticle> news) => [
    for (final m in pulseMoments(event, news, limit: 6).list)
      if (m.text.trim().isNotEmpty) m.text.trim(),
  ];

  // ------------------------------------------------------------------ build

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.viewPaddingOf(context);
    return Scaffold(
      backgroundColor: _bg,
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: FutureBuilder<SessionInfo?>(
          future: _session,
          builder: (context, sessionSnap) {
            final session = sessionSnap.data ?? event.session;
            return FutureBuilder<List<NewsArticle>>(
              future: widget.news,
              builder: (context, snap) {
                final news = snap.data ?? const <NewsArticle>[];
                final pages = <Widget>[
                  _cover(news, snap, session),
                  _page2(news, session),
                  _page3(news, session),
                  _page4(news, session),
                  _storySoFar(news, snap),
                ];
                return Padding(
                  padding: EdgeInsets.only(top: pad.top, bottom: pad.bottom),
                  child: Column(
                    children: [
                      Expanded(
                        child: PageView(
                          controller: _controller,
                          onPageChanged: (p) => setState(() => _at = p),
                          children: [
                            for (final page in pages) _oneScreen(page),
                          ],
                        ),
                      ),
                      _dots(pages.length),
                    ],
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }

  /// One screen at the reader's text size; where the text is enlarged past
  /// what a screen holds, the page scrolls rather than clipping.
  Widget _oneScreen(Widget page) {
    final scale = MediaQuery.textScalerOf(context).scale(1);
    if (scale <= 1.15) return page;
    return SingleChildScrollView(child: SizedBox(height: 760, child: page));
  }

  Widget _dots(int count) => Padding(
    padding: const EdgeInsets.only(top: 8, bottom: 14),
    child: Row(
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
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 4),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i == _at ? _cyan : _faint.withValues(alpha: 0.45),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );

  // --------------------------------------------------------------- the parts

  Widget _topBar() => Padding(
    padding: const EdgeInsets.fromLTRB(6, 2, 14, 0),
    child: Row(
      children: [
        if (!PulseEmbed.of(context))
          IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
            color: Colors.white,
            tooltip: tr('Back'),
            onPressed: () => Navigator.of(context).maybePop(),
          )
        else
          const SizedBox(width: 44),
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
                size: 23,
              ),
              color: on ? _cyan : Colors.white,
              tooltip: on ? tr('Unfollow this story') : tr('Follow this story'),
              onPressed: () => toggleFollow(context, pulseArticle(event)),
            );
          },
        ),
        Builder(
          builder: (context) => IconButton(
            icon: const Icon(Icons.ios_share_rounded, size: 22),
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
    ),
  );

  Widget _heading(String title, String subtitle) => Padding(
    padding: const EdgeInsets.fromLTRB(18, 4, 18, 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 4,
              height: 24,
              margin: const EdgeInsets.only(right: 9),
              decoration: BoxDecoration(
                color: _cyan,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _sans(25, weight: FontWeight.w800, height: 1.1),
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        Text(
          subtitle,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: _sans(13.5, color: _soft),
        ),
      ],
    ),
  );

  Widget _section(String title, {VoidCallback? onSeeAll}) => Padding(
    padding: const EdgeInsets.only(bottom: 9),
    child: Row(
      children: [
        Container(
          width: 4,
          height: 19,
          margin: const EdgeInsets.only(right: 8),
          decoration: BoxDecoration(
            color: _cyan,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _sans(17, weight: FontWeight.w800),
          ),
        ),
        if (onSeeAll != null)
          InkWell(
            onTap: onSeeAll,
            child: Row(
              children: [
                Text(
                  tr('View All'),
                  style: _sans(12.5, color: _cyan, weight: FontWeight.w700),
                ),
                const Icon(Icons.chevron_right_rounded, color: _cyan, size: 17),
              ],
            ),
          ),
      ],
    ),
  );

  BoxDecoration _box({bool hi = false}) => BoxDecoration(
    color: hi ? _cardHi : _card,
    borderRadius: BorderRadius.circular(15),
    border: Border.all(color: _edge),
  );

  Widget _photo(String? url, {double? width, double? height}) {
    Widget fallback() => Container(
      width: width,
      height: height,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0B3550), Color(0xFF06202F)],
        ),
      ),
      child: const Icon(Icons.image_rounded, color: _cyan, size: 26),
    );
    if (url == null || !url.startsWith('http')) return fallback();
    return PulsePhoto(
      imageUrl: url,
      width: width,
      height: height,
      fit: BoxFit.cover,
      errorWidget: (_, _, _) => fallback(),
      placeholder: (_, _) => fallback(),
    );
  }

  /// A list row: cyan icon (or picture), title, line under it, chevron.
  Widget _row(_Row row, {VoidCallback? onTap, bool photo = false}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(15),
      child: Container(
        decoration: _box(),
        padding: EdgeInsets.fromLTRB(
          photo ? 0 : 14,
          photo ? 0 : 11,
          8,
          photo ? 0 : 11,
        ),
        child: Row(
          children: [
            if (photo)
              ClipRRect(
                borderRadius: const BorderRadius.horizontal(
                  left: Radius.circular(15),
                ),
                child: _photo(
                  row.image ?? _image,
                  width: 104,
                  height: _compact ? 52 : 68,
                ),
              )
            else
              Icon(row.icon, color: _cyan, size: 27),
            const SizedBox(width: 13),
            Expanded(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: photo ? 4 : 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Text(
                        row.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _sans(
                          _compact ? 14.5 : 15.5,
                          weight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (row.sub != null && row.sub!.isNotEmpty)
                      Flexible(
                        child: Text(
                          row.sub!,
                          maxLines: photo || _compact ? 1 : 2,
                          overflow: TextOverflow.ellipsis,
                          style: _sans(12.5, color: _soft),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: _soft, size: 21),
          ],
        ),
      ),
    );
  }

  Widget _rows(List<_Row> rows, {bool photo = false, VoidCallback? onTap}) =>
      Column(
        children: [
          for (final (i, row) in rows.indexed) ...[
            if (i > 0) const SizedBox(height: 10),
            Expanded(
              child: _row(row, photo: photo, onTap: onTap),
            ),
          ],
        ],
      );

  Widget _tabs(int page, List<String> labels) {
    final at = _tabAt[page] ?? 0;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: _edge),
      ),
      child: Row(
        children: [
          for (final (i, label) in labels.indexed)
            Expanded(
              child: InkWell(
                onTap: () => setState(() => _tabAt[page] = i),
                borderRadius: BorderRadius.circular(999),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: i == at ? _cyan : Colors.transparent,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _sans(
                      13.5,
                      color: i == at ? const Color(0xFF03222B) : _soft,
                      weight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// A story card: picture left, its source or label in cyan, headline.
  Widget _storyCard(
    List<NewsArticle> news,
    AsyncSnapshot<List<NewsArticle>>? snap,
    int index, {
    String? fallbackTitle,
  }) {
    if (snap != null && snap.hasError) {
      return InkWell(
        onTap: widget.onRetry,
        borderRadius: BorderRadius.circular(15),
        child: Container(
          decoration: _box(),
          padding: const EdgeInsets.all(14),
          alignment: Alignment.center,
          child: Text(
            tr('Could not load the stories. Try again'),
            textAlign: TextAlign.center,
            style: _sans(13.5, color: _cyan, weight: FontWeight.w700),
          ),
        ),
      );
    }
    final article = index < news.length ? news[index] : null;
    final label = article == null
        ? tr('Illustrative')
        : (article.source.isEmpty ? tr('Latest') : article.source);
    final title =
        article?.title ??
        fallbackTitle ??
        trf('What to expect from {name}', {'name': event.name});
    return InkWell(
      onTap: article == null
          ? widget.onSeeAll
          : () => widget.onOpen(news, index),
      borderRadius: BorderRadius.circular(15),
      child: Container(
        decoration: _box(),
        clipBehavior: Clip.antiAlias,
        child: Row(
          children: [
            _photo(article?.cardImageUrl ?? _image, width: 112, height: 92),
            const SizedBox(width: 13),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _sans(11.5, color: _cyan, weight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: _sans(14.5, weight: FontWeight.w700, height: 1.25),
                    ),
                    if (article == null)
                      Text(
                        tr('Sample story'),
                        maxLines: 1,
                        style: _sans(11, color: _faint, height: 1.1),
                      ),
                  ],
                ),
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: _soft, size: 21),
            const SizedBox(width: 4),
          ],
        ),
      ),
    );
  }

  Widget _checkBox(String title, List<String> items, {bool timeline = false}) {
    final shown = items.where((s) => s.trim().isNotEmpty).take(3).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _section(title),
        Expanded(
          child: Container(
            decoration: _box(),
            padding: EdgeInsets.fromLTRB(
              15,
              _compact ? 8 : 12,
              15,
              _compact ? 8 : 12,
            ),
            child: shown.isEmpty
                ? Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      tr('Updates will appear here as they are confirmed.'),
                      style: _sans(13.5, color: _soft),
                    ),
                  )
                : Column(
                    children: [
                      for (final (i, item) in shown.indexed)
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (timeline)
                                  Column(
                                    children: [
                                      Container(
                                        width: 11,
                                        height: 11,
                                        margin: const EdgeInsets.only(top: 3),
                                        decoration: const BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: _cyan,
                                        ),
                                      ),
                                      if (i < shown.length - 1)
                                        Container(
                                          width: 2,
                                          height: 26,
                                          color: _edge,
                                        ),
                                    ],
                                  )
                                else
                                  const Icon(
                                    Icons.check_circle_rounded,
                                    color: _cyan,
                                    size: 20,
                                  ),
                                const SizedBox(width: 11),
                                Expanded(
                                  child: Text(
                                    item,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: _sans(13.5, height: 1.3),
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
    );
  }

  Widget _page({
    required String title,
    required String subtitle,
    required List<Widget> children,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _topBar(),
      _heading(title, subtitle),
      Expanded(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      ),
    ],
  );

  // ------------------------------------------------------------------ cover

  ({String label, IconData icon}) get _badge => switch (layout) {
    EventLayout.briefing => (
      label: _text('chip') ?? tr('BRIEFING'),
      icon: Icons.account_balance_rounded,
    ),
    EventLayout.conflict => (
      label: _text('chip') ?? tr('Conflict'),
      icon: Icons.public_rounded,
    ),
    EventLayout.sports => (
      label: _text('chip') ?? tr('SPORTS'),
      icon: Icons.emoji_events_rounded,
    ),
    EventLayout.festival => (
      label: _text('chip') ?? tr('Festival'),
      icon: Icons.temple_hindu_rounded,
    ),
    EventLayout.summit => (
      label: _text('chip') ?? _text('category') ?? tr('Summit'),
      icon: Icons.groups_rounded,
    ),
    EventLayout.tour => (
      label: _text('chip') ?? _text('category') ?? tr('Briefing'),
      icon: Icons.flight_rounded,
    ),
  };

  List<_Row> _coverTiles(SessionInfo session) {
    final highlights = _highlightRows();
    if (highlights.length >= 3) return highlights.take(3).toList();
    final tiles = <_Row>[...highlights];
    void add(IconData icon, String title, String sub) {
      if (tiles.length < 3 && title.isNotEmpty) {
        tiles.add((icon: icon, title: title, sub: sub, image: null));
      }
    }

    switch (layout) {
      case EventLayout.briefing:
        add(
          Icons.account_balance_rounded,
          tr('Lok Sabha'),
          tr('(Lower House)'),
        );
        add(
          Icons.account_balance_rounded,
          tr('Rajya Sabha'),
          tr('(Upper House)'),
        );
        add(Icons.description_rounded, tr('Parliament'), tr('Business'));
      case EventLayout.sports:
        final teams = _list('participants').length;
        if (teams > 0) {
          add(Icons.groups_rounded, '$teams', tr('Teams'));
        }
        add(Icons.sports_cricket_rounded, tr('T20'), tr('Format'));
        add(Icons.calendar_month_rounded, tr('Fixtures'), tr('Awaited'));
      case EventLayout.festival:
        for (final f in _focusRows()) {
          add(f.icon, f.title, f.sub ?? '');
        }
        add(Icons.groups_rounded, tr('Pilgrimage'), '');
        add(Icons.waves_rounded, tr('Tradition'), '');
        add(Icons.calendar_month_rounded, tr('Dates'), tr('Awaited'));
      case EventLayout.conflict:
        add(Icons.groups_rounded, tr('Civilian'), tr('Impacts'));
        add(Icons.handshake_rounded, tr('Diplomacy'), tr('Highlights'));
        add(Icons.public_rounded, tr('Global'), tr('Response'));
      case EventLayout.summit:
        final people = _list('participants').length + _list('guests').length;
        if (people > 0) add(Icons.groups_rounded, '$people', tr('Countries'));
        for (final f in _focusRows()) {
          add(f.icon, f.title, f.sub ?? '');
        }
        add(Icons.flag_rounded, tr('Outcomes'), '');
      case EventLayout.tour:
        add(Icons.handshake_rounded, tr('Bilateral'), tr('visit'));
        final cities = _venue
            .split(RegExp(r'[,&]'))
            .where((c) => c.trim().isNotEmpty)
            .length;
        if (cities > 1) add(Icons.location_on_rounded, '$cities', tr('cities'));
        add(Icons.savings_rounded, tr('Trade'), tr('dialogue'));
        add(Icons.groups_rounded, tr('Meetings'), '');
    }
    if (event.developments > 0) {
      add(Icons.newspaper_rounded, '${event.developments}', tr('Developments'));
    }
    add(Icons.calendar_month_rounded, event.status, tr('Status'));
    return tiles.take(3).toList();
  }

  Widget _cover(
    List<NewsArticle> news,
    AsyncSnapshot<List<NewsArticle>> snap,
    SessionInfo session,
  ) {
    final name = event.name.trim();
    final year = RegExp(r'\s(\d{4})$').firstMatch(name);
    final head = year == null ? name : name.substring(0, year.start);
    final badge = _badge;
    final tiles = _coverTiles(session);
    final onward = switch (layout) {
      EventLayout.briefing => (
        Icons.calendar_month_rounded,
        tr('Session Calendar'),
        1,
      ),
      EventLayout.sports => (Icons.calendar_month_rounded, tr('Fixtures'), 2),
      EventLayout.festival => (
        Icons.calendar_month_rounded,
        tr('Important Dates'),
        2,
      ),
      EventLayout.conflict => (
        Icons.newspaper_rounded,
        tr('Latest Developments'),
        4,
      ),
      EventLayout.summit => (Icons.track_changes_rounded, tr('Focus Areas'), 1),
      EventLayout.tour => (Icons.flight_rounded, tr('Itinerary'), 1),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // The picture, fading into the page, with the name over it.
        SizedBox(
          height: _compact ? 218 : 268,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Positioned.fill(
                left: 90,
                child: ShaderMask(
                  blendMode: BlendMode.dstIn,
                  shaderCallback: (r) => const LinearGradient(
                    colors: [Colors.transparent, Colors.black],
                    stops: [0, 0.45],
                  ).createShader(r),
                  child: _photo(_image),
                ),
              ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.transparent, _bg],
                    stops: [0.55, 1],
                  ),
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _topBar(),
                  const Spacer(),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 0, 18, 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: _bg.withValues(alpha: 0.55),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: _cyan),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(badge.icon, color: _cyan, size: 15),
                              const SizedBox(width: 6),
                              Text(
                                badge.label,
                                style: _sans(
                                  12,
                                  color: _cyan,
                                  weight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text.rich(
                          TextSpan(
                            text: head,
                            children: [
                              if (year != null)
                                TextSpan(
                                  text: ' ${year.group(1)}',
                                  style: const TextStyle(color: _cyan),
                                ),
                            ],
                          ),
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: _sans(
                            36,
                            weight: FontWeight.w800,
                            height: 1.08,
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
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 2, 18, 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    if (widget.dates.isNotEmpty) ...[
                      const Icon(
                        Icons.calendar_month_rounded,
                        color: _cyan,
                        size: 17,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          widget.dates,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: _sans(13.5, weight: FontWeight.w700),
                        ),
                      ),
                    ],
                    if (_venue.isNotEmpty) ...[
                      Container(
                        width: 1,
                        height: 16,
                        margin: const EdgeInsets.symmetric(horizontal: 12),
                        color: _edge,
                      ),
                      const Icon(
                        Icons.location_on_rounded,
                        color: _cyan,
                        size: 17,
                      ),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          _venue,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: _sans(13.5, weight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ],
                ),
                if (_about.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    _about,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: _sans(14, color: _soft, height: 1.4),
                  ),
                ],
                const SizedBox(height: 14),
                _section(switch (layout) {
                  EventLayout.briefing => tr('Session Highlights'),
                  EventLayout.sports => tr('Season Highlights'),
                  EventLayout.festival => tr('Festival Highlights'),
                  EventLayout.conflict => tr('At a Glance'),
                  EventLayout.summit => tr('Summit Highlights'),
                  EventLayout.tour => tr('Visit Highlights'),
                }),
                SizedBox(
                  height: _compact ? 76 : 88,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final (i, tile) in tiles.indexed) ...[
                        if (i > 0) const SizedBox(width: 10),
                        Expanded(
                          child: InkWell(
                            onTap: () => _go(1),
                            borderRadius: BorderRadius.circular(15),
                            child: Container(
                              decoration: _box(),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 6,
                              ),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(tile.icon, color: _cyan, size: 24),
                                    const SizedBox(height: 6),
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        tile.title,
                                        maxLines: 1,
                                        style: _sans(
                                          16,
                                          weight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                    if (tile.sub != null &&
                                        tile.sub!.isNotEmpty)
                                      Text(
                                        tile.sub!,
                                        maxLines: 1,
                                        textAlign: TextAlign.center,
                                        overflow: TextOverflow.ellipsis,
                                        style: _sans(11.5, color: _soft),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Expanded(child: _storyCard(news, snap, 0)),
                const SizedBox(height: 12),
                InkWell(
                  onTap: () => _go(onward.$3),
                  borderRadius: BorderRadius.circular(15),
                  child: Container(
                    decoration: _box(hi: true),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 15,
                    ),
                    child: Row(
                      children: [
                        Icon(onward.$1, color: _cyan, size: 24),
                        const SizedBox(width: 13),
                        Expanded(
                          child: Text(
                            onward.$2,
                            style: _sans(15.5, weight: FontWeight.w700),
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right_rounded,
                          color: _soft,
                          size: 22,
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
    );
  }

  // ------------------------------------------------------------ pages 2 to 4

  Widget _page2(List<NewsArticle> news, SessionInfo session) =>
      switch (layout) {
        EventLayout.briefing => _agendaPage(news, session),
        EventLayout.conflict => _backgroundPage(news),
        EventLayout.sports => _teamsPage(news),
        EventLayout.festival => _significancePage(news),
        EventLayout.summit => _focusPage(news),
        EventLayout.tour =>
          _isVisit ? _itineraryPage(news) : _backgroundPage(news),
      };

  Widget _page3(List<NewsArticle> news, SessionInfo session) =>
      switch (layout) {
        EventLayout.briefing => _keyIssuesPage(news, session),
        EventLayout.conflict => _humanImpactPage(news),
        EventLayout.sports => _fixturesPage(news),
        EventLayout.festival => _importantDatesPage(news),
        EventLayout.summit => _whosTherePage(news),
        EventLayout.tour =>
          _isVisit ? _keyMeetingsPage(news) : _keyPointsPage(news),
      };

  Widget _page4(List<NewsArticle> news, SessionInfo session) =>
      switch (layout) {
        EventLayout.briefing => _decisionsPage(news, session),
        EventLayout.conflict => _diplomacyPage(news),
        EventLayout.sports => _sportsHighlightsPage(news),
        EventLayout.festival => _visitorPage(news),
        EventLayout.summit => _outcomesPage(news),
        EventLayout.tour => _outcomesPage(news),
      };

  // Briefing ---------------------------------------------------------------

  Widget _agendaPage(List<NewsArticle> news, SessionInfo session) {
    final house = _tabAt[1] ?? 0;
    final bills = [
      for (final b in session.bills)
        (
          icon: Icons.description_rounded,
          title: b.name,
          sub: b.status,
          image: null,
        ),
    ];
    final rows = <_Row>[
      if (bills.isNotEmpty)
        ...bills.take(3)
      else ...[
        (
          icon: Icons.help_outline_rounded,
          title: tr('Question Hour'),
          sub: tr('Members raise questions on government actions.'),
          image: null,
        ),
        (
          icon: Icons.description_rounded,
          title: tr('Legislative Business'),
          sub: tr('Consideration of government and private members’ bills.'),
          image: null,
        ),
        (
          icon: Icons.groups_rounded,
          title: tr('Discussions'),
          sub: tr('Debates on key policy and current issues.'),
          image: null,
        ),
      ],
    ];
    final schedule = _agendaRows();
    return _page(
      title: tr('Agenda'),
      subtitle: tr('Key business and discussions scheduled for the session.'),
      children: [
        _tabs(1, [tr('Lok Sabha'), tr('Rajya Sabha')]),
        const SizedBox(height: 12),
        Expanded(flex: 3, child: _rows(rows, onTap: () => _go(3))),
        const SizedBox(height: 14),
        _section(tr('Indicative Schedule')),
        Expanded(
          flex: 2,
          child: Container(
            decoration: _box(),
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                if (schedule.isNotEmpty)
                  for (final a in schedule.take(3))
                    Row(
                      children: [
                        const Icon(
                          Icons.calendar_month_rounded,
                          color: _cyan,
                          size: 19,
                        ),
                        const SizedBox(width: 10),
                        SizedBox(
                          width: 92,
                          child: Text(
                            a.sub ?? '',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: _sans(12.5, weight: FontWeight.w700),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            a.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: _sans(12.5, color: _soft),
                          ),
                        ),
                      ],
                    )
                else ...[
                  for (final line in [
                    (
                      widget.dates.isEmpty ? tr('Dates awaited') : widget.dates,
                      tr('Session sitting'),
                    ),
                    (
                      house == 0 ? tr('Lok Sabha') : tr('Rajya Sabha'),
                      tr('Question Hour, business'),
                    ),
                    (tr('As listed'), tr('Discussions (subject to listing)')),
                  ])
                    Row(
                      children: [
                        const Icon(
                          Icons.calendar_month_rounded,
                          color: _cyan,
                          size: 19,
                        ),
                        const SizedBox(width: 10),
                        SizedBox(
                          width: 92,
                          child: Text(
                            line.$1,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: _sans(12.5, weight: FontWeight.w700),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            line.$2,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: _sans(12.5, color: _soft),
                          ),
                        ),
                      ],
                    ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(height: _storyH, child: _storyCard(news, null, 1)),
      ],
    );
  }

  Widget _keyIssuesPage(List<NewsArticle> news, SessionInfo session) {
    final fromSession = [
      for (final h in session.highlights)
        (
          icon: Icons.description_rounded,
          title: h.title,
          sub: h.detail,
          image: h.image,
        ),
    ];
    final rows = fromSession.length >= 3
        ? fromSession.take(3).toList()
        : <_Row>[
            (
              icon: Icons.gavel_rounded,
              title: tr('Legislation'),
              sub: tr('Consideration of bills and proposed legal changes.'),
              image: news.isNotEmpty ? news.first.cardImageUrl : _image,
            ),
            (
              icon: Icons.trending_up_rounded,
              title: tr('Public Spending'),
              sub: tr(
                'Review of government spending and key sector priorities.',
              ),
              image: news.length > 1 ? news[1].cardImageUrl : _image,
            ),
            (
              icon: Icons.mic_rounded,
              title: tr('Questions & Debates'),
              sub: tr(
                'Members seek clarifications and discuss issues of national importance.',
              ),
              image: news.length > 2 ? news[2].cardImageUrl : _image,
            ),
          ];
    final points = session.watch.isNotEmpty
        ? session.watch
        : [
            tr('Key bills and policy proposals'),
            tr('Allocation of public funds and priorities'),
            tr('Issues raised by members in both Houses'),
          ];
    return _page(
      title: tr('Key Issues'),
      subtitle: tr(
        'Major themes and subjects expected to be in focus during the session.',
      ),
      children: [
        Expanded(flex: 3, child: _rows(rows, photo: true, onTap: () => _go(4))),
        const SizedBox(height: 14),
        Expanded(
          flex: 2,
          child: _checkBox(tr('Key Discussion Points'), points),
        ),
        const SizedBox(height: 12),
        SizedBox(height: _storyH, child: _storyCard(news, null, 2)),
      ],
    );
  }

  Widget _decisionsPage(List<NewsArticle> news, SessionInfo session) {
    final steps = [
      (
        Icons.description_rounded,
        tr('Introduced'),
        tr('A bill is placed in Parliament.'),
      ),
      (
        Icons.groups_rounded,
        tr('Considered'),
        tr('Discussed and examined in the Houses.'),
      ),
      (
        Icons.check_circle_rounded,
        tr('Passed'),
        tr('Approved by both Houses.'),
      ),
    ];
    final watch = session.watch.isNotEmpty
        ? session.watch.first
        : tr('Key bills, major discussions and any significant developments.');
    final docsUrl =
        session.scheduleUrl ?? session.watchUrl ?? _text('learnMoreUrl');
    return _page(
      title: tr('Decisions & Progress'),
      subtitle: tr(
        'How Parliament works and how key proposals move during the session.',
      ),
      children: [
        _section(tr('Bill Progress: General Process')),
        Container(
          decoration: _box(),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (i, step) in steps.indexed) ...[
                if (i > 0)
                  const Padding(
                    padding: EdgeInsets.only(top: 17),
                    child: Icon(
                      Icons.arrow_forward_rounded,
                      color: _soft,
                      size: 18,
                    ),
                  ),
                Expanded(
                  child: Column(
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: _cyan, width: 1.6),
                        ),
                        child: Icon(step.$1, color: _cyan, size: 26),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        step.$2,
                        style: _sans(13.5, weight: FontWeight.w800),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        step.$3,
                        textAlign: TextAlign.center,
                        maxLines: 3,
                        style: _sans(11, color: _soft),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: _rows([
            (
              icon: Icons.visibility_rounded,
              title: tr('What to Watch'),
              sub: watch,
              image: null,
            ),
            (
              icon: Icons.folder_open_rounded,
              title: tr('Official Documents'),
              sub: tr(
                'Access to session schedules, notices, lists of business and papers.',
              ),
              image: null,
            ),
          ], onTap: docsUrl == null ? () => _go(4) : () => _openUrl(docsUrl)),
        ),
        const SizedBox(height: 12),
        SizedBox(height: _storyH, child: _storyCard(news, null, 3)),
      ],
    );
  }

  Future<void> _openUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri != null) await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  // Conflict ---------------------------------------------------------------

  Widget _backgroundPage(List<NewsArticle> news) {
    final sides = _list('participants');
    final moments = pulseMoments(event, news, limit: 3).list;
    final timeline = moments.isNotEmpty
        ? moments
        : [
            (date: tr('Background'), text: _about),
            (
              date: tr('Developments'),
              text: tr('Key developments are tracked as they are confirmed.'),
            ),
            (
              date: tr('Current'),
              text: tr('The situation remains under close watch.'),
            ),
          ];
    return _page(
      title: tr('Background'),
      subtitle: trf('Key context and major developments in {name}.', {
        'name': event.name,
      }),
      children: [
        if (sides.isNotEmpty)
          Row(
            children: [
              for (final (i, side) in sides.take(2).indexed) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(
                  child: Container(
                    decoration: _box(),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if ('${side['flag'] ?? ''}'.isNotEmpty) ...[
                          Text(
                            '${side['flag']}',
                            style: const TextStyle(fontSize: 24),
                          ),
                          const SizedBox(width: 9),
                        ],
                        Flexible(
                          child: Text(
                            '${side['name'] ?? ''}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: _sans(16, weight: FontWeight.w800),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        const SizedBox(height: 14),
        _section(tr('Key Developments: A Brief Timeline')),
        Expanded(
          child: Column(
            children: [
              for (final (i, m) in timeline.take(3).indexed)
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
                              margin: const EdgeInsets.only(top: 16),
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                color: _cyan,
                              ),
                            ),
                            if (i < 2)
                              Expanded(
                                child: Container(width: 2, color: _cyan),
                              ),
                          ],
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Container(
                            decoration: _box(),
                            margin: EdgeInsets.only(bottom: i < 2 ? 10 : 0),
                            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  m.date,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: _sans(15, weight: FontWeight.w800),
                                ),
                                Text(
                                  m.text,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: _sans(12.5, color: _soft),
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
        _section(tr('Related News'), onSeeAll: widget.onSeeAll),
        SizedBox(height: _storyH, child: _storyCard(news, null, 1)),
      ],
    );
  }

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

  // Sports -----------------------------------------------------------------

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
    final agenda = _agendaRows();
    final rows = agenda.isNotEmpty
        ? agenda.take(3).toList()
        : <_Row>[
            for (final pair in const [
              ('Team A vs Team B', Color(0xFF2E7CD6)),
              ('Team C vs Team D', Color(0xFFF07D1A)),
              ('Team E vs Team F', Color(0xFF7B4FA6)),
            ])
              (
                icon: Icons.shield_rounded,
                title: tr(pair.$1),
                sub: tr('Date: Awaited'),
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
          child: tab == 1 && agenda.isEmpty
              ? _rows([
                  (
                    icon: Icons.emoji_events_rounded,
                    title: tr('No results yet'),
                    sub: tr('Results will appear once matches begin.'),
                    image: null,
                  ),
                ])
              : _rows(rows, onTap: () => _go(4)),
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
        : [
            tr('Format: T20 tournament.'),
            tr('Squad news: Updates from teams.'),
            tr('Players to watch: Key names to follow.'),
          ];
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

  // Festival ---------------------------------------------------------------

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

  // Visit / summit / generic ----------------------------------------------

  List<String> get _cities => [
    for (final c in _venue.split(RegExp(r'\s*(?:,|&|\band\b)\s*')))
      if (c.trim().isNotEmpty) c.trim(),
  ];

  Widget _itineraryPage(List<NewsArticle> news) {
    final cities = _cities;
    final agenda = _agendaRows();
    final stops = agenda.isNotEmpty
        ? agenda.take(2).toList()
        : <_Row>[
            for (final city in cities.take(2))
              (
                icon: Icons.location_on_rounded,
                title: city,
                sub: tr('Meetings and engagements.'),
                image: _image,
              ),
          ];
    return _page(
      title: tr('Itinerary'),
      subtitle: _venue.isEmpty
          ? tr('Visit plan with key engagements and meetings.')
          : trf(
              'Visit plan across {venue} with key engagements and meetings.',
              {'venue': _venue},
            ),
      children: [
        if (cities.length >= 2)
          Container(
            decoration: _box(),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            child: Row(
              children: [
                const Icon(Icons.flight_rounded, color: _cyan, size: 26),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.circle, color: _cyan, size: 11),
                          Expanded(child: Container(height: 2, color: _cyan)),
                          const Icon(
                            Icons.circle_outlined,
                            color: _cyan,
                            size: 13,
                          ),
                        ],
                      ),
                      const SizedBox(height: 7),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            cities.first,
                            style: _sans(13, weight: FontWeight.w700),
                          ),
                          Text(
                            cities.last,
                            style: _sans(13, weight: FontWeight.w700),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 14),
        _section(tr('Itinerary Agenda')),
        Expanded(
          flex: 2,
          child: _rows(
            stops.isEmpty
                ? [
                    (
                      icon: Icons.flight_rounded,
                      title: tr('Engagements awaited'),
                      sub: tr(
                        'The visit plan will be published once confirmed.',
                      ),
                      image: _image,
                    ),
                  ]
                : stops,
            photo: true,
            onTap: () => _go(4),
          ),
        ),
        const SizedBox(height: 14),
        _section(tr('Key Moments')),
        SizedBox(
          height: _compact ? 76 : 88,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, tile) in [
                (Icons.groups_rounded, tr('Leadership'), tr('meetings')),
                (Icons.work_rounded, tr('Business'), tr('engagements')),
                (Icons.eco_rounded, tr('People-to-'), tr('people focus')),
              ].indexed) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(
                  child: Container(
                    decoration: _box(),
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(tile.$1, color: _cyan, size: 22),
                          const SizedBox(height: 6),
                          Text(
                            tile.$2,
                            maxLines: 1,
                            style: _sans(13, weight: FontWeight.w800),
                          ),
                          Text(
                            tile.$3,
                            maxLines: 1,
                            style: _sans(11.5, color: _soft),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(height: _storyH, child: _storyCard(news, null, 1)),
      ],
    );
  }

  Widget _keyMeetingsPage(List<NewsArticle> news) {
    final people = _list('participants');
    final focus = _focusRows();
    final points = _strings('outcomes').isNotEmpty
        ? _strings('outcomes')
        : [
            tr('Discussed ways to expand trade and investment'),
            tr('Explored cooperation in clean energy and critical minerals'),
            tr('Highlighted opportunities in innovation and talent'),
          ];
    return _page(
      title: tr('Key Meetings'),
      subtitle: tr('High-level discussions to advance the partnership.'),
      children: [
        SizedBox(
          height: _compact ? 118 : 156,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, person)
                  in (people.isNotEmpty
                          ? people.take(2).toList()
                          : [
                              {'name': event.name, 'flag': ''},
                              {
                                'name': _venue.isEmpty
                                    ? tr('Host leadership')
                                    : _venue,
                                'flag': '',
                              },
                            ])
                      .indexed) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(
                  child: Container(
                    decoration: _box(),
                    clipBehavior: Clip.antiAlias,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        _photo((person['image'] as String?) ?? _image),
                        const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Colors.transparent, _bg],
                              stops: [0.45, 1],
                            ),
                          ),
                        ),
                        Positioned(
                          left: 12,
                          right: 12,
                          bottom: 10,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${person['flag'] ?? ''} ${person['name'] ?? ''}'
                                    .trim(),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: _sans(15, weight: FontWeight.w800),
                              ),
                              if ('${person['role'] ?? ''}'.isNotEmpty)
                                Text(
                                  '${person['role']}',
                                  maxLines: 1,
                                  style: _sans(11.5, color: _soft),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        _section(tr('Focus Areas')),
        SizedBox(
          height: _compact ? 76 : 88,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, f)
                  in (focus.isNotEmpty
                          ? focus.take(3).toList()
                          : <_Row>[
                              (
                                icon: Icons.savings_rounded,
                                title: tr('Trade'),
                                sub: null,
                                image: _image,
                              ),
                              (
                                icon: Icons.bolt_rounded,
                                title: tr('Energy'),
                                sub: null,
                                image: _image,
                              ),
                              (
                                icon: Icons.memory_rounded,
                                title: tr('Innovation'),
                                sub: null,
                                image: _image,
                              ),
                            ])
                      .indexed) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(
                  child: Container(
                    decoration: _box(),
                    clipBehavior: Clip.antiAlias,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        _photo(f.image ?? _image),
                        const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Colors.transparent, _bg],
                              stops: [0.4, 1],
                            ),
                          ),
                        ),
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 9,
                          child: Text(
                            f.title,
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: _sans(13.5, weight: FontWeight.w800),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        Expanded(child: _checkBox(tr('Key Points from Meetings'), points)),
      ],
    );
  }

  Widget _outcomesPage(List<NewsArticle> news) {
    final outcomes = _strings('outcomes');
    return _page(
      title: tr('Outcomes & Impact'),
      subtitle: tr(
        'Key discussions, possible agreements and the expected impact.',
      ),
      children: [
        Expanded(
          flex: 3,
          child: _rows([
            (
              icon: Icons.forum_rounded,
              title: tr('Discussions'),
              sub: outcomes.isNotEmpty
                  ? outcomes.first
                  : tr('Wide-ranging talks on trade, energy and innovation'),
              image: null,
            ),
            (
              icon: Icons.handshake_rounded,
              title: tr('Agreements'),
              sub: outcomes.length > 1
                  ? outcomes[1]
                  : tr('Details pending source confirmation'),
              image: null,
            ),
            (
              icon: Icons.assignment_rounded,
              title: tr('Next Steps'),
              sub: outcomes.length > 2
                  ? outcomes[2]
                  : tr('Follow-up engagement to carry discussions forward'),
              image: null,
            ),
          ], onTap: () => _go(4)),
        ),
        const SizedBox(height: 14),
        _section(tr('Impact')),
        SizedBox(
          height: _compact ? 104 : 122,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Container(
                  decoration: _box(),
                  padding: const EdgeInsets.all(8),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.bar_chart_rounded,
                        color: _cyan,
                        size: 24,
                      ),
                      const SizedBox(height: 5),
                      Text(
                        tr('Trade'),
                        style: _sans(14.5, weight: FontWeight.w800),
                      ),
                      Text(
                        tr(
                          'Potential to expand trade and investment opportunities',
                        ),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        style: _sans(11.5, color: _soft),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Container(
                  decoration: _box(),
                  padding: const EdgeInsets.all(8),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.groups_rounded, color: _cyan, size: 24),
                      const SizedBox(height: 5),
                      Text(
                        tr('Cooperation'),
                        style: _sans(14.5, weight: FontWeight.w800),
                      ),
                      Text(
                        tr(
                          'Stronger partnership in energy, innovation and people-to-people ties',
                        ),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        style: _sans(11.5, color: _soft),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(height: _storyH, child: _storyCard(news, null, 2)),
      ],
    );
  }

  Widget _focusPage(List<NewsArticle> news) {
    final focus = _focusRows();
    final rows = focus.isNotEmpty
        ? focus.take(4).toList()
        : _highlightRows().take(4).toList();
    return _page(
      title: tr('Focus Areas'),
      subtitle: trf('What {name} is centred on.', {'name': event.name}),
      children: [
        Expanded(
          child: _rows(
            rows.isEmpty
                ? [
                    (
                      icon: Icons.track_changes_rounded,
                      title: tr('Agenda awaited'),
                      sub: tr('Focus areas will be listed once confirmed.'),
                      image: null,
                    ),
                  ]
                : rows,
            onTap: () => _go(4),
          ),
        ),
        const SizedBox(height: 14),
        _section(tr('Related News'), onSeeAll: widget.onSeeAll),
        SizedBox(height: _storyH, child: _storyCard(news, null, 1)),
      ],
    );
  }

  Widget _whosTherePage(List<NewsArticle> news) {
    final participants = _list('participants');
    final guests = _list('guests');
    Widget chips(
      List<Map<String, dynamic>> people, {
      bool guest = false,
    }) => Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final p in people.take(18))
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: _card,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: guest ? _cyan : _edge),
            ),
            child: Text(
              '${p['flag'] ?? ''} ${p['name'] ?? ''}'.trim(),
              style: _sans(13, weight: FontWeight.w600),
            ),
          ),
        if (people.length > 18)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: _cardHi,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: _cyan),
            ),
            child: Text(
              trf('+{n} more', {'n': '${people.length - 18}'}),
              style: _sans(13, color: _cyan, weight: FontWeight.w700),
            ),
          ),
      ],
    );
    return _page(
      title: tr('Who’s There'),
      subtitle: trf('Participants and guests at {name}.', {'name': event.name}),
      children: [
        _section(trf('Participants ({n})', {'n': '${participants.length}'})),
        Expanded(
          child: SingleChildScrollView(
            child: participants.isEmpty
                ? Text(
                    tr('Participants will be listed once confirmed.'),
                    style: _sans(13.5, color: _soft),
                  )
                : chips(participants),
          ),
        ),
        if (guests.isNotEmpty) ...[
          const SizedBox(height: 12),
          _section(trf('Guests ({n})', {'n': '${guests.length}'})),
          Expanded(
            child: SingleChildScrollView(child: chips(guests, guest: true)),
          ),
        ],
        const SizedBox(height: 12),
        SizedBox(height: _storyH, child: _storyCard(news, null, 2)),
      ],
    );
  }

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

  // ---------------------------------------------------------- story so far

  Widget _storySoFar(
    List<NewsArticle> news,
    AsyncSnapshot<List<NewsArticle>> snap,
  ) {
    final tab = _tabAt[4] ?? 0;
    final third = switch (layout) {
      EventLayout.conflict => tr('Diplomacy'),
      EventLayout.sports => tr('Results'),
      EventLayout.festival => tr('Preparations'),
      _ => tr('Outcomes'),
    };
    final boxTitle = switch (layout) {
      EventLayout.conflict => tr('Key Developments'),
      EventLayout.sports => tr('Season Milestones'),
      EventLayout.festival => tr('Key Preparation Milestones'),
      EventLayout.tour => _isVisit ? tr('Visit Timeline') : tr('Key Moments'),
      _ => tr('Key Moments'),
    };
    final moments = _momentTexts(news);
    final outcomes = _strings('outcomes');
    final boxItems = outcomes.isNotEmpty ? outcomes : moments;
    return _page(
      title: tr('The Story So Far'),
      subtitle: trf('Latest updates, key points and outcomes from {name}.', {
        'name': event.name,
      }),
      children: [
        _tabs(4, [tr('Latest'), tr('Key Points'), third]),
        const SizedBox(height: 12),
        Expanded(
          flex: 3,
          child: switch (tab) {
            1 => _checkBox(tr('Key Points'), [
              for (final h in _highlightRows())
                '${h.title} ${h.sub ?? ''}'.trim(),
              ..._strings('outcomes'),
              if (_text('didYouKnow') != null) _text('didYouKnow')!,
            ]),
            2 => _checkBox(third, outcomes.isNotEmpty ? outcomes : moments),
            _ => Column(
              children: [
                for (var i = 0; i < 3; i++) ...[
                  if (i > 0) const SizedBox(height: 10),
                  Expanded(child: _storyCard(news, i == 0 ? snap : null, i)),
                ],
              ],
            ),
          },
        ),
        const SizedBox(height: 14),
        Expanded(
          flex: 2,
          child: _checkBox(
            boxTitle,
            boxItems,
            timeline: layout == EventLayout.tour && _isVisit,
          ),
        ),
      ],
    );
  }
}

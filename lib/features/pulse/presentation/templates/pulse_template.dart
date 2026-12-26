import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../news/data/story_follows.dart';
import '../../../news/domain/entities/news_article.dart';
import '../../../news/presentation/widgets/follow_story_button.dart';
import '../../data/pulse_event.dart';
import '../pulse_embed.dart';
import '../pulse_parts.dart' show pulseArticle, pulseMoments, sharePulse;
import '../pulse_photo.dart';

part 'sports_template.dart';
part 'government_template.dart';
part 'diplomacy_template.dart';
part 'festivals_template.dart';
part 'conflicts_template.dart';

// What the Pulse templates share. Each type of topic has exactly one template,
// named after it, in this folder:
//
//   Summits, Elections, Sports, Government, Diplomacy, Festivals, Conflicts
//
// `PulseTopic` (event_page.dart) decides which one a topic gets. Elections
// stands on its own; the other six are five swipeable pages drawn with the
// parts below: the cover, the template's own pages 2 to 4, and The Story So
// Far. To redesign one type, change its file only.
//
// Everything shown comes from the event's record (its `details`, its session
// file where it has one) and its news. Where the record has nothing yet the
// page says "Awaited" rather than inventing one.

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

abstract class PulseTemplate extends StatefulWidget {
  final PulseEvent event;

  /// The dates as the page words them ("Dec 21–30, 2026").
  final String dates;
  final Future<List<NewsArticle>> news;
  final VoidCallback? onRetry;
  final void Function(List<NewsArticle> news, int index) onOpen;
  final VoidCallback onSeeAll;

  const PulseTemplate({
    super.key,
    required this.event,
    required this.dates,
    required this.news,
    this.onRetry,
    required this.onOpen,
    required this.onSeeAll,
  });
}

/// What every template shares; each adds its own words and pages 2 to 4.
abstract class _PulseTemplateState<T extends PulseTemplate> extends State<T> {
  final _controller = PageController();
  int _at = 0;

  /// Whether the stories have arrived, so a card can tell "loading" from
  /// "none yet".
  bool _newsReady = false;

  /// The chosen tab of each tabbed page, by page number.
  final _tabAt = <int, int>{};

  /// A parliament session's own file, where it has one.
  late final Future<SessionInfo?> _session = widget.event.isParliament
      ? SessionInfo.file(widget.event.incidentId)
      : Future.value(null);

  PulseEvent get event => widget.event;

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

  /// "9 Dec 2026" or "Dec 9, 2026", as records write a day.
  DateTime? _day(String text) {
    for (final pattern in const ['d MMM y', 'MMM d, y']) {
      try {
        return DateFormat(pattern, 'en').parseStrict(text.trim());
      } on FormatException {
        continue;
      }
    }
    return null;
  }

  /// Whether a record's day is before today; one it cannot read is not.
  bool _past(String? text) {
    final now = DateTime.now();
    return _day(text ?? '')?.isBefore(DateTime(now.year, now.month, now.day)) ??
        false;
  }

  /// Up to [count] of the record's dates. Where there are more, the oldest
  /// past ones give way to those still to come.
  List<_Row> _nextDates(int count) {
    final rows = _agendaRows();
    while (rows.length > count && _past(rows.first.sub)) {
      rows.removeAt(0);
    }
    return rows.take(count).toList();
  }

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
                _newsReady = snap.connectionState == ConnectionState.done;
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

  /// [_rows], leaving the room of the missing ones empty where there are
  /// fewer than [slots], so one or two rows are not stretched down the page.
  Widget _slots(List<_Row> rows, {int slots = 3, VoidCallback? onTap}) =>
      Column(
        children: [
          for (var i = 0; i < slots || i < rows.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            Expanded(
              child: i < rows.length
                  ? _row(rows[i], onTap: onTap)
                  : const SizedBox.shrink(),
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
    int index,
  ) {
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
    // Where there is no story, the card says so; it never makes one up.
    final label = article == null
        ? ''
        : (article.source.isEmpty ? tr('Latest') : article.source);
    final title =
        article?.title ??
        (!_newsReady
            ? tr('Loading stories')
            : news.isEmpty
            ? tr('Stories will appear here as they are published.')
            : tr('See the full story so far'));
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
                    if (label.isNotEmpty) ...[
                      Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _sans(
                          11.5,
                          color: _cyan,
                          weight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                    ],
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: _sans(14.5, weight: FontWeight.w700, height: 1.25),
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

  /// The badge over the name.
  ({String label, IconData icon}) get _badge;

  /// The cover tiles that stand in where the record has fewer than three.
  List<_Row> _fallbackTiles();

  /// The cover's one way on: its icon, its words and the page it opens.
  (IconData, String, int) get _onward;

  /// The title over the cover tiles.
  String get _highlightsTitle;

  Widget _page2(List<NewsArticle> news, SessionInfo session);
  Widget _page3(List<NewsArticle> news, SessionInfo session);
  Widget _page4(List<NewsArticle> news, SessionInfo session);

  /// The last page's third tab, and the title of the box under it.
  String get _thirdTab => tr('Outcomes');
  String get _momentsTitle => tr('Key Moments');

  List<_Row> _coverTiles(SessionInfo session) {
    final highlights = _highlightRows();
    if (highlights.length >= 3) return highlights.take(3).toList();
    final tiles = <_Row>[...highlights];
    void add(IconData icon, String title, String sub) {
      if (tiles.length < 3 && title.isNotEmpty) {
        tiles.add((icon: icon, title: title, sub: sub, image: null));
      }
    }

    for (final t in _fallbackTiles()) {
      add(t.icon, t.title, t.sub ?? '');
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
    final onward = _onward;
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
                      // Whole: the venue beside it gives way first.
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 250),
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
                _section(_highlightsTitle),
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

  Future<void> _openUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri != null) await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  // ------------------------------------ pages more than one template uses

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

  // ---------------------------------------------------------- story so far

  Widget _storySoFar(
    List<NewsArticle> news,
    AsyncSnapshot<List<NewsArticle>> snap,
  ) {
    final tab = _tabAt[4] ?? 0;
    final third = _thirdTab;
    final boxTitle = _momentsTitle;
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
                  // One card says there are none; the rest stay empty.
                  Expanded(
                    child: i == 0 || i < news.length
                        ? _storyCard(news, i == 0 ? snap : null, i)
                        : const SizedBox.shrink(),
                  ),
                ],
              ],
            ),
          },
        ),
        const SizedBox(height: 14),
        Expanded(flex: 2, child: _checkBox(boxTitle, boxItems)),
      ],
    );
  }
}

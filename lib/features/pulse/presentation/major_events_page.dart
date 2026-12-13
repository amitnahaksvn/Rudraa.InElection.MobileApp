import '../../../core/widgets/app_back_button.dart';
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/script_fonts.dart';
import '../../../core/widgets/civic_widgets.dart';
import '../../comments/presentation/comments_sheet.dart' show timeAgo;
import '../../news/domain/entities/news_article.dart';
import '../../news/presentation/widgets/story_timeline_sheet.dart';
import '../data/pulse_event.dart';
import 'event_page.dart';
import '../../../core/localization/app_localizations.dart';

// The Major Events page, drawn to its design and filled with sample events for
// now. It is laid out on the design's own canvas (853 wide) and scaled to fit
// the room between the status bar and the menu, so it never scrolls and looks
// the same on every phone. Replace [_upcoming], [_ongoing], [_past], [_others]
// and [_highlights] with the server's data when there is some.

const _w = 853.0; // the design's width, which every size below is in
const _h = 1572.0; // from the header's top to the foot of the last card
const _top = 100.0; // where the header starts in the design

const _navy = Color(0xFF0B2A5B);

/// The app's colours for the page being built. The light theme keeps the
/// design's own blues; the dark theme takes the app's ink, accent and surfaces
/// so the page sits in the app like every other.
AppColorScheme _t = AppColorScheme.dark;
bool get _dark => _t.bg == AppColorScheme.dark.bg;
Color get _blue => _dark ? AppColors.accentDark : const Color(0xFF1D4ED8);
const _cyan = Color(0xFF22E1F5);
Color get _ink => _dark ? _t.ink : const Color(0xFF0B2A5B);
Color get _muted => _dark ? _t.inkSoft : const Color(0xFF5F7190);
Color get _page => _dark ? Colors.transparent : const Color(0xFFEAF3FF);
const _sky = [Color(0xFF53EFFA), Color(0xFF14CBEF)];
const _gold = [Color(0xFFFFE27A), Color(0xFFF59E0B), Color(0xFFD97706)];
const _deepBlue = [Color(0xFF3B82F6), Color(0xFF1D4ED8), Color(0xFF1E3A8A)];
const _bulb = [Color(0xFFFFF176), Color(0xFFFFB300), Color(0xFFF57C00)];

TextStyle _sans(
  double size, {
  Color? color,
  FontWeight weight = FontWeight.w500,
  double height = 1.25,
}) => GoogleFonts.inter(
  color: color ?? _ink,
  fontSize: size,
  fontWeight: weight,
  height: height,
);

TextStyle _serif(double size, {Color color = Colors.white}) => GoogleFonts.lora(
  color: color,
  fontSize: size,
  fontWeight: FontWeight.w700,
  height: 1.08,
);

/// The kinds of event this page lists; anything else has a page of its own.
const _majorTypes = {'Summit', 'Tour', 'Event', 'NationalEvent'};

/// An event as the page draws it: the server's record, read for the page's
/// keys. Every word and picture on the page comes from it.
class _Ev {
  final PulseEvent e;
  const _Ev(this.e);

  String? _text(String key) {
    final v = e.details[key];
    return v is String && v.trim().isNotEmpty ? v.trim() : null;
  }

  String get title => e.name;
  String get tagline => e.tagline ?? '';
  String get category => _text('category') ?? _typeLabel(e.type);
  String get venue => _text('venue') ?? '';
  String get date => _dateLine(e);
  bool get tour => e.type == 'Tour';
  bool get live => e.status.toLowerCase() == 'ongoing';

  /// The card's picture; [art] marks one drawn to sit at the card's right,
  /// over a sky, with its own mark in it.
  String? get image => e.imageUrl;
  bool get art => e.details['heroArt'] == true;
  String? get logo => _text('logo');

  /// The small card's picture and label.
  String? get tileImage => _text('tileImage') ?? e.imageUrl;
  String? get chip => _text('chip');

  String? get fact => _text('didYouKnow');
  String? get factImage => _text('didYouKnowImage');
  String? get learnMoreUrl => _text('learnMoreUrl');

  /// A development written into the record, for an event whose incident has
  /// none of its own to show.
  ({String title, String summary, String? image, String source, DateTime? at})?
  get happening {
    final h = e.details['happening'];
    if (h is! Map<String, dynamic> || h['title'] is! String) return null;
    return (
      title: h['title'] as String,
      summary: h['summary'] as String? ?? '',
      image: h['image'] as String?,
      source: h['source'] as String? ?? '',
      at: DateTime.tryParse(h['at'] as String? ?? ''),
    );
  }

  List<Map<String, dynamic>> get highlights {
    final raw = e.details['highlights'];
    return [
      if (raw is List)
        for (final h in raw)
          if (h is Map<String, dynamic> && h['value'] != null) h,
    ];
  }
}

String _typeLabel(String? type) => switch (type) {
  'Summit' => tr('Global Summit'),
  'Tour' => tr('Tour'),
  _ => tr('Event'),
};

/// "Jul 6–7, 2025", "Aug 29 – Sep 2, 2025", or what is known of it.
String _dateLine(PulseEvent e) {
  final from = e.start, to = e.end;
  if (from == null) {
    final when = e.when;
    return when;
  }
  final year = from.year;
  if (to == null) return DateFormat('MMM d, y').format(from);
  if (to.year != year) {
    return '${DateFormat('MMM d, y').format(from)} – ${DateFormat('MMM d, y').format(to)}';
  }
  return from.month == to.month
      ? '${DateFormat('MMM d').format(from)}–${to.day}, $year'
      : '${DateFormat('MMM d').format(from)} – ${DateFormat('MMM d').format(to)}, $year';
}

/// The icons a highlight can name, when it has no picture of its own.
const _highlightIcons = <String, (IconData, List<Color>)>{
  'globe': (Icons.public_rounded, [Color(0xFF38BDF8), Color(0xFF1D4ED8)]),
  'handshake': (
    Icons.handshake_rounded,
    [Color(0xFF38BDF8), Color(0xFF1D4ED8)],
  ),
  'institution': (
    Icons.account_balance_rounded,
    [Color(0xFF38BDF8), Color(0xFF1D4ED8)],
  ),
  'people': (Icons.groups_rounded, [Color(0xFF38BDF8), Color(0xFF1D4ED8)]),
  'flag': (Icons.flag_rounded, [Color(0xFF38BDF8), Color(0xFF1D4ED8)]),
  'calendar': (
    Icons.calendar_month_rounded,
    [Color(0xFF38BDF8), Color(0xFF1D4ED8)],
  ),
  'trophy': (Icons.emoji_events_rounded, _gold),
  'star': (Icons.star_rounded, _gold),
};

class MajorEventsPage extends StatefulWidget {
  const MajorEventsPage({super.key});

  @override
  State<MajorEventsPage> createState() => _MajorEventsPageState();
}

class _MajorEventsPageState extends State<MajorEventsPage> {
  int _at = 0;

  /// How much the page's grid is shrunk on this screen.
  double _gridScale = 1;
  final PageController _pager = PageController();

  List<_Ev> _events = const [];
  bool _loading = true, _failed = false;

  /// Each event's newest developments, fetched once.
  final Map<String, Future<List<NewsArticle>>> _news = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _pager.dispose();
    super.dispose();
  }

  static PulseEvent _filled(PulseEvent e, Iterable<PulseEvent> filed) {
    if (filed.isEmpty) return e;
    final f = filed.first;
    return PulseEvent(
      incidentId: e.incidentId,
      name: e.name,
      status: e.status,
      type: e.type,
      tagline: e.tagline ?? f.tagline,
      expectedDate: e.expectedDate ?? f.expectedDate,
      actualStartDate: e.actualStartDate ?? f.actualStartDate,
      actualEndDate: e.actualEndDate ?? f.actualEndDate,
      imageUrl: e.imageUrl ?? f.imageUrl,
      imageCredit: e.imageCredit ?? f.imageCredit,
      developments: e.developments,
      details: e.details.isNotEmpty ? e.details : f.details,
      seats: e.seats,
      election: e.election,
      session: e.session,
    );
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      // The server's list first; where it holds none of these events, the
      // page's own file in storage.
      var all = const <PulseEvent>[];
      all = await PulseEvent.load();
      // The server lists the incidents with Pulse enabled, and only those are
      // shown. The page's own file in storage fills in the picture and details
      // of the ones the server lists bare.
      var filed = const <PulseEvent>[];
      try {
        filed = await PulseEvent.majorFile();
      } catch (_) {
        if (!all.any((e) => _majorTypes.contains(e.type))) rethrow;
      }
      all = [
        for (final e in all)
          _filled(e, filed.where((f) => f.incidentId == e.incidentId)),
      ];
      // Coming up first, then under way, then what has passed; each in the
      // server's own order.
      int rank(PulseEvent e) => switch (e.status.toLowerCase()) {
        'upcoming' => 0,
        'ongoing' => 1,
        _ => 2,
      };
      final major = [
        for (final e in all)
          if (_majorTypes.contains(e.type)) e,
      ]..sort((a, b) => rank(a).compareTo(rank(b)));
      if (!mounted) return;
      setState(() {
        _events = [for (final e in major) _Ev(e)];
        _loading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _failed = true;
          _loading = false;
        });
      }
    }
  }

  _Ev? get _current =>
      _events.isEmpty ? null : _events[_at.clamp(0, _events.length - 1)];

  Future<List<NewsArticle>> _newsOf(_Ev ev) => _news.putIfAbsent(
    ev.e.incidentId,
    () => PulseEvent.news(ev.e.incidentId),
  );

  void _explore(_Ev ev) => Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => EventPage(event: ev.e)));

  /// Brings the event to the card, from the small cards or the list.
  void _show(_Ev ev) {
    final i = _events.indexOf(ev);
    if (i < 0 || !_pager.hasClients) return;
    _pager.animateToPage(
      i,
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
    );
  }

  void _viewAll() => showModalBottomSheet<void>(
    context: context,
    backgroundColor: _dark ? _t.surface : Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheet) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        children: [
          for (final ev in _events)
            ListTile(
              title: Text(
                ev.title,
                style: GoogleFonts.inter(
                  fontWeight: FontWeight.w700,
                  color: _ink,
                ),
              ),
              subtitle: Text(ev.date, style: GoogleFonts.inter(color: _muted)),
              trailing: Icon(Icons.arrow_forward_rounded, color: _blue),
              onTap: () {
                Navigator.of(sheet).pop();
                _show(ev);
              },
            ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    _t = civicColors(context);
    return _scaffold(context);
  }

  Widget _scaffold(BuildContext context) =>
      AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Scaffold(
          backgroundColor: _page,
          body: LayoutBuilder(
            builder: (context, room) {
              final inset = MediaQuery.viewPaddingOf(context).top;
              final free = room.maxHeight - inset - 4;
              // Fit the full width first, and give back what the height lacks
              // from the gaps, up to a point; past that, shrink uniformly.
              final byWidth = room.maxWidth / _w;
              final cut = (_h - free / byWidth).clamp(0.0, 110.0);
              final tall = _h - cut;
              final scale = byWidth < free / tall ? byWidth : free / tall;
              _gridScale = scale;
              // Where the light sheet begins, on the screen.
              final sheet = inset + (497 - 0.2 * cut - _top) * scale + 4;
              return Stack(
                children: [
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 0,
                    height: sheet + 40,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: _dark
                              ? const [
                                  Color(0xFF04141C),
                                  Color(0xFF07304A),
                                  Color(0xCC0B4767),
                                  Color(0x000A3350),
                                ]
                              : const [
                                  Color(0xFF0B2F78),
                                  Color(0xFF1966CC),
                                  Color(0xFF4C9BF2),
                                  Color(0xFFA9D0FA),
                                ],
                          stops: const [0, 0.38, 0.75, 1],
                        ),
                      ),
                    ),
                  ),
                  if (!_dark)
                    for (final (dx, dy, size, a) in const [
                      (-0.15, -0.02, 0.7, 0.5),
                      (0.45, -0.045, 0.8, 0.55),
                      (1.0, -0.015, 0.7, 0.5),
                      (0.1, -0.2, 0.5, 0.22),
                      (0.9, -0.24, 0.45, 0.18),
                    ])
                      Positioned(
                        left: room.maxWidth * dx - room.maxWidth * size / 2,
                        top:
                            sheet +
                            room.maxHeight * dy -
                            room.maxWidth * size * 0.18,
                        width: room.maxWidth * size,
                        height: room.maxWidth * size * 0.36,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: RadialGradient(
                              colors: [
                                Colors.white.withValues(alpha: a),
                                Colors.white.withValues(alpha: 0),
                              ],
                            ),
                          ),
                        ),
                      ),
                  Positioned(
                    left: 0,
                    right: 0,
                    top: sheet,
                    bottom: 0,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: _page,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(26),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    top: inset,
                    height: free + 4,
                    child: FittedBox(
                      fit: BoxFit.contain,
                      alignment: Alignment.topCenter,
                      child: SizedBox(
                        width: _w,
                        height: tall,
                        child: _canvas(context, cut),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      );

  /// Every position here is the design's, less [_top] for the header's start.
  /// A card with nothing to show is left out and those below it move up.
  Widget _canvas(BuildContext context, double c) {
    Widget at(double x, double y, double w, double h, Widget child) =>
        Positioned(left: x, top: y - _top, width: w, height: h, child: child);
    final header = <Widget>[
      at(
        22,
        104,
        60,
        58,
        Align(
          alignment: Alignment.topLeft,
          child: AppBackButton(onPhoto: true, scale: _gridScale),
        ),
      ),
      at(
        114,
        108,
        330,
        49,
        Align(
          alignment: Alignment.centerLeft,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(tr('Major Events'), maxLines: 1, style: _serif(36)),
          ),
        ),
      ),
    ];
    final now = _current;
    if (now == null) {
      return Stack(
        clipBehavior: Clip.none,
        children: [
          ...header,
          at(
            40,
            400,
            _w - 80,
            300,
            Center(
              child: _loading
                  ? const CircularProgressIndicator(color: _cyan)
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _failed
                              ? tr('The events could not be loaded.')
                              : tr('No major events yet.'),
                          style: _sans(26, weight: FontWeight.w700),
                        ),
                        if (_failed) ...[
                          const SizedBox(height: 18),
                          TextButton(
                            onPressed: _load,
                            child: Text(
                              tr('Retry'),
                              style: _sans(24, color: _blue),
                            ),
                          ),
                        ],
                      ],
                    ),
            ),
          ),
        ],
      );
    }
    final others = [
      for (final ev in _events)
        if (ev != now) ev,
    ];
    final highlights = now.highlights.isNotEmpty;
    final fact = now.fact != null;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        ...header,
        // The event cards, one to a page.
        at(
          16,
          190 - 0.1 * c,
          822,
          365 - 0.25 * c,
          PageView.builder(
            controller: _pager,
            itemCount: _events.length,
            onPageChanged: (i) => setState(() => _at = i),
            itemBuilder: (context, i) => _HeroCard(
              hero: _events[i],
              onExplore: () => _explore(_events[i]),
            ),
          ),
        ),
        at(0, 560 - 0.35 * c, _w, 18, _dots(_events.length)),
        // The cards on the sheet, stacked from the first.
        ..._stack(at, c, now, others, highlights, fact),
      ],
    );
  }

  List<Widget> _stack(
    Widget Function(double, double, double, double, Widget) at,
    double c,
    _Ev now,
    List<_Ev> others,
    bool highlights,
    bool fact,
  ) {
    // (x, width, height, top in the design, builder) in the design's order.
    final slots = <(double, double, double, double, Widget Function())>[
      if (others.isNotEmpty)
        (26, 802, 371 - 0.2 * c, 597 - 0.45 * c, () => _otherEvents(others)),
      if (highlights)
        (31, 796, 265, 1000 - 0.8 * c, () => _highlightsCard(now)),
      (26, 802, 236, 1287 - 0.9 * c, () => _happening(now)),
      if (fact) (26, 801, 110, 1545 - c, () => _didYouKnow(now)),
    ];
    // Where each would sit with every card present, and how far up a card
    // moves for each one before it that is missing.
    final full = [
      (597 - 0.45 * c, 371 - 0.2 * c),
      (1000 - 0.8 * c, 265.0),
      (1287 - 0.9 * c, 236.0),
      (1545 - c, 110.0),
    ];
    final present = [others.isNotEmpty, highlights, true, fact];
    final out = <Widget>[];
    var slot = 0;
    var shift = 0.0;
    for (var i = 0; i < full.length; i++) {
      if (!present[i]) {
        shift += full[i].$2 + 22;
        continue;
      }
      final (x, w, h, top, build) = slots[slot++];
      out.add(at(x, top - shift, w, h, build()));
    }
    return out;
  }

  Widget _dots(int count) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      for (var i = 0; i < count; i++)
        Container(
          width: i == _at ? 30 : 16,
          height: 16,
          margin: const EdgeInsets.symmetric(horizontal: 5.5),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            color: i == _at ? Colors.white : Colors.transparent,
            border: Border.all(color: Colors.white, width: 2.5),
          ),
        ),
    ],
  );

  Widget _panel(Widget child) => Container(
    // Whatever scrolls inside stops at the card's edge.
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: _dark
          ? _t.surface.withValues(alpha: 0.88)
          : Colors.white.withValues(alpha: 0.82),
      borderRadius: BorderRadius.circular(28),
      border: Border.all(color: _dark ? _t.border : Colors.white, width: 2),
      boxShadow: [
        BoxShadow(
          color: _blue.withValues(alpha: 0.10),
          blurRadius: 24,
          offset: const Offset(0, 8),
        ),
      ],
    ),
    child: child,
  );

  Widget _head(
    Widget icon,
    String title,
    String action,
    VoidCallback onTap, {
    double titleSize = 27,
    double gap = 14,
  }) => Row(
    children: [
      icon,
      SizedBox(width: gap),
      Expanded(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            title,
            maxLines: 1,
            style: _sans(titleSize, weight: FontWeight.w800),
          ),
        ),
      ),
      const SizedBox(width: 12),
      ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 270),
        child: InkWell(
          onTap: onTap,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              children: [
                Text(
                  action,
                  style: _sans(21, color: _blue, weight: FontWeight.w800),
                ),
                const SizedBox(width: 6),
                Icon(Icons.arrow_forward_rounded, color: _blue, size: 24),
              ],
            ),
          ),
        ),
      ),
    ],
  );

  Widget _otherEvents(List<_Ev> others) => _panel(
    Padding(
      padding: const EdgeInsets.fromLTRB(20, 22, 18, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _head(
            const _GradIcon(Icons.star_rounded, _gold, 48),
            tr('Other Key Events'),
            tr('View All'),
            _viewAll,
            titleSize: 28,
          ),
          const SizedBox(height: 22),
          // A short screen leaves the cards less room: their pictures give
          // it up.
          Flexible(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 260),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                clipBehavior: Clip.none,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final t in others) ...[
                      _TileCard(tile: t, onTap: () => _show(t)),
                      const SizedBox(width: 17),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _highlightsCard(_Ev ev) {
    final items = ev.highlights.take(4).toList();
    return _panel(
      Padding(
        padding: const EdgeInsets.fromLTRB(28, 24, 26, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _head(
              const _GradIcon(Icons.campaign_rounded, _deepBlue, 50),
              tr('Event Highlights'),
              tr('See All Highlights'),
              () => _story(ev),
              titleSize: 30,
            ),
            const SizedBox(height: 14),
            SizedBox(
              height: 160,
              child: Row(
                children: [
                  for (final (i, h) in items.indexed) ...[
                    if (i > 0)
                      Container(
                        width: 1.5,
                        margin: const EdgeInsets.symmetric(vertical: 8),
                        color: _dark ? _t.border : const Color(0xFFD8E4F5),
                      ),
                    Expanded(child: _stat(h)),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stat(Map<String, dynamic> h) {
    final image = h['image'];
    final named = _highlightIcons[h['icon']] ?? _highlightIcons['star']!;
    Widget figures(double width) => SizedBox(
      width: width,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (image is String && image.isNotEmpty)
            CachedNetworkImage(
              imageUrl: image,
              height: 58,
              errorWidget: (_, _, _) => const SizedBox(height: 58),
            )
          else
            _GradIcon(named.$1, named.$2, 58),
          const SizedBox(height: 4),
          Text(
            '${h['value']}',
            style: _sans(40, weight: FontWeight.w800, height: 1.1),
          ),
          if (h['label'] != null)
            Text(
              '${h['label']}',
              textAlign: TextAlign.center,
              style: _sans(22, weight: FontWeight.w700, height: 1.2),
            ),
          if (h['sub'] != null)
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '${h['sub']}',
                maxLines: 1,
                textAlign: TextAlign.center,
                style: _sans(
                  19.5,
                  color: _muted,
                  weight: FontWeight.w400,
                  height: 1.2,
                ),
              ),
            ),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: LayoutBuilder(
        builder: (context, box) => Center(
          child: FittedBox(fit: BoxFit.scaleDown, child: figures(box.maxWidth)),
        ),
      ),
    );
  }

  void _story(_Ev ev) => showStoryTimeline(
    context,
    NewsArticle(
      id: ev.e.incidentId,
      incidentId: ev.e.incidentId,
      incidentName: ev.e.name,
      title: ev.e.name,
      summary: ev.e.tagline ?? '',
      source: '',
      url: '',
      category: 'News',
    ),
  );

  Widget _happening(_Ev ev) => FutureBuilder<List<NewsArticle>>(
    future: _newsOf(ev),
    builder: (context, snap) {
      final news = (snap.data ?? const <NewsArticle>[]).firstOrNull;
      final own = ev.happening;
      // The incident's newest development, else the one in the record.
      final item = news != null
          ? (
              title: news.title,
              summary: news.summary,
              image: news.thumbnailUrl ?? news.imageUrl,
              source: news.source,
              at: news.displayTime,
            )
          : own;
      return _panel(
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: 40,
                child: Row(
                  children: [
                    const SizedBox(width: 2),
                    const _GradIcon(
                      Icons.monitor_heart_outlined,
                      _deepBlue,
                      44,
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Text(
                        tr('What’s Happening?'),
                        style: _sans(28, weight: FontWeight.w800),
                      ),
                    ),
                    if (ev.live ||
                        (item?.at != null &&
                            DateTime.now().difference(item!.at!).inHours < 24))
                      _livePill(),
                  ],
                ),
              ),
              const SizedBox(height: 17),
              SizedBox(
                height: 150,
                child: item == null
                    ? Center(
                        child: snap.connectionState != ConnectionState.done
                            ? const CircularProgressIndicator(color: _cyan)
                            : Text(
                                snap.hasError
                                    ? tr('The news could not be loaded.')
                                    : tr('No developments yet.'),
                                style: _sans(
                                  21,
                                  color: _muted,
                                  weight: FontWeight.w400,
                                ),
                              ),
                      )
                    : _news1(ev, item),
              ),
            ],
          ),
        ),
      );
    },
  );

  Widget _livePill() => Container(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    height: 38,
    decoration: BoxDecoration(
      color: _dark ? const Color(0xFF123B2A) : const Color(0xFFD3F5DF),
      borderRadius: BorderRadius.circular(999),
    ),
    child: Row(
      children: [
        Container(
          width: 15,
          height: 15,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            color: Color(0xFF16A34A),
          ),
        ),
        const SizedBox(width: 9),
        Text(
          tr('Live'),
          style: _sans(
            21,
            color: _dark ? const Color(0xFF4ADE80) : const Color(0xFF15803D),
            weight: FontWeight.w800,
          ),
        ),
      ],
    ),
  );

  Widget _news1(
    _Ev ev,
    ({String title, String summary, String? image, String source, DateTime? at})
    a,
  ) {
    final image = a.image;
    final at = a.at;
    final meta = [if (at != null) timeAgo(at.toLocal())].join('  •  ');
    return InkWell(
      onTap: () => _story(ev),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (image != null) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(
                width: 325,
                height: 150,
                child: CachedNetworkImage(
                  imageUrl: image,
                  fit: BoxFit.cover,
                  errorWidget: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
            ),
            const SizedBox(width: 20),
          ],
          Expanded(
            child: Stack(
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 44),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        a.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: _sans(
                          23.5,
                          weight: FontWeight.w800,
                          height: 1.15,
                        ),
                      ),
                      const SizedBox(height: 6),
                      if (a.summary.isNotEmpty)
                        Text(
                          a.summary,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: _sans(
                            19,
                            color: _muted,
                            weight: FontWeight.w400,
                            height: 1.2,
                          ),
                        ),
                      const Spacer(),
                      Text(
                        meta,
                        style: _sans(
                          16,
                          color: _muted,
                          weight: FontWeight.w400,
                          height: 1.1,
                        ),
                      ),
                    ],
                  ),
                ),
                const Positioned(right: 0, top: 58, child: _ArrowDot()),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _didYouKnow(_Ev ev) {
    final url = ev.learnMoreUrl;
    final image = ev.factImage;
    return Container(
      padding: const EdgeInsets.fromLTRB(22, 0, 22, 0),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: _dark
              ? [_t.surface2, _t.surface]
              : const [Color(0xFFDCEBFF), Color(0xFFC3DCF8)],
        ),
        border: Border.all(color: _dark ? _t.border : Colors.white, width: 2),
      ),
      child: Row(
        children: [
          if (image != null)
            CachedNetworkImage(
              imageUrl: image,
              width: 70,
              height: 72,
              errorWidget: (_, _, _) => const SizedBox(width: 70),
            )
          else
            Container(
              width: 66,
              height: 66,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white,
              ),
              child: const _GradIcon(Icons.lightbulb_rounded, _bulb, 46),
            ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr('Did You Know?'),
                  style: _sans(22, color: _blue, weight: FontWeight.w800),
                ),
                const SizedBox(height: 3),
                Text(
                  ev.fact!,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: _sans(18, weight: FontWeight.w400, height: 1.28),
                ),
              ],
            ),
          ),
          if (url != null)
            InkWell(
              onTap: () => launchUrl(
                Uri.parse(url),
                mode: LaunchMode.externalApplication,
              ),
              borderRadius: BorderRadius.circular(999),
              child: Container(
                height: 46,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      tr('Learn More'),
                      style: _sans(19, color: _blue, weight: FontWeight.w800),
                    ),
                    const SizedBox(width: 5),
                    Icon(Icons.arrow_forward_rounded, color: _blue, size: 22),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The event in focus: its picture, the words over it, and the way in.
class _HeroCard extends StatelessWidget {
  final _Ev hero;
  final VoidCallback onExplore;

  const _HeroCard({required this.hero, required this.onExplore});

  @override
  Widget build(BuildContext context) => Container(
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(34),
      color: const Color(0xFF0A2A66),
      border: Border.all(color: _cyan.withValues(alpha: 0.45), width: 2),
    ),
    child: Stack(
      fit: StackFit.expand,
      children: [
        if (hero.art && hero.image != null) ...[
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF7DB8EE), Color(0xFFB4D6F4)],
              ),
            ),
          ),
          Positioned(
            right: 0,
            top: 0,
            bottom: 0,
            // Its left edge fades into the sky, with no seam.
            child: ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (r) => const LinearGradient(
                colors: [Colors.transparent, Colors.black],
                stops: [0, 0.3],
              ).createShader(r),
              child: CachedNetworkImage(
                imageUrl: hero.image!,
                fit: BoxFit.fitHeight,
                errorWidget: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          ),
        ] else if (hero.image != null)
          CachedNetworkImage(
            imageUrl: hero.image!,
            fit: BoxFit.cover,
            errorWidget: (_, _, _) => const SizedBox.shrink(),
          ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [
                const Color(0xFF0A2A66).withValues(alpha: 0.96),
                const Color(0xFF0A2A66).withValues(alpha: 0.62),
                const Color(0xFF0A2A66).withValues(alpha: 0.0),
              ],
              stops: const [0, 0.4, 0.74],
            ),
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.transparent,
                const Color(0xFF0A2A66).withValues(alpha: 0.4),
              ],
              stops: const [0.6, 1],
            ),
          ),
        ),
        if (hero.logo != null && !hero.art)
          Positioned(
            right: 14,
            top: 0,
            width: 160,
            height: 200,
            child: CachedNetworkImage(
              imageUrl: hero.logo!,
              fit: BoxFit.contain,
              errorWidget: (_, _, _) => const SizedBox.shrink(),
            ),
          ),
        Positioned(
          left: 30,
          top: 31,
          child: Container(
            height: 38,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: _navy.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              children: [
                if (hero.tour)
                  const _GradIcon(Icons.flight_takeoff_rounded, _sky, 27)
                else
                  const _GlobeIcon(27),
                const SizedBox(width: 9),
                Text(
                  hero.category,
                  style: _sans(20, color: _cyan, weight: FontWeight.w700),
                ),
              ],
            ),
          ),
        ),
        // The words take what the date line leaves: a taller script or a
        // shorter screen shrinks them rather than letting the two meet.
        Positioned(
          left: 30,
          top: 80,
          width: 530,
          bottom: 22,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.topLeft,
                  child: SizedBox(
                    width: 470,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 420,
                          child: Text(
                            hero.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: _serif(55),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          hero.tagline,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: _sans(
                            22.5,
                            color: Colors.white,
                            weight: FontWeight.w500,
                            height: 1.38,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 32,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Row(
                    children: [
                      const Icon(
                        Icons.calendar_month_rounded,
                        color: Colors.white,
                        size: 30,
                      ),
                      const SizedBox(width: 11),
                      Text(hero.date, style: _sans(21, color: Colors.white)),
                      if (hero.venue.isNotEmpty) ...[
                        const SizedBox(width: 34),
                        const Icon(
                          Icons.location_on_rounded,
                          color: Colors.white,
                          size: 30,
                        ),
                        const SizedBox(width: 9),
                        Text(hero.venue, style: _sans(21, color: Colors.white)),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        Positioned(
          right: 20,
          bottom: 10,
          child: InkWell(
            onTap: onExplore,
            borderRadius: BorderRadius.circular(999),
            child: Container(
              width: 227,
              height: 60,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF53EFFA), Color(0xFF14CBEF)],
                ),
                border: Border.all(color: _navy, width: 2.5),
                boxShadow: [
                  BoxShadow(
                    color: _cyan.withValues(alpha: 0.7),
                    blurRadius: 20,
                  ),
                ],
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              // A longer label shrinks to the button rather than running out.
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  children: [
                    Text(
                      tr('Explore Event'),
                      style: _sans(22, color: _navy, weight: FontWeight.w800),
                    ),
                    const SizedBox(width: 8),
                    const Icon(
                      Icons.arrow_forward_rounded,
                      color: _navy,
                      size: 28,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

/// A small event card: its picture, name, dates and a way in.
class _TileCard extends StatelessWidget {
  final _Ev tile;
  final VoidCallback onTap;

  const _TileCard({required this.tile, required this.onTap});

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(18),
    child: Container(
      width: 232,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: _dark
            ? Colors.white.withValues(alpha: 0.05)
            : Colors.white.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(21),
        border: Border.all(color: _dark ? _t.border : Colors.white, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: SizedBox(
                width: 226,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (tile.tileImage != null)
                      CachedNetworkImage(
                        imageUrl: tile.tileImage!,
                        fit: BoxFit.cover,
                        errorWidget: (_, _, _) => const _TilePlaceholder(),
                      )
                    else
                      const _TilePlaceholder(),
                    if (tile.chip != null)
                      Positioned(
                        left: 0,
                        bottom: 10,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 5,
                          ),
                          decoration: const BoxDecoration(
                            color: Color(0xFFF97316),
                            borderRadius: BorderRadius.horizontal(
                              right: Radius.circular(10),
                            ),
                          ),
                          child: Text(
                            tile.chip!,
                            style: _sans(
                              19,
                              color: Colors.white,
                              weight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(13, 9, 0, 0),
            child: Text(
              tile.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: _sans(22.5, weight: FontWeight.w800, height: 1.22),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 13, right: 4, bottom: 3),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    tile.date,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _sans(15.5, color: _muted, weight: FontWeight.w400),
                  ),
                ),
                const _ArrowDot(),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// What stands in for a small card's picture that has none.
class _TilePlaceholder extends StatelessWidget {
  const _TilePlaceholder();

  @override
  Widget build(BuildContext context) => const DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFEAF3FF), Color(0xFFCFE2FA)],
      ),
    ),
    child: Center(
      child: Icon(Icons.public_rounded, color: Color(0xFF8DB4E8), size: 80),
    ),
  );
}

/// The small blue arrow in a pale circle.
class _ArrowDot extends StatelessWidget {
  const _ArrowDot();

  @override
  Widget build(BuildContext context) => Container(
    width: 38,
    height: 38,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: _dark ? _blue.withValues(alpha: 0.18) : const Color(0xFFD5E5FF),
    ),
    child: Icon(Icons.arrow_forward_rounded, color: _blue, size: 22),
  );
}

class _GradIcon extends StatelessWidget {
  final IconData icon;
  final List<Color> colors;
  final double size;

  const _GradIcon(this.icon, this.colors, this.size);

  @override
  Widget build(BuildContext context) => ShaderMask(
    blendMode: BlendMode.srcIn,
    shaderCallback: (r) => LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: colors,
    ).createShader(r),
    child: Icon(icon, size: size, color: Colors.white),
  );
}

/// A small globe: blue sea, green land, a few lines of latitude, a highlight.
class _GlobeIcon extends StatelessWidget {
  final double size;

  const _GlobeIcon(this.size);

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: CustomPaint(painter: _GlobePainter()),
  );
}

class _GlobePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2;
    final c = Offset(r, r);
    final circle = Rect.fromCircle(center: c, radius: r);
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.4, -0.5),
          colors: [Color(0xFF7DD3FC), Color(0xFF2563EB), Color(0xFF1E3A8A)],
          stops: [0, 0.6, 1],
        ).createShader(circle),
    );
    canvas.save();
    canvas.clipPath(Path()..addOval(circle));
    final land = Paint()..color = const Color(0xFF22C55E);
    // Two rough continents.
    canvas.drawPath(
      Path()
        ..moveTo(r * 0.35, r * 0.55)
        ..quadraticBezierTo(r * 0.75, r * 0.3, r * 1.0, r * 0.6)
        ..quadraticBezierTo(r * 0.85, r * 0.95, r * 0.95, r * 1.25)
        ..quadraticBezierTo(r * 0.6, r * 1.5, r * 0.5, r * 1.0)
        ..close(),
      land,
    );
    canvas.drawPath(
      Path()
        ..moveTo(r * 1.25, r * 0.45)
        ..quadraticBezierTo(r * 1.7, r * 0.5, r * 1.75, r * 0.9)
        ..quadraticBezierTo(r * 1.5, r * 1.0, r * 1.35, r * 0.8)
        ..close(),
      land,
    );
    canvas.drawPath(
      Path()
        ..moveTo(r * 1.1, r * 1.35)
        ..quadraticBezierTo(r * 1.5, r * 1.2, r * 1.6, r * 1.55)
        ..quadraticBezierTo(r * 1.3, r * 1.8, r * 1.1, r * 1.35)
        ..close(),
      land,
    );
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.02
      ..color = Colors.white.withValues(alpha: 0.35);
    for (final y in [0.5, 1.0, 1.5]) {
      canvas.drawLine(Offset(0, r * y), Offset(size.width, r * y), line);
    }
    canvas.drawOval(
      Rect.fromCenter(center: c, width: r * 1.1, height: r * 2),
      line,
    );
    canvas.restore();
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.width * 0.04
        ..color = const Color(0xFF1E40AF).withValues(alpha: 0.6),
    );
  }

  @override
  bool shouldRepaint(_GlobePainter old) => false;
}

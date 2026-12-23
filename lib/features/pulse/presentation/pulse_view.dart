import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'pulse_photo.dart';
import '../../news/presentation/photo_prefetch.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/civic_widgets.dart';
import '../../../core/theme/script_fonts.dart';
import '../data/pulse_event.dart';
import 'election_outlook_pages.dart';
import 'major_events_page.dart';
import 'pulse_brief_page.dart';
import 'pulse_editorial_theme.dart';
import 'pulse_event_pages.dart';
import '../../../core/localization/app_localizations.dart';

/// The night theme's darkest navy, shaded over its cards' photographs.
const _night = Color(0xFF04151C);

TextStyle _sans(
  double size, {
  Color? color,
  FontWeight weight = FontWeight.w500,
}) => GoogleFonts.inter(
  color: color,
  fontSize: size,
  fontWeight: weight,
  height: 1.3,
);

TextStyle _serif(double size) =>
    GoogleFonts.lora(fontSize: size, fontWeight: FontWeight.w700, height: 1.2);

/// "The Pulse" on one screen: the topics, the session in focus taking whatever
/// room is left, and the things to watch. Every event is the server's.
class PulseView extends StatefulWidget {
  final VoidCallback onSoon;

  const PulseView({super.key, required this.onSoon});

  /// The least height the page is laid out in; a shorter room, or very large
  /// text, scrolls rather than squeezes.
  static const double minHeight = 540;

  @override
  State<PulseView> createState() => _PulseViewState();
}

class _PulseViewState extends State<PulseView> {
  AppColorScheme get c => civicColors(context);

  List<PulseEvent> _events = const [];
  bool _loading = true, _failed = false;

  /// The language the events on screen were asked for in.
  String? _language;

  /// What was last shown, for the next visit to draw at once while it asks
  /// again. Tied to the language and the loaders it was read with.
  static ({
    String language,
    Object loader,
    Object pageLoader,
    List<PulseEvent> events,
    PulsePageContent page,
  })?
  _last;

  void _remember() {
    final language = _language;
    if (language == null || _events.isEmpty) return;
    _last = (
      language: language,
      loader: PulseEvent.load,
      pageLoader: PulsePageContent.load,
      events: _events,
      page: _page,
    );
  }

  /// Loads the page, and loads it again when the reader changes language.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final language = Localizations.localeOf(context).languageCode;
    if (language == _language) return;
    _language = language;
    final last = _last;
    if (last != null &&
        last.language == language &&
        identical(last.loader, PulseEvent.load) &&
        identical(last.pageLoader, PulsePageContent.load)) {
      _events = last.events;
      _page = last.page;
    }
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    // Alongside the events, not after them: it says what order the pills take.
    _loadPage();
    try {
      final events = await PulseEvent.load();
      if (mounted) {
        setState(() => _events = events);
        _remember();
        prefetchPhotos(events.map((e) => pulsePhoto(e.picture)));
      }
    } catch (error) {
      debugPrint('Pulse events not loaded: $error');
      if (mounted) setState(() => _failed = true);
    }
    if (mounted) setState(() => _loading = false);
  }

  /// The pill tapped; null for "All".
  String? _tab;

  /// The pills after "All": in the order the page's record lists them, then any
  /// it leaves out, in the order the server's events first name them.
  List<String> get _tabs {
    final named = {
      for (final e in _events)
        if (e.tab.isNotEmpty) e.tab,
    };
    return [
      for (final tab in _page.tabs)
        if (named.remove(tab)) tab,
      ...named,
    ];
  }

  /// The pill in force: "All" again once a tapped one has no event left.
  String? get _picked => _tabs.contains(_tab) ? _tab : null;

  List<PulseEvent> get _shown {
    final picked = _picked;
    return picked == null
        ? _events
        : [
            for (final e in _events)
              if (e.tab == picked) e,
          ];
  }

  /// The first event shown: the database's `EventOrder` decides what leads.
  PulseEvent? get _lead => _shown.firstOrNull;

  /// Every other event shown, in the server's order.
  List<PulseEvent> get _watching => _shown.where((e) => e != _lead).toList();

  PulsePageContent _page = const PulsePageContent();

  Future<void> _loadPage() async {
    final page = await PulsePageContent.load();
    prefetchPhotos(page.images.map(pulsePhoto));
    if (!mounted) return;
    // A read that failed comes back empty: keep what is on screen.
    if (page.title == null && _page.title != null) return;
    setState(() => _page = page);
    _remember();
  }

  /// The event's own picture, wherever its card falls.
  String _image(PulseEvent e) => e.picture;

  void _open(PulseEvent event) => openPulseEvent(context, event);

  /// A picture from the database, else a plain ground, never a borrowed one.
  Widget _picture(String? url, {Alignment alignment = Alignment.center}) {
    final ground = ColoredBox(color: c.surface);
    if (url == null || !url.startsWith('http')) return ground;
    // Kept on the device, so a picture downloads once, not on every launch.
    return PulsePhoto(
      imageUrl: url,
      fit: BoxFit.cover,
      alignment: alignment,
      fadeInDuration: const Duration(milliseconds: 150),
      fadeOutDuration: const Duration(milliseconds: 150),
      placeholder: (_, _) => const _Shimmer(),
      errorWidget: (_, _, _) => ground,
    );
  }

  /// The design's heights. The first screen's cards stretch alike to fill the
  /// phone's page, within reason.
  static const _titleRoom = 78.0, _featureRoom = 158.0;
  static const _mosaicRoom = 232.0, _wideRoom = 102.0, _duoRoom = 112.0;
  static const _aheadRoom = 80.0, _pairRoom = 124.0;
  static const _gap = 8.0, _side = 8.0, _pillRoom = 34.0;

  /// By day a card with its words under the picture stands taller, so the
  /// picture keeps its size; the page scrolls a little further for it.
  double get _mosaicHeight => _dark ? _mosaicRoom : 276;
  double get _duoHeight => _dark ? _duoRoom : 142;
  double get _pairHeight => _dark ? _pairRoom : 142;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, room) {
      final text = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.5);
      const cards = _featureRoom + _mosaicRoom + _wideRoom + _duoRoom;
      final tabs = _tabs;
      final pills = tabs.isEmpty ? 0.0 : _pillRoom * text + _gap;
      final spare = room.maxHeight - _titleRoom * text - pills - 4 * _gap - 6;
      final k = (spare / cards).clamp(0.85, 1.15) * text;
      // The tiles under the events belong to no one pill.
      final all = _picked == null;
      final ahead = all && _page.majorEvents.title != null;
      final pair =
          all &&
          (_page.manifestos.title != null || _page.schemes.title != null);
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(_side, 0, _side, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: _gap,
          children: [
            SizedBox(height: _titleRoom * text, child: _title()),
            if (tabs.isNotEmpty)
              SizedBox(height: _pillRoom * text, child: _pills(tabs)),
            if (_events.isEmpty)
              SizedBox(height: _featureRoom * 3 * k, child: _noEvents())
            else
              ..._cards(k),
            if (ahead) SizedBox(height: _aheadRoom * k, child: _ahead()),
            if (pair)
              SizedBox(
                height: _pairHeight * k,
                child: _pair(room.maxWidth - 2 * _side),
              ),
          ],
        ),
      );
    },
  );

  /// The lead; a tall card beside two; then a wide card and a pair, in turn.
  List<Widget> _cards(double k) {
    var rest = _watching;
    Widget row(double height, List<Widget> cards) => SizedBox(
      height: height * k,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: _gap,
        children: [for (final card in cards) Expanded(child: card)],
      ),
    );
    final out = <Widget>[SizedBox(height: _featureRoom * k, child: _feature())];
    var at = 0;
    if (rest.length >= 3) {
      out.add(
        SizedBox(
          height: _mosaicHeight * k,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: _gap,
            children: [
              Expanded(flex: 43, child: _tall(rest[0])),
              Expanded(
                flex: 57,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: _gap,
                  children: [
                    Expanded(flex: _dark ? 98 : 100, child: _sideCard(rest[1])),
                    Expanded(
                      flex: _dark ? 124 : 150,
                      child: _footCard(rest[2], at++),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
      rest = rest.sublist(3);
    }
    var wide = true;
    while (rest.isNotEmpty) {
      if (wide || rest.length == 1) {
        out.add(row(_wideRoom, [_sideCard(rest[0], accent: at++)]));
        rest = rest.sublist(1);
      } else {
        // The mockup's pair reads cyan, then gold.
        out.add(
          row(_duoHeight, [_footCard(rest[0], at + 1), _footCard(rest[1], at)]),
        );
        at += 2;
        rest = rest.sublist(2);
      }
      wide = !wide;
    }
    return out;
  }

  /// In place of the events: their shapes while loading, then why there are
  /// none.
  Widget _noEvents() {
    if (_loading) {
      return Column(
        spacing: _gap,
        children: [
          for (var i = 0; i < 3; i++)
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: const _Shimmer(),
              ),
            ),
        ],
      );
    }
    return Center(
      child: _failed
          ? TextButton(
              onPressed: _load,
              child: Text(
                tr('Could not load the events. Try again'),
                style: _sans(13, color: c.accent),
              ),
            )
          : Text(tr('No events yet'), style: _sans(13, color: c.inkSoft)),
    );
  }

  /// The pills that pick one kind of event.
  Widget _pills(List<String> tabs) => ListView(
    scrollDirection: Axis.horizontal,
    // Off to the screen's edge, not cut at the page's margin.
    clipBehavior: Clip.none,
    children: [
      for (final tab in [null, ...tabs])
        Padding(
          padding: const EdgeInsets.only(right: _gap),
          child: _tabPill(tab),
        ),
    ],
  );

  Widget _tabPill(String? tab) {
    final selected = tab == _picked;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? c.accent : (_dark ? c.surface : _day),
        shape: StadiumBorder(
          side: BorderSide(color: selected ? c.accent : c.border),
        ),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: () => setState(() => _tab = tab),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 15),
            child: Center(
              child: Text(
                tab == null ? tr('All') : tr(tab),
                style: _sans(
                  12.5,
                  color: selected ? c.onAccent : c.ink,
                  weight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// "THE" spaced over a large "Pulse", its end in the accent, a line on
  /// what the page is, and a compact "60s Brief" button to the daily digest.
  Widget _title() {
    final name = _page.highlight ?? '';
    final cut = name.length > 2 ? name.length - 2 : 0;
    return Padding(
      padding: const EdgeInsets.only(left: 18, right: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.topLeft,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    (_page.title ?? '').toUpperCase(),
                    style: _sans(
                      10,
                      color: c.ink,
                      weight: FontWeight.w600,
                    ).copyWith(letterSpacing: 6, height: 1),
                  ),
                  Text.rich(
                    TextSpan(
                      text: name.substring(0, cut),
                      children: [
                        TextSpan(
                          text: name.substring(cut),
                          style: TextStyle(color: c.accent),
                        ),
                      ],
                    ),
                    style: _serif(44).copyWith(color: c.ink, height: 1.05),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_page.subtitle != null)
                        Container(width: 23, height: 3, color: c.accent),
                      const SizedBox(width: 8),
                      Text(
                        _page.subtitle ?? '',
                        style: _sans(10.5, color: c.inkSoft),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          Material(
            color: c.accent.withValues(alpha: _dark ? 0.16 : 0.12),
            shape: StadiumBorder(
              side: BorderSide(color: c.accent.withValues(alpha: 0.45)),
            ),
            child: InkWell(
              customBorder: const StadiumBorder(),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => PulseBriefPage(
                    initialEvents: _events.isEmpty ? null : _events,
                  ),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 7,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.bolt_rounded, size: 14, color: c.accent),
                    const SizedBox(width: 4),
                    Text(
                      tr('60s Brief'),
                      style: _sans(
                        11.5,
                        color: c.accent,
                        weight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  static const _gold = Color(0xFFF2B431), _cyan = Color(0xFF22C3DD);

  /// The cards are navy by night and a soft blue-grey by day, where white
  /// glared off the pale page; their words take the opposite.
  bool get _dark => Theme.of(context).brightness == Brightness.dark;
  static const _day = Color(0xFFD5E2EA);
  Color get _ground => _dark ? const Color(0xFF082630) : _day;
  Color get _maroon =>
      _dark ? const Color(0xFF45101A) : const Color(0xFFE6D5D9);
  Color get _ink => _dark ? Colors.white : c.ink;
  Color get _inkSoft => _dark ? Colors.white70 : c.inkSoft;

  /// A bordered card: its picture, a shade for the words, and the words.
  Widget _card({
    required VoidCallback onTap,
    required List<Widget> layers,
    required Widget child,
    Color? ground,
    EdgeInsets padding = const EdgeInsets.fromLTRB(16, 10, 10, 10),
  }) => Container(
    clipBehavior: Clip.antiAlias,
    foregroundDecoration: BoxDecoration(
      borderRadius: BorderRadius.circular(16),
      border: Border.all(
        color: _dark
            ? Colors.white.withValues(alpha: 0.14)
            : const Color(0x2E0B2A3A),
      ),
    ),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(16),
      color: ground ?? _ground,
      boxShadow: _dark
          ? null
          : const [
              BoxShadow(
                color: Color(0x140B2A3A),
                blurRadius: 8,
                offset: Offset(0, 2),
              ),
            ],
    ),
    child: Stack(
      fit: StackFit.expand,
      children: [
        ...layers,
        Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            child: Padding(padding: padding, child: child),
          ),
        ),
      ],
    ),
  );

  Widget _shade(
    Color color,
    Alignment from,
    Alignment to,
    List<double> stops,
  ) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: from,
        end: to,
        colors: [
          color,
          color.withValues(alpha: 0.75),
          color.withValues(alpha: 0),
        ],
        stops: stops,
      ),
    ),
  );

  /// A card whose picture fills it, the words at its foot. By night they lie on
  /// a shade over the picture; by day they have their own panel under it, so
  /// dark words never sit on a photograph and the photograph stays clear.
  Widget _footed({
    required VoidCallback onTap,
    required Widget picture,
    required List<double> shade,
    required Widget words,
  }) => _dark
      ? _card(
          onTap: onTap,
          layers: [
            picture,
            _shade(_night, Alignment.bottomCenter, Alignment.topCenter, shade),
          ],
          child: words,
        )
      : _card(
          onTap: onTap,
          layers: const [],
          padding: EdgeInsets.zero,
          child: LayoutBuilder(
            builder: (context, room) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: picture),
                ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: room.maxHeight * 0.75),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
                    child: words,
                  ),
                ),
              ],
            ),
          ),
        );

  /// A picture at the card's right, melting into its ground toward the words.
  List<Widget> _atRight(PulseEvent e, Color ground, double share) => [
    Align(
      alignment: Alignment.centerRight,
      child: FractionallySizedBox(
        widthFactor: share,
        heightFactor: 1,
        child: Stack(
          fit: StackFit.expand,
          children: [
            _picture(_image(e)),
            _shade(
              ground,
              Alignment.centerLeft,
              Alignment.centerRight,
              _dark ? const [0, 0.18, 0.6] : const [0, 0.02, 0.26],
            ),
          ],
        ),
      ),
    ),
  ];

  /// The name broken where the design breaks it.
  static String _name(PulseEvent e) {
    final title = e.title;
    if (title.contains(' Assembly')) {
      return title.replaceFirst(' Assembly', '\nAssembly');
    }
    final twoWords = title.split(' ').length == 2;
    return twoWords || title.startsWith('Parliament ')
        ? title.replaceFirst(' ', '\n')
        : title;
  }

  Widget _heading(PulseEvent e, double size, {int lines = 3}) => Text(
    _name(e),
    maxLines: lines,
    overflow: TextOverflow.ellipsis,
    style: _serif(size).copyWith(color: _ink, height: 1.12),
  );

  /// The calendar line: when, and the seats. Nothing where neither is known.
  Widget _facts(PulseEvent e, {String? when}) {
    final facts = [
      if (e.status == 'Ended') tr('Ended'),
      if ((when ?? e.when).isNotEmpty)
        e.details['tentative'] == true
            ? trf('Tentative {dates}', {'dates': e.when})
            : when ?? e.when,
      if (e.seats != null) trf('{n} Seats', {'n': '${e.seats}'}),
    ];
    if (facts.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        children: [
          Icon(Icons.calendar_today_outlined, size: 12, color: _inkSoft),
          const SizedBox(width: 6),
          // Set smaller on a narrow card, never cut: "117 Seats" must read.
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                facts.join('   •   '),
                maxLines: 1,
                style: _sans(10.5, color: _ink),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// "● UPCOMING" in gold, or "● ONGOING" in red.
  Widget _pill(PulseEvent e) {
    final (state, live) = _state(e);
    // By day each is a shade deeper, to be read on a pale pill.
    final color = live
        ? const Color(0xFFE5232E)
        : state == 'Ended'
        ? (_dark ? Colors.white54 : c.inkSoft)
        : (_dark ? _gold : const Color(0xFF8A5A00));
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: Color.lerp(_dark ? _night : _day, color, 0.2),
        border: Border.all(color: color.withValues(alpha: 0.7)),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Text(
            tr(state).toUpperCase(),
            style: _sans(
              9,
              color: live && _dark ? Colors.white : color,
              weight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  /// Words kept whole: shrunk together where the card is short. Set at least
  /// [least] wide and scaled into anything narrower, so no word is broken;
  /// [hug] makes them only as tall as they are.
  Widget _words(
    Alignment at,
    double share,
    List<Widget> children, {
    double least = 0,
    bool hug = false,
  }) => LayoutBuilder(
    builder: (context, room) => Align(
      alignment: at,
      heightFactor: hug ? 1 : null,
      child: SizedBox(
        width: room.maxWidth * share,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: at,
          child: SizedBox(
            width: math.max(room.maxWidth * share, least),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: children,
            ),
          ),
        ),
      ),
    ),
  );

  /// The event's days, or "Starts Soon" in the month before them.
  String? _soonOr(PulseEvent e) {
    final begins = e.start;
    if (begins == null) return null;
    final days = begins.difference(DateUtils.dateOnly(DateTime.now())).inDays;
    return days > 0 && days <= 30 ? tr('Starts Soon') : null;
  }

  /// Subtle domain-tinted ground for cards so each Pulse type has clear visual
  /// character without overpowering its headline.
  Color _domainGround(PulseEvent e) {
    if (e.type == 'UnionBudget') return _maroon;
    if (!_dark) return _day;
    return switch (e.type) {
      'Conflict' => const Color(0xFF2C1018),
      'Festival' => const Color(0xFF2D190C),
      'Sports' => const Color(0xFF0E292A),
      _ => _ground,
    };
  }

  /// The event in focus, over the full width.
  Widget _feature() {
    final e = _lead!;
    final theme = PulseTheme.of(context, e);
    final ground = _domainGround(e);
    return _card(
      onTap: () => _open(e),
      ground: ground,
      layers: _atRight(e, ground, _dark ? 0.7 : 0.4),
      child: _words(
        Alignment.centerLeft,
        _dark ? 0.66 : 0.58,
        least: _dark ? 0 : 200,
        [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _pill(e),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  theme.kicker,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _sans(
                    9,
                    color: theme.accent,
                    weight: FontWeight.w800,
                  ).copyWith(letterSpacing: 0.7),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _heading(e, 23, lines: 2),
          if ((e.tagline ?? '').isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              e.tagline!,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: _sans(11, color: _dark ? _inkSoft : _ink),
            ),
          ],
          _facts(e, when: _soonOr(e)),
        ],
      ),
    );
  }

  /// The tall card: a portrait picture, the words at its foot.
  Widget _tall(PulseEvent e) => _footed(
    onTap: () => _open(e),
    picture: _picture(_image(e), alignment: const Alignment(0, -0.6)),
    shade: const [0, 0.3, 0.6],
    words: _words(
      Alignment.bottomLeft,
      1,
      least: _dark ? 0 : 150,
      hug: !_dark,
      [_pill(e), const SizedBox(height: 8), _heading(e, 24), _facts(e)],
    ),
  );

  /// Words at the left, the picture at the right; tinted by domain.
  Widget _sideCard(PulseEvent e, {int? accent}) {
    final ground = _domainGround(e);
    final narrow = accent == null;
    final bar = narrow
        ? null
        : (e.type == null
              ? (accent.isEven ? _gold : _cyan)
              : PulseTheme.of(context, e).accent);
    return _card(
      onTap: () => _open(e),
      ground: ground,
      layers: _atRight(e, ground, _dark ? 0.64 : (narrow ? 0.3 : 0.42)),
      child: _barred(
        bar,
        _words(
          Alignment.centerLeft,
          _dark ? (narrow ? 0.7 : 0.62) : (narrow ? 0.68 : 0.55),
          least: _dark ? 0 : (narrow ? 125 : 180),
          [_heading(e, narrow ? 19 : 17), _facts(e)],
        ),
      ),
    );
  }

  /// A picture with the words at its foot, beside a domain-coloured bar.
  Widget _footCard(PulseEvent e, int accent) {
    final bar = e.type == null
        ? (accent.isEven ? _gold : _cyan)
        : PulseTheme.of(context, e).accent;
    final words = _barred(
      bar,
      _words(Alignment.bottomLeft, 1, hug: !_dark, [
        _heading(e, 15.5),
        _facts(e),
      ]),
    );
    return _footed(
      onTap: () => _open(e),
      picture: _picture(_image(e), alignment: const Alignment(0, -0.4)),
      shade: const [0, 0.4, 0.75],
      words: _dark
          ? Align(alignment: Alignment.bottomLeft, child: words)
          : words,
    );
  }

  /// The thin coloured bar beside an election's name.
  Widget _barred(Color? color, Widget child) => color == null
      ? child
      : LayoutBuilder(
          builder: (context, room) => Stack(
            alignment: Alignment.bottomLeft,
            children: [
              Padding(padding: const EdgeInsets.only(left: 11), child: child),
              Positioned(
                left: 0,
                bottom: 14,
                height: math.min(34, room.maxHeight),
                width: 3,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            ],
          ),
        );

  /// Where the event stands today.
  (String, bool) _state(PulseEvent e) {
    final today = DateUtils.dateOnly(DateTime.now());
    final begins = e.start;
    final live =
        e.status == 'Ongoing' ||
        (begins != null &&
            !today.isBefore(begins) &&
            !today.isAfter(e.end ?? begins));
    if (e.status == 'Ended') return ('Ended', false);
    return (live ? 'Ongoing' : 'Upcoming', live);
  }

  Widget _arrow({Color? color}) => Container(
    width: 36,
    height: 36,
    decoration: BoxDecoration(shape: BoxShape.circle, color: color),
    child: Icon(Icons.arrow_forward_rounded, size: 20, color: c.ink),
  );

  /// The banner to all the year's major events.
  Widget _ahead() => Container(
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(22),
      color: _dark ? c.surface : _day,
      border: Border.all(color: c.border),
    ),
    child: Stack(
      fit: StackFit.expand,
      children: [
        Positioned(
          left: 0,
          top: 0,
          bottom: 0,
          width: MediaQuery.sizeOf(context).width * 0.4,
          child: ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (r) => const LinearGradient(
              colors: [Colors.white, Colors.white, Colors.transparent],
              stops: [0, 0.4, 1],
            ).createShader(r),
            child: _picture(_page.majorEvents.image),
          ),
        ),
        Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const MajorEventsPage()),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(0, 12, 14, 12),
              child: Row(
                children: [
                  const Spacer(flex: 5),
                  Expanded(
                    flex: 5,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.public, size: 15, color: c.ink),
                              const SizedBox(width: 5),
                              Text(
                                _page.majorEvents.tag ?? '',
                                style: _sans(12.5, weight: FontWeight.w700),
                              ),
                            ],
                          ),
                          Text(_page.majorEvents.title!, style: _serif(25)),
                          Text(
                            _page.majorEvents.subtitle ?? '',
                            style: _sans(11.5, color: c.inkSoft),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _arrow(color: c.border),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );

  /// The manifestos, and the government's schemes.
  Widget _pair(double w) {
    final manifestos = _page.manifestos, schemes = _page.schemes;
    final left = manifestos.title == null
        ? null
        : _link(
            manifestos.image,
            manifestos.title!,
            () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const ManifestosPage(title: 'Party manifestos'),
              ),
            ),
          );
    final right = schemes.title == null
        ? null
        : _link(schemes.image, schemes.title!, widget.onSoon);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: _gap,
      children: [
        if (left != null && right != null)
          SizedBox(width: w * 0.331, child: left)
        else if (left != null)
          Expanded(child: left),
        if (right != null) Expanded(child: right),
      ],
    );
  }

  Widget _link(String? image, String title, VoidCallback onTap) => _footed(
    onTap: onTap,
    picture: _picture(image),
    shade: const [0, 0.35, 0.65],
    words: _words(Alignment.bottomLeft, 1, hug: !_dark, [
      Text(
        title,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: _serif(17).copyWith(color: _ink),
      ),
    ]),
  );
}

/// A light sweeping across the place of something still loading.
class _Shimmer extends StatefulWidget {
  const _Shimmer();

  @override
  State<_Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<_Shimmer>
    with SingleTickerProviderStateMixin {
  late final _sweep = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  )..repeat();

  @override
  void dispose() {
    _sweep.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = civicColors(context);
    // Well apart from each other: most cards lay a dark shade over their
    // picture, and two near-alike tones vanished under it.
    final base = Color.lerp(c.surface, c.ink, 0.1)!;
    final light = Color.lerp(c.surface, c.ink, 0.35)!;
    return AnimatedBuilder(
      animation: _sweep,
      builder: (_, _) => DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment(-3 + 4 * _sweep.value, -0.3),
            end: Alignment(-1 + 4 * _sweep.value, 0.3),
            colors: [base, light, base],
          ),
        ),
      ),
    );
  }
}

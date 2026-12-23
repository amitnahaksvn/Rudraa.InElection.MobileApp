import 'pulse_photo.dart';
import '../../../core/widgets/app_back_button.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/script_fonts.dart';
import '../../../core/widgets/civic_widgets.dart';
import '../../../core/widgets/destination_art.dart';
import '../../../core/widgets/loading_photo.dart';
import '../../../core/network/api_client.dart';
import '../../news/data/repositories/news_repository.dart';
import '../../news/domain/entities/news_article.dart';
import '../../news/presentation/pages/story_pager_page.dart';
import '../../news/presentation/widgets/follow_story_button.dart';
import '../../news/presentation/widgets/story_timeline_sheet.dart';
import '../../parties/presentation/pages/party_list_page.dart';
import '../data/election_outlook.dart';
import '../data/election_parties.dart';
import '../data/election_template.dart';
import '../data/pulse_event.dart';
import 'election_outlook_pages.dart';
import 'election_results_page.dart';
import 'pulse_parts.dart';
import 'seat_views.dart';
import 'pulse_embed.dart';

TextStyle _sans(
  double size, {
  required Color color,
  FontWeight weight = FontWeight.w500,
  double height = 1.3,
}) => GoogleFonts.inter(
  color: color,
  fontSize: size,
  fontWeight: weight,
  height: height,
);

/// A rounded, outlined surface, tappable when [onTap] is given.
Widget _card(AppColorScheme c, {required Widget child, VoidCallback? onTap}) =>
    Material(
      color: c.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: c.border, width: 1.5),
      ),
      child: onTap == null ? child : InkWell(onTap: onTap, child: child),
    );

/// A way further in, drawn as the Elections tab draws its tiles: an edge and a
/// light in its own colours, with its icon faint in the corner.
Widget _tile(
  AppColorScheme c, {
  required List<Color> tint,
  required IconData icon,
  required VoidCallback onTap,
  required Widget child,
}) => Container(
  decoration: BoxDecoration(
    borderRadius: BorderRadius.circular(32),
    gradient: LinearGradient(
      begin: Alignment.topRight,
      end: Alignment.bottomLeft,
      colors: [tint.last.withValues(alpha: 0.85), c.border, c.border],
    ),
  ),
  padding: const EdgeInsets.all(2.4),
  child: Material(
    color: c.surface,
    borderRadius: BorderRadius.circular(29.6),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Stack(
        fit: StackFit.expand,
        children: [
          CardGlow(tint.last),
          CardWatermark(icon: icon, color: tint.last, size: 150),
          child,
        ],
      ),
    ),
  ),
);

/// The one template for every state's election, in light and dark. It is laid
/// out on a fixed width and fills the screen without scrolling: spare height
/// goes to the stories, and a short screen shrinks the whole page together.
///
/// All it says of the election is the server's: a figure it does not have shows
/// as a dash.
class StateElectionPage extends StatefulWidget {
  final PulseEvent event;

  const StateElectionPage({super.key, required this.event});

  @override
  State<StateElectionPage> createState() => _StateElectionPageState();
}

class _StateElectionPageState extends State<StateElectionPage> {
  PulseEvent get event => widget.event;

  /// How much the page's grid is shrunk on this screen.
  double _canvas = 1;

  /// How the page words itself: the election file's `template`, or the app's
  /// usual wording until it arrives or where it has none.
  ElectionTemplate _t = const ElectionTemplate();

  /// Set once the election file has arrived with none of these, so that no
  /// tile leads to an empty page.
  bool _noManifestos = false, _noPolls = false;

  /// Whether the election file is still on its way. Until it arrives the two
  /// tiles are not drawn, so one never shows and then goes.
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _loadTemplate();
  }

  Future<void> _loadTemplate() async {
    final url = event.election.resultsUrl;
    if (url == null) return;
    _loading = true;
    try {
      final outlook = await ElectionOutlook.load(url);
      if (!mounted) return;
      setState(() {
        _loading = false;
        _t = outlook.template;
        _noManifestos = outlook.manifestos.isEmpty;
        _noPolls = outlook.before.isEmpty && outlook.after.isEmpty;
      });
    } catch (_) {
      // The usual wording stands.
      if (mounted) setState(() => _loading = false);
    }
  }

  /// The state's short name, for titles.
  String get _state =>
      _t.stateName ??
      event.election.stateName ??
      event.title.replaceFirst(' Assembly Election', '');

  static const _icons = {
    'map': Icons.map_outlined,
    'flag': Icons.flag_outlined,
    'chart': Icons.bar_chart_rounded,
    'manifesto': Icons.description_rounded,
    'poll': Icons.poll_rounded,
    'vote': Icons.how_to_vote_outlined,
    'people': Icons.groups_outlined,
    'city': Icons.location_city_outlined,
    'trophy': Icons.emoji_events_outlined,
    'timeline': Icons.timeline_rounded,
    'news': Icons.newspaper_rounded,
    'gavel': Icons.gavel_rounded,
    'globe': Icons.public_rounded,
  };

  IconData _icon(String tile, IconData fallback) =>
      _icons[_t.icon(tile)] ?? fallback;

  List<Color> _tint(String tile, List<Color> fallback) =>
      switch (_t.colors(tile)) {
        [final a, final b] => [Color(a), Color(b)],
        _ => fallback,
      };

  String _word(String tile, String field, String fallback) =>
      tr(_t.text('tiles.$tile.$field', fallback));

  /// The layout's width, and the least height all of it needs.
  static const double _width = 853;
  static const double _height = 1440;

  /// The side margin of every section, and the space between two of them.
  static const double _margin = 32, _gap = 26;

  /// The whole story, as an article, for its timeline and for following it.
  NewsArticle get _article => pulseArticle(event);

  void _openParties(BuildContext context) {
    final parties = ElectionParties(
      event.election.partyCodes,
      resultsUrl: event.election.resultsUrl,
    );
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            PartyListPage(repository: parties, history: parties.history),
      ),
    );
  }

  void _openSeats(BuildContext context) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => SeatsPage(
        title: _t.pageTitle('seats', _state, '{state} seats'),
        resultsUrl: event.election.resultsUrl,
      ),
    ),
  );

  void _openResults(BuildContext context) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ElectionResultsPage(
        title: _t.pageTitle('results', _state, '{state} results'),
        url: event.election.resultsUrl,
      ),
    ),
  );

  void _openOutlook(BuildContext context, {required bool polls}) {
    final url = event.election.resultsUrl;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => polls
            ? PollsPage(
                title: _t.pageTitle('polls', _state, '{state} Polls'),
                url: url,
                photo: event.imageUrl,
                expected: event.election.expectedLabel,
                fallback: event.fallbackImage,
                article: _article,
              )
            : ManifestosPage(
                title: _t.pageTitle('manifestos', _state, '{state} manifestos'),
                url: url,
                photo: event.imageUrl,
                expected: event.election.expectedLabel,
                fallback: event.fallbackImage,
              ),
      ),
    );
  }

  /// The story so far, in the pop-up sheet: every development of the event.
  void _story(BuildContext context) => showStoryTimeline(context, _article);

  @override
  Widget build(BuildContext context) {
    final c = civicColors(context);
    final inset = MediaQuery.viewPaddingOf(context).top;
    // The photograph runs under the status bar, so its icons stay light.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: c.bg,
        body: Padding(
          // Clear of the menu's raised middle button.
          padding: const EdgeInsets.only(bottom: 22),
          child: LayoutBuilder(
            builder: (context, room) {
              final scale = math.min(
                room.maxWidth / _width,
                (room.maxHeight - inset) / _height,
              );
              _canvas = scale;
              return FittedBox(
                child: SizedBox(
                  width: room.maxWidth / scale,
                  height: room.maxHeight / scale,
                  // The layout fixes every size, so text size is not applied
                  // twice.
                  child: MediaQuery.withNoTextScaling(
                    child: Material(
                      type: MaterialType.transparency,
                      child: _page(context, c, inset / scale),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  /// The screen split into the pages the record names; null with none.
  Widget? _paged(BuildContext context, AppColorScheme c, double inset) {
    final pages = [
      for (final names in event.pages) ?_sidePage(context, c, names),
    ];
    if (pages.isEmpty) return null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Taller than on one page, to show more of the picture.
        _hero(context, c, inset, height: 440),
        const SizedBox(height: _gap),
        Expanded(
          child: PulsePages(pages, on: c.accent, off: c.inkFaint),
        ),
      ],
    );
  }

  /// One page with the sections it names: `explore`, `stories` and
  /// `milestones`. Null where none of them has anything to show.
  Widget? _sidePage(
    BuildContext context,
    AppColorScheme c,
    List<String> names,
  ) {
    final milestones =
        !_t.hidden('sections.milestones') &&
        event.election.milestones.isNotEmpty;
    final sections = <Widget>[
      for (final name in names)
        ...switch (name) {
          'explore' => [
            if (!_t.hidden('sections.explore')) ...[
              _heading(c, tr(_t.text('sections.explore.title', 'Explore'))),
              _explore(context, c),
              const SizedBox(height: 16),
            ],
            _outlook(context, c),
            const SizedBox(height: _gap),
          ],
          'stories' => [
            if (!_t.hidden('sections.keyStories')) ...[
              _heading(
                c,
                tr(_t.text('sections.keyStories.title', 'Key Stories')),
                link: tr(_t.text('sections.keyStories.link', 'See all')),
                onLink: () => _story(context),
              ),
              _KeyStories(
                key: ValueKey(_t.keyImpacts.join(',')),
                incidentId: event.incidentId,
                impacts: _t.keyImpacts,
                // Inside the feed a long list would hold the reader here.
                down: PulseEmbed.of(context) ? 3 : 10,
              ),
              const SizedBox(height: _gap),
            ],
          ],
          'milestones' => [
            if (milestones) ...[
              _heading(
                c,
                tr(_t.text('sections.milestones.title', 'Milestones')),
              ),
              _milestoneList(c),
              const SizedBox(height: _gap),
            ],
          ],
          _ => const <Widget>[],
        },
    ];
    if (sections.isEmpty) return null;
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: sections,
      ),
    );
  }

  Widget _page(BuildContext context, AppColorScheme c, double inset) {
    final paged = _paged(context, c, inset);
    if (paged != null) return paged;
    final keyStories = !_t.hidden('sections.keyStories');
    final explore = !_t.hidden('sections.explore');
    final milestones = !_t.hidden('sections.milestones');
    final impacts = _t.keyImpacts;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _hero(context, c, inset),
        const SizedBox(height: _gap),
        if (keyStories) ...[
          _heading(
            c,
            tr(_t.text('sections.keyStories.title', 'Key Stories')),
            link: tr(_t.text('sections.keyStories.link', 'See all')),
            onLink: () => _story(context),
          ),
          Expanded(
            child: _KeyStories(
              key: ValueKey(impacts.join(',')),
              incidentId: event.incidentId,
              impacts: impacts,
            ),
          ),
          const SizedBox(height: _gap),
        ] else
          const Spacer(),
        if (explore) ...[
          _heading(c, tr(_t.text('sections.explore.title', 'Explore'))),
          _explore(context, c),
          const SizedBox(height: 16),
        ],
        _outlook(context, c),
        if (milestones) ...[
          const SizedBox(height: _gap),
          _heading(
            c,
            tr(_t.text('sections.milestones.title', 'Milestones')),
            // No link unless the data words one.
            link: tr(_t.text('sections.milestones.link', '')),
            onLink: () => _story(context),
          ),
          if (event.election.milestones.isNotEmpty) _milestones(c),
        ],
      ],
    );
  }

  /// The photograph across the whole width, with the state's name over its
  /// foot. It is darkened in both themes, so what lies on it is always white.
  Widget _hero(
    BuildContext context,
    AppColorScheme c,
    double inset, {
    double height = 330,
  }) {
    Widget fallback(BuildContext _) =>
        Image.asset(event.fallbackImage, fit: BoxFit.cover);
    // "Goa" over "Assembly Election 2027", so a long name never breaks badly.
    final given = _t.stateName ?? event.election.stateName;
    final at = given != null && event.name.startsWith(given)
        ? given.length
        : event.name.indexOf(' Assembly Election');
    final name = at < 0 ? event.name : event.name.substring(0, at);
    final kind = at < 0 ? null : event.name.substring(at).trim();
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(36)),
      child: SizedBox(
        height: height + inset,
        child: Stack(
          fit: StackFit.expand,
          children: [
            event.imageUrl == null
                ? fallback(context)
                : PulsePhoto(
                    imageUrl: event.imageUrl!,
                    fit: BoxFit.cover,
                    placeholder: (_, _) => PhotoLoading(ground: c.surface2),
                    errorWidget: (context, _, _) => fallback(context),
                  ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0x99000F18),
                    Color(0x00000F18),
                    Color(0x00000F18),
                    Color(0xE6000F18),
                  ],
                  stops: [0, 0.35, 0.45, 1],
                ),
              ),
            ),
            Positioned(
              left: _margin,
              right: _margin,
              top: inset + 8,
              child: Row(
                children: [
                  if (!PulseEmbed.of(context))
                    AppBackButton(onPhoto: true, scale: _canvas),
                  const Spacer(),
                  _onPhoto(
                    FittedBox(
                      child: Theme(
                        data: ThemeData(brightness: Brightness.dark),
                        child: FollowStoryButton(article: _article),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  _onPhoto(
                    // Its own context, so the sheet knows where the button is.
                    Builder(
                      builder: (context) => IconButton(
                        tooltip: tr(tr('Share')),
                        onPressed: () => sharePulse(context, [
                          event.name,
                          event.election.expectedLabel,
                        ], incidentId: event.incidentId),
                        icon: const Icon(
                          Icons.ios_share_rounded,
                          size: 42,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              left: _margin,
              right: _margin,
              bottom: 22,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xCC061C2C),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: c.highlight.withValues(alpha: 0.75),
                            width: 1.5,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                color: event.status == 'Ongoing'
                                    ? const Color(0xFFEF4444)
                                    : c.highlight,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              [
                                tr(
                                  event.status.isEmpty
                                      ? 'Upcoming'
                                      : event.status,
                                ).toUpperCase(),
                                if (event.seats != null)
                                  trf('{n} for a majority', {
                                    'n': '${event.seats! ~/ 2 + 1}',
                                  }).toUpperCase(),
                              ].join('  ·  '),
                              style: _sans(
                                18,
                                color: Colors.white,
                                weight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      name,
                      maxLines: 1,
                      style: GoogleFonts.lora(
                        color: Colors.white,
                        fontSize: 64,
                        fontWeight: FontWeight.w700,
                        height: 1.15,
                        shadows: const [
                          Shadow(color: Color(0x99000000), blurRadius: 18),
                        ],
                      ),
                    ),
                  ),
                  Text(
                    [
                      ?kind,
                      // Only an announced date: the estimate is left to the
                      // milestones.
                      if (event.start != null) event.when,
                      if (event.election.voters case final voters?)
                        trf('{voters} voters', {'voters': voters}),
                    ].join('  ·  '),
                    style: _sans(
                      26,
                      color: Colors.white,
                      weight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// A dark disc that keeps a button readable on any photograph.
  Widget _onPhoto(Widget child) => Container(
    width: 90,
    height: 90,
    decoration: const BoxDecoration(
      shape: BoxShape.circle,
      color: Color(0x8C000F18),
    ),
    child: child,
  );

  Widget _heading(
    AppColorScheme c,
    String text, {
    String? link,
    VoidCallback? onLink,
  }) => SizedBox(
    height: 56,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: _margin),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 6,
            height: 34,
            margin: const EdgeInsets.only(right: 14),
            decoration: BoxDecoration(
              color: c.accent,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          Expanded(
            child: Text(
              text,
              style: _sans(32, color: c.ink, weight: FontWeight.w800),
            ),
          ),
          if (link != null && link.isNotEmpty)
            InkWell(
              onTap: onLink,
              borderRadius: BorderRadius.circular(20),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      link,
                      style: _sans(
                        24,
                        color: c.accent,
                        weight: FontWeight.w700,
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      color: c.accent,
                      size: 30,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    ),
  );

  /// The three ways further in, each headed by its own figure.
  Widget _explore(BuildContext context, AppColorScheme c) {
    final election = event.election;
    final parties = election.partyCodes.length;
    final year = '${election.lastResultYear ?? tr('the last election')}';
    final tiles = [
      if (!_t.hidden('tiles.seats'))
        (
          _icon('seats', Icons.map_outlined),
          '${event.seats ?? '—'}',
          _word('seats', 'caption', 'Seats'),
          _word('seats', 'title', 'Constituencies'),
          _tint('seats', const [Color(0xFF3B82F6), Color(0xFF8B5CF6)]),
          () => _openSeats(context),
        ),
      if (!_t.hidden('tiles.parties'))
        (
          _icon('parties', Icons.flag_outlined),
          parties == 0 ? '—' : '$parties',
          _word('parties', 'caption', 'In the contest'),
          _word('parties', 'title', 'Parties'),
          _tint('parties', const [Color(0xFFEC4899), Color(0xFFF97316)]),
          () => _openParties(context),
        ),
      if (!_t.hidden('tiles.results'))
        (
          _icon('results', Icons.bar_chart_rounded),
          election.lastResult ?? '—',
          _word(
            'results',
            'caption',
            'Won in {year}',
          ).replaceAll('{year}', year),
          _word('results', 'title', 'Past Results'),
          _tint('results', const [Color(0xFF14B8A6), Color(0xFF22C55E)]),
          () => _openResults(context),
        ),
    ];
    if (tiles.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: _margin),
      child: SizedBox(
        height: 232,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 16,
          children: [
            for (final (icon, figure, caption, title, tint, open) in tiles)
              Expanded(
                child: _tile(
                  c,
                  tint: tint,
                  icon: icon,
                  onTap: open,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 18, 14, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        IconBadge(icon: icon, tint: tint, size: 68),
                        const Spacer(),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            figure,
                            style: _sans(
                              40,
                              color: c.ink,
                              weight: FontWeight.w800,
                              height: 1.15,
                            ),
                          ),
                        ),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            caption,
                            style: _sans(21, color: c.inkSoft),
                          ),
                        ),
                        const SizedBox(height: 10),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Row(
                            children: [
                              Text(
                                title,
                                style: _sans(
                                  23,
                                  color: c.accent,
                                  weight: FontWeight.w700,
                                ),
                              ),
                              Icon(
                                Icons.chevron_right,
                                size: 28,
                                color: c.accent,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// What is promised and what is forecast for the coming vote.
  Widget _outlook(BuildContext context, AppColorScheme c) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: _margin),
    child: SizedBox(
      height: 108,
      child: _loading
          ? null
          : Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 16,
              children: [
                for (final (icon, title, detail, polls, tint) in [
                  if (!_noManifestos && !_t.hidden('tiles.manifestos'))
                    (
                      _icon('manifestos', Icons.description_rounded),
                      _word('manifestos', 'title', 'Manifestos'),
                      _word('manifestos', 'detail', 'Party promises'),
                      false,
                      _tint('manifestos', const [
                        Color(0xFF8B5CF6),
                        Color(0xFFEC4899),
                      ]),
                    ),
                  if (!_noPolls && !_t.hidden('tiles.polls'))
                    (
                      _icon('polls', Icons.poll_rounded),
                      _word('polls', 'title', 'Polls'),
                      _word('polls', 'detail', 'Opinion and exit'),
                      true,
                      _tint('polls', const [
                        Color(0xFFF59E0B),
                        Color(0xFFF97316),
                      ]),
                    ),
                ])
                  Expanded(
                    child: _tile(
                      c,
                      tint: tint,
                      icon: icon,
                      onTap: () => _openOutlook(context, polls: polls),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Row(
                          children: [
                            IconBadge(icon: icon, tint: tint, size: 62),
                            const SizedBox(width: 18),
                            Expanded(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      title,
                                      style: _sans(
                                        26,
                                        color: c.ink,
                                        weight: FontWeight.w700,
                                      ),
                                    ),
                                    Text(
                                      detail,
                                      style: _sans(21, color: c.inkSoft),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            Icon(
                              Icons.chevron_right,
                              size: 30,
                              color: c.inkFaint,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
    ),
  );

  Widget _milestones(AppColorScheme c) {
    final steps = event.election.milestones;
    // The step the election is heading to: the first not yet done.
    final next = steps.indexWhere((m) => !m.done);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: _margin - 8),
      child: SizedBox(
        height: 160,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (i, step) in steps.indexed)
              Expanded(
                child: Column(
                  children: [
                    // The line runs from the first dot to the last.
                    Row(
                      children: [
                        Expanded(
                          child: Container(
                            height: 3,
                            color: i == 0
                                ? null
                                : (next == -1 || i <= next
                                      ? c.accent
                                      : c.border),
                          ),
                        ),
                        _stepDot(c, step, next: i == next),
                        Expanded(
                          child: Container(
                            height: 3,
                            color: i == steps.length - 1
                                ? null
                                : (next == -1 || i < next
                                      ? c.accent
                                      : c.border),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Column(
                        children: [
                          SizedBox(
                            height: 52,
                            child: Text(
                              step.name,
                              maxLines: 2,
                              textAlign: TextAlign.center,
                              style: _sans(
                                21,
                                color: i == next ? c.accent : c.ink,
                                weight: FontWeight.w700,
                                height: 1.15,
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            step.date,
                            maxLines: 2,
                            textAlign: TextAlign.center,
                            style: _sans(20, color: c.inkSoft, height: 1.2),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// A step's dot: ticked once done, glowing while it is the one ahead.
  Widget _stepDot(
    AppColorScheme c,
    ({String name, String date, bool done}) step, {
    required bool next,
  }) => Container(
    width: 30,
    height: 30,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: step.done ? c.accent : c.surface,
      border: Border.all(
        color: step.done || next ? c.accent : c.inkFaint,
        width: 2.5,
      ),
      boxShadow: next
          ? [
              BoxShadow(
                color: c.accent.withValues(alpha: 0.45),
                blurRadius: 14,
                spreadRadius: 3,
              ),
            ]
          : null,
    ),
    child: step.done ? Icon(Icons.check, size: 20, color: c.onAccent) : null,
  );

  /// The milestones down the page, for a screen split into pages.
  Widget _milestoneList(AppColorScheme c) {
    final steps = event.election.milestones;
    final next = steps.indexWhere((m) => !m.done);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: _margin),
      child: Column(
        children: [
          for (final (i, step) in steps.indexed)
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Column(
                    children: [
                      const SizedBox(height: 4),
                      _stepDot(c, step, next: i == next),
                      if (i < steps.length - 1)
                        Expanded(
                          child: Container(
                            width: 3,
                            color: next == -1 || i < next ? c.accent : c.border,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(width: 24),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 44),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            step.name,
                            style: _sans(
                              30,
                              color: i == next ? c.accent : c.ink,
                              weight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(step.date, style: _sans(24, color: c.inkSoft)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// The story's critical developments, newest first.
/// A tap opens the article, with the rest a swipe left or right away.
class _KeyStories extends StatefulWidget {
  final String incidentId;

  /// The impact levels that count as key, where the data names them; else
  /// only the critical ones.
  final Set<String> impacts;

  /// How many to list down the page; 0 for the row of cards across it, which
  /// would take the swipe meant for the next page.
  final int down;

  const _KeyStories({
    super.key,
    required this.incidentId,
    this.impacts = const {},
    this.down = 0,
  });

  @override
  State<_KeyStories> createState() => _KeyStoriesState();
}

class _KeyStoriesState extends State<_KeyStories> {
  late Future<List<NewsArticle>> _stories = _fetch();

  Future<List<NewsArticle>> _fetch() => widget.impacts.isEmpty
      ? PulseEvent.keyStories(widget.incidentId)
      : PulseEvent.fetchKeyStories(
          NewsRepository(client: const ApiClient()),
          widget.incidentId,
          impacts: {for (final i in widget.impacts) ArticleImpact.parse(i)},
        );

  void _retry() => setState(() {
    _stories = _fetch();
  });

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _stories,
    builder: (context, snapshot) {
      final c = civicColors(context);
      if (snapshot.connectionState != ConnectionState.done) {
        return widget.down == 0
            ? const _StorySkeletons()
            : const _StorySkeletons(down: true);
      }
      if (snapshot.hasError) {
        return Center(
          child: TextButton(
            onPressed: _retry,
            child: Text(
              tr('Could not load the stories. Try again'),
              style: _sans(24, color: c.accent),
            ),
          ),
        );
      }
      final stories = snapshot.requireData;
      if (stories.isEmpty) {
        return Center(
          child: Text(
            tr('No key stories yet'),
            style: _sans(24, color: c.inkSoft),
          ),
        );
      }
      if (widget.down > 0) {
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < math.min(widget.down, stories.length); i++)
                _line(context, stories, i),
            ],
          ),
        );
      }
      return ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 32),
        itemCount: stories.length,
        itemBuilder: (context, index) => Padding(
          padding: const EdgeInsets.only(right: 18),
          child: SizedBox(width: 340, child: _story(context, stories, index)),
        ),
      );
    },
  );

  void _openAt(BuildContext context, List<NewsArticle> stories, int index) =>
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => StoryPagerPage(
            events: stories,
            initialIndex: index,
            incidentId: widget.incidentId,
          ),
        ),
      );

  Widget _line(BuildContext context, List<NewsArticle> stories, int index) {
    final c = civicColors(context);
    final story = stories[index];
    final image = story.imageUrl ?? story.thumbnailUrl;
    final blank = ColoredBox(
      color: c.surface2,
      child: Icon(Icons.newspaper_rounded, color: c.inkFaint, size: 44),
    );
    final at = story.displayTime;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: _card(
        c,
        onTap: () => _openAt(context, stories, index),
        child: SizedBox(
          height: 170,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: 230,
                child: image == null
                    ? blank
                    : LoadingPhoto(
                        url: image,
                        previewUrl: story.thumbnailUrl,
                        fit: BoxFit.cover,
                        memCacheWidth: 600,
                        ground: c.surface2,
                        errorBuilder: (_) => blank,
                      ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 10, 16, 10),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        story.title,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: _sans(
                          25,
                          color: c.ink,
                          weight: FontWeight.w700,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        [
                          if (story.source.isNotEmpty) story.source,
                          if (at != null)
                            DateFormat('d MMM').format(at.toLocal()),
                        ].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _sans(20, color: c.inkSoft),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _story(BuildContext context, List<NewsArticle> stories, int index) {
    final c = civicColors(context);
    final story = stories[index];
    final image = story.imageUrl ?? story.thumbnailUrl;
    final blank = ColoredBox(
      color: c.surface2,
      child: Center(
        child: Icon(Icons.newspaper_rounded, color: c.inkFaint, size: 48),
      ),
    );
    final at = story.displayTime;
    return _card(
      c,
      onTap: () => _openAt(context, stories, index),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: image == null
                ? blank
                : LoadingPhoto(
                    url: image,
                    previewUrl: story.thumbnailUrl,
                    fit: BoxFit.cover,
                    memCacheWidth: 800,
                    ground: c.surface2,
                    errorBuilder: (_) => blank,
                  ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  height: 100,
                  child: Text(
                    story.title,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: _sans(
                      25,
                      color: c.ink,
                      weight: FontWeight.w700,
                      height: 1.3,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  [
                    if (story.source.isNotEmpty) story.source,
                    if (at != null) DateFormat('d MMM').format(at.toLocal()),
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _sans(21, color: c.inkSoft),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Empty story cards, with the feed's light passing over them, while the
/// stories load.
class _StorySkeletons extends StatelessWidget {
  final bool down;
  const _StorySkeletons({this.down = false});

  Widget _down(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 32),
    child: Column(
      spacing: 14,
      children: [
        for (var i = 0; i < 3; i++)
          SizedBox(
            height: 170,
            width: double.infinity,
            child: PhotoLoading(ground: civicColors(context).surface2),
          ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => Semantics(
    label: tr('Loading stories'),
    child: down
        ? _down(context)
        : ListView.builder(
            scrollDirection: Axis.horizontal,
            physics: const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 32),
            itemCount: 3,
            itemBuilder: (context, _) => Container(
              width: 340,
              margin: const EdgeInsets.only(right: 18),
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
              ),
              child: PhotoLoading(ground: civicColors(context).surface2),
            ),
          ),
  );
}

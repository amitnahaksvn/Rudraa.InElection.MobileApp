import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../../core/config/feature_flags.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/party_colors.dart';
import '../../../core/theme/script_fonts.dart';
import '../../../core/widgets/app_back_button.dart';
import '../../../core/widgets/loading_photo.dart';
import '../../news/data/repositories/news_repository.dart';
import '../../news/data/story_follows.dart';
import '../../news/domain/entities/news_article.dart';
import '../../news/presentation/pages/story_pager_page.dart';
import '../../news/presentation/widgets/follow_story_button.dart';
import '../../news/presentation/widgets/story_timeline_sheet.dart';
import '../../parties/presentation/pages/party_list_page.dart';
import '../data/election_landscape.dart';
import '../data/election_outlook.dart';
import '../data/election_parties.dart';
import '../data/election_results.dart';
import '../data/election_template.dart';
import '../data/pulse_event.dart';
import 'election_outlook_pages.dart';
import 'election_results_page.dart';
import 'pulse_embed.dart';
import 'pulse_parts.dart' show pulseArticle, sharePulse;
import 'pulse_photo.dart';
import 'seat_views.dart';
import 'voter_readiness_sheet.dart';

// The one template for every state's election: five swipeable pages in the
// dark navy and cyan of the Pulse briefing, the same in light and dark.
//
//   1  Cover: the state over its picture, its figures, the last result.
//   2  Political Landscape: the main parties, the others, the big picture.
//   3  Party Manifestos: each party's promises, and the themes across them.
//   4  Opinion Polls: each agency's forecast, party by party.
//   5  Election Roadmap: the dates, and the key stories.
//
// The figures, promises, polls and dates are the server's. Who the parties are
// to the contest is not on the server yet and stands in [ElectionLandscape].
// Where a party has released nothing, or no agency has polled, the page says
// so and shows what is known instead: nothing is made up.

const _bg = Color(0xFF03101F);
const _card = Color(0xFF071C30);
const _edge = Color(0xFF1B4A66);
const _cyan = Color(0xFF16D9E8);
const _soft = Color(0xFFB9CBD8);
const _faint = Color(0xFF7E97A6);
const _ink = Color(0xFF0B1B3A);

/// The grid the pages are drawn on: this wide, and at least this tall below
/// the status bar. A shorter screen shrinks the whole page together.
const double _wide = 390, _tall = 664;

/// Kept clear at the head for the buttons, and at the foot for the dots.
const double _head = 46, _foot = 34;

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

BoxDecoration _box({double radius = 14}) => BoxDecoration(
  color: _card.withValues(alpha: 0.85),
  borderRadius: BorderRadius.circular(radius),
  border: Border.all(color: _edge),
);

/// The subjects a reader compares parties on, and the words that mark a
/// manifesto's heading as being about one.
final _themes = <(IconData, Color, String, RegExp)>[
  (
    Icons.work_rounded,
    const Color(0xFF3B9BFF),
    'Jobs',
    RegExp('job|youth|employ|industr', caseSensitive: false),
  ),
  (
    Icons.eco_rounded,
    const Color(0xFF6FD64B),
    'Farmers',
    RegExp('farm|agri|dairy', caseSensitive: false),
  ),
  (
    Icons.school_rounded,
    const Color(0xFF35B6F2),
    'Education',
    RegExp('educat|school|student', caseSensitive: false),
  ),
  (
    Icons.monitor_heart_rounded,
    const Color(0xFFF45FD0),
    'Health',
    RegExp('health', caseSensitive: false),
  ),
  (
    Icons.bolt_rounded,
    const Color(0xFFFFB020),
    'Power',
    RegExp('power|electric|energy', caseSensitive: false),
  ),
];

/// A line of the last result.
typedef _Won = ({String party, int seats});

class StateElectionPage extends StatefulWidget {
  final PulseEvent event;

  const StateElectionPage({super.key, required this.event});

  @override
  State<StateElectionPage> createState() => _StateElectionPageState();
}

class _StateElectionPageState extends State<StateElectionPage> {
  final _pages = PageController();
  int _at = 0;

  /// How much the grid is shrunk on this screen.
  double _scale = 1;

  PulseEvent get event => widget.event;
  StateElection get election => event.election;

  /// The election's file; null until it has arrived.
  ElectionOutlook? _outlook;
  bool _loading = true, _failed = false;

  /// The latest past election, where its file could be had.
  ElectionResult? _last;
  Map<String, String> _resultLogos = const {};

  /// The reader's choices; until there is one, the page picks.
  String? _party;
  int _poll = 0;

  Future<List<NewsArticle>>? _stories;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final url = election.resultsUrl;
    if (url == null) {
      _loading = false;
      _stories = _fetchStories();
      return;
    }
    await Future.wait([_loadOutlook(url), _loadResults(url)]);
  }

  Future<void> _loadOutlook(String url) async {
    ElectionOutlook? outlook;
    try {
      outlook = await ElectionOutlook.load(url);
    } catch (_) {
      // Said on the pages that need it, with a way to try again.
    }
    if (!mounted) return;
    setState(() {
      _outlook = outlook;
      _failed = outlook == null;
      _loading = false;
      // Which stories are key is the file's to say.
      _stories ??= _fetchStories();
    });
  }

  Future<void> _loadResults(String url) async {
    try {
      final results = await ElectionResult.load(url);
      if (!mounted || results.isEmpty) return;
      setState(() {
        _last = results.first;
        _resultLogos = {
          for (final r in results.reversed)
            for (final p in r.parties)
              if (p.logoUrl case final logo?) ...{
                partyBrief(p.abbreviation): logo,
                partyBrief(p.name): logo,
              },
        };
      });
    } catch (_) {
      // The page stands without the last result.
    }
  }

  void _retry() {
    setState(() {
      _loading = true;
      _failed = false;
    });
    _load();
  }

  /// The critical stories, and the newest after them where they are few: a
  /// quiet election still has news.
  Future<List<NewsArticle>> _fetchStories() async {
    final impacts = _t.keyImpacts;
    final key = impacts.isEmpty
        ? await PulseEvent.keyStories(event.incidentId)
        : await PulseEvent.fetchKeyStories(
            NewsRepository(client: const ApiClient()),
            event.incidentId,
            impacts: {for (final i in impacts) ArticleImpact.parse(i)},
          );
    if (key.length >= 3) return key;
    try {
      final ids = {for (final a in key) a.id};
      return [
        ...key,
        for (final a in await PulseEvent.news(event.incidentId))
          if (!ids.contains(a.id)) a,
      ];
    } catch (_) {
      if (key.isEmpty) rethrow;
      return key;
    }
  }

  // ------------------------------------------------------------- the record

  ElectionTemplate get _t => _outlook?.template ?? const ElectionTemplate();

  /// The state's short name, for titles.
  String get _state =>
      _t.stateName ??
      election.stateName ??
      event.title.replaceFirst(' Assembly Election', '');

  String get _year =>
      RegExp(r'\d{4}').firstMatch(event.name)?.group(0) ??
      event.expectedDate?.split('-').first ??
      '';

  int? get _house => event.seats ?? _last?.totalSeats;

  int? get _majority => switch (_house) {
    final int seats => seats ~/ 2 + 1,
    null => null,
  };

  static bool _known(String date) =>
      date.trim().isNotEmpty && date.trim().toUpperCase() != 'TBA';

  /// The five assemblies all end in the spring of 2027 and last voted from
  /// February to March; until the commission announces dates, that window is
  /// what is expected.
  bool get _spring2027 =>
      event.start == null && event.expectedDate == '2027-02';

  /// When the vote is: as announced, else as expected.
  String get _polling {
    if (event.start != null) return '${event.when}, ${event.start!.year}';
    final steps = election.milestones;
    if (steps.length > 1 && _known(steps[steps.length - 2].date)) {
      return steps[steps.length - 2].date;
    }
    final month = _spring2027
        ? 'Feb – Mar 2027'
        : election.expectedLabel ?? event.when;
    return month.isEmpty ? '' : trf('{date} (Expected)', {'date': month});
  }

  /// The steps to the result. The last two are the vote and the count, whose
  /// dates are filled in while the record says "TBA".
  List<({String name, String date, bool done})> get _steps {
    final given = election.milestones.isNotEmpty
        ? election.milestones
        : [
            (name: tr('Model Code of Conduct'), date: 'TBA', done: false),
            (name: tr('Notification'), date: 'TBA', done: false),
            (name: tr('Nomination Process'), date: 'TBA', done: false),
            (name: tr('Polling'), date: 'TBA', done: false),
            (name: tr('Results'), date: 'TBA', done: false),
          ];
    return [
      for (final (i, s) in given.indexed)
        (
          name: s.name,
          date: _known(s.date) || given.length != 5
              ? s.date
              : i == 3 && _polling.isNotEmpty
              ? _polling
              : i == 4 && _spring2027
              ? trf('{date} (Expected)', {'date': 'Mar 2027'})
              : tr('TBA'),
          done: s.done,
        ),
    ];
  }

  /// The three that won most last time, and the rest together.
  List<_Won> get _won {
    final last = _last;
    if (last == null) return const [];
    final top = [...last.parties]..sort((a, b) => b.seats.compareTo(a.seats));
    final named = [
      for (final p in top.where((p) => p.seats > 0).take(3))
        (party: partyBrief(p.abbreviation), seats: p.seats),
    ];
    final rest =
        last.totalSeats - named.fold<int>(0, (sum, p) => sum + p.seats);
    return [...named, if (rest > 0) (party: 'Others', seats: rest)];
  }

  Map<String, String> get _logos => {..._resultLogos, ...?_outlook?.partyLogos};

  /// The parties whose marks stand for [party], which may be an alliance.
  List<String> _members(String party) =>
      _outlook?.alliances[party] ??
      switch (party) {
        'INDIA' => const ['Congress'],
        _ when party.contains(' + ') => party.split(' + '),
        _ => [party],
      };

  /// The colour a party is known by: the file's, else the past results', else
  /// one of its own. A navy that would sink into the page is lifted.
  Color _color(String party) {
    if (party == 'Others') return const Color(0xFFA9B4C2);
    final colors = _outlook?.partyColors ?? const {};
    final words = _last?.parties
        .where((p) => partyBrief(p.abbreviation) == party)
        .firstOrNull
        ?.colors;
    final color = switch (colors[party]) {
      final int argb => Color(argb),
      _ => switch (party) {
        'BJP' || 'NDA' => const Color(0xFFFF8C1A),
        'SP' || 'SP + Congress' => const Color(0xFFE8343F),
        'Congress' || 'INDIA' => const Color(0xFF2D7FF9),
        'AAP' => const Color(0xFF0E8A86),
        'BSP' => const Color(0xFF8B5CF6),
        'SAD' => const Color(0xFF1F3A93),
        // Named, as the records' colours for these are those of a rival they
        // stand beside.
        'AD(S)' => const Color(0xFFEC4899),
        'NPP' => const Color(0xFFF2C230),
        'JD(U)' => const Color(0xFF1B9E4B),
        'NPF' => const Color(0xFFE0559A),
        'KPA' => const Color(0xFF35B6F2),
        'MGP' => const Color(0xFFF2C230),
        _ => partyBrandColor(words, fallback: partyFallbackColor(party)),
      },
    };
    final hsl = HSLColor.fromColor(color);
    return hsl.lightness < 0.42 && hsl.hue > 200 && hsl.hue < 260
        ? hsl.withLightness(0.62).toColor()
        : color;
  }

  // ------------------------------------------------------------ ways further

  void _push(WidgetBuilder page) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: page));

  void _openParties() {
    final parties = ElectionParties(
      election.partyCodes,
      resultsUrl: election.resultsUrl,
    );
    _push((_) => PartyListPage(repository: parties, history: parties.history));
  }

  void _openSeats() => _push(
    (_) => SeatsPage(
      title: _t.pageTitle('seats', _state, '{state} seats'),
      resultsUrl: election.resultsUrl,
    ),
  );

  void _openResults() => _push(
    (_) => ElectionResultsPage(
      title: _t.pageTitle('results', _state, '{state} results'),
      url: election.resultsUrl,
    ),
  );

  void _openManifestos() => _push(
    (_) => ManifestosPage(
      title: _t.pageTitle('manifestos', _state, '{state} manifestos'),
      url: election.resultsUrl,
      photo: event.imageUrl,
      expected: election.expectedLabel,
      fallback: event.fallbackImage,
    ),
  );

  void _openPolls() => _push(
    (_) => PollsPage(
      title: _t.pageTitle('polls', _state, '{state} Polls'),
      url: election.resultsUrl,
      photo: event.imageUrl,
      expected: election.expectedLabel,
      fallback: event.fallbackImage,
      article: pulseArticle(event),
    ),
  );

  void _go(int page) => _pages.animateToPage(
    page,
    duration: const Duration(milliseconds: 300),
    curve: Curves.easeOut,
  );

  // ------------------------------------------------------------------ build

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.viewPaddingOf(context);
    final landscape = ElectionLandscape.of(event, last: _last);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: _bg,
        body: Padding(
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
              final pages = [
                _cover(landscape, inset, size),
                if (!_t.hidden('tiles.parties'))
                  _screen(inset, _landscapePage(landscape)),
                if (!_t.hidden('tiles.manifestos'))
                  _screen(inset, _manifestosPage(landscape)),
                if (!_t.hidden('tiles.polls')) _screen(inset, _pollsPage()),
                _screen(inset, _roadmapPage()),
              ];
              return SizedBox.fromSize(
                size: room.biggest,
                child: FittedBox(
                  child: SizedBox.fromSize(
                    size: size,
                    // The grid fixes every size, so text size is not applied
                    // twice.
                    child: MediaQuery.withNoTextScaling(
                      child: Stack(
                        children: [
                          PageView(
                            controller: _pages,
                            onPageChanged: (p) => setState(() => _at = p),
                            children: pages,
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
        ),
      ),
    );
  }

  Widget _screen(double inset, Widget child) => Padding(
    padding: EdgeInsets.fromLTRB(14, inset + _head, 14, _foot),
    child: child,
  );

  Widget _topBar() => Row(
    children: [
      if (!PulseEmbed.of(context)) AppBackButton(onPhoto: true, scale: _scale),
      const Spacer(),
      if (FeatureFlags.current.value.voterChecklist)
        IconButton(
          icon: const Icon(Icons.how_to_vote_outlined, size: 23),
          color: Colors.white,
          tooltip: tr('Voter checklist'),
          onPressed: () => showVoterReadinessSheet(
            context,
            stateName: _state,
            expectedDate: election.expectedLabel,
          ),
        ),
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
            election.expectedLabel,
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
            key: ValueKey('election-dot-$i'),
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

  Widget _title(String title, String line) => Padding(
    padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _bar(34),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(title, style: _sans(24, weight: FontWeight.w700)),
              ),
              const SizedBox(height: 3),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(line, style: _sans(13.5, color: _soft)),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _section(String title, {String? link, VoidCallback? onLink}) => Row(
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
      if (link != null)
        InkWell(
          onTap: onLink,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                Text(
                  link,
                  style: _sans(13, color: _cyan, weight: FontWeight.w700),
                ),
                const Icon(Icons.chevron_right_rounded, color: _cyan, size: 20),
              ],
            ),
          ),
        ),
    ],
  );

  /// A card that can be tapped, with its light over the card's own colour.
  Widget _tap({
    required Widget child,
    VoidCallback? onTap,
    Decoration? decoration,
    double radius = 14,
    String? label,
    bool? selected,
  }) => Semantics(
    button: onTap != null,
    label: label,
    selected: selected,
    child: Material(
      type: MaterialType.transparency,
      child: Ink(
        decoration: decoration ?? _box(radius: radius),
        child: InkWell(
          borderRadius: BorderRadius.circular(radius),
          onTap: onTap,
          child: child,
        ),
      ),
    ),
  );

  /// A picture from the network or the app, or [blank] where there is none.
  Widget _image(
    String? source, {
    required Widget blank,
    BoxFit fit = BoxFit.cover,
    Alignment alignment = Alignment.center,
  }) => source == null
      ? blank
      : source.startsWith('assets/')
      ? Image.asset(source, fit: fit, alignment: alignment)
      : CachedNetworkImage(
          imageUrl: source,
          fit: fit,
          alignment: alignment,
          memCacheWidth: 600,
          placeholder: (_, _) => blank,
          errorWidget: (_, _, _) => blank,
        );

  /// A party's mark on a white disc: its logo, else its letters. An alliance
  /// is its members' marks, one over the other.
  Widget _mark(String party, double size) {
    Widget disc(String name, double size) {
      final color = _color(name);
      final letters = ColoredBox(
        color: color,
        child: Center(
          child: name == 'Others'
              ? Icon(Icons.groups_rounded, size: size * 0.6, color: _ink)
              : Padding(
                  padding: EdgeInsets.all(size * 0.14),
                  child: FittedBox(
                    child: Text(
                      name.length <= 7
                          ? name
                          : name
                                .split(' ')
                                .where((w) => w.isNotEmpty)
                                .take(3)
                                .map((w) => w[0].toUpperCase())
                                .join(),
                      style: _sans(
                        14,
                        color: onBrandColor(color),
                        weight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
        ),
      );
      final logo = name == 'Others' ? null : _logos[name];
      return Container(
        width: size,
        height: size,
        clipBehavior: Clip.antiAlias,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white,
        ),
        child: logo == null
            ? letters
            : Padding(
                padding: EdgeInsets.all(size * 0.09),
                child: ClipOval(
                  child: _image(logo, blank: letters, fit: BoxFit.contain),
                ),
              ),
      );
    }

    final members = _members(party);
    if (members.length < 2) return disc(members.firstOrNull ?? party, size);
    return SizedBox.square(
      dimension: size,
      child: Stack(
        children: [
          Positioned(left: 0, top: 0, child: disc(members[0], size * 0.68)),
          Positioned(right: 0, bottom: 0, child: disc(members[1], size * 0.68)),
        ],
      ),
    );
  }

  /// What stands on a page whose data is on its way, or could not be had.
  Widget _waiting() => _loading
      ? Semantics(
          label: tr('Loading'),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: const PhotoLoading(ground: _card),
          ),
        )
      : Center(
          child: TextButton(
            onPressed: _retry,
            child: Text(
              tr('Could not load. Try again'),
              style: _sans(15, color: _cyan, weight: FontWeight.w600),
            ),
          ),
        );

  // --------------------------------------------------------------- 1  cover

  Widget _cover(ElectionLandscape landscape, double inset, Size size) {
    Widget fallback(BuildContext _) =>
        Image.asset(event.fallbackImage, fit: BoxFit.cover);
    final line = [
      tr('Assembly Election'),
      if (election.voters case final voters?)
        trf('{voters} Voters', {'voters': voters}),
    ].join('  ·  ');
    return Stack(
      children: [
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          height: size.height * 0.44,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (event.imageUrl case final url?)
                PulsePhoto(
                  imageUrl: url,
                  fit: BoxFit.cover,
                  placeholder: (_, _) => const PhotoLoading(ground: _card),
                  errorWidget: (context, _, _) => fallback(context),
                )
              else
                fallback(context),
              // Darker to the left and the foot, where the name lies.
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xD903101F), Color(0x0003101F)],
                    stops: [0, 0.75],
                  ),
                ),
              ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0x8003101F),
                      Color(0x0003101F),
                      Color(0x3303101F),
                      _bg,
                    ],
                    stops: [0, 0.25, 0.6, 1],
                  ),
                ),
              ),
            ],
          ),
        ),
        _screen(
          inset,
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Spacer(),
              Container(
                margin: const EdgeInsets.only(left: 6),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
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
                    const Icon(Icons.groups_rounded, color: _cyan, size: 17),
                    const SizedBox(width: 6),
                    Text(
                      tr('State Election'),
                      style: _sans(12, color: _cyan, weight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.only(left: 6),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 300),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          // A name of two words stands on two lines.
                          _state.replaceFirst(' ', '\n'),
                          style: GoogleFonts.lora(
                            color: Colors.white,
                            fontSize: 42,
                            fontWeight: FontWeight.w700,
                            height: 1.05,
                            shadows: const [
                              Shadow(color: Color(0x99000000), blurRadius: 16),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          trf('Election {year}', {'year': _year}).trim(),
                          style: _sans(
                            28,
                            color: _cyan,
                            weight: FontWeight.w800,
                            height: 1.15,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              for (final (icon, text) in [
                if (_polling.isNotEmpty)
                  (
                    Icons.calendar_month_outlined,
                    trf('Polling: {date}', {'date': _polling}),
                  ),
                (Icons.how_to_vote_outlined, line),
              ])
                Padding(
                  padding: const EdgeInsets.only(left: 8, bottom: 6),
                  child: Row(
                    children: [
                      Icon(icon, color: _cyan, size: 18),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          text,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: _sans(13.5),
                        ),
                      ),
                    ],
                  ),
                ),
              if (landscape.about case final about?)
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 5, 8, 0),
                  child: Text(
                    tr(about),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: _sans(13.5, height: 1.4),
                  ),
                ),
              const SizedBox(height: 14),
              _figures(),
              const SizedBox(height: 14),
              _lastResult(),
              const SizedBox(height: 4),
            ],
          ),
        ),
      ],
    );
  }

  Widget _figures() => SizedBox(
    height: 86,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 9,
      children: [
        for (final (icon, figure, caption, open) in [
          (
            Icons.event_seat_rounded,
            '${_house ?? '—'}',
            tr(_t.text('tiles.seats.caption', 'Seats')),
            _t.hidden('tiles.seats') ? null : _openSeats,
          ),
          (Icons.groups_rounded, election.voters ?? '—', tr('Voters'), null),
          (Icons.flag_rounded, '${_majority ?? '—'}', tr('Majority'), null),
          (
            Icons.event_available_rounded,
            '${election.lastResultYear ?? _last?.year ?? '—'}',
            tr('Last Election'),
            _t.hidden('tiles.results') ? null : _openResults,
          ),
        ])
          Expanded(
            child: _tap(
              onTap: open,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 9),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Icon(icon, color: _cyan, size: 23),
                    FittedBox(
                      child: Text(
                        figure,
                        style: _sans(18, weight: FontWeight.w800, height: 1.1),
                      ),
                    ),
                    FittedBox(child: Text(caption, style: _sans(12))),
                  ],
                ),
              ),
            ),
          ),
      ],
    ),
  );

  Widget _lastResult() {
    final won = _won;
    final year = election.lastResultYear ?? _last?.year;
    final hidden = _t.hidden('tiles.results');
    return _tap(
      onTap: hidden ? null : _openResults,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 11, 10, 11),
        child: Column(
          children: [
            Row(
              children: [
                _bar(17),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    year == null
                        ? tr('Previous Result')
                        : trf('Previous Result ({year})', {'year': '$year'}),
                    style: _sans(16, weight: FontWeight.w700),
                  ),
                ),
                if (!hidden)
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: _cyan,
                    size: 22,
                  ),
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 112,
              child: won.isEmpty
                  ? Center(
                      child: Text(
                        // The record's own line, while the file is away.
                        election.lastResult ?? '—',
                        style: _sans(20, weight: FontWeight.w700),
                      ),
                    )
                  : Column(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: SizedBox(
                            height: 24,
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                for (final p in won)
                                  Expanded(
                                    flex: p.seats,
                                    child: ColoredBox(color: _color(p.party)),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        for (final p in won)
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 20,
                                    height: 11,
                                    decoration: BoxDecoration(
                                      color: _color(p.party),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                  ),
                                  const SizedBox(width: 11),
                                  Expanded(
                                    child: Text(
                                      tr(p.party),
                                      style: _sans(13, height: 1.1),
                                    ),
                                  ),
                                  Text(
                                    '${p.seats}',
                                    style: _sans(
                                      15,
                                      weight: FontWeight.w700,
                                      height: 1.1,
                                    ),
                                  ),
                                ],
                              ),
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

  // ----------------------------------------------------------- 2  landscape

  static const _pointIcons = [
    Icons.track_changes_rounded,
    Icons.trending_up_rounded,
    Icons.groups_rounded,
    Icons.account_balance_rounded,
  ];

  Widget _landscapePage(ElectionLandscape landscape) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _title(
        tr('Political Landscape'),
        tr('Key parties, alliances and leaders in the contest.'),
      ),
      Expanded(
        child: landscape.leaders.isEmpty
            ? _waiting()
            : Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 10,
                children: [
                  for (final p in landscape.leaders.take(3))
                    Expanded(child: _portrait(p)),
                ],
              ),
      ),
      if (landscape.others.isNotEmpty) ...[
        const SizedBox(height: 16),
        _section(tr('Other Key Parties')),
        const SizedBox(height: 10),
        SizedBox(
          height: 70,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: [
              for (final p in landscape.others.take(3))
                Expanded(
                  child: _tap(
                    onTap: _openParties,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(7, 6, 5, 6),
                      child: Row(
                        children: [
                          _mark(p.party, 31),
                          const SizedBox(width: 7),
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    tr(p.party),
                                    style: _sans(13, weight: FontWeight.w700),
                                  ),
                                ),
                                Flexible(
                                  child: Text(
                                    tr(p.role),
                                    maxLines: 3,
                                    overflow: TextOverflow.ellipsis,
                                    style: _sans(10.5, height: 1.2),
                                  ),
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
      ],
      if (landscape.points.isNotEmpty) ...[
        const SizedBox(height: 16),
        Container(
          decoration: _box(),
          padding: const EdgeInsets.fromLTRB(12, 12, 10, 6),
          child: Column(
            children: [
              _section(tr('The Big Picture')),
              const SizedBox(height: 6),
              for (final (i, point) in landscape.points.take(4).indexed)
                SizedBox(
                  height: 34,
                  child: Row(
                    children: [
                      const SizedBox(width: 10),
                      Icon(_pointIcons[i], color: _cyan, size: 22),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Text(
                          tr(point),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: _sans(13, height: 1.2),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
      const SizedBox(height: 4),
    ],
  );

  /// A party's card: its face, over its colour, with its mark and its part in
  /// the contest.
  Widget _portrait(LandscapeParty p) {
    final color = _color(p.party);
    final foot = Color.alphaBlend(color.withValues(alpha: 0.3), _bg);
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: _tap(
        onTap: _openParties,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [color, foot],
          ),
        ),
        child: LayoutBuilder(
          builder: (context, room) => Stack(
            children: [
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: room.maxHeight * 0.72,
                child: _image(
                  p.photo,
                  blank: FittedBox(
                    child: Icon(
                      Icons.person_rounded,
                      color: Colors.white.withValues(alpha: 0.28),
                    ),
                  ),
                  alignment: const Alignment(0, -0.7),
                ),
              ),
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: color.withValues(alpha: 0.7)),
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [foot.withValues(alpha: 0), foot],
                      stops: const [0.4, 0.71],
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 6,
                right: 6,
                bottom: 9,
                child: Column(
                  children: [
                    _mark(p.party, 46),
                    const SizedBox(height: 8),
                    FittedBox(
                      child: Text(
                        tr(p.party),
                        style: _sans(16, weight: FontWeight.w700),
                      ),
                    ),
                    FittedBox(child: Text(tr(p.role), style: _sans(12))),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------- 3  manifestos

  /// The parties the page lists: those the file names, else those of the
  /// landscape, and any other with a manifesto.
  List<String> _manifestoParties(ElectionLandscape landscape) {
    final chosen = _outlook?.manifestoParties ?? const [];
    final promised = [
      for (final m in _outlook?.manifestos ?? const <Manifesto>[])
        partyBrief(m.party),
    ];
    final usual = chosen.isNotEmpty
        ? chosen.map(partyBrief)
        : [
            for (final p in [...landscape.leaders, ...landscape.others])
              if (p.party != 'Others') p.party,
          ];
    // One not on the list goes first, so that it is not out of sight.
    return {...promised.where((p) => !usual.contains(p)), ...usual}.toList();
  }

  Widget _manifestosPage(ElectionLandscape landscape) {
    final outlook = _outlook;
    final parties = _manifestoParties(landscape);
    Manifesto? of(String? party) => outlook?.manifestos
        .where((m) => partyBrief(m.party) == party)
        .firstOrNull;
    final party =
        _party ??
        parties.where((p) => of(p) != null).firstOrNull ??
        parties.firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _title(
          tr('Party Manifestos'),
          tr('Key promises and agenda from major parties.'),
        ),
        if (parties.isNotEmpty) ...[
          SizedBox(
            height: 78,
            child: _strip([
              for (final p in parties)
                _choice(
                  on: p == party,
                  color: _color(p),
                  onTap: () => setState(() => _party = p),
                  child: Column(
                    children: [
                      Expanded(child: _mark(p, 38)),
                      const SizedBox(height: 4),
                      FittedBox(
                        child: Text(
                          tr(p.length > 14 ? _initials(p) : p),
                          style: _sans(
                            12.5,
                            color: p == party ? Colors.white : _ink,
                            weight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ]),
          ),
          const SizedBox(height: 18),
        ],
        Expanded(
          child: _loading || _failed || party == null
              ? _waiting()
              : _promises(party, of(party)),
        ),
        const SizedBox(height: 14),
        Container(
          decoration: _box(),
          padding: const EdgeInsets.fromLTRB(9, 9, 9, 11),
          child: Column(
            children: [
              _section(
                tr('Manifesto Themes'),
                link: tr('Compare All'),
                onLink: _openManifestos,
              ),
              const SizedBox(height: 9),
              SizedBox(
                height: 76,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 7,
                  children: [
                    for (final (icon, color, name, words) in _themes)
                      Expanded(
                        child: _theme(
                          icon,
                          color,
                          name,
                          () => _compare(icon, color, name, words),
                        ),
                      ),
                    Expanded(
                      child: _theme(
                        Icons.more_horiz_rounded,
                        _cyan,
                        'More',
                        _openManifestos,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
      ],
    );
  }

  String _initials(String name) => name
      .split(' ')
      .where((w) => w.isNotEmpty)
      .map((w) => w[0].toUpperCase())
      .join();

  /// Choices side by side: across the page where up to five fit, else a row
  /// that slides.
  Widget _strip(List<Widget> choices) => choices.length <= 5
      ? Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [for (final c in choices) Expanded(child: c)],
        )
      : ListView.separated(
          scrollDirection: Axis.horizontal,
          // The chosen one's light is not cut at the edge.
          clipBehavior: Clip.none,
          itemCount: choices.length,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (_, i) => SizedBox(width: 78, child: choices[i]),
        );

  /// One of a row of white cards; the chosen one is lit.
  Widget _choice({
    required bool on,
    required Color color,
    required VoidCallback onTap,
    required Widget child,
  }) => DecoratedBox(
    // Outside the card, whose own ink is cut at its edges.
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(12),
      boxShadow: on ? const [BoxShadow(color: _cyan, blurRadius: 9)] : null,
    ),
    child: _tap(
      onTap: onTap,
      selected: on,
      radius: 12,
      decoration: BoxDecoration(
        color: on ? null : Colors.white,
        gradient: on
            ? LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  color,
                  Color.alphaBlend(const Color(0x99031020), color),
                ],
              )
            : null,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: on ? _cyan : Colors.white, width: 2.5),
      ),
      child: Padding(padding: const EdgeInsets.all(5), child: child),
    ),
  );

  Widget _promises(String party, Manifesto? m) {
    final issues = _outlook?.issues;
    final points = m == null
        ? issues?.items ?? const <String>[]
        : manifestoHeadlines(m, 5);
    final mark = _color(party);
    return _tap(
      onTap: _openManifestos,
      radius: 16,
      decoration: BoxDecoration(
        color: const Color(0xFFF1F4FD),
        borderRadius: BorderRadius.circular(16),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Stack(
          children: [
            Positioned(
              right: -12,
              bottom: -14,
              child: Opacity(opacity: 0.08, child: _mark(party, 110)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 11, 12, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 66,
                        height: 52,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: mark,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: _mark(party, 42),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                m?.party ?? tr(party),
                                style: _sans(
                                  18,
                                  color: _ink,
                                  weight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFDCE6F8),
                                borderRadius: BorderRadius.circular(5),
                              ),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  m == null
                                      ? tr('Manifesto awaited')
                                      : switch (m.releasedOn) {
                                          final String day => trf(
                                            m.kind == 'Manifesto'
                                                ? 'Released: {date}'
                                                : 'Announced: {date}',
                                            {'date': day},
                                          ),
                                          null => tr(m.kind),
                                        },
                                  style: _sans(
                                    12,
                                    color: const Color(0xFF26426F),
                                    weight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (m != null)
                        const Icon(
                          Icons.open_in_new_rounded,
                          color: Color(0xFF26426F),
                          size: 20,
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  if (m == null)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        [
                          trf(
                            '{party} has not released its promises for this election yet.',
                            {'party': tr(party)},
                          ),
                          if (issues != null)
                            trf('What voters care about, per {source}:', {
                              'source': issues.source,
                            }),
                        ].join('\n\n'),
                        style: _sans(13.5, color: _ink, height: 1.3),
                      ),
                    ),
                  for (final point in points.take(5))
                    Expanded(
                      child: Row(
                        children: [
                          const SizedBox(width: 4),
                          Icon(
                            m == null
                                ? Icons.bar_chart_rounded
                                : Icons.check_circle_rounded,
                            color: const Color(0xFF12507E),
                            size: 21,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              point,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: _sans(13.5, color: _ink, height: 1.15),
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
      ),
    );
  }

  Widget _theme(IconData icon, Color color, String name, VoidCallback onTap) =>
      _tap(
        onTap: onTap,
        radius: 10,
        decoration: BoxDecoration(
          color: const Color(0xFF0C2A45),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: _edge),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 9),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Icon(icon, color: color, size: 29),
              FittedBox(
                child: Text(
                  tr(name),
                  style: _sans(11.5, weight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      );

  /// What each party promises on one theme.
  void _compare(IconData icon, Color color, String name, RegExp words) {
    final found = [
      for (final m in _outlook?.manifestos ?? const <Manifesto>[])
        (
          party: m.party,
          points: [
            for (final s in m.sections)
              if (words.hasMatch(s.title)) ...s.points,
          ],
        ),
    ].where((f) => f.points.isNotEmpty).toList();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: _card,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.7,
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Icon(icon, color: color, size: 28),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        tr(name),
                        style: _sans(20, weight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                if (found.isEmpty)
                  Text(
                    tr('No party has announced a promise on this yet.'),
                    style: _sans(15, color: _soft),
                  ),
                for (final f in found) ...[
                  Row(
                    children: [
                      _mark(partyBrief(f.party), 30),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          f.party,
                          style: _sans(16, weight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  for (final p in f.points)
                    Padding(
                      padding: const EdgeInsets.only(left: 40, bottom: 7),
                      child: Text('•  $p', style: _sans(14.5, color: _soft)),
                    ),
                  const SizedBox(height: 12),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  // --------------------------------------------------------------- 4  polls

  /// Exit polls first, once there are any, then the newest surveys. A site's
  /// own estimate is no survey, and is left to the polls page.
  List<({Poll poll, bool exit})> get _surveys {
    final outlook = _outlook;
    if (outlook == null) return const [];
    List<({Poll poll, bool exit})> newest(List<Poll> polls, bool exit) =>
        [
          for (final p in polls)
            if (p.kind == null && p.figures.isNotEmpty) (poll: p, exit: exit),
        ]..sort(
          (a, b) => (pollDate(b.poll.publishedOn) ?? DateTime(0)).compareTo(
            pollDate(a.poll.publishedOn) ?? DateTime(0),
          ),
        );
    return [...newest(outlook.after, true), ...newest(outlook.before, false)];
  }

  Widget _pollsPage() {
    final surveys = _surveys;
    final at = math.min(_poll, math.max(0, surveys.length - 1));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _title(tr('Opinion Polls'), tr('What recent surveys suggest.')),
        if (_loading || _failed)
          Expanded(child: _waiting())
        else if (surveys.isEmpty)
          ..._noPolls()
        else ...[
          SizedBox(
            height: 96,
            child: _strip([
              for (final (i, s) in surveys.indexed)
                _choice(
                  on: i == at,
                  color: const Color(0xFF0B3350),
                  onTap: () => setState(() => _poll = i),
                  child: _agency(s.poll, on: i == at),
                ),
            ]),
          ),
          const SizedBox(height: 16),
          ..._forecast(surveys[at].poll, exit: surveys[at].exit),
        ],
        const SizedBox(height: 4),
      ],
    );
  }

  Widget _agency(Poll poll, {required bool on}) {
    final ink = on ? Colors.white : _ink;
    final day = pollDate(poll.publishedOn);
    return Column(
      children: [
        Container(
          width: 32,
          height: 32,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(7),
          ),
          child: _image(
            poll.logo,
            fit: BoxFit.contain,
            blank: const Icon(Icons.poll_rounded, color: _ink, size: 26),
          ),
        ),
        Expanded(
          child: Center(
            // Shrunk to fit, so that a long name is never cut mid-word.
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                _twoLines(poll.agency),
                textAlign: TextAlign.center,
                style: _sans(
                  10.5,
                  color: ink,
                  weight: FontWeight.w700,
                  height: 1.1,
                ),
              ),
            ),
          ),
        ),
        Text(
          day == null
              ? poll.publishedOn ?? ''
              : DateFormat('d MMM').format(day),
          maxLines: 1,
          style: _sans(10.5, color: ink),
        ),
      ],
    );
  }

  /// A name broken at the space nearest its middle.
  static String _twoLines(String name) {
    if (name.length <= 10) return name;
    final middle = name.length / 2;
    final spaces = [
      for (var i = 0; i < name.length; i++)
        if (name[i] == ' ') i,
    ]..sort((a, b) => (a - middle).abs().compareTo((b - middle).abs()));
    return spaces.isEmpty
        ? name
        : name.replaceRange(spaces.first, spaces.first + 1, '\n');
  }

  List<Widget> _forecast(Poll poll, {required bool exit}) {
    final figures = rankedFigures(poll);
    final lead = figures.first;
    final next = figures.length > 1 && figures[1].party != 'Others'
        ? figures[1]
        : null;
    final close = next != null && tooClose(figures, poll);
    final unit = poll.voteOnly ? '%' : '';
    final names = {
      'party': lead.party,
      'other': next?.party ?? '',
      'amount': '${pollRange(lead)}$unit',
    };
    final story = next == null
        ? trf('{party} is projected at {amount}.', names)
        : close
        ? trf('{party} and {other} are neck-and-neck.', names)
        : poll.voteOnly
        ? trf('{party} leads {other} on share of the vote.', names)
        : trf('{party} is ahead of {other}.', names);
    final verdict = close
        ? poll.voteOnly
              ? tr('The gap is within the margin of error')
              : tr('The two ranges overlap')
        : poll.voteOnly
        ? tr('Share of the vote, not seats')
        : switch (poll.house ?? _house) {
            final int house => trf('{n} seats needed for a majority', {
              'n': '${house ~/ 2 + 1}',
            }),
            null => null,
          };
    final parties = poll.partySeats.isNotEmpty ? poll.partySeats : figures;
    return [
      _snapshot(
        heading: [
          exit ? tr('Exit Poll Snapshot') : tr('Poll Snapshot'),
          if (poll.sample case final n?)
            trf('{n} asked', {'n': NumberFormat('#,##,##0').format(n)}),
          if (poll.marginOfError case final e?) '±$e%',
        ].join('  ·  '),
        title: close
            ? tr('Too Close to Call')
            : trf('{party} Ahead', {'party': lead.party}),
        line: story,
        sides: [
          (party: lead.party, figure: '${pollRange(lead)}$unit'),
          if (next != null)
            (party: next.party, figure: '${pollRange(next)}$unit'),
        ],
        verdict: verdict,
      ),
      const SizedBox(height: 14),
      Expanded(
        child: _estimates(
          title: poll.voteOnly ? tr('Vote Share') : tr('Seat Estimate'),
          tail: poll.voteOnly ? null : tr('(Range)'),
          rows: _fold(parties),
          unit: unit,
          full: poll.voteOnly
              ? parties.map((p) => p.high).reduce(math.max)
              : poll.house ?? _house,
          note: poll.note,
        ),
      ),
    ];
  }

  /// The first four, and the rest together.
  List<PollSeats> _fold(List<PollSeats> all) {
    num mid(PollSeats s) => s.low + s.high;
    final named = [
      for (final s in all)
        if (s.party != 'Others') s,
    ]..sort((a, b) => mid(b).compareTo(mid(a)));
    final rest = [...named.skip(4), ...all.where((s) => s.party == 'Others')];
    num sum(num Function(PollSeats) of) {
      final total = rest.fold<num>(0, (t, s) => t + of(s));
      return total is int ? total : num.parse(total.toStringAsFixed(1));
    }

    return [
      ...named.take(4),
      if (rest.isNotEmpty)
        (party: 'Others', low: sum((s) => s.low), high: sum((s) => s.high)),
    ];
  }

  /// No agency has polled the state: the last result stands in, and says so.
  List<Widget> _noPolls() {
    final won = _won;
    final year = '${_last?.year ?? election.lastResultYear ?? ''}';
    return [
      _snapshot(
        heading: tr('Poll Snapshot'),
        title: tr('No Poll Yet'),
        line: trf('No agency has published a survey for {state}.', {
          'state': _state,
        }),
        sides: [
          for (final p in won.where((p) => p.party != 'Others').take(2))
            (party: p.party, figure: '${p.seats}'),
        ],
        verdict: won.isEmpty
            ? null
            : trf('Seats won in {year}, not a forecast', {'year': year}),
      ),
      const SizedBox(height: 14),
      Expanded(
        child: won.isEmpty
            ? const SizedBox.shrink()
            : _estimates(
                title: tr('Last Result'),
                tail: '($year)',
                rows: _fold([
                  for (final p in _last!.parties)
                    if (p.seats > 0)
                      (
                        party: partyBrief(p.abbreviation),
                        low: p.seats,
                        high: p.seats,
                      ),
                ]),
                unit: '',
                full: _house,
                note: tr(
                  'Shown until the first opinion poll for this election is published.',
                ),
              ),
      ),
    ];
  }

  Widget _snapshot({
    required String heading,
    required String title,
    required String line,
    required List<({String party, String figure})> sides,
    String? verdict,
  }) => _tap(
    onTap: _openPolls,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 9),
      child: Column(
        children: [
          Row(
            children: [
              const SizedBox(width: 3),
              Expanded(
                child: Text(
                  heading,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _sans(13),
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: _cyan, size: 20),
            ],
          ),
          SizedBox(
            height: 34,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(title, style: _sans(26, weight: FontWeight.w700)),
            ),
          ),
          SizedBox(
            height: 20,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(line, style: _sans(13.5)),
            ),
          ),
          if (sides.isNotEmpty) ...[
            const SizedBox(height: 8),
            SizedBox(
              height: 66,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 9,
                children: [for (final s in sides) Expanded(child: _side(s))],
              ),
            ),
          ],
          if (verdict != null) ...[
            const SizedBox(height: 7),
            Container(
              height: 27,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: const Color(0xFFFFE27A),
                borderRadius: BorderRadius.circular(14),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  children: [
                    const Icon(Icons.balance_rounded, color: _ink, size: 17),
                    const SizedBox(width: 8),
                    Text(
                      verdict,
                      style: _sans(13, color: _ink, weight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    ),
  );

  Widget _side(({String party, String figure}) s) {
    final color = _color(s.party);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: color),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          // Dark enough for the white on it, whatever the party's colour.
          colors: [
            Color.alphaBlend(const Color(0x40031020), color),
            Color.alphaBlend(const Color(0x80031020), color),
          ],
        ),
      ),
      child: Row(
        children: [
          _mark(s.party, 46),
          const SizedBox(width: 9),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr(s.party),
                    style: _sans(12.5, weight: FontWeight.w600),
                  ),
                  Text(
                    s.figure,
                    style: _sans(22, weight: FontWeight.w700, height: 1.15),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Party by party: solid to the low figure, paler on to the high one,
  /// against [full].
  Widget _estimates({
    required String title,
    required String? tail,
    required List<PollSeats> rows,
    required String unit,
    required num? full,
    String? note,
  }) {
    final whole = math.max<num>(
      1,
      full ?? rows.map((r) => r.high).fold<num>(1, math.max),
    );
    return Container(
      decoration: _box(),
      padding: const EdgeInsets.fromLTRB(8, 10, 12, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _bar(17),
              const SizedBox(width: 8),
              Text(title, style: _sans(15.5, weight: FontWeight.w700)),
              if (tail != null) Text(' $tail', style: _sans(13)),
            ],
          ),
          const SizedBox(height: 4),
          for (final r in rows)
            Expanded(
              child: Row(
                children: [
                  _mark(r.party, 25),
                  const SizedBox(width: 9),
                  SizedBox(
                    width: 66,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        tr(r.party),
                        style: _sans(13, weight: FontWeight.w600),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: SizedBox(
                        height: 8,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            const ColoredBox(color: Color(0xFF4A5A6B)),
                            for (final (to, alpha) in [
                              (r.high, 0.55),
                              (r.low, 1.0),
                            ])
                              FractionallySizedBox(
                                alignment: Alignment.centerLeft,
                                widthFactor: (to / whole)
                                    .clamp(0, 1)
                                    .toDouble(),
                                child: ColoredBox(
                                  color: _color(
                                    r.party,
                                  ).withValues(alpha: alpha),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 82,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Text(
                        '${pollRange(r)}$unit',
                        style: _sans(14, weight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (note != null)
            Padding(
              padding: const EdgeInsets.only(left: 4, top: 3),
              child: Text(
                note,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: _sans(10.5, color: _soft, height: 1.2),
              ),
            ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------- 5  roadmap

  static const _stepIcons = [
    Icons.gavel_rounded,
    Icons.campaign_rounded,
    Icons.assignment_ind_rounded,
    Icons.how_to_vote_rounded,
    Icons.bar_chart_rounded,
  ];

  Widget _roadmapPage() {
    final steps = _steps;
    // The step the election is heading to: the first not yet done.
    final next = steps.indexWhere((s) => !s.done);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _title(
          tr('Election Roadmap'),
          event.start == null
              ? tr('Key dates and milestones (expected).')
              : tr('Key dates and milestones.'),
        ),
        if (!_t.hidden('sections.milestones'))
          for (final (i, step) in steps.take(6).indexed)
            SizedBox(
              height: 54,
              child: Row(
                children: [
                  SizedBox(
                    width: 30,
                    child: Column(
                      children: [
                        Expanded(
                          child: Container(
                            width: 2,
                            color: i == 0
                                ? null
                                : next == -1 || i <= next
                                ? _cyan
                                : _faint,
                          ),
                        ),
                        _stepDot(done: step.done, next: i == next),
                        Expanded(
                          child: Container(
                            width: 2,
                            color: i == math.min(steps.length, 6) - 1
                                ? null
                                : next == -1 || i < next
                                ? _cyan
                                : _faint,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Container(
                      height: 48,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: _box(radius: 12),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  step.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: _sans(14, weight: FontWeight.w700),
                                ),
                                Text(
                                  step.date,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: _sans(12, color: _soft),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            _stepIcons[math.min(i, _stepIcons.length - 1)],
                            color: _cyan,
                            size: 26,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
        const SizedBox(height: 16),
        Expanded(
          child: _t.hidden('sections.keyStories')
              ? const SizedBox.shrink()
              : _keyStories(),
        ),
        const SizedBox(height: 4),
      ],
    );
  }

  /// A step's dot: ticked once done, ringed while it is the one ahead.
  Widget _stepDot({required bool done, required bool next}) => Container(
    width: 21,
    height: 21,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: done ? _cyan : _bg,
      border: Border.all(
        color: done || next ? _cyan : Colors.white,
        width: 1.8,
      ),
      boxShadow: next ? const [BoxShadow(color: _cyan, blurRadius: 7)] : null,
    ),
    child: done
        ? const Icon(Icons.check_rounded, size: 15, color: _bg)
        : next
        ? const Center(
            child: SizedBox.square(
              dimension: 8,
              child: DecoratedBox(
                decoration: BoxDecoration(shape: BoxShape.circle, color: _cyan),
              ),
            ),
          )
        : null,
  );

  Widget _keyStories() => Container(
    decoration: _box(),
    padding: const EdgeInsets.fromLTRB(10, 9, 10, 8),
    child: Column(
      children: [
        _section(
          tr(_t.text('sections.keyStories.title', 'Key Stories')),
          link: tr(_t.text('sections.keyStories.link', 'See All')),
          onLink: () => showStoryTimeline(context, pulseArticle(event)),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: FutureBuilder(
            future: _stories,
            builder: (context, snap) {
              if (snap.hasError) {
                return Center(
                  child: TextButton(
                    onPressed: () => setState(() => _stories = _fetchStories()),
                    child: Text(
                      tr('Could not load the stories. Try again'),
                      style: _sans(14, color: _cyan),
                    ),
                  ),
                );
              }
              final stories = snap.data;
              if (stories == null) {
                return Semantics(
                  label: tr('Loading stories'),
                  child: const PhotoLoading(ground: _card),
                );
              }
              if (stories.isEmpty) {
                return Center(
                  child: Text(
                    tr('No key stories yet'),
                    style: _sans(14, color: _soft),
                  ),
                );
              }
              return LayoutBuilder(
                builder: (context, room) {
                  final fit = math.max(1, room.maxHeight ~/ 74);
                  return Column(
                    children: [
                      for (var i = 0; i < math.min(fit, stories.length); i++)
                        SizedBox(
                          height: math.min(room.maxHeight / fit, 92),
                          child: _story(stories, i),
                        ),
                    ],
                  );
                },
              );
            },
          ),
        ),
      ],
    ),
  );

  Widget _story(List<NewsArticle> stories, int index) {
    final story = stories[index];
    final at = story.displayTime;
    const blank = ColoredBox(
      color: Color(0xFF0C2A45),
      child: Center(
        child: Icon(Icons.newspaper_rounded, color: _faint, size: 28),
      ),
    );
    return InkWell(
      onTap: () => _push(
        (_) => StoryPagerPage(
          events: stories,
          initialIndex: index,
          incidentId: event.incidentId,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(9),
              child: SizedBox(
                width: 108,
                height: double.infinity,
                child: switch (story.thumbnailUrl ?? story.imageUrl) {
                  final url? => LoadingPhoto(
                    url: url,
                    fit: BoxFit.cover,
                    memCacheWidth: 400,
                    ground: _card,
                    errorBuilder: (_) => blank,
                  ),
                  null => blank,
                },
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Flexible(
                    child: Text(
                      story.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: _sans(13.5, weight: FontWeight.w600),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    [
                      if (story.source.isNotEmpty) story.source,
                      if (at != null) DateFormat('d MMM').format(at.toLocal()),
                    ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _sans(11.5, color: _soft),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

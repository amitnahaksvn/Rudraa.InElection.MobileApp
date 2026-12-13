import '../../../../core/widgets/app_back_button.dart';
import 'dart:async';
import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:in_election/core/theme/script_fonts.dart';
import '../../../../core/navigation/app_shell.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/party_colors.dart';
import '../../../../core/widgets/civic_widgets.dart';
import '../../../explore/data/election_repository.dart';
import '../../../explore/domain/election.dart';
import '../../../parties/data/repositories/party_repository.dart';
import '../../data/historic_states.dart';
import '../../data/india_geo.dart';
import '../../data/prime_ministers.dart';
import '../../data/repositories/map_repository.dart';
import '../../domain/entities/state_government.dart';
import '../widgets/india_map.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/widgets/equal_height_row.dart';
import '../../../../core/localization/english_date.dart';
import '../../../../core/localization/names.dart';

const Color _kNeutral = Color(0xFF7A8699);

/// Independents are grey; every party has its own colour.
const Color _kIndependent = Color(0xFF9AA0A6);

String _logoKey(String? partyCode) => (partyCode ?? '').trim().toUpperCase();

Color _partyColor(String? colors, String key) {
  final k = key.trim().toUpperCase();
  if (k == 'IND' || k == 'IND.' || k.startsWith('INDEPENDENT')) {
    return _kIndependent;
  }
  return partyBrandColor(colors, fallback: partyFallbackColor(key));
}

/// The Lok Sabha as a time machine: every general election on a timeline, the
/// map of who won each state, and the national result for the chosen year.
///
/// Everything shown comes from the API. The national results come from
/// `/api/Elections`; state colours come from `/api/StateGovernments`, which
/// only has some years — for the rest the map says so rather than guessing.
class PoliticalMapPage extends StatefulWidget {
  /// Below this height (an iPhone SE, the 375×667 window an iPad gives this
  /// iPhone app, a 360pt-wide Android phone) the cards under the map are set
  /// closer, to leave the map more of the screen. The same short screens the
  /// feed and Explore set closer.
  static const double compactBelow = 700;

  /// The least room, under the status bar, the page needs to fit on one
  /// screen with a map worth reading; below it the page scrolls.
  static const double _oneScreenMinHeight = 460;

  /// The election to open on; the latest when null or not on the timeline.
  final int? initialYear;
  final MapRepository? repository;
  final ElectionRepository? electionRepository;
  final PartyRepository? partyRepository;
  final Future<List<StateShape>> Function() loadShapes;
  const PoliticalMapPage({
    super.key,
    this.initialYear,
    this.repository,
    this.electionRepository,
    this.partyRepository,
    this.loadShapes = loadIndiaStates,
  });

  @override
  State<PoliticalMapPage> createState() => _PoliticalMapPageState();
}

class _PoliticalMapPageState extends State<PoliticalMapPage> {
  late final _repo = widget.repository ?? MapRepository(const ApiClient());
  late final _electionRepo =
      widget.electionRepository ?? ElectionRepository(const ApiClient());
  late final _partyRepo =
      widget.partyRepository ?? PartyRepository(const ApiClient());

  /// Each party's logo, by party code. Results show a plain colour dot for a
  /// party without one, and for every party until these arrive.
  Map<String, String> _logos = const {};

  // The state outlines never change, so they are loaded once and never torn
  // down; switching year only refetches the (small) results.
  late Future<List<StateShape>> _geoFuture;

  static const _house = 'lok_sabha';

  /// General elections, oldest first.
  List<ElectionRecord> _elections = const [];

  /// Years that have state-by-state results.
  Set<int> _stateYears = const {};

  int? _year;
  Map<String, StateGovernment> _govByName = const {};
  int _request = 0;
  bool _loadingStates = false;
  bool _ready = false;
  bool _error = false;
  String? _selected;

  /// Which step button started the load in flight (-1 previous, +1 next), so
  /// that button can show it is working; 0 when the timeline was used.
  int _stepDir = 0;

  /// Holds back the results request while a finger slides along the
  /// timeline, so only the year it rests on is fetched.
  Timer? _scrubTimer;

  @override
  void initState() {
    super.initState();
    _geoFuture = widget.loadShapes();
    _loadAll();
    _loadLogos();
  }

  Future<void> _loadLogos() async {
    try {
      final parties = await _partyRepo.getParties();
      if (!mounted) return;
      setState(() {
        _logos = {
          for (final p in parties)
            if (p.logoImageUrl != null && p.logoImageUrl!.isNotEmpty)
              _logoKey(p.partyCode): p.logoImageUrl!,
        };
      });
    } catch (_) {
      // The results read fine without logos.
    }
  }

  @override
  void dispose() {
    _scrubTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadAll() async {
    setState(() {
      _ready = false;
      _error = false;
    });
    List<ElectionRecord> elections = const [];
    List<int> stateYears = const [];
    try {
      stateYears = await _repo.getYears(house: _house);
    } catch (_) {}
    try {
      elections =
          (await _electionRepo.getElections())
              .where((e) => e.isGeneralElection)
              .toList()
            ..sort((a, b) => a.year.compareTo(b.year));
    } catch (_) {}
    if (!mounted) return;
    if (elections.isEmpty && stateYears.isEmpty) {
      setState(() {
        _ready = true;
        _error = true;
      });
      return;
    }
    final years = {...elections.map((e) => e.year), ...stateYears}.toList()
      ..sort();
    setState(() {
      _elections = elections;
      _stateYears = stateYears.toSet();
      _year = years.contains(widget.initialYear)
          ? widget.initialYear
          : years.last;
      _ready = true;
    });
    await _loadStates();
  }

  /// State results for the selected year, when that year has any. Stale
  /// results are never shown against a newly selected year.
  Future<void> _loadStates() async {
    final request = ++_request;
    final year = _year;
    if (year == null || !_stateYears.contains(year)) {
      setState(() {
        _govByName = const {};
        _loadingStates = false;
      });
      return;
    }
    setState(() {
      _loadingStates = true;
      _govByName = const {};
    });
    try {
      final govs = await _repo.getStateGovernments(year: year, house: _house);
      if (!mounted || request != _request) return;
      setState(() {
        // The API answers with each state's latest result up to this year,
        // so a state that held no election (or has none recorded) comes back
        // with an older one. Only this election's results belong on its map.
        _govByName = {
          for (final g in govs)
            if (g.electionYear == year) normaliseStateName(g.stateName): g,
        };
        _loadingStates = false;
      });
    } catch (_) {
      if (!mounted || request != _request) return;
      setState(() => _loadingStates = false);
    }
  }

  List<int> get _years {
    final years = {..._elections.map((e) => e.year), ..._stateYears}.toList()
      ..sort();
    return years;
  }

  void _pickYear(int year) {
    if (year == _year) return;
    _scrubTimer?.cancel();
    setState(() {
      _year = year;
      _selected = null;
    });
    _loadStates();
  }

  /// A year passed over while sliding along the timeline: the page follows
  /// at once, and its results are fetched when the finger settles.
  void _scrubYear(int year) {
    if (year == _year) return;
    _scrubTimer?.cancel();
    // Whatever was being fetched belongs to a year already left behind.
    _request++;
    setState(() {
      _year = year;
      _selected = null;
      _govByName = const {};
      _loadingStates = _stateYears.contains(year);
    });
    _scrubTimer = Timer(const Duration(milliseconds: 180), _loadStates);
  }

  /// Steps to the election before ([by] -1) or after (+1) the chosen one.
  /// Null at either end of the timeline, which disables that button.
  VoidCallback? _stepper(int by) {
    final years = _years;
    final i = years.indexOf(_year ?? -1) + by;
    if (i < 0 || i >= years.length) return null;
    return () {
      _stepDir = by;
      _pickYear(years[i]);
    };
  }

  /// The Prime Ministers of the Lok Sabha an election returned, from the
  /// public record (see prime_ministers.dart).
  List<PrimeMinisterTerm> _pmsFor(ElectionRecord e) {
    final listed = primeMinistersOfLokSabha(e.year);
    if (listed.isNotEmpty) return listed;
    // An election newer than the list: whoever held office in its term.
    final date = e.electionDate;
    if (date == null) return const [];
    final i = _elections.indexOf(e);
    final next = i >= 0 && i + 1 < _elections.length
        ? _elections[i + 1].electionDate
        : null;
    return primeMinistersFor(date, next);
  }

  ElectionRecord? get _election {
    for (final e in _elections) {
      if (e.year == _year) return e;
    }
    return null;
  }

  /// This year's result for a state on the map: its own, or the one recorded
  /// for the unit it belongs to (see [resultFallbackFor]).
  StateGovernment? _govFor(String norm) {
    final own = _govByName[norm];
    if (own != null) return own;
    final group = resultFallbackFor(norm);
    return group == null ? null : _govByName[group];
  }

  Color _colorFor(String norm) {
    final g = _govFor(norm);
    if (g == null) return civicColors(context).surface2;
    return _partyColor(g.rulingPartyColors, g.rulingPartyCode ?? g.rulingLabel);
  }

  void _openState(String norm) {
    if (_loadingStates) return;
    final colors = civicColors(context);
    final g = _govFor(norm);
    setState(() => _selected = norm);
    if (g == null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              _stateYears.contains(_year)
                  ? tr('No general election result for this state')
                  : trf(
                      'State-by-state results for {year} aren’t available yet',
                      {'year': '$_year'},
                    ),
              style: GoogleFonts.publicSans(color: colors.bg, fontSize: 13),
            ),
            duration: const Duration(seconds: 2),
            backgroundColor: colors.ink,
          ),
        );
      setState(() => _selected = null);
      return;
    }
    showModalBottomSheet(
      context: context,
      backgroundColor: colors.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => _StateSheet(gov: g, logos: _logos),
    ).whenComplete(() {
      if (mounted) setState(() => _selected = null);
    });
  }

  void _showInfo() {
    final colors = civicColors(context);
    showModalBottomSheet(
      context: context,
      backgroundColor: colors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _Grabber(),
              Text(
                tr('How to read this map'),
                style: GoogleFonts.lora(
                  color: colors.ink,
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 10),
              for (final line in [
                tr(
                  'Pick a year on the timeline to travel through every Lok Sabha general election.',
                ),
                tr(
                  'Each state is coloured by the party that won the most of its Lok Sabha seats that year. Tap a state for its full result.',
                ),
                tr(
                  'Where state-by-state results for a year aren’t recorded yet, the map stays grey — the national result below still applies.',
                ),
                tr(
                  'Overall results count the seats with a recorded party result. Percentages are shares of those seats.',
                ),
                tr(
                  'Prime Ministers and their terms are from the public record.',
                ),
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 7, right: 10),
                        child: Icon(
                          Icons.circle,
                          size: 6,
                          color: colors.accent,
                        ),
                      ),
                      Expanded(
                        child: Text(
                          line,
                          style: GoogleFonts.publicSans(
                            color: colors.inkSoft,
                            fontSize: 14,
                            height: 1.45,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _retry() {
    setState(() => _geoFuture = widget.loadShapes());
    _loadAll();
  }

  @override
  Widget build(BuildContext context) {
    final colors = civicColors(context);
    // Read here, above the SafeArea, which takes it off for the page inside.
    final statusBar = MediaQuery.paddingOf(context).top;
    return Scaffold(
      backgroundColor: colors.page,
      body: SafeArea(
        bottom: false,
        child: FutureBuilder<List<StateShape>>(
          future: _geoFuture,
          builder: (context, geoSnap) {
            final shapes = geoSnap.data;
            final header = _Header(colors: colors, onInfo: _showInfo);
            if (geoSnap.hasError || (_ready && _error)) {
              return Column(
                children: [
                  header,
                  Expanded(
                    child: _ErrorView(colors: colors, onRetry: _retry),
                  ),
                ],
              );
            }
            if (shapes == null || !_ready) {
              return Column(
                children: [
                  header,
                  Expanded(
                    child: Center(
                      child: CircularProgressIndicator(color: colors.accent),
                    ),
                  ),
                ],
              );
            }
            final year = _year!;
            final hasStates = _stateYears.contains(year);
            final map = _MapPanel(
              // The states as they stood at this election.
              shapes: statesForElection(shapes, year),
              colors: colors,
              colorFor: _colorFor,
              selected: _selected,
              onTapState: _openState,
              loading: _loadingStates,
              // In a year with results, a state without one held no
              // election (or has none recorded): striped, so it stands out.
              noResult: hasStates && !_loadingStates && _govByName.isNotEmpty
                  ? (norm) => _govFor(norm) == null
                  : null,
              onPrevious: _stepper(-1),
              onNext: _stepper(1),
              busyPrevious: _loadingStates && _stepDir < 0,
              busyNext: _loadingStates && _stepDir > 0,
              note: hasStates
                  ? null
                  : trf(
                      'State-by-state results for {year} aren’t available yet',
                      {'year': '$year'},
                    ),
            );
            final years = _years;
            final timeline = LayoutBuilder(
              builder: (context, c) {
                final bannerH = c.maxWidth * _Banner.aspect;
                // As in the design, the wave runs across the artwork's lower
                // part, which fades into the page behind it.
                final top = bannerH - 40 - bannerH * 0.33;
                return SizedBox(
                  // The artwork has faded out by the foot of the timeline, so the
                  // block ends there and the map takes the rest.
                  height: top + _Timeline.height,
                  child: Stack(
                    children: [
                      Positioned(
                        left: 0,
                        right: 0,
                        top: 0,
                        height: bannerH,
                        // Below the wave the artwork is gone: dark, like the page.
                        child: _Banner(
                          fadeTo: ((top + 32) / bannerH).clamp(0.3, 1.0),
                        ),
                      ),
                      Positioned(
                        left: 0,
                        right: 0,
                        top: top,
                        height: _Timeline.height,
                        child: _Timeline(
                          years: years,
                          selected: year,
                          colors: colors,
                          onPick: (y) {
                            _stepDir = 0;
                            _pickYear(y);
                          },
                          onScrub: (y) {
                            _stepDir = 0;
                            _scrubYear(y);
                          },
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
            // One screen, no scrolling, on every phone: the map takes what the
            // header, the timeline and the cards leave it, and a short screen
            // sets the cards closer to leave it more. An iPhone SE, the
            // window an iPad gives this iPhone app and a 360pt Android used
            // to get a page twice their height, the results below the fold.
            // Only at large text sizes, or on a screen too short for a map
            // at all, does the page scroll instead of squeezing.
            return LayoutBuilder(
              builder: (context, constraints) {
                final page = constraints.maxHeight + statusBar;
                final cards = _BottomCards(
                  colors: colors,
                  year: year,
                  election: _election,
                  ordinal: _election == null
                      ? null
                      : _elections.indexOf(_election!) + 1,
                  primeMinisters: _election == null
                      ? const []
                      : _pmsFor(_election!),
                  logos: _logos,
                  compact: page < PoliticalMapPage.compactBelow,
                );
                final roomy =
                    constraints.maxHeight >=
                        PoliticalMapPage._oneScreenMinHeight &&
                    MediaQuery.textScalerOf(context).scale(1) <= 1.15;
                if (roomy) {
                  return Column(
                    children: [
                      header,
                      timeline,
                      Expanded(child: map),
                      cards,
                    ],
                  );
                }
                return SingleChildScrollView(
                  child: Column(
                    children: [
                      header,
                      timeline,
                      SizedBox(height: 380, child: map),
                      cards,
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
}

class _Header extends StatelessWidget {
  final AppColorScheme colors;
  final VoidCallback onInfo;
  const _Header({required this.colors, required this.onInfo});

  @override
  Widget build(BuildContext context) {
    final c = colors;
    final title = FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text(
        tr('India Political Time Machine'),
        maxLines: 1,
        style: GoogleFonts.publicSans(
          color: c.ink,
          fontSize: 21,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.3,
        ),
      ),
    );
    final subtitle = FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text(
        tr('See how India voted over the years. Tap a state for details.'),
        maxLines: 1,
        style: GoogleFonts.publicSans(color: c.inkSoft, fontSize: 12.5),
      ),
    );
    final info = IconButton(
      tooltip: tr('How to read this map'),
      onPressed: onInfo,
      icon: Icon(Icons.info_outline_rounded, color: c.accent),
    );
    // The Map tab has the bottom menu to leave by, and no way back to show.
    if (AppTabObserver.isTabRoot(context)) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(8, 6, 8, 2),
        child: Row(
          children: [
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [title, const SizedBox(height: 2), subtitle],
              ),
            ),
            info,
          ],
        ),
      );
    }
    // The map opened from Elections keeps its way back, on the title's line
    // and level with it.
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 2, 8, 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 40,
            child: Row(
              children: [
                AppBackButton(),
                Expanded(child: title),
                info,
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 48, right: 48),
            child: subtitle,
          ),
        ],
      ),
    );
  }
}

/// The artwork above the timeline: Prime Ministers and Parliament House in
/// a tricolour wash. A fixed illustration, fading into the page at its foot.
class _Banner extends StatelessWidget {
  /// Where, as a fraction of its height, the artwork has faded to black.
  final double fadeTo;
  const _Banner({this.fadeTo = 1});

  /// Height over width of the artwork.
  static const aspect = 480 / 1280;

  static const grey = ColorFilter.matrix([
    0.2126,
    0.7152,
    0.0722,
    0,
    0,
    0.2126,
    0.7152,
    0.0722,
    0,
    0,
    0.2126,
    0.7152,
    0.0722,
    0,
    0,
    0,
    0,
    0,
    1,
    0,
  ]);

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (r) => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: const [Colors.black, Colors.black, Colors.transparent],
        stops: [0, fadeTo * 0.7, fadeTo],
      ).createShader(r),
      child: Image.asset(timelineBanner, fit: BoxFit.fill),
    ),
  );
}

/// Every election year as a node on a gentle wave, coloured from blue in the
/// past to gold today. Tap a node to travel there, or slide along the wave
/// to pass through the years.
class _Timeline extends StatelessWidget {
  static const height = 62.0;

  final List<int> years; // oldest first
  final int selected;
  final AppColorScheme colors;
  final ValueChanged<int> onPick;

  /// A year reached by sliding, which may be one of many in quick succession.
  final ValueChanged<int> onScrub;

  const _Timeline({
    required this.years,
    required this.selected,
    required this.colors,
    required this.onPick,
    required this.onScrub,
  });

  static const _stops = [
    Color(0xFF3B82F6),
    Color(0xFF8B5CF6),
    Color(0xFFEC4899),
    Color(0xFFF97316),
    Color(0xFFFACC15),
  ];

  static Color colorAt(double t) {
    final scaled = t.clamp(0.0, 1.0) * (_stops.length - 1);
    final i = scaled.floor().clamp(0, _stops.length - 2);
    return Color.lerp(_stops[i], _stops[i + 1], scaled - i)!;
  }

  @override
  Widget build(BuildContext context) {
    if (years.isEmpty) return const SizedBox(height: 8);
    return SizedBox(
      height: height,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final geo = _TimelineGeometry(years.length, constraints.biggest);
          return Semantics(
            label: trf('Election year {year}. {n} elections.', {
              'year': '$selected',
              'n': '${years.length}',
            }),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (d) {
                var best = 0;
                var bestD = double.infinity;
                for (var i = 0; i < years.length; i++) {
                  final dd = (geo.node(i) - d.localPosition).distanceSquared;
                  if (dd < bestD) {
                    bestD = dd;
                    best = i;
                  }
                }
                onPick(years[best]);
              },
              // Sliding follows the finger across, wherever it drifts up or
              // down, and picks the year beneath it.
              onHorizontalDragStart: (d) =>
                  onScrub(years[geo.nearestAcross(d.localPosition.dx)]),
              onHorizontalDragUpdate: (d) =>
                  onScrub(years[geo.nearestAcross(d.localPosition.dx)]),
              child: CustomPaint(
                size: constraints.biggest,
                painter: _TimelinePainter(
                  years: years,
                  selected: selected,
                  geo: geo,
                  ink: colors.ink,
                  inkSoft: colors.inkSoft,
                  bg: colors.bg,
                  accent: colors.accent,
                  onAccent: colors.onAccent,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _TimelineGeometry {
  final int count;
  final Size size;
  _TimelineGeometry(this.count, this.size);

  static const _padX = 22.0;
  static const _baseY = 28.0;
  static const _ampY = 9.0;

  double get _base => _baseY;
  double get _amp => _ampY;

  Offset node(int i) {
    final t = count == 1 ? 0.5 : i / (count - 1);
    final x = _padX + t * (size.width - _padX * 2);
    final y = _base - math.sin(2 * math.pi * 1.4 * t - math.pi / 2) * _amp;
    return Offset(x, y);
  }

  /// The node closest to [x], going by position across only.
  int nearestAcross(double x) {
    if (count == 1) return 0;
    final t = (x - _padX) / (size.width - _padX * 2);
    return (t * (count - 1)).round().clamp(0, count - 1);
  }
}

class _TimelinePainter extends CustomPainter {
  final List<int> years;
  final int selected;
  final _TimelineGeometry geo;
  final Color ink, inkSoft, bg, accent, onAccent;

  _TimelinePainter({
    required this.years,
    required this.selected,
    required this.geo,
    required this.ink,
    required this.inkSoft,
    required this.bg,
    required this.accent,
    required this.onAccent,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final n = years.length;
    // The line, drawn in short segments so it can shift colour along its way.
    for (var i = 0; i < n - 1; i++) {
      final a = geo.node(i), b = geo.node(i + 1);
      final mid = Offset((a.dx + b.dx) / 2, (a.dy + b.dy) / 2);
      final t = n == 1 ? 0.0 : (i + 0.5) / (n - 1);
      final seg = Path()
        ..moveTo(a.dx, a.dy)
        ..quadraticBezierTo(mid.dx, mid.dy, b.dx, b.dy);
      canvas.drawPath(
        seg,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 8
          ..strokeCap = StrokeCap.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4)
          ..color = _Timeline.colorAt(t).withValues(alpha: 0.55),
      );
      canvas.drawPath(
        seg,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round
          ..color = _Timeline.colorAt(t),
      );
    }
    final sel = years.indexOf(selected);
    final spacing = n > 1 ? geo.node(1).dx - geo.node(0).dx : size.width;
    final labelSize = spacing < 22 ? 9.0 : 10.0;

    // Labels go on the lower row when there's room, otherwise the upper row,
    // otherwise they're left out; the selected year is placed first, in a pill.
    final placed = <Rect>[];
    TextPainter label(int i, bool isSel) => TextPainter(
      text: TextSpan(
        text: '${years[i]}',
        style: TextStyle(
          color: isSel ? onAccent : ink,
          fontSize: isSel ? 11 : labelSize,
          fontWeight: isSel ? FontWeight.w800 : FontWeight.w600,
          // Labels above the line sit on the artwork.
          shadows: isSel
              ? null
              : const [Shadow(color: Color(0xCC000000), blurRadius: 3)],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    for (var i = 0; i < n; i++) {
      final p = geo.node(i);
      final t = n == 1 ? 0.0 : i / (n - 1);
      final isSel = i == sel;
      if (isSel) {
        canvas.drawCircle(
          p,
          11,
          Paint()..color = accent.withValues(alpha: 0.25),
        );
        canvas.drawCircle(
          p,
          8,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..color = accent,
        );
        canvas.drawCircle(p, 3.5, Paint()..color = ink);
      } else {
        canvas.drawCircle(p, 5, Paint()..color = _Timeline.colorAt(t));
      }
    }

    final order = [
      if (sel >= 0) sel,
      for (var i = 0; i < n; i++)
        if (i != sel) i,
    ];
    for (final i in order) {
      final p = geo.node(i);
      final isSel = i == sel;
      final tp = label(i, isSel);
      final x = (p.dx - tp.width / 2).clamp(2.0, size.width - tp.width - 2);
      final below = p.dy + (isSel ? 12 : 8);
      final above = p.dy - 8 - tp.height;
      for (final y in isSel ? [below] : [below, above]) {
        final rect = isSel
            ? Rect.fromLTWH(x - 7, y - 2, tp.width + 14, tp.height + 4)
            : Rect.fromLTWH(x, y, tp.width, tp.height);
        if (placed.any((r) => r.overlaps(rect.inflate(1.5)))) continue;
        placed.add(rect);
        if (isSel) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(rect, const Radius.circular(999)),
            Paint()..color = accent,
          );
        }
        tp.paint(canvas, Offset(x, y));
        break;
      }
    }
  }

  @override
  bool shouldRepaint(_TimelinePainter old) =>
      old.selected != selected ||
      old.years != years ||
      old.geo.size != geo.size ||
      old.ink != ink ||
      old.accent != accent;
}

class _MapPanel extends StatelessWidget {
  final List<StateShape> shapes;
  final AppColorScheme colors;
  final Color Function(String) colorFor;
  final String? selected;
  final ValueChanged<String> onTapState;
  final bool loading;
  final String? note;

  /// True for states with no result this year, drawn striped; null when
  /// the year has no state results at all.
  final bool Function(String normName)? noResult;

  /// Step to the election before or after; null at the ends.
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  /// The button whose tap is still loading.
  final bool busyPrevious;
  final bool busyNext;

  const _MapPanel({
    required this.shapes,
    required this.colors,
    required this.colorFor,
    required this.selected,
    required this.onTapState,
    required this.loading,
    required this.note,
    this.noResult,
    required this.onPrevious,
    required this.onNext,
    this.busyPrevious = false,
    this.busyNext = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.zero,
      child: Stack(
        fit: StackFit.expand,
        children: [
          IndiaMap(
            shapes: shapes,
            colorOf: colorFor,
            onTapState: onTapState,
            selectedState: selected,
            borderColor: colors.bg,
            highlightColor: colors.ink,
            hatchOf: noResult,
            hatchColor: colors.inkSoft,
          ),
          // What the stripes mean, shown only when some state has them.
          if (noResult != null &&
              shapes.any((s) => noResult!(normaliseStateName(s.name))))
            Positioned(top: 6, right: 10, child: _StripeLegend(colors: colors)),
          // Previous and next election, at the map's edges over open sea so
          // they don't cover a state.
          Align(
            alignment: const Alignment(-1, 0.3),
            child: _StepButton(
              colors: colors,
              icon: Icons.chevron_left_rounded,
              tooltip: tr('Previous election'),
              onPressed: onPrevious,
              busy: busyPrevious,
            ),
          ),
          Align(
            alignment: const Alignment(1, 0.3),
            child: _StepButton(
              colors: colors,
              icon: Icons.chevron_right_rounded,
              tooltip: tr('Next election'),
              onPressed: onNext,
              busy: busyNext,
            ),
          ),
          if (loading)
            Positioned(
              top: 0,
              left: 40,
              right: 40,
              child: LinearProgressIndicator(
                minHeight: 2.5,
                backgroundColor: Colors.transparent,
                valueColor: AlwaysStoppedAnimation(colors.accent),
              ),
            ),
          if (note != null)
            Positioned(
              left: 0,
              right: 0,
              bottom: 6,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: colors.surface.withValues(alpha: 0.94),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: colors.border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.info_outline_rounded,
                        size: 15,
                        color: colors.inkSoft,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          note!,
                          style: GoogleFonts.publicSans(
                            color: colors.inkSoft,
                            fontSize: 12,
                          ),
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
}

class _StripeLegend extends StatelessWidget {
  final AppColorScheme colors;
  const _StripeLegend({required this.colors});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
    decoration: BoxDecoration(
      color: colors.surface.withValues(alpha: 0.92),
      borderRadius: BorderRadius.circular(999),
      border: Border.all(color: colors.border),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 16,
          height: 12,
          child: CustomPaint(painter: _StripeSwatch(colors.inkSoft)),
        ),
        const SizedBox(width: 6),
        Text(
          tr('No election or result'),
          style: GoogleFonts.publicSans(
            color: colors.inkSoft,
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    ),
  );
}

class _StripeSwatch extends CustomPainter {
  final Color color;
  _StripeSwatch(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(3),
    );
    canvas.save();
    canvas.clipRRect(rect);
    final line = Paint()
      ..color = color.withValues(alpha: 0.75)
      ..strokeWidth = 1.2;
    for (var x = -size.height; x < size.width; x += 5) {
      canvas.drawLine(Offset(x, size.height), Offset(x + size.height, 0), line);
    }
    canvas.restore();
    canvas.drawRRect(
      rect,
      Paint()
        ..style = PaintingStyle.stroke
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_StripeSwatch old) => old.color != color;
}

class _StepButton extends StatefulWidget {
  final AppColorScheme colors;
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  /// This button's tap is still loading: its arrow gives way to a spinner,
  /// its ring lights up and it pulses until the results arrive.
  final bool busy;

  const _StepButton({
    required this.colors,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.busy = false,
  });

  @override
  State<_StepButton> createState() => _StepButtonState();
}

class _StepButtonState extends State<_StepButton>
    with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 650),
  );
  bool _down = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(_StepButton old) {
    super.didUpdateWidget(old);
    _sync();
  }

  /// Pulses while busy, unless the reader has asked for less motion.
  void _sync() {
    final animate = widget.busy && !MediaQuery.disableAnimationsOf(context);
    if (animate && !_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    } else if (!animate && (_pulse.isAnimating || _pulse.value != 0)) {
      _pulse.animateTo(0, duration: const Duration(milliseconds: 150));
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors;
    final busy = widget.busy;
    final enabled = widget.onPressed != null;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      // Shrinks under the finger, springs back, then swells and settles in a
      // slow pulse while its results load.
      child: Listener(
        onPointerDown: enabled ? (_) => setState(() => _down = true) : null,
        onPointerUp: (_) => setState(() => _down = false),
        onPointerCancel: (_) => setState(() => _down = false),
        child: AnimatedScale(
          scale: _down ? 0.86 : 1,
          duration: const Duration(milliseconds: 110),
          curve: Curves.easeOut,
          child: ScaleTransition(
            scale: Tween(
              begin: 1.0,
              end: 1.16,
            ).animate(CurvedAnimation(parent: _pulse, curve: Curves.easeInOut)),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: busy
                    ? [
                        BoxShadow(
                          color: colors.accent.withValues(alpha: 0.45),
                          blurRadius: 14,
                        ),
                      ]
                    : const [],
              ),
              child: IconButton(
                tooltip: widget.tooltip,
                onPressed: widget.onPressed,
                iconSize: 28,
                // The same teal outline as the page's other round buttons.
                style: IconButton.styleFrom(
                  backgroundColor: colors.bg.withValues(alpha: 0.7),
                  foregroundColor: colors.accent,
                  disabledBackgroundColor: colors.bg.withValues(alpha: 0.4),
                  disabledForegroundColor: colors.accent.withValues(alpha: 0.3),
                  side: BorderSide(
                    color: enabled
                        ? colors.accent
                        : colors.accent.withValues(alpha: 0.3),
                    width: 1.4,
                  ),
                  minimumSize: const Size(44, 44),
                ),
                icon: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  transitionBuilder: (child, animation) => ScaleTransition(
                    scale: animation,
                    child: FadeTransition(opacity: animation, child: child),
                  ),
                  child: busy
                      ? SizedBox(
                          key: const ValueKey('busy'),
                          width: 28,
                          height: 28,
                          child: Padding(
                            padding: const EdgeInsets.all(4),
                            child: CircularProgressIndicator(
                              strokeWidth: 2.4,
                              color: colors.accent,
                            ),
                          ),
                        )
                      : Icon(widget.icon, key: const ValueKey('arrow')),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The national result for the chosen year, beside the year itself.
/// A party's logo on white inside a ring of its colour; a dot of that colour
/// where there is no logo. Either way it takes the same room.
class _PartyMark extends StatelessWidget {
  final String? logo;
  final Color color;
  final double size;
  final double dot;
  const _PartyMark({
    required this.logo,
    required this.color,
    required this.size,
    required this.dot,
  });

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: Center(
      child: logo == null
          ? Container(
              width: dot,
              height: dot,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            )
          : Container(
              width: size,
              height: size,
              padding: EdgeInsets.all(size * 0.14),
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                border: Border.all(color: color, width: size * 0.08),
              ),
              child: ClipOval(
                child: CachedNetworkImage(
                  imageUrl: logo!,
                  fit: BoxFit.contain,
                  fadeInDuration: const Duration(milliseconds: 120),
                  errorWidget: (ctx, url, err) => const SizedBox.shrink(),
                ),
              ),
            ),
    ),
  );
}

/// Opens an election's details: every party's result and, when any are
/// given, its Prime Ministers. Null when the election has no results to show.
VoidCallback? _detailsOpener(
  BuildContext context,
  AppColorScheme colors,
  ElectionRecord? election,
  int? ordinal,
  List<PrimeMinisterTerm> primeMinisters,
  Map<String, String> logos,
) {
  if (election == null || election.results.isEmpty) return null;
  return () => showModalBottomSheet(
    context: context,
    backgroundColor: colors.surface,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (_) => _ElectionSheet(
      election: election,
      ordinal: ordinal,
      primeMinisters: primeMinisters,
      logos: logos,
    ),
  );
}

class _BottomCards extends StatelessWidget {
  final AppColorScheme colors;
  final int year;
  final ElectionRecord? election;
  final int? ordinal;
  final List<PrimeMinisterTerm> primeMinisters;
  final Map<String, String> logos;

  /// Set closer, for a short screen.
  final bool compact;

  const _BottomCards({
    required this.colors,
    required this.year,
    required this.election,
    required this.ordinal,
    required this.primeMinisters,
    required this.logos,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final results = _Results(
      colors: colors,
      year: year,
      election: election,
      logos: logos,
      compact: compact,
      // The results on their own; the Prime Ministers are on the other card.
      onOpen: _detailsOpener(
        context,
        colors,
        election,
        ordinal,
        const [],
        logos,
      ),
    );
    _YearCard yearCard({required bool narrow}) => _YearCard(
      colors: colors,
      year: year,
      election: election,
      ordinal: ordinal,
      primeMinisters: primeMinisters,
      logos: logos,
      compact: compact,
      narrow: narrow,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: LayoutBuilder(
        builder: (context, constraints) {
          // Side by side on every phone, a 360pt Android and an iPhone SE
          // as much as an iPhone 17; stacked only at large text sizes.
          if (constraints.maxWidth < 300 ||
              MediaQuery.textScalerOf(context).scale(1) > 1.15) {
            return Column(
              children: [
                results,
                const SizedBox(height: 10),
                yearCard(narrow: false),
              ],
            );
          }
          final yearCardNarrow = constraints.maxWidth < 360;
          // Side by side at the same width and height.
          return EqualHeightRow(
            children: [
              Expanded(child: results),
              const SizedBox(width: 10),
              Expanded(child: yearCard(narrow: yearCardNarrow)),
            ],
          );
        },
      ),
    );
  }
}

class _Card extends StatelessWidget {
  final AppColorScheme colors;
  final Widget child;
  final bool compact;
  const _Card({
    required this.colors,
    required this.child,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.fromLTRB(12, compact ? 7 : 9, 12, compact ? 7 : 9),
    decoration: BoxDecoration(
      color: colors.surface,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: colors.border),
    ),
    child: child,
  );
}

class _Results extends StatelessWidget {
  final AppColorScheme colors;
  final int year;
  final ElectionRecord? election;

  /// Opens the election's details from anywhere on the card.
  final VoidCallback? onOpen;
  final Map<String, String> logos;

  /// Set closer, for a short screen.
  final bool compact;
  const _Results({
    required this.colors,
    required this.year,
    required this.election,
    required this.onOpen,
    required this.logos,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = colors;
    final all = [...?election?.results]
      ..sort((a, b) => b.seatsWon.compareTo(a.seatsWon));
    final total = all.fold<int>(0, (s, r) => s + r.seatsWon);
    const top = 3;
    final shown = all.take(top).toList();
    final rest = all.skip(top).fold<int>(0, (s, r) => s + r.seatsWon);
    final restCount = math.max(all.length - top, 0);

    final card = _Card(
      colors: c,
      compact: compact,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    trf('Overall Results ({year})', {'year': '$year'}),
                    maxLines: 1,
                    style: GoogleFonts.publicSans(
                      color: c.ink,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              if (total > 0) ...[
                const SizedBox(width: 8),
                Text(
                  trf('{n} seats', {'n': '$total'}),
                  style: GoogleFonts.publicSans(
                    color: c.ink,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ],
          ),
          SizedBox(height: compact ? 6 : 10),
          if (all.isEmpty)
            Text(
              trf('No national result recorded for {year}.', {'year': '$year'}),
              style: GoogleFonts.publicSans(color: c.inkSoft, fontSize: 12.5),
            )
          else ...[
            for (final r in shown)
              _ResultLine(
                colors: c,
                // The party's abbreviation (BJP, INC), which the API sends
                // as its code, rather than a name that wraps in a narrow row.
                label: r.partyCode ?? r.partyName,
                color: _partyColor(r.partyColors, r.partyCode ?? r.partyName),
                logo: logos[_logoKey(r.partyCode)],
                seats: r.seatsWon,
                total: total,
                compact: compact,
              ),
            if (restCount > 0)
              _ResultLine(
                colors: c,
                label: trf('Others ({n})', {'n': '$restCount'}),
                color: _kNeutral,
                seats: rest,
                total: total,
                compact: compact,
              ),
          ],
        ],
      ),
    );
    if (onOpen == null) return card;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onOpen,
      child: card,
    );
  }
}

class _ResultLine extends StatelessWidget {
  final AppColorScheme colors;
  final String label;
  final Color color;
  final String? logo;
  final int seats;
  final int total;
  final bool compact;

  const _ResultLine({
    required this.colors,
    required this.label,
    required this.color,
    this.logo,
    required this.seats,
    required this.total,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = colors;
    final share = total == 0 ? 0.0 : seats / total;
    // The name has the full width of its own line; the numbers sit at the
    // end of the bar beneath it.
    return Padding(
      padding: EdgeInsets.only(bottom: compact ? 3 : 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _PartyMark(logo: logo, color: color, size: 20, dot: 9),
          const SizedBox(width: 7),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.publicSans(color: c.ink, fontSize: 11.5),
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: share,
                          minHeight: 4,
                          backgroundColor: c.surface2,
                          valueColor: AlwaysStoppedAnimation(color),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 32,
                      child: Text(
                        '$seats',
                        textAlign: TextAlign.right,
                        style: GoogleFonts.publicSans(
                          color: c.ink,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 40,
                      child: Text(
                        '${(share * 100).toStringAsFixed(1)}%',
                        textAlign: TextAlign.right,
                        style: GoogleFonts.publicSans(
                          color: c.inkSoft,
                          fontSize: 10.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _YearCard extends StatelessWidget {
  /// Tall enough that this card matches the results card beside it.
  static const _photoHeight = 143.0;

  /// On a short screen, as tall as the results card beside it, set closer
  /// there too, so the map keeps the rest and neither card has a gap.
  static const _compactPhotoHeight = 120.0;

  final AppColorScheme colors;
  final int year;
  final ElectionRecord? election;
  final int? ordinal;
  final List<PrimeMinisterTerm> primeMinisters;
  final Map<String, String> logos;

  /// Set closer, for a short screen.
  final bool compact;

  /// Half of a phone under 380pt wide: a narrower photo, so a long name
  /// such as "Jawaharlal" keeps its line rather than breaking mid-word.
  final bool narrow;

  const _YearCard({
    required this.colors,
    required this.year,
    required this.election,
    required this.ordinal,
    required this.primeMinisters,
    required this.logos,
    this.compact = false,
    this.narrow = false,
  });

  static String date(DateTime d) => englishDate('d MMM y').format(d);

  static String term(PrimeMinisterTerm t) =>
      '${date(t.start)} – ${t.end == null ? tr('present') : date(t.end!)}';

  static String _ordinal(int n) {
    final mod100 = n % 100;
    if (mod100 >= 11 && mod100 <= 13) return '${n}th';
    return switch (n % 10) {
      1 => '${n}st',
      2 => '${n}nd',
      3 => '${n}rd',
      _ => '${n}th',
    };
  }

  @override
  Widget build(BuildContext context) {
    final c = colors;
    final photoHeight = compact ? _compactPhotoHeight : _photoHeight;
    // The Prime Minister the election returned; for an election newer than
    // the list, the first to hold office in its term.
    var lead = leadPrimeMinister(year);
    if (lead == null) {
      for (final t in primeMinisters) {
        if (!t.acting) {
          lead = t;
          break;
        }
      }
    }
    final openDetails = _detailsOpener(
      context,
      c,
      election,
      ordinal,
      primeMinisters,
      logos,
    );
    final card = _Card(
      colors: c,
      compact: compact,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '$year',
                      style: GoogleFonts.publicSans(
                        color: c.ink,
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        height: 1.1,
                      ),
                    ),
                  ),
                ],
              ),
              if (ordinal != null) ...[
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  // One line, as the FittedBox draws it: left to wrap, the
                  // line measured two on a narrow phone, and the cards side
                  // by side were made that much taller than either needed.
                  child: Text(
                    trf('{nth} Lok Sabha Election', {
                      'nth': _ordinal(ordinal!),
                      'n': '$ordinal',
                    }),
                    maxLines: 1,
                    softWrap: false,
                    style: GoogleFonts.publicSans(
                      color: c.ink,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
              if (lead != null) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Container(height: 1, color: c.border),
                ),
                Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: ColorFiltered(
                        colorFilter: _Banner.grey,
                        child: Image.asset(
                          portraitFor(lead, year),
                          width: narrow ? 56 : 72,
                          height: photoHeight,
                          fit: BoxFit.cover,
                          alignment: const Alignment(0, -0.6),
                        ),
                      ),
                    ),
                    const SizedBox(width: 9),
                    // Name and term, with the way into the details at the
                    // bottom right.
                    Expanded(
                      child: SizedBox(
                        height: photoHeight,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Spacer(),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  localName(lead.name),
                                  maxLines: 2,
                                  style: GoogleFonts.publicSans(
                                    color: c.ink,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    height: 1.15,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    '${lead.partyShort} · ${term(lead)}',
                                    style: GoogleFonts.publicSans(
                                      color: c.inkSoft,
                                      fontSize: 11,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const Spacer(),
                            if (openDetails != null)
                              Align(
                                alignment: Alignment.bottomRight,
                                child: SizedBox(
                                  width: 30,
                                  height: 30,
                                  child: IconButton.outlined(
                                    tooltip: tr('View details'),
                                    padding: EdgeInsets.zero,
                                    iconSize: 16,
                                    style: IconButton.styleFrom(
                                      foregroundColor: c.accent,
                                      side: BorderSide(
                                        color: c.accent,
                                        width: 1.4,
                                      ),
                                    ),
                                    onPressed: openDetails,
                                    icon: const Icon(
                                      Icons.arrow_forward_rounded,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ],
      ),
    );
    if (openDetails == null) return card;
    // The whole card opens the details, as its button does.
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: openDetails,
      child: card,
    );
  }
}

/// Every party's national result for one election.
class _ElectionSheet extends StatelessWidget {
  final ElectionRecord election;
  final int? ordinal;
  final List<PrimeMinisterTerm> primeMinisters;
  final Map<String, String> logos;
  const _ElectionSheet({
    required this.election,
    required this.ordinal,
    required this.primeMinisters,
    required this.logos,
  });

  @override
  Widget build(BuildContext context) {
    final c = civicColors(context);
    final results = [...election.results]
      ..sort((a, b) => b.seatsWon.compareTo(a.seatsWon));
    final total = results.fold<int>(0, (s, r) => s + r.seatsWon);
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      builder: (_, controller) => ListView(
        controller: controller,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
        children: [
          const _Grabber(),
          Text(
            localElectionName(election.name),
            style: GoogleFonts.lora(
              color: c.ink,
              fontSize: 21,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            [
              if (ordinal != null)
                trf('{nth} Lok Sabha election', {
                  'nth': _YearCard._ordinal(ordinal!),
                  'n': '$ordinal',
                }),
              trf('{n} seats with a recorded result', {'n': '$total'}),
            ].join(' · '),
            style: GoogleFonts.publicSans(color: c.inkSoft, fontSize: 13),
          ),
          if (primeMinisters.isNotEmpty) ...[
            const SizedBox(height: 18),
            Text(
              primeMinisters.length == 1
                  ? tr('PRIME MINISTER')
                  : tr('PRIME MINISTERS THIS LOK SABHA'),
              style: GoogleFonts.publicSans(
                color: c.accent,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.1,
              ),
            ),
            const SizedBox(height: 10),
            for (final t in primeMinisters)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  children: [
                    ClipOval(
                      child: Image.asset(
                        portraitFor(t, election.year),
                        width: 44,
                        height: 44,
                        fit: BoxFit.cover,
                        alignment: const Alignment(0, -0.6),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            t.acting
                                ? trf('{name} (acting)', {
                                    'name': localName(t.name),
                                  })
                                : localName(t.name),
                            style: GoogleFonts.publicSans(
                              color: c.ink,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            '${localName(t.party)} · ${_YearCard.term(t)}',
                            style: GoogleFonts.publicSans(
                              color: c.inkSoft,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            Text(
              tr('RESULT'),
              style: GoogleFonts.publicSans(
                color: c.accent,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.1,
              ),
            ),
          ],
          const SizedBox(height: 14),
          for (final r in results) ...[
            Row(
              children: [
                _PartyMark(
                  logo: logos[_logoKey(r.partyCode)],
                  color: _partyColor(r.partyColors, r.partyCode ?? r.partyName),
                  size: 30,
                  dot: 11,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    r.partyCode ?? r.partyName,
                    style: GoogleFonts.publicSans(color: c.ink, fontSize: 14),
                  ),
                ),
                Text(
                  '${r.seatsWon}',
                  style: GoogleFonts.publicSans(
                    color: c.ink,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (r.voteSharePercent != null) ...[
                  const SizedBox(width: 12),
                  // Always on one line: wide enough for "100.0% vote", and
                  // scaled down rather than wrapped at large text sizes.
                  SizedBox(
                    width: 74,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Text(
                        trf('{pct}% vote', {
                          'pct': r.voteSharePercent!.toStringAsFixed(1),
                        }),
                        maxLines: 1,
                        softWrap: false,
                        style: GoogleFonts.publicSans(
                          color: c.inkSoft,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            Divider(height: 20, color: c.border),
          ],
        ],
      ),
    );
  }
}

class _StateSheet extends StatelessWidget {
  final StateGovernment gov;
  final Map<String, String> logos;
  const _StateSheet({required this.gov, required this.logos});

  @override
  Widget build(BuildContext context) {
    final c = civicColors(context);
    final results = [...gov.results]
      ..sort((a, b) => b.seatsWon.compareTo(a.seatsWon));
    final denom =
        gov.totalAssemblySeats ??
        (results.isEmpty ? 1 : results.first.seatsWon);

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _Grabber(),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        localName(gov.stateName),
                        style: GoogleFonts.lora(
                          color: c.ink,
                          fontSize: 21,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        trf('Largest party: {party}', {
                          'party': gov.rulingLabel,
                        }),
                        style: GoogleFonts.publicSans(
                          color: c.inkSoft,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: c.surface2,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${gov.electionYear}',
                    style: GoogleFonts.publicSans(
                      color: c.inkSoft,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            for (final r in results) ...[
              _StateResultRow(
                result: r,
                denom: denom,
                // The logo sent with the result, or else the party's own.
                logo: (r.logoImageUrl?.isNotEmpty ?? false)
                    ? r.logoImageUrl
                    : logos[_logoKey(r.partyCode)],
              ),
              const SizedBox(height: 12),
            ],
            Text(
              gov.totalAssemblySeats != null
                  ? trf('{n} Lok Sabha seats · bars show seats won', {
                      'n': '${gov.totalAssemblySeats}',
                    })
                  : tr('Bars show seats won'),
              style: GoogleFonts.publicSans(color: c.inkFaint, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}

class _StateResultRow extends StatelessWidget {
  final StatePartyResult result;
  final int denom;
  final String? logo;
  const _StateResultRow({
    required this.result,
    required this.denom,
    required this.logo,
  });

  @override
  Widget build(BuildContext context) {
    final c = civicColors(context);
    final brand = _partyColor(result.colors, result.partyCode ?? result.label);
    final frac = denom <= 0 ? 0.0 : (result.seatsWon / denom).clamp(0.0, 1.0);
    final vote = result.voteSharePercent;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _PartyMark(logo: logo, color: brand, size: 30, dot: 12),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                result.label,
                style: GoogleFonts.publicSans(
                  color: c.ink,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Text(
              result.seatsWon == 1
                  ? tr('1 seat')
                  : trf('{n} seats', {'n': '${result.seatsWon}'}),
              style: GoogleFonts.publicSans(color: c.ink, fontSize: 13),
            ),
            if (vote != null) ...[
              const SizedBox(width: 10),
              Text(
                '${vote.toStringAsFixed(1)}%',
                style: GoogleFonts.publicSans(color: c.inkSoft, fontSize: 12),
              ),
            ],
          ],
        ),
        const SizedBox(height: 7),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: frac,
            minHeight: 7,
            backgroundColor: c.surface2,
            valueColor: AlwaysStoppedAnimation(brand),
          ),
        ),
      ],
    );
  }
}

class _Grabber extends StatelessWidget {
  const _Grabber();

  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      width: 40,
      height: 4,
      margin: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        color: civicColors(context).border,
        borderRadius: BorderRadius.circular(2),
      ),
    ),
  );
}

class _ErrorView extends StatelessWidget {
  final AppColorScheme colors;
  final VoidCallback onRetry;
  const _ErrorView({required this.colors, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final c = colors;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(
                color: c.accentSoft,
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.public_off_rounded, size: 38, color: c.accent),
            ),
            const SizedBox(height: 18),
            Text(
              "Couldn't load the political map",
              textAlign: TextAlign.center,
              style: GoogleFonts.lora(
                color: c.ink,
                fontSize: 20,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: onRetry,
              style: FilledButton.styleFrom(
                backgroundColor: c.accent,
                foregroundColor: c.onAccent,
                minimumSize: const Size(140, 48),
              ),
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}

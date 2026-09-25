import '../../../../core/widgets/civic_widgets.dart';
import 'package:flutter/material.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/party_colors.dart';
import '../../data/india_geo.dart';
import '../../data/repositories/map_repository.dart';
import '../../domain/entities/state_government.dart';
import '../widgets/india_map.dart';

const Color _kNoData = Color(0xFFE2E6EC);
const Color _kNeutral = Color(0xFF7A8699);

class PoliticalMapPage extends StatefulWidget {
  const PoliticalMapPage({super.key});

  @override
  State<PoliticalMapPage> createState() => _PoliticalMapPageState();
}

class _PoliticalMapPageState extends State<PoliticalMapPage> {
  final _repo = MapRepository(ApiClient());

  // The state outlines never change, so they are loaded exactly once and are
  // NOT tied to the government-data future. Switching house/year only refetches
  // the (small) government data — the map itself is never torn down, which is
  // what previously caused the whole screen to blink to a spinner.
  late final Future<List<StateShape>> _geoFuture;

  // General (Lok Sabha) elections lead by default — they carry the most weight
  // for a national political read.
  String _house = 'lok_sabha'; // 'assembly' | 'lok_sabha'
  int? _year; // null = latest; otherwise "as of" this election year

  List<int> _years = const [];
  List<StateGovernment> _govs = const [];
  Map<String, StateGovernment> _govByName = const {};

  bool _dataLoading = false; // a refresh is in flight (map stays painted)
  bool _firstLoaded = false; // first government payload has arrived
  bool _dataError = false;
  String? _selected;

  @override
  void initState() {
    super.initState();
    _geoFuture = loadIndiaStates();
    _fetchData(refreshYears: true);
  }

  /// Fetches the government data for the current house/year. Keeps whatever is
  /// already on screen until the new payload lands, so transitions are seamless.
  Future<void> _fetchData({bool refreshYears = false}) async {
    setState(() {
      _dataLoading = true;
      _dataError = false;
    });
    try {
      final govs = await _repo.getStateGovernments(year: _year, house: _house);
      final years = refreshYears ? await _repo.getYears(house: _house) : _years;
      if (!mounted) return;
      setState(() {
        _govs = govs;
        _govByName = {
          for (final g in govs) normaliseStateName(g.stateName): g,
        };
        if (refreshYears) _years = years;
        _dataLoading = false;
        _firstLoaded = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _dataLoading = false;
        _firstLoaded = true;
        _dataError = true;
      });
    }
  }

  void _setHouse(String house) {
    if (_house == house) return;
    setState(() {
      _house = house;
      _year = null; // reset to latest; year set changes per house
      _selected = null;
    });
    _fetchData(refreshYears: true);
  }

  /// Moves through the available election years. [direction] is +1 for newer,
  /// -1 for older. The years list is newest-first.
  void _stepYear(int direction) {
    if (_years.isEmpty) return;
    final current = _year ?? _years.first;
    final idx = _years.indexOf(current);
    if (idx < 0) return;
    final next = idx - direction; // newest-first, so newer = smaller index
    if (next < 0 || next >= _years.length) return;
    setState(() {
      _year = _years[next];
      _selected = null;
    });
    _fetchData();
  }

  bool get _isLokSabha =>
      _house == 'lok_sabha' || _house == 'general' || _house == 'ls';

  Color _colorFor(String norm) {
    final g = _govByName[norm];
    if (g == null) return _kNoData;
    return partyBrandColor(g.rulingPartyColors, fallback: _kNeutral);
  }

  void _onTapState(String norm, AppColorScheme colors) {
    final g = _govByName[norm];
    setState(() => _selected = norm);
    if (g == null) {
      final what = _isLokSabha ? 'general election' : 'assembly';
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('No $what result for this state',
                style: AppTypography.body(Colors.white, size: 13)),
            duration: const Duration(seconds: 2),
            backgroundColor: colors.ink,
          ),
        );
      return;
    }
    showModalBottomSheet(
      context: context,
      backgroundColor: colors.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => _StateSheet(gov: g, isLokSabha: _isLokSabha, colors: colors),
    ).whenComplete(() {
      if (mounted) setState(() => _selected = null);
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = civicColors(context);
    return Scaffold(
      backgroundColor: colors.bg,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Header(colors: colors),
            Expanded(
              child: FutureBuilder<List<StateShape>>(
                future: _geoFuture,
                builder: (context, geoSnap) {
                  // First paint waits for the outlines AND the first data load.
                  if (geoSnap.connectionState != ConnectionState.done ||
                      !_firstLoaded) {
                    if (geoSnap.hasError || (_dataError && _govs.isEmpty)) {
                      return _ErrorView(
                        colors: colors,
                        onRetry: () => _fetchData(refreshYears: true),
                      );
                    }
                    return Center(
                        child: CircularProgressIndicator(color: colors.accent));
                  }
                  if (_dataError && _govs.isEmpty) {
                    return _ErrorView(
                      colors: colors,
                      onRetry: () => _fetchData(refreshYears: true),
                    );
                  }
                  return _MapBody(
                    shapes: geoSnap.data!,
                    govs: _govs,
                    colors: colors,
                    selected: _selected,
                    house: _house,
                    isLokSabha: _isLokSabha,
                    years: _years,
                    selectedYear: _year,
                    loading: _dataLoading,
                    onHouseChanged: _setHouse,
                    onStepYear: _stepYear,
                    colorFor: _colorFor,
                    onTapState: (n) => _onTapState(n, colors),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final AppColorScheme colors;
  const _Header({required this.colors});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.of(context).maybePop(),
            child: Icon(Icons.arrow_back_ios_new, size: 18, color: colors.ink),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Political Map',
                    style: AppTypography.headline(colors.ink, size: 22)),
                const SizedBox(height: 2),
                Text('Largest party by state · pick election & year',
                    style: AppTypography.caption(colors.inkSoft)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MapBody extends StatelessWidget {
  final List<StateShape> shapes;
  final List<StateGovernment> govs;
  final AppColorScheme colors;
  final String? selected;
  final String house;
  final bool isLokSabha;
  final List<int> years;
  final int? selectedYear;
  final bool loading;
  final ValueChanged<String> onHouseChanged;
  final ValueChanged<int> onStepYear;
  final Color Function(String) colorFor;
  final ValueChanged<String> onTapState;

  const _MapBody({
    required this.shapes,
    required this.govs,
    required this.colors,
    required this.selected,
    required this.house,
    required this.isLokSabha,
    required this.years,
    required this.selectedYear,
    required this.loading,
    required this.onHouseChanged,
    required this.onStepYear,
    required this.colorFor,
    required this.onTapState,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Election type — General (Lok Sabha) leads and is selected by default.
          _ElectionTypeToggle(
              house: house, colors: colors, onChanged: onHouseChanged),
          const SizedBox(height: 14),
          // Hero year + story-style progress dots. Swipe here or on the map.
          _YearSwiper(
            years: years,
            selected: selectedYear,
            colors: colors,
            onStep: onStepYear,
          ),
          const SizedBox(height: 12),
          // Horizontal swipes on the map step through election years: swipe left
          // for a newer election, right for an older one.
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragEnd: (d) {
              final v = d.primaryVelocity ?? 0;
              if (v.abs() < 120) return;
              onStepYear(v < 0 ? 1 : -1);
            },
            child: Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: colors.border),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(15),
                child: AspectRatio(
                  aspectRatio: 0.86,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      // The map is kept on screen across refreshes; only its fill
                      // colours change once new data arrives — no blink to blank.
                      IndiaMap(
                        shapes: shapes,
                        colorOf: colorFor,
                        onTapState: onTapState,
                        selectedState: selected,
                        borderColor: colors.surface,
                      ),
                      // A hairline progress bar signals a refresh without hiding
                      // the map.
                      Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        child: AnimatedOpacity(
                          opacity: loading ? 1 : 0,
                          duration: const Duration(milliseconds: 180),
                          child: LinearProgressIndicator(
                            minHeight: 2.5,
                            backgroundColor: Colors.transparent,
                            valueColor: AlwaysStoppedAnimation(colors.accent),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Row(
              children: [
                Icon(Icons.touch_app_outlined, size: 13, color: colors.inkFaint),
                const SizedBox(width: 5),
                Expanded(
                  child: Text('Tap a state for details · swipe the map to change year',
                      style: AppTypography.caption(colors.inkFaint)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          _Legend(govs: govs, colors: colors),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: colors.surface2,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline, size: 15, color: colors.inkFaint),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    isLokSabha
                        ? 'Each state is coloured by the party that won the most '
                            'Lok Sabha seats there in the selected general '
                            'election. Swipe the map or pick a year above to travel '
                            'through elections.'
                        : 'Each state is coloured by the single party that won the '
                            'most seats in its assembly election as of the selected '
                            'year. In coalition states the governing alliance may differ.',
                    style: AppTypography.caption(colors.inkSoft),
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

/// Election-type selector. General (Lok Sabha) is placed first and is the
/// default, giving the national-level result top billing; Assembly is secondary.
class _ElectionTypeToggle extends StatelessWidget {
  final String house;
  final AppColorScheme colors;
  final ValueChanged<String> onChanged;

  const _ElectionTypeToggle({
    required this.house,
    required this.colors,
    required this.onChanged,
  });

  bool get _isLokSabha =>
      house == 'lok_sabha' || house == 'general' || house == 'ls';

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: colors.surface2,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          _seg(l.t('map.general'), 'lok_sabha', Icons.account_balance, _isLokSabha),
          _seg(l.t('map.assembly'), 'assembly', Icons.location_city,
              house == 'assembly'),
        ],
      ),
    );
  }

  Widget _seg(String label, String value, IconData icon, bool selected) {
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onChanged(value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(
            color: selected ? colors.surface : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.06),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          alignment: Alignment.center,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: selected ? colors.accent : colors.inkSoft),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodyMed(
                      selected ? colors.ink : colors.inkSoft, size: 13.5),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Modern, swipe-first year navigator. The year itself is the hero: it sits big
/// and centred, animating in the direction of travel as you swipe (here or on
/// the map). Faint chevrons hint the gesture and double as a tap fallback, and a
/// story-style segmented bar underneath indicates position across the full run
/// of elections. Convention throughout: left = newer, right = older.
class _YearSwiper extends StatefulWidget {
  final List<int> years; // newest-first
  final int? selected; // null = latest
  final AppColorScheme colors;
  final ValueChanged<int> onStep; // +1 newer, -1 older

  const _YearSwiper({
    required this.years,
    required this.selected,
    required this.colors,
    required this.onStep,
  });

  @override
  State<_YearSwiper> createState() => _YearSwiperState();
}

class _YearSwiperState extends State<_YearSwiper> {
  // Direction the hero year slides in from on change. With left = newer, moving
  // to a newer year slides in from the left (-1); older slides in from the
  // right (+1).
  double _dir = 1;

  int get _n => widget.years.length;

  int get _idx {
    final current = widget.selected ?? widget.years.first;
    return widget.years.indexOf(current).clamp(0, _n - 1);
  }

  @override
  void didUpdateWidget(covariant _YearSwiper old) {
    super.didUpdateWidget(old);
    final oldY = old.selected ?? (old.years.isEmpty ? 0 : old.years.first);
    final newY = widget.selected ?? (widget.years.isEmpty ? 0 : widget.years.first);
    if (newY != oldY) _dir = newY > oldY ? -1 : 1;
  }

  void _step(int d) {
    final idx = _idx;
    // Newest-first list: newer = smaller index. Guard the ends.
    if (d > 0 && idx <= 0) return;
    if (d < 0 && idx >= _n - 1) return;
    widget.onStep(d);
  }

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors;
    if (widget.years.isEmpty) return const SizedBox.shrink();

    final idx = _idx;
    final year = widget.years[idx];
    final canNewer = idx > 0;
    final canOlder = idx < _n - 1;
    // Left = newer, so position from the left is the newest-first index itself:
    // segment 0 = newest, segment n-1 = oldest.
    final isLatest = idx == 0;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onHorizontalDragEnd: (d) {
        final v = d.primaryVelocity ?? 0;
        if (v.abs() < 100) return;
        _step(v < 0 ? 1 : -1); // swipe left = newer, right = older
      },
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _chevron(Icons.chevron_left, canNewer, () => _step(1)),
              const SizedBox(width: 10),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 260),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                transitionBuilder: (child, anim) => ClipRect(
                  child: SlideTransition(
                    position: Tween<Offset>(
                      begin: Offset(0.35 * _dir, 0),
                      end: Offset.zero,
                    ).animate(anim),
                    child: FadeTransition(opacity: anim, child: child),
                  ),
                ),
                child: Row(
                  key: ValueKey(year),
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Text('$year',
                        style: AppTypography.headline(colors.ink, size: 26)),
                    if (isLatest) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding:
                            const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: colors.accent.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          context.l10n.t('map.latest'),
                          style: AppTypography.caption(colors.accent).copyWith(
                              fontSize: 10, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 10),
              _chevron(Icons.chevron_right, canOlder, () => _step(-1)),
            ],
          ),
          const SizedBox(height: 10),
          // Story-style segmented position indicator (newest → oldest). Segments
          // from the newest up to the current year fill with accent, so you can
          // read at a glance how far back in history you are.
          SizedBox(
            height: 4,
            child: Row(
              children: [
                for (int i = 0; i < _n; i++) ...[
                  Expanded(
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      height: i == idx ? 4 : 3,
                      decoration: BoxDecoration(
                        color: i <= idx
                            ? colors.accent
                            : colors.inkFaint.withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  if (i < _n - 1) const SizedBox(width: 3),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _chevron(IconData icon, bool enabled, VoidCallback onTap) {
    return GestureDetector(
      onTap: enabled ? onTap : null,
      behavior: HitTestBehavior.opaque,
      child: Icon(
        icon,
        size: 24,
        color: enabled
            ? widget.colors.inkFaint
            : widget.colors.inkFaint.withValues(alpha: 0.22),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  final List<StateGovernment> govs;
  final AppColorScheme colors;
  const _Legend({required this.govs, required this.colors});

  @override
  Widget build(BuildContext context) {
    final byParty = <String, Color>{};
    for (final g in govs) {
      byParty.putIfAbsent(
        g.rulingLabel,
        () => partyBrandColor(g.rulingPartyColors, fallback: _kNeutral),
      );
    }
    final entries = byParty.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('LEADING PARTY',
            style: AppTypography.monoLabel(colors.inkFaint, size: 10.5)),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final e in entries)
              _LegendChip(label: e.key, color: e.value, colors: colors),
            _LegendChip(label: 'No data', color: _kNoData, colors: colors),
          ],
        ),
      ],
    );
  }
}

class _LegendChip extends StatelessWidget {
  final String label;
  final Color color;
  final AppColorScheme colors;
  const _LegendChip(
      {required this.label, required this.color, required this.colors});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 7),
          Text(label,
              style: AppTypography.caption(colors.ink)
                  .copyWith(fontWeight: FontWeight.w600, fontSize: 12)),
        ],
      ),
    );
  }
}

class _StateSheet extends StatelessWidget {
  final StateGovernment gov;
  final bool isLokSabha;
  final AppColorScheme colors;
  const _StateSheet(
      {required this.gov, required this.isLokSabha, required this.colors});

  @override
  Widget build(BuildContext context) {
    final results = [...gov.results]..sort((a, b) => b.seatsWon.compareTo(a.seatsWon));
    final denom = gov.totalAssemblySeats ??
        (results.isEmpty ? 1 : results.first.seatsWon);

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 18),
                decoration: BoxDecoration(
                  color: colors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(gov.stateName,
                          style: AppTypography.headline(colors.ink, size: 21)),
                      const SizedBox(height: 3),
                      Text(
                        'Largest party: ${gov.rulingPartyName ?? gov.rulingLabel}',
                        style: AppTypography.caption(colors.inkSoft),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                  decoration: BoxDecoration(
                    color: colors.surface2,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text('${gov.electionYear}',
                      style: AppTypography.mono(colors.inkSoft, size: 12)),
                ),
              ],
            ),
            const SizedBox(height: 18),
            for (final r in results) ...[
              _ResultRow(result: r, denom: denom, colors: colors),
              const SizedBox(height: 12),
            ],
            const SizedBox(height: 2),
            Text(
              gov.totalAssemblySeats != null
                  ? (isLokSabha
                      ? '${gov.totalAssemblySeats} Lok Sabha seats · bars show seats won'
                      : 'Assembly of ${gov.totalAssemblySeats} seats · bars show seats won')
                  : 'Bars show seats won',
              style: AppTypography.caption(colors.inkFaint),
            ),
          ],
        ),
      ),
    );
  }
}

class _ResultRow extends StatelessWidget {
  final StatePartyResult result;
  final int denom;
  final AppColorScheme colors;
  const _ResultRow(
      {required this.result, required this.denom, required this.colors});

  @override
  Widget build(BuildContext context) {
    final brand = partyBrandColor(result.colors, fallback: _kNeutral);
    final frac = denom <= 0 ? 0.0 : (result.seatsWon / denom).clamp(0.0, 1.0);
    final vote = result.voteSharePercent;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(color: brand, shape: BoxShape.circle),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Text(result.label,
                  style: AppTypography.bodyMed(colors.ink, size: 14)),
            ),
            Text('${result.seatsWon} seats',
                style: AppTypography.mono(colors.ink, size: 12.5)),
            if (vote != null) ...[
              const SizedBox(width: 10),
              Text('${vote.toStringAsFixed(1)}%',
                  style: AppTypography.mono(colors.inkFaint, size: 12)),
            ],
          ],
        ),
        const SizedBox(height: 7),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: frac,
            minHeight: 7,
            backgroundColor: colors.surface2,
            valueColor: AlwaysStoppedAnimation(brand),
          ),
        ),
      ],
    );
  }
}

class _ErrorView extends StatelessWidget {
  final AppColorScheme colors;
  final VoidCallback onRetry;
  const _ErrorView({required this.colors, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.public_off, size: 46, color: colors.inkFaint),
            const SizedBox(height: 12),
            Text("Couldn't load the political map",
                style: AppTypography.body(colors.inkSoft),
                textAlign: TextAlign.center),
            const SizedBox(height: 20),
            GestureDetector(
              onTap: onRetry,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                decoration: BoxDecoration(
                  color: colors.accent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child:
                    Text('Retry', style: AppTypography.bodyMed(colors.onAccent)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

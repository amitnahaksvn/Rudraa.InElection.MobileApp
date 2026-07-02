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

  String _house = 'assembly'; // 'assembly' | 'lok_sabha'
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
    final colors = AppColorScheme.light;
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
          // House (Assembly / Lok Sabha) toggle
          _HouseToggle(house: house, colors: colors, onChanged: onHouseChanged),
          const SizedBox(height: 12),
          // Year stepper (‹ / ›)
          _YearStepper(
            years: years,
            selected: selectedYear,
            isLokSabha: isLokSabha,
            loading: loading,
            colors: colors,
            onStep: onStepYear,
          ),
          const SizedBox(height: 12),
          Container(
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
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Text('Tap a state to see the full result',
                style: AppTypography.caption(colors.inkFaint)),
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
                            'election. Use ‹ › to travel through election years.'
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

class _HouseToggle extends StatelessWidget {
  final String house;
  final AppColorScheme colors;
  final ValueChanged<String> onChanged;

  const _HouseToggle({
    required this.house,
    required this.colors,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: colors.surface2,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          _seg(l.t('map.assembly'), 'assembly'),
          _seg(l.t('map.general'), 'lok_sabha'),
        ],
      ),
    );
  }

  Widget _seg(String label, String value) {
    final selected = house == value;
    return Expanded(
      child: GestureDetector(
        onTap: () => onChanged(value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selected ? colors.surface : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: AppTypography.bodyMed(
                selected ? colors.ink : colors.inkSoft, size: 13.5),
          ),
        ),
      ),
    );
  }
}

/// Left/right stepper through the available election years. The year list is
/// newest-first, so the ‹ button steps to an older election and › to a newer
/// one. Buttons disable at the ends of the range.
class _YearStepper extends StatelessWidget {
  final List<int> years;
  final int? selected;
  final bool isLokSabha;
  final bool loading;
  final AppColorScheme colors;
  final ValueChanged<int> onStep;

  const _YearStepper({
    required this.years,
    required this.selected,
    required this.isLokSabha,
    required this.loading,
    required this.colors,
    required this.onStep,
  });

  @override
  Widget build(BuildContext context) {
    if (years.isEmpty) return const SizedBox.shrink();
    final current = selected ?? years.first;
    final idx = years.indexOf(current);
    // Newest-first: idx 0 is the newest year, last index is the oldest.
    final canGoNewer = idx > 0;
    final canGoOlder = idx >= 0 && idx < years.length - 1;
    final isLatest = idx <= 0;

    return Container(
      height: 52,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        children: [
          _arrow(
            icon: Icons.chevron_left,
            enabled: canGoOlder,
            onTap: () => onStep(-1),
          ),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  isLokSabha ? 'GENERAL ELECTION' : 'AS OF ELECTION YEAR',
                  style: AppTypography.monoLabel(colors.inkFaint, size: 9.5),
                ),
                const SizedBox(height: 2),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '$current',
                      style: AppTypography.headline(colors.ink, size: 18),
                    ),
                    if (isLatest) ...[
                      const SizedBox(width: 7),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: colors.accent.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          context.l10n.t('map.latest'),
                          style: AppTypography.caption(colors.accent).copyWith(
                              fontSize: 10.5, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          _arrow(
            icon: Icons.chevron_right,
            enabled: canGoNewer,
            onTap: () => onStep(1),
          ),
        ],
      ),
    );
  }

  Widget _arrow({
    required IconData icon,
    required bool enabled,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: enabled ? onTap : null,
      behavior: HitTestBehavior.opaque,
      child: Container(
        width: 44,
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: enabled ? colors.surface2 : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(
          icon,
          size: 24,
          color: enabled ? colors.ink : colors.inkFaint.withValues(alpha: 0.4),
        ),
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

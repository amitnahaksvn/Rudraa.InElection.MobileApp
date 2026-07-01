import 'package:flutter/material.dart';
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

class _MapData {
  final List<StateShape> shapes;
  final Map<String, StateGovernment> govByName;
  final List<StateGovernment> govs;
  const _MapData(this.shapes, this.govByName, this.govs);
}

class _PoliticalMapPageState extends State<PoliticalMapPage> {
  late Future<_MapData> _future;
  String? _selected;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_MapData> _load() async {
    final results = await Future.wait([
      loadIndiaStates(),
      MapRepository(ApiClient()).getStateGovernments(),
    ]);
    final shapes = results[0] as List<StateShape>;
    final govs = results[1] as List<StateGovernment>;
    final byName = <String, StateGovernment>{
      for (final g in govs) normaliseStateName(g.stateName): g,
    };
    return _MapData(shapes, byName, govs);
  }

  Color _colorFor(_MapData data, String norm) {
    final g = data.govByName[norm];
    if (g == null) return _kNoData;
    return partyBrandColor(g.rulingPartyColors, fallback: _kNeutral);
  }

  void _onTapState(_MapData data, String norm, AppColorScheme colors) {
    final g = data.govByName[norm];
    setState(() => _selected = norm);
    if (g == null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('No recent assembly data for this state',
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
      builder: (_) => _StateSheet(gov: g, colors: colors),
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
              child: FutureBuilder<_MapData>(
                future: _future,
                builder: (context, snap) {
                  if (snap.connectionState != ConnectionState.done) {
                    return Center(
                        child: CircularProgressIndicator(color: colors.accent));
                  }
                  if (snap.hasError || !snap.hasData) {
                    return _ErrorView(
                      colors: colors,
                      onRetry: () => setState(() => _future = _load()),
                    );
                  }
                  return _MapBody(
                    data: snap.data!,
                    colors: colors,
                    selected: _selected,
                    colorFor: (n) => _colorFor(snap.data!, n),
                    onTapState: (n) => _onTapState(snap.data!, n, colors),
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
                Text('Largest party by state · latest assembly election',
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
  final _MapData data;
  final AppColorScheme colors;
  final String? selected;
  final Color Function(String) colorFor;
  final ValueChanged<String> onTapState;

  const _MapBody({
    required this.data,
    required this.colors,
    required this.selected,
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
          Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: colors.border),
            ),
            child: AspectRatio(
              aspectRatio: 0.86,
              child: IndiaMap(
                shapes: data.shapes,
                colorOf: colorFor,
                onTapState: onTapState,
                selectedState: selected,
                borderColor: colors.surface,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Text('Tap a state to see the full result',
                style: AppTypography.caption(colors.inkFaint)),
          ),
          const SizedBox(height: 18),
          _Legend(govs: data.govs, colors: colors),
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
                    'Each state is coloured by the single party that won the most '
                    'seats in its most recent assembly election. In coalition '
                    'states the governing alliance may differ.',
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
  final AppColorScheme colors;
  const _StateSheet({required this.gov, required this.colors});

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
                  ? 'Assembly of ${gov.totalAssemblySeats} seats · bars show seats won'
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

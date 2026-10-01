import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/party_colors.dart';
import '../../../../core/widgets/civic_widgets.dart';
import '../../../map/presentation/pages/political_map_page.dart';
import '../../../candidates/presentation/pages/candidates_page.dart';
import '../../data/election_repository.dart';
import '../../domain/election.dart';

class ElectionsPage extends StatefulWidget {
  final ElectionRepository? repository;
  const ElectionsPage({super.key, this.repository});
  @override
  State<ElectionsPage> createState() => _ElectionsPageState();
}

class _ElectionsPageState extends State<ElectionsPage> {
  late Future<List<ElectionRecord>> _future;
  late final _repo = widget.repository ?? ElectionRepository(const ApiClient());
  String _query = '';
  @override
  void initState() {
    super.initState();
    _future = _repo.getElections();
  }

  void _reload() => setState(() {
    _future = _repo.getElections();
  });
  @override
  Widget build(BuildContext context) {
    final c = civicColors(context);
    return Scaffold(
      backgroundColor: c.page,
      body: SafeArea(
        child: CivicViewport(
          child: Column(
            children: [
              const CivicHeader(
                title: 'India general elections',
                subtitle: 'Your guide to Lok Sabha contests and results.',
              ),
              CivicSearch(
                hint: 'Search a general election or year',
                onChanged: (v) => setState(() => _query = v),
              ),
              Expanded(
                child: FutureBuilder<List<ElectionRecord>>(
                  future: _future,
                  builder: (context, snap) {
                    if (snap.connectionState != ConnectionState.done) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (snap.hasError) {
                      return CivicMessage(
                        title: 'Elections could not load',
                        message: 'Check your connection and try again.',
                        onRetry: _reload,
                      );
                    }
                    final all = snap.data ?? [];
                    final items =
                        all
                            .where(
                              (e) =>
                                  e.isGeneralElection &&
                                  '${e.name} ${e.stateName ?? ''} ${e.year}'
                                      .toLowerCase()
                                      .contains(_query.trim().toLowerCase()),
                            )
                            .toList()
                          ..sort((a, b) => b.year.compareTo(a.year));
                    if (items.isEmpty) {
                      return const CivicMessage(
                        title: 'No contests found',
                        message: 'Try another election name or year.',
                      );
                    }
                    return RefreshIndicator(
                      onRefresh: () async {
                        _reload();
                        await _future;
                      },
                      child: ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
                        children: [
                          Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 12,
                            children: [
                              Text(
                                '${items.length} contests',
                                style: AppTypography.bodyMed(
                                  c.inkSoft,
                                  size: 13,
                                ),
                              ),
                              TextButton.icon(
                                onPressed: () => Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => const PoliticalMapPage(),
                                  ),
                                ),
                                icon: const Icon(Icons.map_outlined, size: 18),
                                label: Text(
                                  'Lok Sabha map',
                                  style: AppTypography.bodyMed(
                                    c.accent,
                                    size: 13,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          for (var i = 0; i < items.length; i++) ...[
                            if (i == 0 || items[i].year != items[i - 1].year)
                              Padding(
                                padding: const EdgeInsets.only(
                                  top: 8,
                                  bottom: 14,
                                ),
                                child: Row(
                                  children: [
                                    Text(
                                      '${items[i].year}',
                                      style: AppTypography.headline(
                                        c.ink,
                                        size: 22,
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(child: Divider(color: c.border)),
                                  ],
                                ),
                              ),
                            ElectionResultCard(election: items[i]),
                          ],
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Recorded seat distribution stays visible; the full breakdown is expandable.
class ElectionResultCard extends StatelessWidget {
  final ElectionRecord election;
  const ElectionResultCard({super.key, required this.election});
  @override
  Widget build(BuildContext context) {
    final e = election, c = civicColors(context);
    final results = [...e.results]
      ..sort((a, b) => b.seatsWon.compareTo(a.seatsWon));
    final seats = results.fold<int>(0, (sum, r) => sum + r.seatsWon);
    final positive = results.where((r) => r.seatsWon > 0).toList();
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Material(
        color: c.surface,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _label(
                        context,
                        e.type == 'LokSabha'
                            ? 'Lok Sabha'
                            : e.type == 'Assembly'
                            ? 'Assembly'
                            : e.type,
                      ),
                      _label(context, e.status),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(e.name, style: AppTypography.headline(c.ink, size: 21)),
                  const SizedBox(height: 8),
                  Text(
                    '${e.stateName ?? 'India'}${e.electionDate == null ? '' : ' • ${DateFormat.yMMMd().format(e.electionDate!)}'}',
                    style: AppTypography.caption(c.inkSoft),
                  ),
                  const SizedBox(height: 22),
                  if (seats > 0) ...[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '$seats',
                          style: AppTypography.headline(c.ink, size: 30),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 3),
                            child: Text(
                              'seats in recorded results',
                              style: AppTypography.caption(c.inkSoft),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Semantics(
                      label:
                          'Recorded seat distribution. Expand party results for the full breakdown.',
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(5),
                        child: SizedBox(
                          height: 12,
                          child: Row(
                            children: [
                              for (final r in positive)
                                Expanded(
                                  flex: r.seatsWon,
                                  child: Container(
                                    color: partyBrandColor(
                                      r.partyColors,
                                      fallback: c.accent,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 16,
                      runSpacing: 8,
                      children: [
                        for (final r in positive.take(3))
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: partyBrandColor(
                                    r.partyColors,
                                    fallback: c.accent,
                                  ),
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  '${r.partyCode ?? r.partyName} ${r.seatsWon}',
                                  style: AppTypography.bodyMed(
                                    c.inkSoft,
                                    size: 12,
                                  ),
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ] else
                    Text(
                      results.isEmpty
                          ? 'Party results not yet recorded'
                          : 'No seats in recorded party results',
                      style: AppTypography.body(c.inkSoft, size: 13),
                    ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
            if (results.isNotEmpty)
              Theme(
                data: Theme.of(
                  context,
                ).copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  key: PageStorageKey(e.id),
                  tilePadding: const EdgeInsets.symmetric(horizontal: 18),
                  title: Text(
                    'Party results (${results.length})',
                    style: AppTypography.bodyMed(c.accent, size: 13),
                  ),
                  childrenPadding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
                  children: [
                    for (final r in results)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    r.partyName,
                                    style: AppTypography.bodyMed(
                                      c.ink,
                                      size: 13,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Text(
                                  '${r.seatsWon} seats',
                                  style: AppTypography.bodyMed(c.ink, size: 13),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            LinearProgressIndicator(
                              value: seats <= 0
                                  ? 0
                                  : (r.seatsWon / seats).clamp(0, 1),
                              minHeight: 5,
                              color: partyBrandColor(
                                r.partyColors,
                                fallback: c.accent,
                              ),
                              backgroundColor: c.surface2,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            if (r.voteSharePercent != null)
                              Align(
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  '${r.voteSharePercent!.toStringAsFixed(1)}% recorded vote share',
                                  style: AppTypography.caption(c.inkSoft),
                                ),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            Divider(height: 1, color: c.border),
            InkWell(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) =>
                      CandidatesPage(electionId: e.id, electionName: e.name),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 16,
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.people_outline_rounded,
                      size: 19,
                      color: c.inkSoft,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'View candidates (${e.candidateCount})',
                        style: AppTypography.bodyMed(c.ink, size: 13),
                      ),
                    ),
                    Icon(
                      Icons.arrow_forward_rounded,
                      size: 18,
                      color: c.accent,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _label(BuildContext context, String text) {
    final c = civicColors(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: c.surface2,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(text, style: AppTypography.bodyMed(c.inkSoft, size: 11)),
    );
  }
}

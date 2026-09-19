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
  const ElectionsPage({super.key});
  @override
  State<ElectionsPage> createState() => _ElectionsPageState();
}

class _ElectionsPageState extends State<ElectionsPage> {
  late Future<List<ElectionRecord>> _future;
  String _type = 'All', _query = '';
  @override
  void initState() {
    super.initState();
    _future = ElectionRepository(ApiClient()).getElections();
  }

  void _reload() =>
      setState(() => _future = ElectionRepository(ApiClient()).getElections());
  @override
  Widget build(BuildContext context) {
    final c = civicColors(context);
    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: Column(
          children: [
            const CivicHeader(
              title: 'Elections',
              subtitle:
                  'Explore each contest, its recorded results and the people on the ballot.',
            ),
            CivicSearch(
              hint: 'Search an election, state or year',
              onChanged: (v) => setState(() => _query = v),
            ),
            CivicFilters(
              options: const {
                'All': 'All contests',
                'LokSabha': 'Lok Sabha',
                'Assembly': 'Assembly',
              },
              selected: _type,
              onSelected: (v) => setState(() => _type = v),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                tileColor: c.accentSoft,
                leading: Icon(Icons.map_outlined, color: c.accent),
                title: const Text('Explore the political map'),
                trailing: const Icon(Icons.arrow_forward),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const PoliticalMapPage()),
                ),
              ),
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
                  final items = all
                      .where(
                        (e) =>
                            (_type == 'All' || e.type == _type) &&
                            '${e.name} ${e.stateName ?? ''} ${e.year}'
                                .toLowerCase()
                                .contains(_query.trim().toLowerCase()),
                      )
                      .toList();
                  if (items.isEmpty) {
                    return const CivicMessage(
                      title: 'No contests found',
                      message: 'Try another name or select all contests.',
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
                        Text(
                          '${items.length} recorded elections',
                          style: AppTypography.caption(c.inkSoft),
                        ),
                        const SizedBox(height: 12),
                        ...items.map((e) => _ElectionPanel(election: e)),
                      ],
                    ),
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

class _ElectionPanel extends StatelessWidget {
  final ElectionRecord election;
  const _ElectionPanel({required this.election});
  @override
  Widget build(BuildContext context) {
    final e = election, c = civicColors(context);
    final seats = e.results.fold<int>(0, (sum, r) => sum + r.seatsWon);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: c.surface,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: ExpansionTile(
          key: PageStorageKey(e.id),
          tilePadding: const EdgeInsets.all(16),
          leading: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: c.accentSoft,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text('${e.year}', style: AppTypography.bodyMed(c.accent)),
          ),
          title: Text(e.name, style: AppTypography.bodyMed(c.ink)),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              '${e.stateName ?? 'India'} • ${e.status}${e.electionDate == null ? '' : '\n${DateFormat.yMMMd().format(e.electionDate!)}'}',
              style: AppTypography.caption(c.inkSoft),
            ),
          ),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          children: [
            if (e.results.isEmpty)
              const CivicNote(
                'Party results have not been recorded for this contest.',
              )
            else ...[
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  '$seats seats in recorded party results',
                  style: AppTypography.caption(c.inkSoft),
                ),
              ),
              const SizedBox(height: 10),
              ...e.results.map((r) {
                final brand = partyBrandColor(
                  r.partyColors,
                  fallback: c.accent,
                );
                return Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              r.partyName,
                              style: AppTypography.bodyMed(c.ink, size: 13),
                            ),
                          ),
                          Text(
                            '${r.seatsWon} seats',
                            style: AppTypography.bodyMed(c.ink, size: 13),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      LinearProgressIndicator(
                        value: seats == 0 ? 0 : r.seatsWon / seats,
                        minHeight: 6,
                        color: brand,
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
                );
              }),
            ],
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) =>
                      CandidatesPage(electionId: e.id, electionName: e.name),
                ),
              ),
              icon: const Icon(Icons.people_outline),
              label: Text('View candidates (${e.candidateCount})'),
            ),
          ],
        ),
      ),
    );
  }
}

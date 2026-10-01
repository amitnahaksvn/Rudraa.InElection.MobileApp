import 'package:flutter/material.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/party_colors.dart';
import '../../../../core/widgets/civic_widgets.dart';
import '../../data/manifesto_repository.dart';
import '../../domain/entities/manifesto.dart';
import '../widgets/promise_distribution.dart';
import 'manifesto_detail_page.dart';

class ManifestoPage extends StatefulWidget {
  const ManifestoPage({super.key});
  @override
  State<ManifestoPage> createState() => _ManifestoPageState();
}

class _ManifestoPageState extends State<ManifestoPage> {
  late Future<List<Manifesto>> _future;
  String _level = 'all', _query = '';
  int? _year;
  @override
  void initState() {
    super.initState();
    _future = ManifestoRepository(ApiClient()).getManifestos();
  }

  void _reload() => setState(
    () => _future = ManifestoRepository(ApiClient()).getManifestos(),
  );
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
                title: 'Manifesto tracker',
                subtitle: 'What was promised. What progress is recorded.',
              ),
              CivicSearch(
                hint: 'Search a party, state or promise',
                onChanged: (v) => setState(() => _query = v),
              ),
              CivicFilters(
                options: const {
                  'all': 'All manifestos',
                  'national': 'National',
                  'state': 'State',
                },
                selected: _level,
                onSelected: (v) => setState(() => _level = v),
              ),
              Expanded(
                child: FutureBuilder<List<Manifesto>>(
                  future: _future,
                  builder: (context, snap) {
                    if (snap.connectionState != ConnectionState.done) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (snap.hasError) {
                      return CivicMessage(
                        title: 'Manifestos could not load',
                        message: 'Check your connection and try again.',
                        onRetry: _reload,
                      );
                    }
                    final all = snap.data ?? [];
                    final years =
                        all.map((m) => m.electionYear).toSet().toList()
                          ..sort((a, b) => b.compareTo(a));
                    final items =
                        all
                            .where(
                              (m) =>
                                  (_level == 'all' || m.level.name == _level) &&
                                  (_year == null || m.electionYear == _year) &&
                                  '${m.partyName} ${m.partyCode} ${m.stateName ?? ''} ${m.promises.map((p) => p.title).join(' ')}'
                                      .toLowerCase()
                                      .contains(_query.trim().toLowerCase()),
                            )
                            .toList()
                          ..sort(
                            (a, b) => b.electionYear.compareTo(a.electionYear),
                          );
                    return RefreshIndicator(
                      onRefresh: () async {
                        _reload();
                        await _future;
                      },
                      child: ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                        children: [
                          DropdownButtonFormField<int>(
                            initialValue: _year,
                            decoration: const InputDecoration(
                              labelText: 'Election year',
                              border: OutlineInputBorder(),
                            ),
                            items: [
                              const DropdownMenuItem(
                                value: null,
                                child: Text('All years'),
                              ),
                              ...years.map(
                                (v) => DropdownMenuItem(
                                  value: v,
                                  child: Text('$v'),
                                ),
                              ),
                            ],
                            onChanged: (v) => setState(() => _year = v),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            '${items.length} manifestos • ${items.fold<int>(0, (sum, m) => sum + m.total)} tracked promises',
                            style: AppTypography.caption(c.inkSoft),
                          ),
                          const SizedBox(height: 12),
                          if (items.isEmpty)
                            const CivicMessage(
                              title: 'No manifestos match',
                              message: 'Try another party, year or level.',
                            ),
                          ...items.map(
                            (m) => Padding(
                              padding: const EdgeInsets.only(bottom: 16),
                              child: Material(
                                color: c.surface,
                                borderRadius: BorderRadius.circular(16),
                                clipBehavior: Clip.antiAlias,
                                child: InkWell(
                                  onTap: () => Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          ManifestoDetailPage(manifesto: m),
                                    ),
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.all(18),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Container(
                                              padding: const EdgeInsets.all(10),
                                              decoration: BoxDecoration(
                                                color: partyBrandColor(
                                                  m.partyColors,
                                                  fallback: c.accent,
                                                ).withValues(alpha: .12),
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                              ),
                                              child: Text(
                                                m.partyAbbreviation ??
                                                    m.partyCode,
                                                style: AppTypography.bodyMed(
                                                  c.ink,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    m.partyName,
                                                    style:
                                                        AppTypography.bodyMed(
                                                          c.ink,
                                                        ),
                                                  ),
                                                  Text(
                                                    '${m.stateName ?? 'National'} • ${m.electionYear}',
                                                    style:
                                                        AppTypography.caption(
                                                          c.inkSoft,
                                                        ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            const Icon(Icons.chevron_right),
                                          ],
                                        ),
                                        const SizedBox(height: 16),
                                        Text(
                                          m.title,
                                          style: AppTypography.headline(
                                            c.ink,
                                            size: 19,
                                          ),
                                        ),
                                        const SizedBox(height: 20),
                                        Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.center,
                                          children: [
                                            Text(
                                              m.total == 0
                                                  ? '—'
                                                  : '${m.completed}',
                                              style: AppTypography.headline(
                                                c.ink,
                                                size: 36,
                                              ),
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Text(
                                                'of ${m.total} tracked promises\nrecorded as completed',
                                                style: AppTypography.caption(
                                                  c.inkSoft,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 16),
                                        PromiseDistribution(
                                          promises: m.promises,
                                        ),
                                        const SizedBox(height: 18),
                                        Divider(height: 1, color: c.border),
                                        const SizedBox(height: 14),
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                'Review promises & evidence',
                                                style: AppTypography.bodyMed(
                                                  c.accent,
                                                  size: 13,
                                                ),
                                              ),
                                            ),
                                            Icon(
                                              Icons.arrow_forward_rounded,
                                              color: c.accent,
                                              size: 18,
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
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

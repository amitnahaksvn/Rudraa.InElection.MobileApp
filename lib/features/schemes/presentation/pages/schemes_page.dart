import 'package:flutter/material.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/civic_widgets.dart';
import '../../data/scheme_repository.dart';
import '../../domain/entities/scheme.dart';
import '../widgets/scheme_card.dart';
import 'eligibility_check_page.dart';
import 'scheme_detail_page.dart';

class SchemesPage extends StatefulWidget {
  const SchemesPage({super.key});
  @override
  State<SchemesPage> createState() => _SchemesPageState();
}

class _SchemesPageState extends State<SchemesPage> {
  late Future<List<Scheme>> _future;
  String _level = 'all', _query = '', _category = 'all';
  String? _state;
  @override
  void initState() {
    super.initState();
    _future = SchemeRepository(ApiClient()).getSchemes();
  }

  void _reload() =>
      setState(() => _future = SchemeRepository(ApiClient()).getSchemes());
  @override
  Widget build(BuildContext context) {
    final c = civicColors(context);
    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: Column(
          children: [
            const CivicHeader(
              title: 'Government schemes',
              subtitle:
                  'Discover support, understand the requirements and find your next step.',
            ),
            CivicSearch(
              hint: 'Search schemes or benefits',
              onChanged: (v) => setState(() => _query = v),
            ),
            CivicFilters(
              options: const {
                'all': 'All schemes',
                'national': 'National',
                'state': 'State',
              },
              selected: _level,
              onSelected: (v) => setState(() {
                _level = v;
                _state = null;
              }),
            ),
            Expanded(
              child: FutureBuilder<List<Scheme>>(
                future: _future,
                builder: (context, snap) {
                  if (snap.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snap.hasError) {
                    return CivicMessage(
                      title: 'Schemes could not load',
                      message: 'Check your connection and try again.',
                      onRetry: _reload,
                    );
                  }
                  final all = snap.data ?? [];
                  final categories = all.map((s) => s.category).toSet().toList()
                    ..sort();
                  final states = <String, String>{
                    for (final s in all)
                      if (s.stateCode != null)
                        s.stateCode!: s.stateName ?? s.stateCode!,
                  };
                  final visible = all
                      .where(
                        (s) =>
                            (_level == 'all' || s.level == _level) &&
                            (_category == 'all' || s.category == _category) &&
                            (_state == null || s.stateCode == _state) &&
                            '${s.name} ${s.shortName ?? ''} ${s.benefits.join(' ')} ${s.category}'
                                .toLowerCase()
                                .contains(_query.trim().toLowerCase()),
                      )
                      .toList();
                  return RefreshIndicator(
                    onRefresh: () async {
                      _reload();
                      await _future;
                    },
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                      children: [
                        Material(
                          color: c.accentSoft,
                          borderRadius: BorderRadius.circular(14),
                          child: ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            leading: Icon(
                              Icons.fact_check_outlined,
                              color: c.accent,
                            ),
                            title: const Text('Find schemes for me'),
                            subtitle: const Text(
                              'A short check based on your circumstances',
                            ),
                            trailing: const Icon(Icons.arrow_forward),
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const EligibilityCheckPage(),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        DropdownButtonFormField<String>(
                          initialValue: _category,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Area of support',
                            border: OutlineInputBorder(),
                          ),
                          items: [
                            const DropdownMenuItem(
                              value: 'all',
                              child: Text('All categories'),
                            ),
                            ...categories.map(
                              (v) => DropdownMenuItem(value: v, child: Text(v)),
                            ),
                          ],
                          onChanged: (v) =>
                              setState(() => _category = v ?? 'all'),
                        ),
                        if (_level != 'national') ...[
                          const SizedBox(height: 12),
                          DropdownButtonFormField<String>(
                            key: ValueKey(_level),
                            initialValue: _state,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'State schemes',
                              border: OutlineInputBorder(),
                            ),
                            items: [
                              const DropdownMenuItem(
                                value: null,
                                child: Text('All states'),
                              ),
                              ...(states.entries.toList()..sort(
                                    (a, b) => a.value.compareTo(b.value),
                                  ))
                                  .map(
                                    (e) => DropdownMenuItem(
                                      value: e.key,
                                      child: Text(e.value),
                                    ),
                                  ),
                            ],
                            onChanged: (v) => setState(() => _state = v),
                          ),
                        ],
                        const SizedBox(height: 16),
                        Text(
                          '${visible.length} schemes',
                          style: AppTypography.caption(c.inkSoft),
                        ),
                        const SizedBox(height: 12),
                        if (visible.isEmpty)
                          const CivicMessage(
                            title: 'No schemes match',
                            message:
                                'Try another category, state or search term.',
                          ),
                        ...visible.map(
                          (s) => Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: SchemeCard(
                              scheme: s,
                              colors: c,
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => SchemeDetailPage(scheme: s),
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
    );
  }
}

import 'package:flutter/material.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/civic_widgets.dart';
import '../../../candidates/presentation/pages/candidates_page.dart';
import '../../../finance/presentation/pages/donors_page.dart';
import '../../../manifesto/presentation/pages/manifesto_page.dart';
import '../../../parties/presentation/pages/party_list_page.dart';
import '../../../schemes/presentation/pages/schemes_page.dart';
import '../../../schemes/presentation/pages/eligibility_check_page.dart';
import 'elections_page.dart';

class ExplorePage extends StatelessWidget {
  const ExplorePage({super.key});
  @override
  Widget build(BuildContext context) {
    final c = civicColors(context);
    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 840),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
              children: [
                Text('Explore', style: AppTypography.bodyMed(c.accent)),
                const SizedBox(height: 12),
                Text(
                  'Public life.\nA clearer picture.',
                  style: AppTypography.display(
                    c.ink,
                  ).copyWith(fontSize: 34, height: 1.13),
                ),
                const SizedBox(height: 12),
                Text(
                  'Get to know the people, promises and decisions that shape your everyday life.',
                  style: AppTypography.body(c.inkSoft),
                ),
                const SizedBox(height: 24),
                Material(
                  color: c.accentSoft,
                  borderRadius: BorderRadius.circular(20),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () => _open(context, const EligibilityCheckPage()),
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Row(
                        children: [
                          Icon(
                            Icons.volunteer_activism_outlined,
                            color: c.accent,
                            size: 32,
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'What support could I get?',
                                  style: AppTypography.headline(
                                    c.ink,
                                    size: 19,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Check schemes against your circumstances',
                                  style: AppTypography.caption(c.inkSoft),
                                ),
                              ],
                            ),
                          ),
                          Icon(Icons.arrow_forward_rounded, color: c.accent),
                        ],
                      ),
                    ),
                  ),
                ),
                _group(context, 'Know your representatives', [
                  _Destination(
                    'Political parties',
                    'People, ideas and electoral records',
                    Icons.groups_outlined,
                    const PartyListPage(),
                  ),
                  _Destination(
                    'Candidates',
                    'Explore the record behind a name',
                    Icons.badge_outlined,
                    const CandidatesPage(),
                  ),
                ]),
                _group(context, 'Promises and public support', [
                  _Destination(
                    'Manifesto tracker',
                    'What was promised. What is recorded.',
                    Icons.fact_check_outlined,
                    const ManifestoPage(),
                  ),
                  _Destination(
                    'Government schemes',
                    'Benefits, requirements and how to apply',
                    Icons.volunteer_activism_outlined,
                    const SchemesPage(),
                  ),
                ]),
                _group(context, 'Elections and money', [
                  _Destination(
                    'Elections',
                    'Contests, results and the political map',
                    Icons.how_to_vote_outlined,
                    const ElectionsPage(),
                  ),
                  _Destination(
                    'Political funding',
                    'Trace recorded contributions to parties',
                    Icons.account_balance_outlined,
                    const DonorsPage(),
                  ),
                ]),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _group(BuildContext context, String title, List<_Destination> items) {
    final c = civicColors(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 28, bottom: 10),
          child: Text(title, style: AppTypography.headline(c.ink, size: 18)),
        ),
        Material(
          color: c.surface,
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (var i = 0; i < items.length; i++) ...[
                if (i > 0) Divider(height: 1, indent: 64, color: c.border),
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 9,
                  ),
                  leading: Icon(items[i].icon, color: c.accent),
                  title: Text(
                    items[i].title,
                    style: AppTypography.bodyMed(c.ink),
                  ),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 5),
                    child: Text(
                      items[i].subtitle,
                      style: AppTypography.caption(c.inkSoft),
                    ),
                  ),
                  trailing: const Icon(Icons.chevron_right, size: 20),
                  onTap: () => _open(context, items[i].page),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  void _open(BuildContext context, Widget page) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
}

class _Destination {
  final String title, subtitle;
  final IconData icon;
  final Widget page;
  const _Destination(this.title, this.subtitle, this.icon, this.page);
}

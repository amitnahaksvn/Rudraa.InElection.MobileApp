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

  // The Manifesto Tracker, Government Schemes and Political Funding links are
  // hidden for now; flip to bring them back.
  static const _showHiddenFeatures = false;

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
                // Explore is pushed onto the stack from the bottom bar, so it
                // needs the same way back the other civic pages get from
                // CivicHeader. Absent when Explore is someone's home screen.
                if (Navigator.of(context).canPop())
                  Align(
                    alignment: Alignment.centerLeft,
                    child: IconButton(
                      tooltip: 'Back',
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: const Icon(Icons.arrow_back_rounded),
                      color: c.ink,
                      padding: EdgeInsets.zero,
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Explore',
                        style: AppTypography.headline(c.ink, size: 30),
                      ),
                    ),
                    Icon(Icons.explore_outlined, color: c.accent, size: 28),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  'People. Promises. Public money.',
                  style: AppTypography.body(c.inkSoft),
                ),
                const SizedBox(height: 24),
                if (_showHiddenFeatures)
                  CivicSupportBanner(
                    onTap: () => _open(context, const EligibilityCheckPage()),
                  ),
                _section(context, 'Know your representatives'),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final tiles = [
                      _tile(
                        context,
                        const _Destination(
                          'Political parties',
                          'Ideas, leaders and seats',
                          Icons.groups_outlined,
                          PartyListPage(),
                        ),
                      ),
                      _tile(
                        context,
                        const _Destination(
                          'Candidates',
                          'People behind the ballot',
                          Icons.badge_outlined,
                          CandidatesPage(),
                        ),
                      ),
                    ];
                    if (constraints.maxWidth < 300 ||
                        MediaQuery.textScalerOf(context).scale(1) > 1.2) {
                      return Column(
                        children: [
                          tiles[0],
                          const SizedBox(height: 12),
                          tiles[1],
                        ],
                      );
                    }
                    return IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(child: tiles[0]),
                          const SizedBox(width: 12),
                          Expanded(child: tiles[1]),
                        ],
                      ),
                    );
                  },
                ),
                if (_showHiddenFeatures) ...[
                  _section(context, 'From promises to everyday life'),
                  _journey(
                    context,
                    const _Destination(
                      'Manifesto tracker',
                      'Follow promises and recorded progress',
                      Icons.fact_check_outlined,
                      ManifestoPage(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  _journey(
                    context,
                    const _Destination(
                      'Government schemes',
                      'Find benefits and how to apply',
                      Icons.volunteer_activism_outlined,
                      SchemesPage(),
                    ),
                  ),
                ],
                _section(context, 'Follow the bigger picture'),
                _journey(
                  context,
                  const _Destination(
                    'Elections',
                    'See the results. Meet the candidates.',
                    Icons.how_to_vote_outlined,
                    ElectionsPage(),
                  ),
                ),
                if (_showHiddenFeatures) ...[
                  const SizedBox(height: 10),
                  _journey(
                    context,
                    const _Destination(
                      'Political funding',
                      'Trace contributions to political parties',
                      Icons.account_balance_outlined,
                      DonorsPage(),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _section(BuildContext context, String title) => Padding(
    padding: const EdgeInsets.only(top: 28, bottom: 14),
    child: Text(
      title,
      style: AppTypography.headline(civicColors(context).ink, size: 18),
    ),
  );

  Widget _tile(BuildContext context, _Destination item) {
    final c = civicColors(context);
    return Material(
      color: c.surface,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _open(context, item.page),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: c.accentSoft,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(item.icon, color: c.accent, size: 28),
              ),
              const SizedBox(height: 22),
              Text(item.title, style: AppTypography.headline(c.ink, size: 20)),
              const SizedBox(height: 8),
              Text(item.subtitle, style: AppTypography.caption(c.inkSoft)),
              const SizedBox(height: 16),
              Icon(Icons.arrow_forward_rounded, size: 20, color: c.accent),
            ],
          ),
        ),
      ),
    );
  }

  Widget _journey(BuildContext context, _Destination item) {
    final c = civicColors(context);
    return Material(
      color: c.surface,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _open(context, item.page),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
          child: Row(
            children: [
              Icon(item.icon, color: c.accent, size: 27),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      style: AppTypography.bodyMed(c.ink, size: 16),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      item.subtitle,
                      style: AppTypography.caption(c.inkSoft),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(Icons.chevron_right_rounded, color: c.inkSoft, size: 20),
            ],
          ),
        ),
      ),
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

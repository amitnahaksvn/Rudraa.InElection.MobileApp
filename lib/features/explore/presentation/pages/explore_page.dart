import 'package:flutter/material.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../candidates/presentation/pages/candidates_page.dart';
import '../../../finance/presentation/pages/donors_page.dart';
import '../../../manifesto/presentation/pages/manifesto_page.dart';
import '../../../parties/presentation/pages/party_list_page.dart';
import '../../../schemes/presentation/pages/schemes_page.dart';
import 'elections_page.dart';

/// The Explore tab — a discovery hub for the app's standalone content features:
/// political parties, the manifesto tracker, and the scheme eligibility engine.
class ExplorePage extends StatelessWidget {
  const ExplorePage({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = AppColorScheme.light;
    final l = context.l10n;

    return Scaffold(
      backgroundColor: colors.bg,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 4, 4),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () => Navigator.of(context).maybePop(),
                    child: Icon(Icons.arrow_back_ios_new, size: 18, color: colors.ink),
                  ),
                  const SizedBox(width: 14),
                  Text(l.t('nav.explore'),
                      style: AppTypography.headline(colors.ink, size: 24)),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text('Browse parties, track manifesto promises, and find schemes.',
                  style: AppTypography.body(colors.inkSoft, size: 14)),
            ),
            const SizedBox(height: 18),
            _FeatureCard(
              title: 'Political Parties',
              subtitle: 'Profiles, ideology, leaders & electoral record',
              icon: Icons.groups_outlined,
              color: colors.accent,
              colors: colors,
              onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const PartyListPage())),
            ),
            const SizedBox(height: 12),
            _FeatureCard(
              title: 'Candidates',
              subtitle: 'Affidavits, assets, criminal records & education',
              icon: Icons.badge_outlined,
              color: colors.disputed,
              colors: colors,
              onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const CandidatesPage())),
            ),
            const SizedBox(height: 12),
            _FeatureCard(
              title: l.t('manifesto.title'),
              subtitle: l.t('manifesto.subtitle'),
              icon: Icons.fact_check_outlined,
              color: colors.info,
              colors: colors,
              onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const ManifestoPage())),
            ),
            const SizedBox(height: 12),
            _FeatureCard(
              title: l.t('schemes.title'),
              subtitle: l.t('schemes.subtitle'),
              icon: Icons.volunteer_activism_outlined,
              color: colors.ai,
              colors: colors,
              onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const SchemesPage())),
            ),
            const SizedBox(height: 12),
            _FeatureCard(
              title: 'Elections',
              subtitle: 'Political maps and general election results',
              icon: Icons.how_to_vote_outlined,
              color: colors.verified,
              colors: colors,
              onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const ElectionsPage())),
            ),
            const SizedBox(height: 12),
            _FeatureCard(
              title: 'Political Funding',
              subtitle: 'Donors, corporate contributions & electoral bonds',
              icon: Icons.account_balance_wallet_outlined,
              color: colors.ai,
              colors: colors,
              onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const DonorsPage())),
            ),
          ],
        ),
      ),
    );
  }
}

class _FeatureCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final AppColorScheme colors;
  final VoidCallback onTap;

  const _FeatureCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.colors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: colors.border),
        ),
        child: Row(
          children: [
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: color, size: 27),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: AppTypography.headline(colors.ink, size: 17)),
                  const SizedBox(height: 3),
                  Text(subtitle, style: AppTypography.caption(colors.inkSoft)),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: colors.inkFaint, size: 22),
          ],
        ),
      ),
    );
  }
}

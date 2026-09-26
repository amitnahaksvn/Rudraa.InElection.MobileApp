import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/civic_widgets.dart';
import '../../../candidates/presentation/pages/candidates_page.dart';
import '../../../finance/presentation/pages/donors_page.dart';
import '../../../manifesto/presentation/pages/manifesto_page.dart';
import '../../../parties/presentation/pages/party_list_page.dart';
import '../../../schemes/presentation/pages/schemes_page.dart';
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
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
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
                      icon: const Icon(Icons.arrow_back_ios_new, size: 18),
                      color: c.ink,
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                const SizedBox(height: 8),
                Text(
                  'Explore',
                  style: GoogleFonts.lora(
                    color: c.ink,
                    fontSize: 32,
                    fontWeight: FontWeight.w600,
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Know who represents you. Understand what your vote decides.',
                  style: GoogleFonts.publicSans(
                    color: c.inkSoft,
                    fontSize: 15,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 24),
                _FeatureCard(
                  colors: c,
                  eyebrow: 'Lok Sabha',
                  title: 'India general elections',
                  subtitle: 'Explore the vote that shapes the Lok Sabha',
                  action: 'Explore results',
                  icon: Icons.how_to_vote_rounded,
                  onTap: () => _open(context, const ElectionsPage()),
                ),
                _Section(title: 'Know your representatives', colors: c),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final tiles = [
                      _Tile(
                        colors: c,
                        icon: Icons.groups_rounded,
                        title: 'Political parties',
                        subtitle:
                            'The ideas, symbols and people behind each party',
                        onTap: () => _open(context, const PartyListPage()),
                      ),
                      _Tile(
                        colors: c,
                        icon: Icons.badge_rounded,
                        title: 'Candidates',
                        subtitle: 'Meet the people seeking your vote',
                        onTap: () => _open(context, const CandidatesPage()),
                      ),
                    ];
                    // Side by side where they fit; stacked on narrow phones
                    // and at large text sizes.
                    if (constraints.maxWidth < 340 ||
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
                  _Section(title: 'From promises to everyday life', colors: c),
                  _Row(
                    colors: c,
                    icon: Icons.fact_check_outlined,
                    title: 'Manifesto tracker',
                    subtitle: 'Follow promises and recorded progress',
                    onTap: () => _open(context, const ManifestoPage()),
                  ),
                  const SizedBox(height: 10),
                  _Row(
                    colors: c,
                    icon: Icons.volunteer_activism_outlined,
                    title: 'Government schemes',
                    subtitle: 'Find benefits and how to apply',
                    onTap: () => _open(context, const SchemesPage()),
                  ),
                  _Section(title: 'Follow the money', colors: c),
                  _Row(
                    colors: c,
                    icon: Icons.account_balance_outlined,
                    title: 'Political funding',
                    subtitle: 'Trace contributions to political parties',
                    onTap: () => _open(context, const DonorsPage()),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _open(BuildContext context, Widget page) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
}

class _Section extends StatelessWidget {
  final String title;
  final AppColorScheme colors;
  const _Section({required this.title, required this.colors});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(2, 30, 2, 12),
    child: Text(
      title.toUpperCase(),
      style: GoogleFonts.publicSans(
        color: colors.accent,
        fontSize: 12,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.1,
      ),
    ),
  );
}

/// The one destination Explore leads with: large, lit, with a clear action.
class _FeatureCard extends StatelessWidget {
  final AppColorScheme colors;
  final String eyebrow;
  final String title;
  final String subtitle;
  final String action;
  final IconData icon;
  final VoidCallback onTap;

  const _FeatureCard({
    required this.colors,
    required this.eyebrow,
    required this.title,
    required this.subtitle,
    required this.action,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = colors;
    return Material(
      color: c.surface,
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: c.border),
            gradient: RadialGradient(
              center: const Alignment(0.9, -0.9),
              radius: 1.3,
              colors: [c.accent.withValues(alpha: 0.28), c.surface],
            ),
          ),
          padding: const EdgeInsets.all(22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      eyebrow.toUpperCase(),
                      style: GoogleFonts.publicSans(
                        color: c.accent,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.1,
                      ),
                    ),
                  ),
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: c.accent,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(icon, color: c.onAccent, size: 28),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Text(
                title,
                style: GoogleFonts.lora(
                  color: c.ink,
                  fontSize: 24,
                  fontWeight: FontWeight.w600,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                subtitle,
                style: GoogleFonts.publicSans(
                  color: c.inkSoft,
                  fontSize: 14.5,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Flexible(
                    child: Text(
                      action,
                      style: GoogleFonts.publicSans(
                        color: c.accent,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(Icons.arrow_forward_rounded, color: c.accent, size: 18),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A destination as a tile, used two across.
class _Tile extends StatelessWidget {
  final AppColorScheme colors;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _Tile({
    required this.colors,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = colors;
    return Material(
      color: c.surface,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: c.border),
          ),
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: c.accentSoft,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: c.accent, size: 24),
              ),
              const SizedBox(height: 18),
              Text(
                title,
                style: GoogleFonts.publicSans(
                  color: c.ink,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                subtitle,
                style: GoogleFonts.publicSans(
                  color: c.inkSoft,
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 14),
              Icon(Icons.arrow_forward_rounded, color: c.accent, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}

/// A destination as a full-width row, for the lists kept behind the flag.
class _Row extends StatelessWidget {
  final AppColorScheme colors;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _Row({
    required this.colors,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = colors;
    return Material(
      color: c.surface,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: c.border),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: c.accentSoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: c.accent, size: 22),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: GoogleFonts.publicSans(
                        color: c.ink,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: GoogleFonts.publicSans(
                        color: c.inkSoft,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: c.inkFaint),
            ],
          ),
        ),
      ),
    );
  }
}

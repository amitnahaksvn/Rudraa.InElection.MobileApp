import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../news/data/repositories/news_repository.dart';
import '../../../reels/presentation/bloc/reel_bloc.dart';
import '../../../reels/presentation/bloc/reel_state.dart';

/// Terms of use plus the full register of where this app's data comes from.
///
/// This screen is the single place attribution lives. Detail screens credit a
/// source by name but never link out, so nothing in the app navigates the user
/// to an external site — the sources are named here instead.
///
/// The dataset register below mirrors the backend's `data_source` seed table
/// (see ApplicationDbContextInitialiser). Keep the two in step when a source is
/// added or retired. The news-outlet list is fetched live from the feed service
/// so it cannot drift as feeds are added.
class TermsPage extends StatelessWidget {
  const TermsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ReelBloc, ReelState>(
      buildWhen: (p, c) => p.isDark != c.isDark,
      builder: (context, state) {
        final colors = state.isDark ? AppColorScheme.dark : AppColorScheme.light;

        return Scaffold(
          backgroundColor: colors.bg,
          appBar: AppBar(
            backgroundColor: colors.bg,
            elevation: 0,
            foregroundColor: colors.ink,
            title: Text('Terms & Data Sources',
                style: AppTypography.headline(colors.ink, size: 18)),
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 48),
            children: [
              _Prose(
                'InElection aggregates publicly available information about '
                'Indian elections, parties, candidates and government schemes, '
                'and presents it in one place. It is an information service, '
                'not an official record and not political advice.',
                colors,
              ),
              const SizedBox(height: 22),

              _Heading('Terms of use', colors),
              const SizedBox(height: 10),
              _Numbered(const [
                'Everything shown here is compiled from the public sources '
                    'listed below. Where a source is wrong, incomplete or out of '
                    'date, this app will reflect that.',
                'Financial, criminal and electoral figures are transcribed from '
                    'filed nomination affidavits and official results. A pending '
                    'case is an allegation, not a conviction.',
                'Summaries of news coverage are machine-generated. They condense '
                    'a publisher\'s reporting and may lose nuance; the publisher '
                    'is credited on every article.',
                'Listing a party, candidate, scheme or outlet is not an '
                    'endorsement of it, and no source listed below endorses this '
                    'app.',
                'The app does not link out to external websites. Sources are '
                    'named here so you can look them up yourself.',
              ], colors),
              const SizedBox(height: 26),

              _Heading('Where the data comes from', colors),
              const SizedBox(height: 6),
              _Prose(
                'Sources are ranked by how directly they come from the record: '
                'an official filing outranks a mirror of it, which outranks a '
                'reference work, which outranks press coverage.',
                colors,
              ),
              const SizedBox(height: 16),

              for (final group in _sourceGroups) ...[
                _GroupCard(group: group, colors: colors),
                const SizedBox(height: 12),
              ],

              const SizedBox(height: 14),
              _Heading('News outlets we aggregate', colors),
              const SizedBox(height: 6),
              _Prose(
                'Headlines and summaries in the News feed originate with these '
                'publishers. Each retains copyright in its own reporting.',
                colors,
              ),
              const SizedBox(height: 14),
              _OutletList(colors: colors),
            ],
          ),
        );
      },
    );
  }
}

// ─── The dataset register ─────────────────────────────────────────────────────

class _SourceGroup {
  final String title;
  final String blurb;
  final IconData icon;
  final List<({String name, String note})> entries;

  const _SourceGroup({
    required this.title,
    required this.blurb,
    required this.icon,
    required this.entries,
  });
}

/// Mirrors the backend `data_source` seed, grouped by its `tier` column.
const _sourceGroups = <_SourceGroup>[
  _SourceGroup(
    title: 'Official records',
    blurb: 'Primary sources — the filing or result itself.',
    icon: Icons.account_balance_outlined,
    entries: [
      (
        name: 'Election Commission of India',
        note: 'Notifications, candidate nominations and the electoral roll '
            'framework. The primary source of truth.',
      ),
      (
        name: 'ECI Results',
        note: 'Official constituency-wise results for general and state '
            'elections.',
      ),
      (
        name: 'ECI Affidavits',
        note: 'Form 26 nomination affidavits exactly as filed by candidates — '
            'assets, liabilities, criminal cases, education.',
      ),
      (
        name: 'Sansad (Parliament of India)',
        note: 'Lok Sabha and Rajya Sabha member profiles, questions, debates '
            'and attendance.',
      ),
      (
        name: 'State legislative assembly portals',
        note: 'Member directories for state assemblies.',
      ),
      (
        name: 'Urban local body portals',
        note: 'Municipal corporation and council listings for mayors and '
            'corporators.',
      ),
      (
        name: 'Press Information Bureau',
        note: 'Government press releases — evidence that a scheme exists and '
            'what it promises.',
      ),
    ],
  ),
  _SourceGroup(
    title: 'Structured mirrors & analysis',
    blurb: 'Organisations that parse official filings into usable data.',
    icon: Icons.dataset_outlined,
    entries: [
      (
        name: 'MyNeta (ADR)',
        note: 'The Association for Democratic Reforms\' parsed mirror of ECI '
            'affidavits. Headline figures are cross-checked against the '
            'original filing.',
      ),
      (
        name: 'Association for Democratic Reforms',
        note: 'Reports and analyses on candidate finances, criminal cases and '
            'party funding.',
      ),
      (
        name: 'PRS Legislative Research',
        note: 'MP track records, bill summaries and legislative analysis.',
      ),
    ],
  ),
  _SourceGroup(
    title: 'Reference',
    blurb: 'Used for identity, biography and imagery only — never for '
        'financial, criminal or affidavit facts.',
    icon: Icons.menu_book_outlined,
    entries: [
      (
        name: 'Wikidata',
        note: 'Identity resolution and biographical scaffolding.',
      ),
      (
        name: 'Official party websites',
        note: 'Party-published leadership, history and biography pages.',
      ),
      (
        name: 'Wikipedia',
        note: 'Biography and photographs only.',
      ),
    ],
  ),
];

// ─── News outlets (fetched live) ──────────────────────────────────────────────

/// Pulls the outlet list from the feed service so it stays accurate as feeds
/// are added or dropped. Falls back to a plain statement if the call fails —
/// this screen must render offline.
class _OutletList extends StatefulWidget {
  final AppColorScheme colors;
  const _OutletList({required this.colors});

  @override
  State<_OutletList> createState() => _OutletListState();
}

class _OutletListState extends State<_OutletList> {
  late final Future<List<String>> _outlets;

  @override
  void initState() {
    super.initState();
    _outlets = NewsRepository().getFilterOptions().then(
          (o) => o.sources.map((s) => _humanise(s.value)).toList()..sort(),
        );
  }

  /// Feed sources arrive as identifiers ("DainikBhaskar", "ABPNews"). Split on
  /// case boundaries so they read as names. Acronym runs stay intact.
  static String _humanise(String raw) => raw
      .replaceAllMapped(
          RegExp(r'(?<=[a-z0-9])(?=[A-Z])'), (_) => ' ')
      .replaceAllMapped(
          RegExp(r'(?<=[A-Z])(?=[A-Z][a-z])'), (_) => ' ')
      .trim();

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors;
    return FutureBuilder<List<String>>(
      future: _outlets,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 18),
            child: Center(
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                    strokeWidth: 2, color: colors.accent),
              ),
            ),
          );
        }

        final outlets = snap.data ?? const <String>[];
        if (outlets.isEmpty) {
          return _Prose(
            'The feed aggregates national and regional Indian outlets '
            'alongside major international wires. Connect to the internet to '
            'see the current list.',
            colors,
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 7,
              runSpacing: 7,
              children: [
                for (final o in outlets)
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: colors.surface2,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(o,
                        style: AppTypography.caption(colors.inkSoft)),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text('${outlets.length} outlets currently in the feed.',
                style: AppTypography.caption(colors.inkFaint)),
          ],
        );
      },
    );
  }
}

// ─── Small building blocks ────────────────────────────────────────────────────

class _Heading extends StatelessWidget {
  final String text;
  final AppColorScheme colors;
  const _Heading(this.text, this.colors);

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: GoogleFonts.publicSans(
          fontSize: 17,
          fontWeight: FontWeight.w800,
          color: colors.ink,
        ),
      );
}

class _Prose extends StatelessWidget {
  final String text;
  final AppColorScheme colors;
  const _Prose(this.text, this.colors);

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: AppTypography.body(colors.inkSoft, size: 13.5)
            .copyWith(height: 1.55),
      );
}

class _Numbered extends StatelessWidget {
  final List<String> items;
  final AppColorScheme colors;
  const _Numbered(this.items, this.colors);

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < items.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 22,
                    child: Text('${i + 1}.',
                        style: AppTypography.mono(colors.inkFaint, size: 12)),
                  ),
                  Expanded(child: _Prose(items[i], colors)),
                ],
              ),
            ),
        ],
      );
}

class _GroupCard extends StatelessWidget {
  final _SourceGroup group;
  final AppColorScheme colors;
  const _GroupCard({required this.group, required this.colors});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(group.icon, size: 18, color: colors.accent),
              const SizedBox(width: 9),
              Expanded(
                child: Text(group.title,
                    style: AppTypography.bodyMed(colors.ink, size: 14.5)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(group.blurb,
              style: AppTypography.caption(colors.inkFaint)
                  .copyWith(height: 1.45)),
          const SizedBox(height: 12),
          for (var i = 0; i < group.entries.length; i++) ...[
            if (i > 0) ...[
              const SizedBox(height: 10),
              Divider(height: 1, color: colors.border),
              const SizedBox(height: 10),
            ],
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(group.entries[i].name,
                    style: AppTypography.bodyMed(colors.ink, size: 13.5)),
                const SizedBox(height: 3),
                Text(group.entries[i].note,
                    style: AppTypography.caption(colors.inkSoft)
                        .copyWith(height: 1.45)),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

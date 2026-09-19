import '../../../../core/widgets/civic_profile_widgets.dart';
import '../../../../core/widgets/source_link.dart';
import '../../../../core/widgets/civic_widgets.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/party_colors.dart';
import '../../../candidates/presentation/pages/person_profile_page.dart';
import '../../../finance/presentation/pages/party_finance_page.dart';
import '../../data/repositories/party_repository.dart';
import '../../domain/entities/party.dart';
import '../../domain/entities/party_detail.dart';

/// Opens a leader's full profile (bio, party roles, electoral history).
void _openLeaderProfile(
  BuildContext context, {
  required int personId,
  required String name,
  String? photoUrl,
  required Color accent,
}) {
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => PersonProfilePage(
        personId: personId,
        previewName: name,
        previewPhotoUrl: photoUrl,
        accent: accent,
      ),
    ),
  );
}

class PartyDetailPage extends StatefulWidget {
  final Party party;
  final PartyRepository? repository;
  const PartyDetailPage({super.key, required this.party, this.repository});

  @override
  State<PartyDetailPage> createState() => _PartyDetailPageState();
}

class _PartyDetailPageState extends State<PartyDetailPage>
    with SingleTickerProviderStateMixin {
  late final _repo = widget.repository ?? PartyRepository(ApiClient());
  PartyDetail? _detail;
  bool _failed = false;
  bool _loading = true;

  late final TabController _tabController;
  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
    _loadDetail();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadDetail() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final d = await _repo.getPartyDetail(widget.party.partyCode);
      if (mounted) setState(() => _detail = d);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Color _partyColor() {
    return partyBrandColor(
      widget.party.colors,
      fallback: partyFallbackColor(widget.party.partyCode),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = civicColors(context);
    final partyColor = _partyColor();
    final party = widget.party;
    final detail = _detail;

    final logoUrl = detail?.logoImageUrl ?? party.logoImageUrl;

    return Scaffold(
      backgroundColor: colors.bg,
      appBar: AppBar(
        title: Text(
          'Party profile',
          style: AppTypography.bodyMed(colors.ink, size: 17),
        ),
        backgroundColor: colors.bg,
        scrolledUnderElevation: 0,
      ),
      body: CivicViewport(
        child: NestedScrollView(
          controller: _scrollController,
          headerSliverBuilder: (context, _) => [
            SliverToBoxAdapter(
              child: _ProfileHeader(
                party: party,
                detail: detail,
                partyColor: partyColor,
                colors: colors,
                logoUrl: logoUrl,
                onViewElections: () {
                  _tabController.animateTo(3);
                  if (_scrollController.hasClients) {
                    _scrollController.animateTo(
                      _scrollController.position.maxScrollExtent,
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 250),
                      curve: Curves.easeOut,
                    );
                  }
                },
              ),
            ),
            if (_loading)
              const SliverToBoxAdapter(
                child: LinearProgressIndicator(minHeight: 2),
              ),
            if (_failed)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'The full party profile could not load. Showing available summary information.',
                        style: AppTypography.body(colors.inkSoft, size: 13),
                      ),
                      TextButton.icon(
                        onPressed: _loadDetail,
                        icon: const Icon(Icons.refresh),
                        label: const Text('Retry profile'),
                      ),
                    ],
                  ),
                ),
              ),
            SliverPersistentHeader(
              pinned: true,
              delegate: _StickyTabBarDelegate(
                colors: colors,
                tabBar: TabBar(
                  controller: _tabController,
                  labelColor: colors.accent,
                  unselectedLabelColor: colors.inkSoft,
                  indicatorColor: colors.accent,
                  labelStyle: GoogleFonts.inter(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                  unselectedLabelStyle: GoogleFonts.inter(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  tabs: const [
                    Tab(text: 'Overview'),
                    Tab(text: 'History'),
                    Tab(text: 'Alliances'),
                    Tab(text: 'Elections'),
                    Tab(text: 'Finance'),
                  ],
                ),
              ),
            ),
          ],
          body: TabBarView(
            controller: _tabController,
            children: [
              _TabBody(
                children: _overviewSections(party, detail, partyColor, colors),
              ),
              _TabBody(children: _historySections(detail, partyColor, colors)),
              _TabBody(children: _allianceSections(detail, partyColor, colors)),
              _TabBody(children: _electionSections(detail, partyColor, colors)),
              PartyFinanceTab(partyCode: party.partyCode, accent: partyColor),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _overviewSections(
    Party party,
    PartyDetail? detail,
    Color partyColor,
    AppColorScheme colors,
  ) {
    final about =
        detail?.foundingStory ?? detail?.description ?? party.description;
    final ideologySummary = detail?.ideologySummary ?? party.ideologySummary;
    final symbolName = detail?.electionSymbolName ?? party.electionSymbolName;
    final symbolImg =
        detail?.electionSymbolImageUrl ?? party.electionSymbolImageUrl;
    final website = detail?.officialWebsite ?? party.officialWebsite;
    final wiki = detail?.wikipediaUrl;

    return [
      // Ruling status — prominent, at the very top of the page.
      if ((detail?.isRulingAtCentre ?? party.isRulingAtCentre) ||
          (detail?.statePresences.any((p) => p.formsGovernment) ?? false)) ...[
        _RulingStatusRow(
          isRulingAtCentre: detail?.isRulingAtCentre ?? party.isRulingAtCentre,
          rulingStateCount:
              detail?.statePresences.where((p) => p.formsGovernment).length ??
              0,
          partyColor: partyColor,
          colors: colors,
        ),
        const SizedBox(height: 18),
      ],

      // Leadership highlights — chief, house leaders, state leaders, treasurer.
      if (detail?.leadershipHighlights != null &&
          !detail!.leadershipHighlights!.isEmpty) ...[
        _Section('Leadership', colors),
        const SizedBox(height: 10),
        _LeadershipHighlightsCard(
          highlights: detail.leadershipHighlights!,
          partyColor: partyColor,
          colors: colors,
        ),
        const SizedBox(height: 22),
      ],

      // About / founding story
      if (about != null && about.trim().isNotEmpty) ...[
        _Section('About', colors),
        const SizedBox(height: 8),
        _ExpandableText(text: about, colors: colors),
        const SizedBox(height: 22),
      ],

      // Quick facts
      _Section('Key facts', colors),
      const SizedBox(height: 10),
      _FactGrid(party: party, detail: detail, colors: colors),
      if (symbolName != null && symbolName.trim().isNotEmpty) ...[
        const SizedBox(height: 10),
        _SymbolBadge(
          symbolName: symbolName,
          imageUrl: symbolImg,
          partyColor: partyColor,
          colors: colors,
        ),
      ],
      const SizedBox(height: 22),

      // Philosophy (ideology summary + tags + raw political-position text —
      // no Left/Right/Centre badge or colour-coding).
      if ((ideologySummary != null && ideologySummary.trim().isNotEmpty) ||
          (detail != null && detail.ideologies.isNotEmpty) ||
          (detail?.politicalPosition != null &&
              detail!.politicalPosition!.trim().isNotEmpty)) ...[
        _Section('Philosophy', colors),
        const SizedBox(height: 10),
        _PhilosophyCard(
          summary: ideologySummary,
          ideologies: detail?.ideologies ?? const [],
          politicalPosition: detail?.politicalPosition,
          partyColor: partyColor,
          colors: colors,
        ),
        const SizedBox(height: 22),
      ],

      // Wings & affiliates
      if (detail != null && detail.wings.isNotEmpty) ...[
        _Section('Wings & affiliates', colors),
        const SizedBox(height: 10),
        _WingsCard(wings: detail.wings, partyColor: partyColor, colors: colors),
        const SizedBox(height: 22),
      ],

      // State presence
      if (detail != null && detail.statePresences.isNotEmpty) ...[
        _Section('State presence', colors),
        const SizedBox(height: 10),
        _StatePresenceCard(
          presences: detail.statePresences,
          partyColor: partyColor,
          colors: colors,
        ),
        const SizedBox(height: 22),
      ],

      // Headquarters & offices
      if (detail != null && detail.offices.isNotEmpty) ...[
        _Section('Headquarters & offices', colors),
        const SizedBox(height: 10),
        ...detail.offices.map(
          (o) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _OfficeCard(
              office: o,
              partyColor: partyColor,
              colors: colors,
            ),
          ),
        ),
        const SizedBox(height: 14),
      ],

      // Links — trimmed to website + Wikipedia; social handles live in the header.
      if ((website != null && website.trim().isNotEmpty) ||
          (wiki != null && wiki.trim().isNotEmpty)) ...[
        _Section('Links', colors),
        const SizedBox(height: 10),
        _LinksCard(website: website, wikipediaUrl: wiki, colors: colors),
      ],

      if ((detail?.twitterHandle ?? party.twitterHandle) != null ||
          (detail?.instagramHandle ?? party.instagramHandle) != null ||
          detail?.facebookHandle != null) ...[
        const SizedBox(height: 22),
        _Section('Social profiles', colors),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if ((detail?.twitterHandle ?? party.twitterHandle) != null)
              SourceLink(
                source: _socialUrl(
                  detail?.twitterHandle ?? party.twitterHandle!,
                  'x.com',
                ),
                label: 'X / Twitter',
              ),
            if ((detail?.instagramHandle ?? party.instagramHandle) != null)
              SourceLink(
                source: _socialUrl(
                  detail?.instagramHandle ?? party.instagramHandle!,
                  'instagram.com',
                ),
                label: 'Instagram',
              ),
            if (detail?.facebookHandle != null)
              SourceLink(
                source: _socialUrl(detail!.facebookHandle!, 'facebook.com'),
                label: 'Facebook',
              ),
          ],
        ),
      ],

      if (_loading && detail == null) ...[
        const SizedBox(height: 24),
        Center(
          child: SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2, color: partyColor),
          ),
        ),
      ],
    ];
  }

  List<Widget> _historySections(
    PartyDetail? detail,
    Color partyColor,
    AppColorScheme colors,
  ) {
    if (detail == null) {
      return [
        Text(
          _loading
              ? 'Loading history…'
              : _failed
              ? 'History is unavailable while the profile could not load.'
              : 'No history recorded.',
          style: AppTypography.body(colors.inkSoft),
        ),
      ];
    }
    final flagImg = detail.partyFlagImageUrl;
    final flagDesc = detail.flagDescription;

    return [
      if (detail.founders.isNotEmpty) ...[
        _Section('Founders', colors),
        const SizedBox(height: 10),
        _FoundersSection(
          founders: detail.founders,
          partyColor: partyColor,
          colors: colors,
        ),
        const SizedBox(height: 22),
      ],
      if ((flagImg != null && flagImg.isNotEmpty) ||
          (flagDesc != null && flagDesc.trim().isNotEmpty)) ...[
        _Section('Party flag', colors),
        const SizedBox(height: 10),
        _PartyFlagCard(
          imageUrl: flagImg,
          description: flagDesc,
          partyColor: partyColor,
          colors: colors,
        ),
        const SizedBox(height: 22),
      ],
      if (detail.timeline.isNotEmpty) ...[
        _Section('History & milestones', colors),
        const SizedBox(height: 10),
        _TimelineSection(
          events: detail.timeline,
          partyColor: partyColor,
          colors: colors,
        ),
        const SizedBox(height: 22),
      ],
      if (detail.leaders.isNotEmpty) ...[
        _Section('Leadership roster', colors),
        const SizedBox(height: 10),
        _LeadershipSection(
          leaders: detail.leaders,
          partyColor: partyColor,
          colors: colors,
        ),
      ],
    ];
  }

  List<Widget> _allianceSections(
    PartyDetail? detail,
    Color partyColor,
    AppColorScheme colors,
  ) {
    if (detail == null || detail.coalitions.isEmpty) {
      return [
        Text(
          _loading
              ? 'Loading alliances…'
              : _failed
              ? 'Alliance information could not load.'
              : 'No alliance history recorded.',
          style: AppTypography.body(colors.inkFaint, size: 13),
        ),
      ];
    }
    // Current memberships first, then past ones most-recent-first.
    final sorted = [...detail.coalitions]
      ..sort((a, b) {
        if (a.isCurrent != b.isCurrent) return a.isCurrent ? -1 : 1;
        return (b.startYear ?? 0).compareTo(a.startYear ?? 0);
      });
    return [
      _Section('Alliance history', colors),
      const SizedBox(height: 10),
      ...sorted.map(
        (c) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: _CoalitionCard(
            coalition: c,
            partyColor: partyColor,
            colors: colors,
          ),
        ),
      ),
    ];
  }

  List<Widget> _electionSections(
    PartyDetail? detail,
    Color partyColor,
    AppColorScheme colors,
  ) {
    if (detail == null || detail.electionHistory.isEmpty) {
      return [
        Text(
          _loading
              ? 'Loading elections…'
              : _failed
              ? 'Election history could not load.'
              : 'No election history recorded.',
          style: AppTypography.body(colors.inkFaint, size: 13),
        ),
      ];
    }
    return [
      _Section('Electoral track record', colors),
      const SizedBox(height: 10),
      Text(
        'Recorded results for each contest, with seats won and vote share shown separately.',
        style: AppTypography.body(colors.inkSoft, size: 13),
      ),
      const SizedBox(height: 16),
      _ElectionHistorySection(
        history: detail.electionHistory,
        partyColor: partyColor,
        colors: colors,
      ),
    ];
  }
}

// ─── Sticky TabBar (pinned below the collapsing header) ───────────────────────

class _StickyTabBarDelegate extends SliverPersistentHeaderDelegate {
  final TabBar tabBar;
  final AppColorScheme colors;

  const _StickyTabBarDelegate({required this.tabBar, required this.colors});

  @override
  double get minExtent => tabBar.preferredSize.height;
  @override
  double get maxExtent => tabBar.preferredSize.height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.bg,
        border: Border(bottom: BorderSide(color: colors.border, width: 0.6)),
      ),
      child: tabBar,
    );
  }

  @override
  bool shouldRebuild(covariant _StickyTabBarDelegate oldDelegate) =>
      oldDelegate.tabBar != tabBar || oldDelegate.colors != colors;
}

/// A tab's scrollable body, hosted as the `body` of the shared NestedScrollView.
class _TabBody extends StatelessWidget {
  final List<Widget> children;
  const _TabBody({required this.children});

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 48),
          sliver: SliverList(delegate: SliverChildListDelegate(children)),
        ),
      ],
    );
  }
}

// ─── Ruling status (prominent, top of Overview) ────────────────────────────────

class _RulingStatusRow extends StatelessWidget {
  final bool isRulingAtCentre;
  final int rulingStateCount;
  final Color partyColor;
  final AppColorScheme colors;

  const _RulingStatusRow({
    required this.isRulingAtCentre,
    required this.rulingStateCount,
    required this.partyColor,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        if (isRulingAtCentre) _pill(Icons.flag, 'Ruling at the Centre'),
        if (rulingStateCount > 0)
          _pill(
            Icons.account_balance,
            'Ruling in $rulingStateCount state${rulingStateCount == 1 ? '' : 's'}',
          ),
      ],
    );
  }

  Widget _pill(IconData icon, String label) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(
      color: partyColor.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(999),
      border: Border.all(color: partyColor.withValues(alpha: 0.3)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: partyColor),
        const SizedBox(width: 6),
        Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: partyColor,
          ),
        ),
      ],
    ),
  );
}

// ─── Profile header (logo, name, ruling/social row, follow) ───────────────────

class _ProfileHeader extends StatelessWidget {
  final Party party;
  final PartyDetail? detail;
  final Color partyColor;
  final AppColorScheme colors;
  final String? logoUrl;
  final VoidCallback onViewElections;
  const _ProfileHeader({
    required this.party,
    required this.detail,
    required this.partyColor,
    required this.colors,
    required this.logoUrl,
    required this.onViewElections,
  });

  @override
  Widget build(BuildContext context) {
    final abbr = detail?.abbreviation ?? party.abbreviation ?? party.partyCode;
    final name = detail?.name ?? party.name;
    final translation = detail?.translation ?? party.translation;
    final founded = detail?.foundedYear ?? party.foundedDate?.year;
    final recognition = detail?.recognitionStatus ?? party.recognitionStatus;
    final website = detail?.officialWebsite ?? party.officialWebsite;
    final ls =
        detail?.lokSabhaSeatsCurrentCount ?? party.lokSabhaSeatsCurrentCount;
    final rs =
        detail?.rajyaSabhaSeatsCurrentCount ??
        party.rajyaSabhaSeatsCurrentCount;
    final cover = detail?.coverImageUrl ?? party.coverImageUrl;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (cover?.trim().isNotEmpty == true) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: CachedNetworkImage(
                imageUrl: cover!,
                height: 140,
                width: double.infinity,
                fit: BoxFit.cover,
                errorWidget: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
            const SizedBox(height: 18),
          ],
          Row(
            children: [
              Container(
                width: 76,
                height: 76,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: partyColor.withValues(alpha: .25)),
                ),
                child: logoUrl?.trim().isNotEmpty == true
                    ? CachedNetworkImage(
                        imageUrl: logoUrl!,
                        fit: BoxFit.contain,
                        errorWidget: (_, _, _) => _logoFallback(abbr),
                      )
                    : _logoFallback(abbr),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      abbr,
                      style: AppTypography.bodyMed(colors.ink, size: 16),
                    ),
                    if (recognition != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        recognition,
                        style: AppTypography.caption(colors.inkSoft),
                      ),
                    ],
                    if (founded != null) ...[
                      const SizedBox(height: 5),
                      Text(
                        'Founded $founded',
                        style: AppTypography.caption(colors.inkSoft),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text(name, style: AppTypography.headline(colors.ink, size: 28)),
          if (translation?.trim().isNotEmpty == true) ...[
            const SizedBox(height: 8),
            Text(
              translation!,
              style: AppTypography.body(colors.inkSoft, size: 14),
            ),
          ],
          if (detail?.slogan?.trim().isNotEmpty == true) ...[
            const SizedBox(height: 12),
            Text(
              '“${detail!.slogan}”',
              style: AppTypography.body(colors.inkSoft, size: 14),
            ),
          ],
          const SizedBox(height: 20),
          ProfileFacts(
            facts: {
              'Lok Sabha seats': ls == null ? 'Not recorded' : '$ls',
              'Rajya Sabha seats': rs == null ? 'Not recorded' : '$rs',
            },
          ),
          const SizedBox(height: 6),
          Text(
            'Recorded parliamentary representation',
            style: AppTypography.caption(colors.inkSoft),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              if (website?.trim().isNotEmpty == true)
                SourceLink(source: website!, label: 'Official website'),
              TextButton.icon(
                onPressed: onViewElections,
                icon: const Icon(Icons.how_to_vote_outlined, size: 18),
                label: const Text('Election record'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _logoFallback(String abbr) => Center(
    child: Text(
      abbr,
      textAlign: TextAlign.center,
      style: AppTypography.bodyMed(const Color(0xFF161B2E), size: 14),
    ),
  );
}

// ─── Expandable text ──────────────────────────────────────────────────────────

class _ExpandableText extends StatefulWidget {
  final String text;
  final AppColorScheme colors;
  const _ExpandableText({required this.text, required this.colors});

  @override
  State<_ExpandableText> createState() => _ExpandableTextState();
}

class _ExpandableTextState extends State<_ExpandableText> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final long = widget.text.length > 220;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AnimatedSize(
          duration: const Duration(milliseconds: 180),
          alignment: Alignment.topCenter,
          child: Text(
            widget.text,
            style: AppTypography.body(widget.colors.inkSoft),
            maxLines: _expanded || !long ? null : 4,
            overflow: _expanded || !long
                ? TextOverflow.visible
                : TextOverflow.ellipsis,
          ),
        ),
        if (long)
          GestureDetector(
            onTap: () => setState(() => _expanded = !_expanded),
            child: Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                _expanded ? 'Show less' : 'Read more',
                style: AppTypography.bodyMed(widget.colors.accent, size: 13),
              ),
            ),
          ),
      ],
    );
  }
}

// ─── Key facts grid ───────────────────────────────────────────────────────────

class _FactGrid extends StatelessWidget {
  final Party party;
  final PartyDetail? detail;
  final AppColorScheme colors;

  const _FactGrid({
    required this.party,
    required this.detail,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    final members = detail?.totalMembersMillion;
    final hq = detail?.headquarters;
    final type = detail?.partyType ?? party.partyType;
    final recognition = detail?.recognitionStatus ?? party.recognitionStatus;
    final president = detail?.currentPresident ?? party.currentPresident;
    final formationPlace = detail?.formationPlace;
    final previousName = detail?.previousName;

    final facts = <_Fact>[
      if (president != null) _Fact('President', president),
      if (members != null) _Fact('Members', _members(members)),
      if (type != null) _Fact('Type', _cap(type)),
      if (formationPlace != null && formationPlace.trim().isNotEmpty)
        _Fact('Formed in', formationPlace),
      if (hq != null) _Fact('Headquarters', hq),
      if (previousName != null && previousName.trim().isNotEmpty)
        _Fact('Formerly', previousName),
      if (recognition != null) _Fact('Status', recognition),
    ];

    if (facts.isEmpty) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        children: [
          for (var i = 0; i < facts.length; i++) ...[
            ProfileField(
              label: facts[i].label,
              value: facts[i].value,
              colors: colors,
            ),
            if (i < facts.length - 1) Divider(height: 1, color: colors.border),
          ],
        ],
      ),
    );
  }

  static String _members(double m) {
    if (m >= 10) return '${(m / 10).toStringAsFixed(1)} crore';
    return '${(m * 10).toStringAsFixed(1)} lakh';
  }

  static String _cap(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}

class _Fact {
  final String label;
  final String value;
  const _Fact(this.label, this.value);
}

// ─── Election symbol (distinct from the party logo shown in the header) ──────

class _SymbolBadge extends StatelessWidget {
  final String symbolName;
  final String? imageUrl;
  final Color partyColor;
  final AppColorScheme colors;

  const _SymbolBadge({
    required this.symbolName,
    required this.imageUrl,
    required this.partyColor,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: partyColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            clipBehavior: Clip.antiAlias,
            alignment: Alignment.center,
            child: imageUrl != null && imageUrl!.isNotEmpty
                ? Padding(
                    padding: const EdgeInsets.all(5),
                    child: CachedNetworkImage(
                      imageUrl: imageUrl!,
                      fit: BoxFit.contain,
                      errorWidget: (ctx, url, err) => Icon(
                        Icons.how_to_vote_outlined,
                        size: 18,
                        color: partyColor,
                      ),
                    ),
                  )
                : Icon(Icons.how_to_vote_outlined, size: 18, color: partyColor),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'ELECTION SYMBOL',
                  style: AppTypography.monoLabel(colors.inkFaint, size: 10.5),
                ),
                const SizedBox(height: 3),
                Text(
                  symbolName,
                  style: AppTypography.body(colors.ink, size: 13.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Party flag (History tab — distinct from the election symbol) ────────────

class _PartyFlagCard extends StatelessWidget {
  final String? imageUrl;
  final String? description;
  final Color partyColor;
  final AppColorScheme colors;

  const _PartyFlagCard({
    required this.imageUrl,
    required this.description,
    required this.partyColor,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: partyColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            clipBehavior: Clip.antiAlias,
            alignment: Alignment.center,
            child: imageUrl != null && imageUrl!.isNotEmpty
                ? Padding(
                    padding: const EdgeInsets.all(5),
                    child: CachedNetworkImage(
                      imageUrl: imageUrl!,
                      fit: BoxFit.contain,
                      errorWidget: (ctx, url, err) => Icon(
                        Icons.flag_outlined,
                        size: 18,
                        color: partyColor,
                      ),
                    ),
                  )
                : Icon(Icons.flag_outlined, size: 18, color: partyColor),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              (description != null && description!.trim().isNotEmpty)
                  ? description!
                  : 'Party flag',
              style: AppTypography.body(colors.ink, size: 13.5),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Philosophy (ideology summary + tags + raw position text) ────────────────

class _PhilosophyCard extends StatelessWidget {
  final String? summary;
  final List<String> ideologies;
  final String? politicalPosition;
  final Color partyColor;
  final AppColorScheme colors;

  const _PhilosophyCard({
    required this.summary,
    required this.ideologies,
    required this.politicalPosition,
    required this.partyColor,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (summary != null && summary!.trim().isNotEmpty) ...[
            Text(
              summary!,
              style: AppTypography.body(colors.inkSoft, size: 13.5),
            ),
            if (ideologies.isNotEmpty ||
                (politicalPosition?.trim().isNotEmpty ?? false))
              const SizedBox(height: 14),
          ],
          if (ideologies.isNotEmpty)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: ideologies
                  .map(
                    (i) => Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: partyColor.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        i,
                        style: GoogleFonts.inter(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: partyColor,
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          if (politicalPosition != null &&
              politicalPosition!.trim().isNotEmpty) ...[
            if (ideologies.isNotEmpty) const SizedBox(height: 12),
            Text(
              politicalPosition!,
              style: GoogleFonts.inter(fontSize: 12, color: colors.inkFaint),
            ),
          ],
        ],
      ),
    );
  }
}

// ─── Leadership highlights (compact, Overview) ────────────────────────────────

class _LeadershipHighlightsCard extends StatelessWidget {
  final PartyLeadershipHighlights highlights;
  final Color partyColor;
  final AppColorScheme colors;

  const _LeadershipHighlightsCard({
    required this.highlights,
    required this.partyColor,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    final rows = <(String, PartyLeader)>[
      if (highlights.partyChief != null)
        ('Party Chief', highlights.partyChief!),
      if (highlights.lokSabhaLeader != null)
        ('Lok Sabha Leader', highlights.lokSabhaLeader!),
      if (highlights.rajyaSabhaLeader != null)
        ('Rajya Sabha Leader', highlights.rajyaSabhaLeader!),
      for (final l in highlights.stateAssemblyLeaders)
        ('${l.stateName ?? 'State'} Assembly Leader', l),
      if (highlights.treasurer != null) ('Treasurer', highlights.treasurer!),
    ];

    if (rows.isEmpty) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _openLeaderProfile(
                context,
                personId: rows[i].$2.personId,
                name: rows[i].$2.fullName,
                photoUrl: rows[i].$2.photoImageUrl,
                accent: partyColor,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 11),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: partyColor.withValues(alpha: 0.15),
                        shape: BoxShape.circle,
                      ),
                      clipBehavior: Clip.antiAlias,
                      alignment: Alignment.center,
                      child: rows[i].$2.photoImageUrl != null
                          ? CachedNetworkImage(
                              imageUrl: rows[i].$2.photoImageUrl!,
                              fit: BoxFit.cover,
                              width: 36,
                              height: 36,
                              errorWidget: (ctx, url, err) => _LeaderInitials(
                                initials: _initials(rows[i].$2.fullName),
                                partyColor: partyColor,
                              ),
                            )
                          : _LeaderInitials(
                              initials: _initials(rows[i].$2.fullName),
                              partyColor: partyColor,
                            ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            rows[i].$1.toUpperCase(),
                            style: AppTypography.monoLabel(
                              colors.inkFaint,
                              size: 10,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            rows[i].$2.fullName,
                            style: AppTypography.bodyMed(
                              colors.ink,
                              size: 13.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right, size: 16, color: colors.inkFaint),
                  ],
                ),
              ),
            ),
            if (i < rows.length - 1) Divider(height: 1, color: colors.border),
          ],
        ],
      ),
    );
  }

  static String _initials(String fullName) {
    final parts = fullName.trim().split(' ');
    if (parts.length >= 2) return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    return fullName.substring(0, fullName.length.clamp(0, 2)).toUpperCase();
  }
}

// ─── Leadership (full historical roster) ──────────────────────────────────────

class _LeadershipSection extends StatefulWidget {
  final List<PartyLeader> leaders;
  final Color partyColor;
  final AppColorScheme colors;

  const _LeadershipSection({
    required this.leaders,
    required this.partyColor,
    required this.colors,
  });

  @override
  State<_LeadershipSection> createState() => _LeadershipSectionState();
}

class _LeadershipSectionState extends State<_LeadershipSection> {
  bool _showAll = false;

  @override
  Widget build(BuildContext context) {
    // The API returns one row per (person, role), so a leader who has held
    // several positions — e.g. President, Founder and Notable leader — appears
    // multiple times. Collapse those into a single card per person, then order
    // current leaders first and the rest by display order.
    final groups = _groupLeaders(widget.leaders)
      ..sort((a, b) {
        if (a.isCurrent != b.isCurrent) return a.isCurrent ? -1 : 1;
        return a.displayOrder.compareTo(b.displayOrder);
      });
    final visible = _showAll ? groups : groups.take(4).toList();

    return Column(
      children: [
        ...visible.map(
          (g) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _LeaderCard(
              group: g,
              partyColor: widget.partyColor,
              colors: widget.colors,
            ),
          ),
        ),
        if (groups.length > 4)
          _MoreButton(
            expanded: _showAll,
            collapsedLabel: 'Show all ${groups.length} leaders',
            colors: widget.colors,
            onTap: () => setState(() => _showAll = !_showAll),
          ),
      ],
    );
  }
}

/// One person from the leadership list, with every role they have held merged
/// into a single entry.
class _LeaderGroup {
  /// All role rows for this person, ordered so the currently-held / most senior
  /// role comes first and represents the person.
  final List<PartyLeader> roles;
  final PartyLeader primary;

  _LeaderGroup(this.roles) : primary = roles.first;

  String get fullName => primary.fullName;
  String get initials => primary.initials;
  bool get isCurrent => roles.any((r) => r.isCurrent);
  int get displayOrder =>
      roles.map((r) => r.displayOrder).reduce((a, b) => a < b ? a : b);

  String? get photoImageUrl => roles
      .firstWhere((r) => r.photoImageUrl != null, orElse: () => primary)
      .photoImageUrl;
  String? get wikipediaUrl => roles
      .firstWhere((r) => r.wikipediaUrl != null, orElse: () => primary)
      .wikipediaUrl;

  /// Distinct, human-readable role names in priority order.
  List<String> get roleLabels {
    final seen = <String>{};
    final out = <String>[];
    for (final r in roles) {
      final label = _humanizeRole(r.role);
      if (seen.add(label.toLowerCase())) out.add(label);
    }
    return out;
  }
}

/// Groups leader rows by person (keyed on personId), preserving first-seen
/// order, and sorts each person's roles so a current / senior role leads.
List<_LeaderGroup> _groupLeaders(List<PartyLeader> leaders) {
  final byPerson = <int, List<PartyLeader>>{};
  final order = <int>[];
  for (final l in leaders) {
    byPerson
        .putIfAbsent(l.personId, () {
          order.add(l.personId);
          return <PartyLeader>[];
        })
        .add(l);
  }
  return [
    for (final id in order)
      _LeaderGroup(
        [...byPerson[id]!]..sort((a, b) {
          if (a.isCurrent != b.isCurrent) return a.isCurrent ? -1 : 1;
          return a.displayOrder.compareTo(b.displayOrder);
        }),
      ),
  ];
}

/// Turns an API role token into a readable label, e.g. "ParliamentaryLeader" →
/// "Parliamentary Leader", "NotableLeader" → "Notable Leader". Splits camelCase
/// word boundaries while leaving existing casing (and acronyms) intact.
String _humanizeRole(String role) {
  final spaced = role
      .replaceAllMapped(RegExp(r'(?<=[a-z])(?=[A-Z])'), (_) => ' ')
      .trim();
  if (spaced.isEmpty) return role;
  return spaced[0].toUpperCase() + spaced.substring(1);
}

class _LeaderCard extends StatelessWidget {
  final _LeaderGroup group;
  final Color partyColor;
  final AppColorScheme colors;

  const _LeaderCard({
    required this.group,
    required this.partyColor,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    // Combined, deduplicated roles. Keep the subtitle readable — anything past
    // the first three roles collapses into a "+N" hint; the full list is in the
    // detail sheet.
    final labels = group.roleLabels;
    final shown = labels.take(3).toList();
    final extra = labels.length - shown.length;
    final subtitle = extra > 0
        ? '${shown.join(' · ')}  +$extra'
        : shown.join(' · ');
    final photo = group.photoImageUrl;

    return GestureDetector(
      onTap: () => _openLeaderProfile(
        context,
        personId: group.primary.personId,
        name: group.fullName,
        photoUrl: group.photoImageUrl,
        accent: partyColor,
      ),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: colors.border),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: partyColor.withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              clipBehavior: Clip.antiAlias,
              alignment: Alignment.center,
              child: photo != null
                  ? CachedNetworkImage(
                      imageUrl: photo,
                      fit: BoxFit.cover,
                      width: 42,
                      height: 42,
                      errorWidget: (ctx, url, err) => _LeaderInitials(
                        initials: group.initials,
                        partyColor: partyColor,
                      ),
                    )
                  : _LeaderInitials(
                      initials: group.initials,
                      partyColor: partyColor,
                    ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    group.fullName,
                    style: AppTypography.bodyMed(colors.ink, size: 14),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 11.5,
                      color: colors.inkFaint,
                    ),
                  ),
                ],
              ),
            ),
            if (group.isCurrent)
              Container(
                margin: const EdgeInsets.only(right: 4),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: partyColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  'Current',
                  style: GoogleFonts.inter(
                    fontSize: 10,
                    color: partyColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            Icon(Icons.chevron_right, size: 16, color: colors.inkFaint),
          ],
        ),
      ),
    );
  }
}

class _LeaderInitials extends StatelessWidget {
  final String initials;
  final Color partyColor;
  const _LeaderInitials({required this.initials, required this.partyColor});

  @override
  Widget build(BuildContext context) => Text(
    initials,
    style: GoogleFonts.inter(
      fontSize: 13,
      fontWeight: FontWeight.w700,
      color: partyColor,
    ),
  );
}

// ─── Coalition (alliance date-range history) ──────────────────────────────────

class _CoalitionCard extends StatelessWidget {
  final PartyCoalitionItem coalition;
  final Color partyColor;
  final AppColorScheme colors;

  const _CoalitionCard({
    required this.coalition,
    required this.partyColor,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    final sub = <String>[
      coalition.role,
      if (coalition.dateRangeLabel.isNotEmpty) coalition.dateRangeLabel,
    ].join(' · ');

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: partyColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            alignment: Alignment.center,
            child: Icon(Icons.handshake_outlined, size: 18, color: partyColor),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  coalition.abbreviation != null
                      ? '${coalition.coalitionName} (${coalition.abbreviation})'
                      : coalition.coalitionName,
                  style: AppTypography.bodyMed(colors.ink, size: 13.5),
                ),
                const SizedBox(height: 1),
                Text(
                  sub,
                  style: GoogleFonts.inter(
                    fontSize: 11.5,
                    color: colors.inkFaint,
                  ),
                ),
              ],
            ),
          ),
          if (coalition.isCurrent)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: colors.verified.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                'Active',
                style: GoogleFonts.inter(
                  fontSize: 10,
                  color: colors.verified,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ─── State presence ───────────────────────────────────────────────────────────

class _StatePresenceCard extends StatefulWidget {
  final List<StatePresence> presences;
  final Color partyColor;
  final AppColorScheme colors;

  const _StatePresenceCard({
    required this.presences,
    required this.partyColor,
    required this.colors,
  });

  @override
  State<_StatePresenceCard> createState() => _StatePresenceCardState();
}

class _StatePresenceCardState extends State<_StatePresenceCard> {
  bool _showAll = false;

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors;
    final govt = widget.presences.where((p) => p.formsGovernment).toList();
    final others = widget.presences.where((p) => !p.formsGovernment).toList();
    final visibleOthers = _showAll ? others : others.take(6).toList();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (govt.isNotEmpty) ...[
            Text(
              'IN GOVERNMENT',
              style: AppTypography.monoLabel(colors.inkFaint, size: 10.5),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: govt
                  .map(
                    (p) => _StateChip(
                      label: p.governmentRole != null
                          ? '${p.stateName} · ${p.governmentRole}'
                          : p.stateName,
                      color: widget.partyColor,
                      filled: true,
                      colors: colors,
                    ),
                  )
                  .toList(),
            ),
            if (others.isNotEmpty) const SizedBox(height: 16),
          ],
          if (others.isNotEmpty) ...[
            Text(
              'PRESENT IN',
              style: AppTypography.monoLabel(colors.inkFaint, size: 10.5),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: visibleOthers
                  .map(
                    (p) => _StateChip(
                      label: p.stateName,
                      color: widget.partyColor,
                      filled: false,
                      colors: colors,
                    ),
                  )
                  .toList(),
            ),
            if (others.length > 6)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: _MoreButton(
                  expanded: _showAll,
                  collapsedLabel: 'Show ${others.length - 6} more states',
                  colors: colors,
                  onTap: () => setState(() => _showAll = !_showAll),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _StateChip extends StatelessWidget {
  final String label;
  final Color color;
  final bool filled;
  final AppColorScheme colors;

  const _StateChip({
    required this.label,
    required this.color,
    required this.filled,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: filled ? color.withValues(alpha: 0.12) : colors.surface2,
        borderRadius: BorderRadius.circular(999),
        border: filled
            ? Border.all(color: color.withValues(alpha: 0.35))
            : null,
      ),
      child: Text(
        label,
        style: GoogleFonts.inter(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: filled ? color : colors.inkSoft,
        ),
      ),
    );
  }
}

// ─── Vote share trend (real data, replaces fake approval chart) ───────────────

class _ElectionHistorySection extends StatefulWidget {
  final List<ElectionResult> history;
  final Color partyColor;
  final AppColorScheme colors;

  const _ElectionHistorySection({
    required this.history,
    required this.partyColor,
    required this.colors,
  });

  @override
  State<_ElectionHistorySection> createState() =>
      _ElectionHistorySectionState();
}

class _ElectionHistorySectionState extends State<_ElectionHistorySection> {
  bool _showAll = false;

  @override
  Widget build(BuildContext context) {
    final sorted = [...widget.history]
      ..sort((a, b) => b.year.compareTo(a.year));
    final visible = _showAll ? sorted : sorted.take(5).toList();

    return Column(
      children: [
        ...visible.map(
          (r) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _ElectionResultCard(
              result: r,
              partyColor: widget.partyColor,
              colors: widget.colors,
            ),
          ),
        ),
        if (sorted.length > 5)
          _MoreButton(
            expanded: _showAll,
            collapsedLabel: 'Show all ${sorted.length} elections',
            colors: widget.colors,
            onTap: () => setState(() => _showAll = !_showAll),
          ),
      ],
    );
  }
}

class _ElectionResultCard extends StatelessWidget {
  final ElectionResult result;
  final Color partyColor;
  final AppColorScheme colors;

  const _ElectionResultCard({
    required this.result,
    required this.partyColor,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    final contested = result.seatsContested;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${result.year}',
            style: AppTypography.bodyMed(colors.accent, size: 13),
          ),
          const SizedBox(height: 8),
          Text(
            result.electionName,
            style: AppTypography.headline(colors.ink, size: 18),
          ),
          const SizedBox(height: 20),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: CivicMetric(
                  value: '${result.seatsWon}',
                  label: 'Seats won',
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: CivicMetric(
                  value: result.voteSharePercent == null
                      ? '—'
                      : '${result.voteSharePercent!.toStringAsFixed(1)}%',
                  label: result.voteSharePercent == null
                      ? 'Vote share not recorded'
                      : 'Recorded vote share',
                ),
              ),
            ],
          ),
          if (contested != null && contested > 0) ...[
            const SizedBox(height: 18),
            LinearProgressIndicator(
              value: (result.seatsWon / contested).clamp(0, 1),
              minHeight: 7,
              color: partyColor,
              backgroundColor: colors.surface2,
              borderRadius: BorderRadius.circular(4),
              semanticsLabel: 'Share of contested seats won',
            ),
            const SizedBox(height: 8),
            Text(
              '${result.seatsWon} won out of $contested seats contested',
              style: AppTypography.caption(colors.inkSoft),
            ),
          ] else ...[
            const SizedBox(height: 12),
            Text(
              contested == null
                  ? 'Seats contested not recorded'
                  : '$contested seats contested',
              style: AppTypography.caption(colors.inkSoft),
            ),
          ],
        ],
      ),
    );
  }
}

// ─── Timeline ─────────────────────────────────────────────────────────────────

class _TimelineSection extends StatefulWidget {
  final List<TimelineEvent> events;
  final Color partyColor;
  final AppColorScheme colors;

  const _TimelineSection({
    required this.events,
    required this.partyColor,
    required this.colors,
  });

  @override
  State<_TimelineSection> createState() => _TimelineSectionState();
}

class _TimelineSectionState extends State<_TimelineSection> {
  bool _showAll = false;

  @override
  Widget build(BuildContext context) {
    // Most recent first when a year is present; undated events sink to the end.
    final sorted = [...widget.events]
      ..sort((a, b) {
        final ay = a.year ?? -1;
        final by = b.year ?? -1;
        if (ay != by) return by.compareTo(ay);
        return a.displayOrder.compareTo(b.displayOrder);
      });
    final visible = _showAll ? sorted : sorted.take(5).toList();

    return Column(
      children: [
        ...visible.asMap().entries.map(
          (e) => _TimelineRow(
            event: e.value,
            isLast: e.key == visible.length - 1,
            partyColor: widget.partyColor,
            colors: widget.colors,
          ),
        ),
        if (sorted.length > 5)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: _MoreButton(
              expanded: _showAll,
              collapsedLabel: 'Show all ${sorted.length} events',
              colors: widget.colors,
              onTap: () => setState(() => _showAll = !_showAll),
            ),
          ),
      ],
    );
  }
}

class _TimelineRow extends StatelessWidget {
  final TimelineEvent event;
  final bool isLast;
  final Color partyColor;
  final AppColorScheme colors;

  const _TimelineRow({
    required this.event,
    required this.isLast,
    required this.partyColor,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    final when = event.yearRange ?? (event.year != null ? '${event.year}' : '');
    final hasDetail =
        event.description != null && event.description!.trim().isNotEmpty;

    return GestureDetector(
      onTap: hasDetail
          ? () => _showDetailSheet(
              context,
              colors: colors,
              title: event.title,
              accent: partyColor,
              subtitle: when.isNotEmpty
                  ? '$when · ${_cap(event.eventType)}'
                  : _cap(event.eventType),
              body: event.description,
            )
          : null,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Rail
            Column(
              children: [
                Container(
                  width: 11,
                  height: 11,
                  margin: const EdgeInsets.only(top: 3),
                  decoration: BoxDecoration(
                    color: partyColor,
                    shape: BoxShape.circle,
                    border: Border.all(color: colors.surface, width: 2),
                  ),
                ),
                if (!isLast)
                  Expanded(child: Container(width: 2, color: colors.border)),
              ],
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(bottom: isLast ? 0 : 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (when.isNotEmpty)
                      Text(
                        when,
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          color: partyColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    const SizedBox(height: 2),
                    Text(
                      event.title,
                      style: AppTypography.bodyMed(colors.ink, size: 13.5),
                    ),
                    if (hasDetail) ...[
                      const SizedBox(height: 2),
                      Text(
                        event.description!,
                        style: AppTypography.body(colors.inkSoft, size: 12.5),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _cap(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}

// ─── Links (website + Wikipedia only — social handles live in the header) ────

class _LinksCard extends StatelessWidget {
  final String? website;
  final String? wikipediaUrl;
  final AppColorScheme colors;

  const _LinksCard({
    required this.website,
    required this.wikipediaUrl,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[
      if (website != null && website!.trim().isNotEmpty)
        _LinkRow(icon: Icons.language, label: website!, colors: colors),
      if (wikipediaUrl != null && wikipediaUrl!.trim().isNotEmpty)
        _LinkRow(
          icon: Icons.menu_book_outlined,
          label: wikipediaUrl!,
          colors: colors,
        ),
    ];

    if (rows.isEmpty) {
      return Text(
        'No links available.',
        style: AppTypography.body(colors.inkFaint, size: 13),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: colors.accentSoft,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.accent.withValues(alpha: 0.2)),
      ),
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            rows[i],
            if (i < rows.length - 1)
              Divider(height: 1, color: colors.accent.withValues(alpha: 0.15)),
          ],
        ],
      ),
    );
  }
}

class _LinkRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final AppColorScheme colors;

  const _LinkRow({
    required this.icon,
    required this.label,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Align(
        alignment: Alignment.centerLeft,
        child: SourceLink(
          source: label,
          label: icon == Icons.language
              ? 'Official website'
              : 'Wikipedia profile',
        ),
      ),
    );
  }
}

// ─── Founders ─────────────────────────────────────────────────────────────────

class _FoundersSection extends StatelessWidget {
  final List<PartyFounderItem> founders;
  final Color partyColor;
  final AppColorScheme colors;

  const _FoundersSection({
    required this.founders,
    required this.partyColor,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: founders
          .map(
            (f) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _FounderCard(
                founder: f,
                partyColor: partyColor,
                colors: colors,
              ),
            ),
          )
          .toList(),
    );
  }
}

class _FounderCard extends StatelessWidget {
  final PartyFounderItem founder;
  final Color partyColor;
  final AppColorScheme colors;

  const _FounderCard({
    required this.founder,
    required this.partyColor,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    final hasRemarks =
        founder.remarks != null && founder.remarks!.trim().isNotEmpty;
    final subtitle = <String>[
      if (founder.role != null && founder.role!.trim().isNotEmpty)
        founder.role!,
    ].join(' · ');

    final card = Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: partyColor.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Text(
              founder.initials,
              style: GoogleFonts.inter(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: partyColor,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  founder.founderName,
                  style: AppTypography.bodyMed(colors.ink, size: 14),
                ),
                if (subtitle.isNotEmpty) ...[
                  const SizedBox(height: 1),
                  Text(
                    subtitle,
                    style: GoogleFonts.inter(
                      fontSize: 11.5,
                      color: colors.inkFaint,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (founder.isPrimaryFounder)
            Container(
              margin: const EdgeInsets.only(right: 4),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: partyColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                'Founder',
                style: GoogleFonts.inter(
                  fontSize: 10,
                  color: partyColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          if (hasRemarks)
            Icon(Icons.chevron_right, size: 16, color: colors.inkFaint),
        ],
      ),
    );

    if (!hasRemarks) return card;

    return GestureDetector(
      onTap: () => _showDetailSheet(
        context,
        colors: colors,
        title: founder.founderName,
        accent: partyColor,
        subtitle: founder.role,
        rows: [
          if (founder.role != null && founder.role!.trim().isNotEmpty)
            _SheetRow('Role', founder.role!),
          _SheetRow(
            'Status',
            founder.isPrimaryFounder ? 'Primary founder' : 'Co-founder',
          ),
        ],
        body: founder.remarks,
      ),
      child: card,
    );
  }
}

// ─── Wings & affiliates ───────────────────────────────────────────────────────

class _WingsCard extends StatelessWidget {
  final List<({String label, String name})> wings;
  final Color partyColor;
  final AppColorScheme colors;

  const _WingsCard({
    required this.wings,
    required this.partyColor,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        children: [
          for (var i = 0; i < wings.length; i++) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.groups_outlined, size: 18, color: partyColor),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          wings[i].label.toUpperCase(),
                          style: AppTypography.monoLabel(
                            colors.inkFaint,
                            size: 10.5,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          wings[i].name,
                          style: AppTypography.body(colors.ink, size: 13.5),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (i < wings.length - 1) Divider(height: 1, color: colors.border),
          ],
        ],
      ),
    );
  }
}

// ─── Office / headquarters ────────────────────────────────────────────────────

class _OfficeCard extends StatelessWidget {
  final PartyOffice office;
  final Color partyColor;
  final AppColorScheme colors;

  const _OfficeCard({
    required this.office,
    required this.partyColor,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    final title =
        (office.officeName != null && office.officeName!.trim().isNotEmpty)
        ? office.officeName!
        : _typeLabel(office.addressType);
    final address = office.formattedAddress;
    final phone = office.phoneNumber;
    final email = office.email;
    final hasMap =
        office.googleMapUrl != null && office.googleMapUrl!.trim().isNotEmpty;

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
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
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: partyColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: Icon(
                  Icons.location_on_outlined,
                  size: 18,
                  color: partyColor,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTypography.bodyMed(colors.ink, size: 13.5),
                    ),
                    Text(
                      _typeLabel(office.addressType),
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        color: colors.inkFaint,
                      ),
                    ),
                  ],
                ),
              ),
              if (office.isCurrent)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: colors.verified.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    'Current',
                    style: GoogleFonts.inter(
                      fontSize: 10,
                      color: colors.verified,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
          if (address.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(address, style: AppTypography.body(colors.inkSoft, size: 13)),
          ],
          if (phone != null && phone.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            _contactRow(Icons.phone_outlined, phone),
          ],
          if (email != null && email.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            _contactRow(Icons.mail_outline, email),
          ],
          if (hasMap) ...[
            const SizedBox(height: 8),
            _contactRow(Icons.map_outlined, 'View on map', accent: true),
          ],
        ],
      ),
    );
  }

  Widget _contactRow(IconData icon, String text, {bool accent = false}) {
    final color = accent ? colors.accent : colors.inkSoft;
    return Row(
      children: [
        Icon(icon, size: 15, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: AppTypography.body(color, size: 12.5),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  static String _typeLabel(String? type) {
    if (type == null || type.trim().isEmpty) return 'Office';
    final t = type.replaceAll('_', ' ').trim();
    return t.isEmpty ? 'Office' : t[0].toUpperCase() + t.substring(1);
  }
}

// ─── Shared: section label + "show more" + detail sheet ───────────────────────

class _Section extends StatelessWidget {
  final String text;
  final AppColorScheme colors;
  const _Section(this.text, this.colors);

  @override
  Widget build(BuildContext context) =>
      Text(text, style: AppTypography.headline(colors.ink, size: 18));
}

class _MoreButton extends StatelessWidget {
  final bool expanded;
  final String collapsedLabel;
  final AppColorScheme colors;
  final VoidCallback onTap;

  const _MoreButton({
    required this.expanded,
    required this.collapsedLabel,
    required this.colors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              expanded ? 'Show less' : collapsedLabel,
              style: AppTypography.bodyMed(colors.accent, size: 13),
            ),
            const SizedBox(width: 4),
            Icon(
              expanded ? Icons.expand_less : Icons.expand_more,
              size: 18,
              color: colors.accent,
            ),
          ],
        ),
      ),
    );
  }
}

class _SheetRow {
  final String label;
  final String value;
  const _SheetRow(this.label, this.value);
}

void _showDetailSheet(
  BuildContext context, {
  required AppColorScheme colors,
  required String title,
  required Color accent,
  String? subtitle,
  String? body,
  List<_SheetRow> rows = const [],
  String? link,
}) {
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: colors.surface,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        20 + MediaQuery.of(ctx).padding.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppTypography.headline(colors.ink, size: 20)),
          if (subtitle != null) ...[
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: GoogleFonts.inter(fontSize: 12, color: accent),
            ),
          ],
          if (rows.isNotEmpty) ...[
            const SizedBox(height: 16),
            ...rows.map(
              (r) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 90,
                      child: Text(
                        r.label.toUpperCase(),
                        style: AppTypography.monoLabel(
                          colors.inkFaint,
                          size: 10.5,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        r.value,
                        style: AppTypography.body(colors.ink, size: 14),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (body != null && body.trim().isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(body, style: AppTypography.body(colors.inkSoft)),
          ],
          if (link != null && link.trim().isNotEmpty) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colors.accentSoft,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.menu_book_outlined,
                    size: 16,
                    color: colors.accent,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      link,
                      style: AppTypography.body(colors.accent, size: 12.5),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    ),
  );
}

String _socialUrl(String value, String host) {
  final trimmed = value.trim();
  if (trimmed.startsWith('https://') || trimmed.startsWith('http://')) {
    return trimmed;
  }
  return Uri.https(host, trimmed.replaceFirst(RegExp(r'^@'), '')).toString();
}

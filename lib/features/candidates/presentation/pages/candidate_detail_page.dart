import '../../../../core/widgets/civic_profile_widgets.dart';
import '../../../../core/widgets/source_link.dart';
import 'candidate_compare_page.dart';
import 'person_profile_page.dart';
import '../../../../core/widgets/civic_widgets.dart';
import 'package:flutter/material.dart';
import 'package:in_election/core/theme/script_fonts.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/party_colors.dart';
import '../../../../core/utils/inr_format.dart';
import '../../../../core/widgets/detail_widgets.dart';
import '../../data/repositories/candidate_repository.dart';
import '../../domain/entities/candidate_detail.dart';
import '../../domain/entities/person_profile.dart';
import '../../../../core/config/feature_flags.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/widgets/equal_height_row.dart';
import '../../../../core/localization/names.dart';

/// Full profile of one candidature: identity, contest result and all the
/// affidavit-derived data (criminal record, finances, income, education,
/// expenses, contacts). Reached from a person's electoral history.
class CandidateDetailPage extends StatefulWidget {
  final int candidateId;
  final CandidateRepository? repository;

  // Optional preview values so the header renders instantly while loading.
  final String? previewName;
  final String? previewPhotoUrl;
  final String? previewPartyColors;
  final String? previewPartyCode;

  const CandidateDetailPage({
    super.key,
    required this.candidateId,
    this.repository,
    this.previewName,
    this.previewPhotoUrl,
    this.previewPartyColors,
    this.previewPartyCode,
  });

  @override
  State<CandidateDetailPage> createState() => _CandidateDetailPageState();
}

class _CandidateDetailPageState extends State<CandidateDetailPage> {
  late final _repo = widget.repository ?? CandidateRepository(ApiClient());
  late Future<CandidateDetail> _future;

  @override
  void initState() {
    super.initState();
    _future = _repo.getCandidate(widget.candidateId);
  }

  Color _accent(String? colors, String? code) =>
      partyBrandColor(colors, fallback: partyFallbackColor(code ?? 'IND'));

  @override
  Widget build(BuildContext context) {
    final colors = civicColors(context);
    return FutureBuilder<CandidateDetail>(
      future: _future,
      builder: (context, snap) {
        final accent = _accent(
          snap.data?.partyColors ?? widget.previewPartyColors,
          snap.data?.partyCode ?? widget.previewPartyCode,
        );

        Widget body;
        if (snap.connectionState == ConnectionState.waiting) {
          body = Center(
            child: CircularProgressIndicator(strokeWidth: 2, color: accent),
          );
        } else if (snap.hasError) {
          body = CivicMessage(
            title: tr('Candidate could not load'),
            message: tr('Check your connection and try again.'),
            onRetry: () => setState(() {
              _future = _repo.getCandidate(widget.candidateId);
            }),
          );
        } else {
          body = _CandidateBody(
            candidate: snap.data!,
            repository: _repo,
            accent: accent,
            colors: colors,
          );
        }

        return DetailScaffold(
          // The candidate's name, which stays in view once the page scrolls.
          title:
              snap.data?.personName ??
              widget.previewName ??
              tr('Candidate record'),
          colors: colors,
          accent: accent,
          actions: [
            if (snap.data != null &&
                FeatureFlags.current.value.candidateCompare)
              IconButton(
                tooltip: tr('Compare candidates'),
                icon: Icon(Icons.compare_arrows_rounded, color: colors.ink),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => CandidateComparePage(
                      first: snap.data!,
                      repository: _repo,
                    ),
                  ),
                ),
              ),
          ],
          body: CivicViewport(child: body),
        );
      },
    );
  }
}

class _CandidateBody extends StatelessWidget {
  /// The Sources tab is hidden for now; flip to bring it back.
  static const _showSources = false;

  final CandidateDetail candidate;
  final CandidateRepository repository;
  final Color accent;
  final AppColorScheme colors;
  const _CandidateBody({
    required this.candidate,
    required this.repository,
    required this.accent,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    final c = candidate;
    final tabs = [
      tr('Overview'),
      tr('Declarations'),
      if (_showSources) tr('Sources'),
    ];
    return DefaultTabController(
      length: tabs.length,
      child: NestedScrollView(
        headerSliverBuilder: (context, _) => [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: _Hero(candidate: c, accent: accent, colors: colors),
            ),
          ),
          SliverPersistentHeader(
            pinned: true,
            delegate: ProfileTabs(
              // The chosen tab is a pill, like the app's other filters.
              TabBar(
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                labelPadding: const EdgeInsets.symmetric(horizontal: 18),
                dividerColor: Colors.transparent,
                indicatorSize: TabBarIndicatorSize.tab,
                indicatorPadding: const EdgeInsets.symmetric(vertical: 6),
                indicator: BoxDecoration(
                  color: colors.accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: colors.accent, width: 1.4),
                ),
                splashBorderRadius: BorderRadius.circular(999),
                labelColor: colors.accent,
                unselectedLabelColor: colors.inkSoft,
                labelStyle: AppTypography.bodyMed(colors.ink, size: 14),
                tabs: [for (final t in tabs) Tab(text: t)],
              ),
            ),
          ),
        ],
        body: TabBarView(
          children: [
            // The contest, and the person behind it: their public profile
            // is part of the overview.
            _OverviewTab(
              key: const PageStorageKey('candidate-overview'),
              candidate: c,
              repository: repository,
              accent: accent,
              colors: colors,
            ),
            ProfileTabBody(
              key: const PageStorageKey('candidate-declarations'),
              children: [
                _SectionTitle(
                  tr('Assets & liabilities'),
                  Icons.account_balance_wallet_rounded,
                  colors,
                  accent,
                ),
                _FinancialSection(candidate: c, accent: accent, colors: colors),
                const SizedBox(height: 24),
                _SectionTitle(
                  tr('Recorded criminal cases'),
                  Icons.gavel_rounded,
                  colors,
                  accent,
                ),
                _CriminalSection(candidate: c, colors: colors),
                if (c.incomeRecords.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  _SectionTitle(
                    tr('Income tax declarations'),
                    Icons.receipt_long_rounded,
                    colors,
                    accent,
                  ),
                  _IncomeSection(candidate: c, colors: colors),
                ],
                if (c.expenses.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  _SectionTitle(
                    tr('Election expenses'),
                    Icons.payments_rounded,
                    colors,
                    accent,
                  ),
                  _ExpenseSection(candidate: c, colors: colors),
                ],
              ],
            ),
            if (_showSources)
              ProfileTabBody(
                key: const PageStorageKey('candidate-sources'),
                children: [
                  _AffidavitSection(candidate: c, colors: colors),
                  if (c.notes?.trim().isNotEmpty == true) ...[
                    const SizedBox(height: 24),
                    SectionHeader(tr('Record notes'), colors),
                    Text(c.notes!, style: AppTypography.body(colors.inkSoft)),
                  ],
                ],
              ),
          ],
        ),
      ),
    );
  }
}

// ─── Overview ─────────────────────────────────────────────────────────────────

/// The contest and the person behind it. The record's own sections show at
/// once; the person's public profile is fetched alongside and its sections
/// take their places among them when it arrives.
class _OverviewTab extends StatefulWidget {
  /// The public profile is part of this page now, so the button that opened
  /// it as a page of its own is hidden; flip to bring it back.
  static const _showPublicProfileLink = false;

  final CandidateDetail candidate;
  final CandidateRepository repository;
  final Color accent;
  final AppColorScheme colors;
  const _OverviewTab({
    super.key,
    required this.candidate,
    required this.repository,
    required this.accent,
    required this.colors,
  });

  @override
  State<_OverviewTab> createState() => _OverviewTabState();
}

class _OverviewTabState extends State<_OverviewTab>
    with AutomaticKeepAliveClientMixin {
  late Future<PersonProfile> _future = widget.repository.getPerson(
    widget.candidate.personId,
  );

  @override
  bool get wantKeepAlive => true;

  static const _icons = {
    'Parliamentary activity': Icons.forum_rounded,
    'Timeline': Icons.timeline_rounded,
    'Key achievements': Icons.emoji_events_rounded,
    'Contact': Icons.alternate_email_rounded,
    'In the news': Icons.newspaper_rounded,
    'Party roles': Icons.flag_rounded,
    'Electoral history': Icons.how_to_vote_rounded,
  };

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final c = widget.candidate;
    final colors = widget.colors;
    final accent = widget.accent;
    return FutureBuilder<PersonProfile>(
      future: _future,
      builder: (context, snap) {
        final loading = snap.connectionState != ConnectionState.done;
        final p = snap.data;

        // Some of the profile's sections, in the record's own style.
        Widget profile(Set<ProfilePart> parts) => PersonProfileSections(
          profile: p!,
          accent: accent,
          colors: colors,
          parts: parts,
          header: (title) => _SectionTitle(
            title,
            _icons[title] ?? Icons.label_rounded,
            colors,
            accent,
          ),
        );

        // What the profile says about the person, beyond the record's own
        // lines; said once where the two repeat each other.
        final words = <String>{
          if (c.bio?.trim().isNotEmpty == true) c.bio!.trim(),
          if (p?.displayBio?.trim().isNotEmpty == true) p!.displayBio!.trim(),
          if (p?.bio?.trim().isNotEmpty == true) p!.bio!.trim(),
        };

        return ProfileTabBody(
          children: [
            _SectionTitle(
              tr('Election result'),
              Icons.how_to_vote_rounded,
              colors,
              accent,
            ),
            _ContestSection(candidate: c, accent: accent, colors: colors),
            // Their record at the polls, beneath this contest.
            if (p != null) ...[
              const SizedBox(height: 12),
              profile({ProfilePart.stats}),
            ] else
              const SizedBox(height: 24),
            _SectionTitle(
              tr('About the candidate'),
              Icons.person_rounded,
              colors,
              accent,
            ),
            _Panel(
              accent: accent,
              colors: colors,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _FactGrid(
                    colors: colors,
                    facts: [
                      (
                        Icons.cake_rounded,
                        tr('Age at nomination'),
                        c.ageAtNomination == null
                            ? tr('Not recorded')
                            : trf('{n} years', {'n': '${c.ageAtNomination}'}),
                      ),
                      (
                        Icons.school_rounded,
                        tr('Highest education'),
                        c.highestEducation ?? tr('Not recorded'),
                      ),
                      if (c.occupation != null)
                        (Icons.work_rounded, tr('Occupation'), c.occupation!),
                      if (c.gender != null)
                        (Icons.wc_rounded, tr('Gender'), c.gender!),
                      if (p?.dateOfBirth != null)
                        (
                          Icons.event_rounded,
                          tr('Born'),
                          '${p!.dateOfBirth!.year}',
                        ),
                      if (p?.birthPlace?.trim().isNotEmpty == true)
                        (Icons.place_rounded, tr('Birthplace'), p!.birthPlace!),
                    ],
                  ),
                  for (final text in words) ...[
                    const SizedBox(height: 14),
                    Text(text, style: AppTypography.body(colors.inkSoft)),
                  ],
                  if (_OverviewTab._showPublicProfileLink) ...[
                    const SizedBox(height: 14),
                    OutlinedButton.icon(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => PersonProfilePage(
                            personId: c.personId,
                            previewName: c.personName,
                            previewPhotoUrl: c.photoImageUrl,
                            accent: accent,
                          ),
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: colors.accent,
                        backgroundColor: colors.accent.withValues(alpha: 0.08),
                        side: BorderSide(color: colors.accent, width: 1.4),
                        shape: const StadiumBorder(),
                      ),
                      icon: const Icon(Icons.person_outline),
                      label: Text(tr('View public profile')),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 24),
            if (c.education.isNotEmpty) ...[
              _SectionTitle(
                tr('Education history'),
                Icons.school_rounded,
                colors,
                accent,
              ),
              _EducationSection(candidate: c, accent: accent, colors: colors),
              const SizedBox(height: 24),
            ],
            if (p != null)
              profile({
                ProfilePart.activity,
                ProfilePart.timeline,
                ProfilePart.achievements,
              }),
            if (c.contacts.isNotEmpty) ...[
              _SectionTitle(
                tr('Public contacts'),
                Icons.alternate_email_rounded,
                colors,
                accent,
              ),
              _ContactSection(candidate: c, accent: accent, colors: colors),
              const SizedBox(height: 24),
            ],
            if (p != null)
              profile({
                ProfilePart.contact,
                ProfilePart.news,
                ProfilePart.roles,
                ProfilePart.history,
              }),
            if (loading)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Center(
                  child: SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: accent,
                    ),
                  ),
                ),
              )
            else if (snap.hasError)
              // The record stands on its own; the rest can be asked for again.
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => setState(() {
                    _future = widget.repository.getPerson(c.personId);
                  }),
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: Text(tr('Load the rest of the profile')),
                ),
              ),
          ],
        );
      },
    );
  }
}

// ─── Building blocks ──────────────────────────────────────────────────────────

/// A card for a section. With an [accent] it is edged and lit from its corner
/// in that colour, the party's; without one it is plain.
class _Panel extends StatelessWidget {
  final Color? accent;
  final AppColorScheme colors;
  final EdgeInsetsGeometry padding;
  final Widget child;
  const _Panel({
    this.accent,
    required this.colors,
    this.padding = const EdgeInsets.all(14),
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final lit = accent;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [
            lit?.withValues(alpha: 0.85) ?? colors.border,
            colors.border,
            colors.border,
          ],
        ),
        boxShadow: [
          if (lit != null)
            BoxShadow(
              color: lit.withValues(alpha: 0.12),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
        ],
      ),
      padding: const EdgeInsets.all(1.3),
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(18.7),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            if (lit != null)
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: const Alignment(1, -1),
                        radius: 1.1,
                        colors: [
                          lit.withValues(alpha: 0.2),
                          lit.withValues(alpha: 0),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            Padding(padding: padding, child: child),
          ],
        ),
      ),
    );
  }
}

/// A section's name, behind a short bar of the party's colour and its icon.
class _SectionTitle extends StatelessWidget {
  final String text;
  final IconData icon;
  final AppColorScheme colors;
  final Color accent;
  const _SectionTitle(this.text, this.icon, this.colors, this.accent);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(2, 0, 2, 12),
    child: Row(
      children: [
        Container(
          width: 18,
          height: 4,
          decoration: BoxDecoration(
            color: accent,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 8),
        Icon(icon, size: 16, color: colors.accent),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            tr(text).toUpperCase(),
            style: GoogleFonts.publicSans(
              color: colors.accent,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.1,
            ),
          ),
        ),
      ],
    ),
  );
}

/// An icon on a soft tile of [tone].
class _IconTile extends StatelessWidget {
  final IconData icon;
  final Color tone;
  final double size;
  const _IconTile(this.icon, this.tone, {this.size = 34});

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: tone.withValues(alpha: 0.16),
      borderRadius: BorderRadius.circular(size * 0.3),
    ),
    child: Icon(icon, size: size * 0.52, color: tone),
  );
}

/// Facts as tiles, two across where they fit: an icon, the value and what it
/// is.
class _FactGrid extends StatelessWidget {
  final AppColorScheme colors;
  final List<(IconData, String, String)> facts;
  const _FactGrid({required this.colors, required this.facts});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final columns =
          constraints.maxWidth < 300 ||
              MediaQuery.textScalerOf(context).scale(1) > 1.2
          ? 1
          : 2;
      const gap = 14.0;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final (icon, label, value) in facts)
            SizedBox(
              width: (constraints.maxWidth - gap * (columns - 1)) / columns,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _IconTile(icon, colors.accent),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          value,
                          style: AppTypography.bodyMed(colors.ink, size: 14.5),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          label,
                          style: AppTypography.caption(colors.inkSoft),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      );
    },
  );
}

/// A headline figure in a tile of its own: an icon, the amount and its name.
class _FigureTile extends StatelessWidget {
  final AppColorScheme colors;
  final IconData icon;
  final String value;
  final String label;
  final Color tone;
  const _FigureTile({
    required this.colors,
    required this.icon,
    required this.value,
    required this.label,
    required this.tone,
  });

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: colors.surface2.withValues(alpha: 0.7),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: colors.border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _IconTile(icon, tone),
        const SizedBox(height: 12),
        Text(value, style: AppTypography.headline(colors.ink, size: 20)),
        const SizedBox(height: 3),
        Text(label, style: AppTypography.caption(colors.inkSoft)),
      ],
    ),
  );
}

/// Tiles side by side where they fit, one above the other on a narrow screen
/// or at large text sizes.
class _TileRow extends StatelessWidget {
  final List<Widget> tiles;
  const _TileRow(this.tiles);

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      if (constraints.maxWidth < 300 ||
          MediaQuery.textScalerOf(context).scale(1) > 1.2) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, t) in tiles.indexed) ...[
              if (i > 0) const SizedBox(height: 10),
              t,
            ],
          ],
        );
      }
      return EqualHeightRow(
        children: [
          for (final (i, t) in tiles.indexed) ...[
            if (i > 0) const SizedBox(width: 10),
            Expanded(child: t),
          ],
        ],
      );
    },
  );
}

// ─── Hero ─────────────────────────────────────────────────────────────────────

/// The top of the record: who, for which party and where, how it went, and
/// the three figures people look for first.
class _Hero extends StatelessWidget {
  final CandidateDetail candidate;
  final Color accent;
  final AppColorScheme colors;
  const _Hero({
    required this.candidate,
    required this.accent,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    final c = candidate;
    final cases = c.criminalCaseCount;
    final figures = [
      (
        c.voteSharePercent == null
            ? '—'
            : '${c.voteSharePercent!.toStringAsFixed(1)}%',
        tr('Vote share'),
        null as Color?,
      ),
      (
        c.totalAssets == null ? '—' : inrCompact(c.totalAssets),
        tr('Declared assets'),
        null as Color?,
      ),
      (
        cases == null ? '—' : '$cases',
        tr('Declared cases'),
        // A declared case stands out; none does not.
        cases != null && cases > 0 ? colors.disputed : null,
      ),
    ];
    return _Panel(
      accent: accent,
      colors: colors,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              // The portrait, ringed in the party's colour.
              final portrait = Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: accent, width: 2.5),
                  boxShadow: [
                    BoxShadow(
                      color: accent.withValues(alpha: 0.4),
                      blurRadius: 14,
                    ),
                  ],
                ),
                child: Avatar(
                  photoUrl: c.photoImageUrl,
                  name: c.personName,
                  accent: accent,
                  size: 72,
                ),
              );
              final who = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // The name is the page's title, above; the card starts with
                  // the party.
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 7),
                        child: Container(
                          width: 9,
                          height: 9,
                          decoration: BoxDecoration(
                            color: accent,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          c.partyLabel,
                          style: AppTypography.headline(colors.ink, size: 18),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 7),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.location_on_rounded,
                        color: colors.accent,
                        size: 15,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          [
                            c.constituencyName,
                            if (c.stateName != null) localName(c.stateName!),
                          ].join(', '),
                          style: AppTypography.body(colors.inkSoft, size: 13.5),
                        ),
                      ),
                    ],
                  ),
                  if (c.aliasName?.trim().isNotEmpty == true) ...[
                    const SizedBox(height: 5),
                    Text(
                      trf('Also known as {name}', {'name': '${c.aliasName}'}),
                      style: AppTypography.caption(colors.inkSoft),
                    ),
                  ],
                ],
              );
              // Beside the portrait where there is room; beneath it on a
              // narrow screen or at large text sizes, so the name is not
              // squeezed into a column.
              if (constraints.maxWidth < 280 ||
                  MediaQuery.textScalerOf(context).scale(1) > 1.2) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [portrait, const SizedBox(height: 12), who],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  portrait,
                  const SizedBox(width: 14),
                  Expanded(child: who),
                ],
              );
            },
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              Pill(
                localResult(c.result),
                _resultColor(c.result, colors),
                icon: c.isWinner
                    ? Icons.check_circle_outline
                    : Icons.how_to_vote_outlined,
              ),
              Pill(
                trf('{year} election', {'year': '${c.electionYear}'}),
                colors.inkSoft,
              ),
              if (c.isSittingMember) Pill(tr('Sitting member'), colors.inkSoft),
              if (c.isReContesting) Pill(tr('Recontesting'), colors.inkSoft),
            ],
          ),
          const SizedBox(height: 14),
          // The record at a glance.
          Container(
            decoration: BoxDecoration(
              color: colors.surface2.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: colors.border),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: LayoutBuilder(
              builder: (context, constraints) {
                Widget figure((String, String, Color?) f) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      f.$1,
                      style: AppTypography.headline(
                        f.$3 ?? colors.ink,
                        size: 17,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(f.$2, style: AppTypography.caption(colors.inkSoft)),
                  ],
                );
                if (constraints.maxWidth < 280 ||
                    MediaQuery.textScalerOf(context).scale(1) > 1.2) {
                  return Wrap(
                    spacing: 22,
                    runSpacing: 10,
                    children: [for (final f in figures) figure(f)],
                  );
                }
                return EqualHeightRow(
                  children: [
                    for (final (i, f) in figures.indexed) ...[
                      if (i > 0)
                        VerticalDivider(width: 21, color: colors.border),
                      Expanded(child: figure(f)),
                    ],
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Contest & result ─────────────────────────────────────────────────────────

class _ContestSection extends StatelessWidget {
  final CandidateDetail candidate;
  final Color accent;
  final AppColorScheme colors;
  const _ContestSection({
    required this.candidate,
    required this.accent,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    final c = candidate;
    final stats = [
      (
        tr('Votes received'),
        c.votesReceived == null
            ? tr('Not recorded')
            : inrGroup(c.votesReceived),
      ),
      if (c.rankPosition != null)
        (tr('Position in contest'), '#${c.rankPosition}'),
      if (c.marginVotes != null)
        (
          tr('Recorded margin'),
          trf('{n} votes', {'n': inrGroup(c.marginVotes)}),
        ),
    ];
    final ring = _ShareRing(
      percent: c.voteSharePercent,
      accent: accent,
      colors: colors,
    );
    final figures = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, (label, value)) in stats.indexed) ...[
          if (i > 0) const SizedBox(height: 10),
          Text(
            value,
            style: AppTypography.headline(colors.ink, size: i == 0 ? 20 : 16),
          ),
          const SizedBox(height: 2),
          Text(label, style: AppTypography.caption(colors.inkSoft)),
        ],
      ],
    );
    return _Panel(
      accent: accent,
      colors: colors,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            c.electionName,
            style: AppTypography.bodyMed(colors.inkSoft, size: 14),
          ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, constraints) =>
                constraints.maxWidth < 280 ||
                    MediaQuery.textScalerOf(context).scale(1) > 1.2
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [ring, const SizedBox(height: 14), figures],
                  )
                : Row(
                    children: [
                      ring,
                      const SizedBox(width: 18),
                      Expanded(child: figures),
                    ],
                  ),
          ),
          if (c.constituencyType != null || c.symbolName != null) ...[
            const SizedBox(height: 10),
            Divider(height: 1, color: colors.border),
          ],
          if (c.constituencyType != null)
            ProfileField(
              label: tr('Seat type'),
              value: localElectionType(c.constituencyType!),
              colors: colors,
            ),
          if (c.symbolName != null)
            ProfileField(
              label: tr('Election symbol'),
              value: c.symbolName!,
              colors: colors,
            ),
        ],
      ),
    );
  }
}

/// The share of the vote as a ring that fills as the page opens, with the
/// figure at its centre.
class _ShareRing extends StatelessWidget {
  final double? percent;
  final Color accent;
  final AppColorScheme colors;
  const _ShareRing({
    required this.percent,
    required this.accent,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) => Semantics(
    label: percent == null
        ? tr('Vote share not recorded')
        : trf('Recorded vote share {pct} percent', {
            'pct': percent!.toStringAsFixed(1),
          }),
    child: ExcludeSemantics(
      child: SizedBox(
        width: 104,
        height: 104,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: ((percent ?? 0) / 100).clamp(0.0, 1.0)),
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 1000),
          curve: Curves.easeOutCubic,
          builder: (context, value, child) => CustomPaint(
            painter: _RingPainter(
              value: value,
              fill: accent,
              track: colors.surface2,
            ),
            child: child,
          ),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    percent == null
                        ? tr('Not recorded')
                        : '${percent!.toStringAsFixed(1)}%',
                    maxLines: 1,
                    style: AppTypography.headline(
                      colors.ink,
                      size: percent == null ? 12 : 19,
                    ),
                  ),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    tr('Vote share'),
                    maxLines: 1,
                    style: AppTypography.caption(colors.inkSoft),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _RingPainter extends CustomPainter {
  final double value;
  final Color fill;
  final Color track;
  _RingPainter({required this.value, required this.fill, required this.track});

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 9.0;
    final rect = (Offset.zero & size).deflate(stroke / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, 0, 6.2832, false, paint..color = track);
    if (value > 0) {
      canvas.drawArc(rect, -1.5708, 6.2832 * value, false, paint..color = fill);
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.value != value || old.fill != fill || old.track != track;
}

// ─── Criminal record ──────────────────────────────────────────────────────────

class _CriminalSection extends StatelessWidget {
  final CandidateDetail candidate;
  final AppColorScheme colors;
  const _CriminalSection({required this.candidate, required this.colors});

  @override
  Widget build(BuildContext context) {
    final cases = candidate.criminalCases;
    if (cases.isEmpty) {
      final declared = (candidate.criminalCaseCount ?? 0) > 0;
      return _Panel(
        colors: colors,
        child: Row(
          children: [
            _IconTile(
              declared ? Icons.gavel_rounded : Icons.info_outline_rounded,
              declared ? colors.disputed : colors.inkSoft,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                candidate.criminalCaseCount == null
                    ? tr(
                        'No source has stated how many cases this candidate declared. That is not the same as none.',
                      )
                    : candidate.criminalCaseCount! > 0
                    ? trf(
                        '{n} cases declared; case-level details are not available.',
                        {'n': '${candidate.criminalCaseCount}'},
                      )
                    : tr(
                        'No case details are available in this record. Check the original affidavit for the declaration.',
                      ),
                style: AppTypography.bodyMed(colors.inkSoft, size: 13.5),
              ),
            ),
          ],
        ),
      );
    }
    return Column(
      children: [
        for (final k in cases)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _CriminalCaseCard(item: k, colors: colors),
          ),
      ],
    );
  }
}

class _CriminalCaseCard extends StatelessWidget {
  final CriminalCase item;
  final AppColorScheme colors;
  const _CriminalCaseCard({required this.item, required this.colors});

  @override
  Widget build(BuildContext context) {
    final serious = item.isSerious;
    final accent = serious ? colors.disputed : colors.inkSoft;
    return InfoCard(
      colors: colors,
      borderColor: serious ? colors.disputed.withValues(alpha: 0.4) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                serious ? Icons.gavel : Icons.description_outlined,
                size: 16,
                color: accent,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  item.description ?? item.caseNumber ?? tr('Criminal case'),
                  style: AppTypography.bodyMed(colors.ink, size: 13.5),
                ),
              ),
              if (serious) Pill(tr('Serious'), colors.disputed),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              Pill(item.status, colors.info),
              if (item.chargesFramed)
                Pill(tr('Charges framed'), colors.disputed),
              for (final ch in item.charges) Pill(ch.label, colors.inkSoft),
            ],
          ),
          if (item.courtName != null || item.firNumber != null) ...[
            const SizedBox(height: 8),
            Text(
              [
                if (item.courtName != null) item.courtName,
                if (item.firNumber != null) 'FIR ${item.firNumber}',
                if (item.policeStation != null) item.policeStation,
              ].whereType<String>().join(' · '),
              style: GoogleFonts.inter(fontSize: 11, color: colors.inkFaint),
            ),
          ],
          if (item.sentenceDetails != null) ...[
            const SizedBox(height: 6),
            Text(
              trf('Sentence: {details}', {
                'details': '${item.sentenceDetails}',
              }),
              style: AppTypography.body(colors.inkSoft, size: 12.5),
            ),
          ],
        ],
      ),
    );
  }
}

// ─── Financials ───────────────────────────────────────────────────────────────

class _FinancialSection extends StatelessWidget {
  final CandidateDetail candidate;
  final Color accent;
  final AppColorScheme colors;
  const _FinancialSection({
    required this.candidate,
    required this.accent,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    final f = candidate.financials;
    if (f == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _TileRow([
            _FigureTile(
              colors: colors,
              icon: Icons.account_balance_wallet_rounded,
              tone: colors.accent,
              label: tr('Declared assets'),
              value: candidate.totalAssets == null
                  ? tr('Not recorded')
                  : inrCompact(candidate.totalAssets),
            ),
            _FigureTile(
              colors: colors,
              icon: Icons.credit_card_rounded,
              tone: colors.disputed,
              label: tr('Declared liabilities'),
              value: candidate.totalLiabilities == null
                  ? tr('Not recorded')
                  : inrCompact(candidate.totalLiabilities),
            ),
          ]),
          if (candidate.netWorth != null) ...[
            const SizedBox(height: 10),
            _FigureTile(
              colors: colors,
              icon: Icons.savings_rounded,
              tone: colors.verified,
              label: tr('Net worth'),
              value: inrCompact(candidate.netWorth),
            ),
          ],
          const SizedBox(height: 12),
          Text(
            tr(
              'An itemised financial declaration is not available in this record.',
            ),
            style: AppTypography.caption(colors.inkSoft),
          ),
        ],
      );
    }
    return Column(
      children: [
        _TileRow([
          _FigureTile(
            colors: colors,
            icon: Icons.account_balance_wallet_rounded,
            tone: colors.accent,
            label: tr('Declared assets'),
            value: f.totalAssets == null
                ? tr('Not recorded')
                : inrCompact(f.totalAssets),
          ),
          _FigureTile(
            colors: colors,
            icon: Icons.credit_card_rounded,
            tone: colors.disputed,
            label: tr('Declared liabilities'),
            value: f.totalLiabilities == null
                ? tr('Not recorded')
                : inrCompact(f.totalLiabilities),
          ),
        ]),
        if (f.asOnDate != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                trf('Declaration as of {date}', {
                  'date': _fmtDate(f.asOnDate!),
                }),
                style: AppTypography.caption(colors.inkSoft),
              ),
            ),
          ),
        const SizedBox(height: 10),
        _Panel(
          colors: colors,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          // The tile draws its ink on a Material of its own, above the
          // panel's surface.
          child: Material(
            type: MaterialType.transparency,
            child: Theme(
              data: Theme.of(
                context,
              ).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                // Its own storage key. Without one, the tile's saved open/closed
                // state is looked up under the enclosing tab's PageStorageKey —
                // where the list keeps its scroll offset — and reading that double
                // back as a bool broke the whole Declarations tab.
                key: const PageStorageKey('candidate-financial-details'),
                tilePadding: EdgeInsets.zero,
                title: Text(
                  tr('Detailed amounts'),
                  style: AppTypography.bodyMed(colors.accent, size: 14),
                ),
                iconColor: colors.accent,
                collapsedIconColor: colors.accent,
                children: [
                  ProfileField(
                    label: tr('Total assets'),
                    value: inrFull(f.totalAssets),
                    colors: colors,
                  ),
                  if (f.movableAssets != null)
                    ProfileField(
                      label: tr('Movable assets'),
                      value: inrFull(f.movableAssets),
                      colors: colors,
                    ),
                  if (f.immovableAssets != null)
                    ProfileField(
                      label: tr('Immovable assets'),
                      value: inrFull(f.immovableAssets),
                      colors: colors,
                    ),
                  if (f.selfAssets != null)
                    ProfileField(
                      label: tr('Self'),
                      value: inrFull(f.selfAssets),
                      colors: colors,
                    ),
                  if (f.spouseAssets != null)
                    ProfileField(
                      label: tr('Spouse'),
                      value: inrFull(f.spouseAssets),
                      colors: colors,
                    ),
                  if (f.dependentAssets != null)
                    ProfileField(
                      label: tr('Dependants'),
                      value: inrFull(f.dependentAssets),
                      colors: colors,
                    ),
                  if (f.hufAssets != null)
                    ProfileField(
                      label: tr('Hindu undivided family'),
                      value: inrFull(f.hufAssets),
                      colors: colors,
                    ),
                  ProfileField(
                    label: tr('Total liabilities'),
                    value: inrFull(f.totalLiabilities),
                    colors: colors,
                  ),
                  ProfileField(
                    label: tr('Net worth'),
                    value: inrFull(f.netWorth),
                    colors: colors,
                  ),
                ],
              ),
            ),
          ),
        ),
        if (f.assets.isNotEmpty) ...[
          const SizedBox(height: 10),
          _LineItemsCard(
            title: trf('Assets ({n})', {'n': '${f.assets.length}'}),
            colors: colors,
            rows: [
              for (final a in f.assets)
                _LineItem(
                  label: a.description ?? a.category ?? a.kind,
                  sub: [
                    a.owner,
                    if (a.stateName != null) localName(a.stateName!),
                  ].join(' · '),
                  amount: inrFull(a.valueInr),
                ),
            ],
          ),
        ],
        if (f.liabilities.isNotEmpty) ...[
          const SizedBox(height: 10),
          _LineItemsCard(
            title: trf('Liabilities ({n})', {'n': '${f.liabilities.length}'}),
            colors: colors,
            amountColor: colors.disputed,
            rows: [
              for (final l in f.liabilities)
                _LineItem(
                  label: l.creditorName ?? l.kind,
                  sub: l.owner,
                  amount: inrFull(l.amountInr),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _LineItem {
  final String label;
  final String sub;
  final String amount;
  const _LineItem({
    required this.label,
    required this.sub,
    required this.amount,
  });
}

class _LineItemsCard extends StatelessWidget {
  final String title;
  final List<_LineItem> rows;
  final AppColorScheme colors;
  final Color? amountColor;
  const _LineItemsCard({
    required this.title,
    required this.rows,
    required this.colors,
    this.amountColor,
  });

  @override
  Widget build(BuildContext context) => _Panel(
    colors: colors,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: AppTypography.bodyMed(colors.ink, size: 15)),
        const SizedBox(height: 4),
        for (var i = 0; i < rows.length; i++) ...[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        rows[i].label,
                        style: AppTypography.bodyMed(colors.ink, size: 13),
                      ),
                      if (rows[i].sub.trim().isNotEmpty)
                        Text(
                          rows[i].sub,
                          style: GoogleFonts.inter(
                            fontSize: 10.5,
                            color: colors.inkFaint,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    rows[i].amount,
                    style: AppTypography.bodyMed(
                      amountColor ?? colors.ink,
                      size: 14,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (i < rows.length - 1) Divider(height: 1, color: colors.border),
        ],
      ],
    ),
  );
}

// ─── Income ───────────────────────────────────────────────────────────────────

class _IncomeSection extends StatelessWidget {
  final CandidateDetail candidate;
  final AppColorScheme colors;
  const _IncomeSection({required this.candidate, required this.colors});

  @override
  Widget build(BuildContext context) => _Panel(
    colors: colors,
    child: Column(
      children: [
        for (var i = 0; i < candidate.incomeRecords.length; i++) ...[
          Builder(
            builder: (_) {
              final r = candidate.incomeRecords[i];
              final title = [
                r.owner,
                if (r.assessmentYear != null) 'AY ${r.assessmentYear}',
              ].join(' · ');
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: AppTypography.bodyMed(colors.ink, size: 13),
                          ),
                          Text(
                            [
                              if (r.itrFiled)
                                tr('ITR filed')
                              else
                                tr('ITR not filed'),
                              if (r.panQuoted) tr('PAN quoted'),
                              if (r.incomeSource != null) r.incomeSource!,
                            ].join(' · '),
                            style: GoogleFonts.inter(
                              fontSize: 10.5,
                              color: colors.inkFaint,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        inrFull(r.totalIncomeInr),
                        style: AppTypography.bodyMed(colors.ink, size: 14),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          if (i < candidate.incomeRecords.length - 1)
            Divider(height: 1, color: colors.border),
        ],
      ],
    ),
  );
}

// ─── Education ────────────────────────────────────────────────────────────────

class _EducationSection extends StatelessWidget {
  final CandidateDetail candidate;
  final Color accent;
  final AppColorScheme colors;
  const _EducationSection({
    required this.candidate,
    required this.accent,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) => _Panel(
    accent: accent,
    colors: colors,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < candidate.education.length; i++) ...[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _IconTile(Icons.school_rounded, colors.accent, size: 30),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        candidate.education[i].level,
                        style: AppTypography.bodyMed(colors.ink, size: 13.5),
                      ),
                      if (candidate.education[i].details != null ||
                          candidate.education[i].institution != null)
                        Text(
                          [
                            if (candidate.education[i].details != null)
                              candidate.education[i].details!,
                            if (candidate.education[i].institution != null)
                              candidate.education[i].institution!,
                            if (candidate.education[i].yearCompleted != null)
                              '${candidate.education[i].yearCompleted}',
                          ].join(' · '),
                          style: AppTypography.body(colors.inkFaint, size: 12),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (i < candidate.education.length - 1)
            Divider(height: 1, color: colors.border),
        ],
      ],
    ),
  );
}

// ─── Expenses ─────────────────────────────────────────────────────────────────

class _ExpenseSection extends StatelessWidget {
  final CandidateDetail candidate;
  final AppColorScheme colors;
  const _ExpenseSection({required this.candidate, required this.colors});

  @override
  Widget build(BuildContext context) => _Panel(
    colors: colors,
    child: Column(
      children: [
        for (final e in candidate.expenses) ...[
          ProfileField(
            label: tr('Declared spend'),
            value: inrFull(e.declaredExpenseInr),
            colors: colors,
            dense: true,
          ),
          ProfileField(
            label: tr('Legal ceiling'),
            value: inrFull(e.expenseLimitInr),
            colors: colors,
            dense: true,
          ),
        ],
      ],
    ),
  );
}

// ─── Contacts ─────────────────────────────────────────────────────────────────

class _ContactSection extends StatelessWidget {
  final CandidateDetail candidate;
  final Color accent;
  final AppColorScheme colors;
  const _ContactSection({
    required this.candidate,
    required this.accent,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) => _Panel(
    accent: accent,
    colors: colors,
    child: Column(
      children: [
        for (final ct in candidate.contacts)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                _IconTile(_iconFor(ct.kind), colors.accent, size: 30),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    ct.value,
                    style: AppTypography.body(colors.ink, size: 13),
                  ),
                ),
                Text(
                  ct.kind,
                  style: AppTypography.monoLabel(colors.inkFaint, size: 9.5),
                ),
              ],
            ),
          ),
      ],
    ),
  );

  IconData _iconFor(String kind) {
    switch (kind.toLowerCase()) {
      case 'email':
        return Icons.mail_outline;
      case 'phone':
        return Icons.call_outlined;
      case 'website':
        return Icons.link;
      case 'twitter':
      case 'facebook':
      case 'instagram':
      case 'youtube':
        return Icons.public;
      default:
        return Icons.place_outlined;
    }
  }
}

// ─── Affidavit provenance ─────────────────────────────────────────────────────

class _AffidavitSection extends StatelessWidget {
  final CandidateDetail candidate;
  final AppColorScheme colors;
  const _AffidavitSection({required this.candidate, required this.colors});

  @override
  Widget build(BuildContext context) {
    final a = candidate.affidavit;
    final links = <String, String>{
      if (a?.originalPdfUrl?.trim().isNotEmpty == true)
        tr('Original affidavit'): a!.originalPdfUrl!,
      if (a?.readablePdfUrl?.trim().isNotEmpty == true)
        tr('Readable affidavit'): a!.readablePdfUrl!,
      if (a?.sourceUrl?.trim().isNotEmpty == true)
        tr('Affidavit source'): a!.sourceUrl!,
      if (candidate.sourceUrl?.trim().isNotEmpty == true)
        tr('Candidate record source'): candidate.sourceUrl!,
      if (candidate.financials?.sourceUrl?.trim().isNotEmpty == true)
        tr('Financial declaration source'): candidate.financials!.sourceUrl!,
      if (candidate.wikipediaUrl?.trim().isNotEmpty == true)
        tr('Wikipedia profile'): candidate.wikipediaUrl!,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(tr('Source & affidavit'), colors),
        InfoCard(
          colors: colors,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    a?.isVerified == true
                        ? Icons.verified_outlined
                        : Icons.description_outlined,
                    color: colors.accent,
                    size: 23,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      a == null
                          ? tr('Affidavit not available')
                          : a.isVerified
                          ? tr('Marked as verified')
                          : tr('Verification not confirmed'),
                      style: AppTypography.bodyMed(colors.ink, size: 16),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                tr(
                  'Use the original documents to check the recorded figures and declarations.',
                ),
                style: AppTypography.body(colors.inkSoft, size: 13),
              ),
              if (a?.sourceName != null)
                ProfileField(
                  label: tr('Source'),
                  value: a!.sourceName!,
                  colors: colors,
                ),
              if (a?.filingDate != null)
                ProfileField(
                  label: tr('Filed'),
                  value: _fmtDate(a!.filingDate!),
                  colors: colors,
                ),
              if (a?.verifiedOn != null)
                ProfileField(
                  label: tr('Verified on'),
                  value: _fmtDate(a!.verifiedOn!),
                  colors: colors,
                ),
              if (a?.notes != null)
                Text(
                  a!.notes!,
                  style: AppTypography.body(colors.inkSoft, size: 13),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (links.isEmpty)
          Text(
            tr('No document links have been recorded yet.'),
            style: AppTypography.body(colors.inkSoft, size: 14),
          ),
        for (final entry in links.entries)
          Align(
            alignment: Alignment.centerLeft,
            child: SourceLink(source: entry.value, label: entry.key),
          ),
      ],
    );
  }
}

// ─── helpers ──────────────────────────────────────────────────────────────────

Color _resultColor(String result, AppColorScheme colors) {
  switch (result.toLowerCase()) {
    case 'won':
      return colors.verified;
    case 'runnerup':
      return colors.info;
    case 'lost':
    case 'forfeiteddeposit':
      return colors.inkFaint;
    case 'disqualified':
      return colors.disputed;
    default:
      return colors.inkSoft;
  }
}

String _fmtDate(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

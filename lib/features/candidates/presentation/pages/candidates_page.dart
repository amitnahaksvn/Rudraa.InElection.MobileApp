import 'package:flutter/material.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/party_colors.dart';
import '../../../../core/utils/inr_format.dart';
import '../../../../core/widgets/detail_widgets.dart';
import '../../data/repositories/candidate_repository.dart';
import '../../domain/entities/candidate_person.dart';
import '../../domain/entities/candidate_summary.dart';
import 'candidate_detail_page.dart';
import 'person_profile_page.dart';

import '../../../../core/widgets/civic_directory.dart';
import '../../../../core/widgets/civic_widgets.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/widgets/equal_height_row.dart';
import '../../../../core/localization/names.dart';

class CandidatesPage extends StatefulWidget {
  final int? electionId;
  final String? electionName;
  const CandidatesPage({super.key, this.electionId, this.electionName});
  @override
  State<CandidatesPage> createState() => _CandidatesPageState();
}

class _CandidatesPageState extends State<CandidatesPage> {
  bool _allElections = false;
  int? get _electionId => _allElections ? null : widget.electionId;
  Widget? get _searchScope => widget.electionId == null
      ? null
      : Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
          child: Wrap(
            spacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                _allElections ? tr('Across all elections') : tr('Within this election'),
                style: AppTypography.caption(civicColors(context).inkSoft),
              ),
              TextButton(
                onPressed: () => setState(() => _allElections = !_allElections),
                child: Text(
                  _allElections
                      ? tr('Back to this election')
                      : tr('Search all elections'),
                ),
              ),
            ],
          ),
        );

  static const _title = 'Candidates';
  static const _searchHint = 'Search a name or constituency';
  static const _filters = {'all': 'All candidates', 'winners': 'Elected'};

  @override
  Widget build(BuildContext context) {
    final electionId = _electionId;
    // Across all elections a person is one card carrying every contest they
    // fought; one card per contest would repeat the same face for each year.
    if (electionId == null) {
      return CivicDirectory<CandidatePerson>(
        searchScope: _searchScope,
        title: _title,
        subtitle: tr('Know the person, the contest and the declared record.'),
        searchHint: _searchHint,
        emptyMessage: tr('Try another name, constituency or result filter.'),
        filters: _filters,
        load: (query, filter, offset, limit) =>
            CandidateRepository(ApiClient()).getCandidatePeople(
              search: query,
              winnersOnly: filter == 'winners' ? true : null,
              offset: offset,
              limit: limit,
            ),
        itemBuilder: (context, person, index) =>
            CandidatePersonTile(person: person, colors: civicColors(context)),
      );
    }
    return CivicDirectory<CandidateSummary>(
      requestKey: electionId,
      searchScope: _searchScope,
      title: _title,
      subtitle:
          widget.electionName ??
          tr('Know the person, the contest and the declared record.'),
      searchHint: _searchHint,
      emptyMessage:
          tr('No matches in this election. Try another name or search all elections.'),
      filters: _filters,
      load: (query, filter, offset, limit) =>
          CandidateRepository(ApiClient()).getCandidates(
            search: query,
            electionId: electionId,
            winnersOnly: filter == 'winners' ? true : null,
            offset: offset,
            limit: limit,
          ),
      itemBuilder: (context, candidate, index) =>
          CandidateListTile(candidate: candidate, colors: civicColors(context)),
    );
  }
}

/// A tappable candidate row for global browse/search lists — person-first, with
/// party, contest, result and the two "MyNeta" badges (assets, criminal cases).
/// The card is lit in the party's colour, which also rings the portrait.
class CandidateListTile extends StatelessWidget {
  final CandidateSummary candidate;
  final AppColorScheme colors;
  const CandidateListTile({
    super.key,
    required this.candidate,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    final c = candidate;
    final independent = c.contestingAsIndependent || c.partyName == null;
    // Independents are grey; every party has its own colour.
    final accent = independent
        ? const Color(0xFF9AA0A6)
        : partyBrandColor(
            c.partyColors,
            fallback: partyFallbackColor(c.partyCode ?? 'IND'),
          );
    final resultColor = _resultColor(c.result, colors);
    final where = [
      c.constituencyName,
      if (c.stateName != null) localName(c.stateName!),
    ].join(' · ');
    final cases = c.criminalCaseCount;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [
            accent.withValues(alpha: 0.85),
            colors.border,
            colors.border,
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: 0.12),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      padding: const EdgeInsets.all(1.3),
      child: Material(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18.7),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => CandidateDetailPage(
                candidateId: c.id,
                previewName: c.personName,
                previewPhotoUrl: c.photoImageUrl,
                previewPartyColors: c.partyColors,
                previewPartyCode: c.partyCode,
              ),
            ),
          ),
          child: Stack(
            children: [
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: const Alignment(1, -1),
                        radius: 1.1,
                        colors: [
                          accent.withValues(alpha: 0.22),
                          accent.withValues(alpha: 0),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Tooltip(
                          message: tr('Open public profile'),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => PersonProfilePage(
                                  personId: c.personId,
                                  previewName: c.personName,
                                  previewPhotoUrl: c.photoImageUrl,
                                  accent: accent,
                                ),
                              ),
                            ),
                            // The portrait, ringed in the party's colour.
                            child: Container(
                              padding: const EdgeInsets.all(2.5),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(color: accent, width: 2),
                                boxShadow: [
                                  BoxShadow(
                                    color: accent.withValues(alpha: 0.35),
                                    blurRadius: 10,
                                  ),
                                ],
                              ),
                              child: Avatar(
                                photoUrl: c.photoImageUrl,
                                name: c.personName,
                                accent: accent,
                                size: 54,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                c.personName,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.headline(
                                  colors.ink,
                                  size: 17,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.only(top: 4),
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
                                      localName(c.partyLabel),
                                      style: AppTypography.bodyMed(
                                        colors.inkSoft,
                                        size: 13,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 5),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(
                                    Icons.location_on_rounded,
                                    size: 14,
                                    color: colors.accent,
                                  ),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(
                                      where,
                                      style: AppTypography.caption(
                                        colors.inkSoft,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: colors.accent,
                              width: 1.4,
                            ),
                          ),
                          child: Icon(
                            Icons.arrow_forward_rounded,
                            size: 15,
                            color: colors.accent,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        Pill(trf('{year} election', {'year': '${c.electionYear}'}), colors.inkSoft),
                        Pill(
                          _resultLabel(c.result),
                          resultColor,
                          icon: c.isWinner ? Icons.check_circle_outline : null,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    // The declared record, side by side.
                    Container(
                      decoration: BoxDecoration(
                        color: colors.surface2.withValues(alpha: 0.7),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: colors.border),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      child: EqualHeightRow(
                        children: [
                                                    Expanded(
                                                      child: _Declared(
                                                        colors: colors,
                                                        icon: Icons.account_balance_wallet_rounded,
                                                        value: c.totalAssets == null
                                                            ? '—'
                                                            : inrCompact(c.totalAssets),
                                                        label: c.totalAssets == null
                                                            ? tr('Assets not recorded')
                                                            : tr('Declared assets'),
                                                      ),
                                                    ),
                                                    VerticalDivider(width: 21, color: colors.border),
                                                    Expanded(
                                                      child: _Declared(
                                                        colors: colors,
                                                        icon: Icons.gavel_rounded,
                                                        value: cases == null ? '—' : '$cases',
                                                        label: cases == null
                                                            ? tr('Cases not recorded')
                                                            : tr('Declared cases'),
                                                        // A declared case stands out; none does not.
                                                        tone: cases != null && cases > 0
                                                            ? colors.disputed
                                                            : null,
                                                      ),
                                                    ),
                                                  ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One figure from a candidate's declaration: an icon, the figure and what
/// it is.
class _Declared extends StatelessWidget {
  final AppColorScheme colors;
  final IconData icon;
  final String value;
  final String label;

  /// The colour the figure and its icon take when it should stand out.
  final Color? tone;
  const _Declared({
    required this.colors,
    required this.icon,
    required this.value,
    required this.label,
    this.tone,
  });

  @override
  Widget build(BuildContext context) {
    final lit = tone ?? colors.accent;
    return Row(
      children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: lit.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(9),
          ),
          child: Icon(icon, size: 16, color: lit),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                value,
                style: AppTypography.headline(tone ?? colors.ink, size: 16),
              ),
              const SizedBox(height: 1),
              Text(label, style: AppTypography.caption(colors.inkSoft)),
            ],
          ),
        ),
      ],
    );
  }
}

/// The API says `Pending` for a seat whose winner the source never named. On an election that
/// was held years ago that reads as counting still under way, when what it means is that nobody
/// published the outcome — so it is spelled out rather than shown raw.
String _resultLabel(String result) => localResult(result);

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

/// A person in the all-elections list: who they are and where they stood
/// last, then their election history as a small table — one row per contest
/// with the result and what they declared, each row opening that contest.
class CandidatePersonTile extends StatefulWidget {
  final CandidatePerson person;
  final AppColorScheme colors;
  const CandidatePersonTile({
    super.key,
    required this.person,
    required this.colors,
  });

  @override
  State<CandidatePersonTile> createState() => _CandidatePersonTileState();
}

class _CandidatePersonTileState extends State<CandidatePersonTile> {
  /// Contests shown before "Show all" — keeps a veteran's card from running
  /// the length of the screen.
  static const _collapsedRows = 4;
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final p = widget.person;
    final colors = widget.colors;
    final independent = p.contestingAsIndependent || p.partyName == null;
    final accent = independent
        ? const Color(0xFF9AA0A6)
        : partyBrandColor(
            p.partyColors,
            fallback: partyFallbackColor(p.partyCode ?? 'IND'),
          );
    // One group per election: someone who stood from two seats in one
    // election is one year with two seats under it, not two years.
    final elections = _byElection(p.contests);
    final shown = _expanded || elections.length <= _collapsedRows
        ? elections
        : elections.take(_collapsedRows).toList();
    final latestSeats = elections.isEmpty ? 1 : elections.first.length;
    // The seat the header names; null when their latest election had several.
    final headerSeat = latestSeats > 1 ? null : p.constituencyName;
    final where = [
      headerSeat ?? trf('{n} seats', {'n': '$latestSeats'}),
      if (p.stateName != null) localName(p.stateName!),
    ].join(' · ');
    final anyMultiSeat = elections.any((e) => e.length > 1);
    // When someone fought more than one kind of election (assembly and Lok
    // Sabha, say) the year alone doesn't say which one a row is.
    final mixedTypes = p.contests.map((c) => c.electionType).toSet().length > 1;
    final anyMissing = p.contests.any(
      (c) => c.totalAssets == null || c.criminalCaseCount == null,
    );

    void openContest(CandidatePersonContest c) => Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CandidateDetailPage(
          candidateId: c.id,
          previewName: p.personName,
          previewPhotoUrl: p.photoImageUrl,
          previewPartyColors: p.partyColors,
          previewPartyCode: c.partyCode,
        ),
      ),
    );

    void openProfile() => Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PersonProfilePage(
          personId: p.personId,
          previewName: p.personName,
          previewPhotoUrl: p.photoImageUrl,
          accent: accent,
        ),
      ),
    );

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [
            accent.withValues(alpha: 0.85),
            colors.border,
            colors.border,
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: 0.12),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      padding: const EdgeInsets.all(1.3),
      child: Material(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18.7),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Who: tapping anywhere here opens the person's public profile.
            InkWell(
              onTap: openProfile,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(2.5),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: accent, width: 2),
                        boxShadow: [
                          BoxShadow(
                            color: accent.withValues(alpha: 0.35),
                            blurRadius: 10,
                          ),
                        ],
                      ),
                      child: Avatar(
                        photoUrl: p.photoImageUrl,
                        name: p.personName,
                        accent: accent,
                        size: 54,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            p.personName,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.headline(colors.ink, size: 17),
                          ),
                          const SizedBox(height: 5),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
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
                                  localName(p.partyLabel),
                                  style: AppTypography.bodyMed(
                                    colors.inkSoft,
                                    size: 13,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 5),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.location_on_rounded,
                                size: 14,
                                color: colors.accent,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  where,
                                  style: AppTypography.caption(colors.inkSoft),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    _CircleChevron(color: colors.accent, size: 28),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Divider(height: 1, color: colors.border),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          tr('Election history'),
                          style: AppTypography.headline(colors.ink, size: 15),
                        ),
                      ),
                      Text(
                        p.contests.length == 1
                            ? tr('1 contest')
                            : trf('{n} contests', {'n': '${p.contests.length}'}),
                        style: AppTypography.caption(colors.inkSoft),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _HistoryRow(
                    colors: colors,
                    year: Text(
                      anyMultiSeat ? tr('Election / seat') : tr('Year'),
                      style: AppTypography.caption(colors.inkSoft),
                    ),
                    result: Text(
                      tr('Result'),
                      style: AppTypography.caption(colors.inkSoft),
                    ),
                    assets: Text(
                      tr('Assets'),
                      style: AppTypography.caption(colors.inkSoft),
                    ),
                    cases: Text(
                      tr('Cases'),
                      style: AppTypography.caption(colors.inkSoft),
                    ),
                  ),
                  for (final election in shown) ...[
                    Divider(height: 1, color: colors.border),
                    if (election.length == 1)
                      _ContestRow(
                        contest: election.single,
                        colors: colors,
                        showType: mixedTypes,
                        showSeat:
                            election.single.constituencyName != headerSeat,
                        onTap: () => openContest(election.single),
                      )
                    else
                      _ElectionGroup(
                        contests: election,
                        colors: colors,
                        showType: mixedTypes,
                        onTap: openContest,
                      ),
                  ],
                  if (elections.length > _collapsedRows) ...[
                    Divider(height: 1, color: colors.border),
                    TextButton(
                      onPressed: () => setState(() => _expanded = !_expanded),
                      child: Text(
                        _expanded
                            ? tr('Show fewer')
                            : trf('Show all {n} elections', {'n': '${elections.length}'}),
                      ),
                    ),
                  ],
                  Divider(height: 1, color: colors.border),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          tr('Assets & cases as declared'),
                          style: AppTypography.caption(colors.inkFaint),
                        ),
                      ),
                      if (anyMissing)
                        Text(
                          tr('— Not in source'),
                          style: AppTypography.caption(colors.inkFaint),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The four columns of the history table, plus room for the row's chevron.
class _HistoryRow extends StatelessWidget {
  final AppColorScheme colors;
  final Widget year, result, assets, cases;
  final Widget? trailing;
  const _HistoryRow({
    required this.colors,
    required this.year,
    required this.result,
    required this.assets,
    required this.cases,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Row(
      children: [
        Expanded(flex: 5, child: year),
        Expanded(
          flex: 7,
          child: Align(alignment: Alignment.centerLeft, child: result),
        ),
        Expanded(flex: 6, child: assets),
        Expanded(flex: 4, child: cases),
        SizedBox(
          width: 30,
          child: Align(alignment: Alignment.centerRight, child: trailing),
        ),
      ],
    ),
  );
}

/// One contest in the history table; tapping it opens that candidature.
class _ContestRow extends StatelessWidget {
  final CandidatePersonContest contest;
  final AppColorScheme colors;
  final bool showType, showSeat;
  final VoidCallback onTap;
  const _ContestRow({
    required this.contest,
    required this.colors,
    required this.showType,
    required this.showSeat,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = contest;
    final note = [
      if (showType) _electionTypeShort(c.electionType),
      if (showSeat) c.constituencyName,
    ].join(' · ');
    return InkWell(
      onTap: onTap,
      child: _HistoryRow(
        colors: colors,
        year: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${c.electionYear}',
              style: AppTypography.headline(colors.ink, size: 16),
            ),
            // The election type alone is one word ("Assembly", "विधानसभा")
            // that the narrow column can't wrap: shrunk to fit, never cut.
            if (note.isNotEmpty && !showSeat)
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(note, style: AppTypography.caption(colors.inkSoft)),
              )
            else if (note.isNotEmpty)
              Text(
                note,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.caption(colors.inkSoft),
              ),
          ],
        ),
        result: _ResultPill(result: c.result, colors: colors),
        assets: _AssetsCell(value: c.totalAssets, colors: colors),
        cases: _CasesCell(value: c.criminalCaseCount, colors: colors),
        trailing: _CircleChevron(color: colors.inkSoft, size: 24),
      ),
    );
  }
}

class _CircleChevron extends StatelessWidget {
  final Color color;
  final double size;
  const _CircleChevron({required this.color, required this.size});

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      border: Border.all(color: color, width: 1.4),
    ),
    child: Icon(Icons.chevron_right_rounded, size: size * 0.6, color: color),
  );
}

/// A result short enough for the history table's result column.
String _resultShortLabel(String result) {
  switch (result.toLowerCase()) {
    case 'runnerup':
      return tr('Runner-up');
    case 'forfeiteddeposit':
      return tr('Lost deposit');
    case 'pending':
      return tr('Not recorded');
    case 'won':
      return tr('Won');
    case 'lost':
      return tr('Lost');
    case 'disqualified':
      return tr('Disqualified');
    default:
      return result;
  }
}

String _electionTypeShort(String type) => localElectionType(type);

/// Contests grouped by election, keeping the API's newest-first order.
List<List<CandidatePersonContest>> _byElection(
  List<CandidatePersonContest> contests,
) {
  final groups = <int, List<CandidatePersonContest>>{};
  for (final c in contests) {
    groups.putIfAbsent(c.electionId, () => []).add(c);
  }
  return groups.values.toList();
}

/// One election someone fought from several seats: the year on its own line,
/// then a row per seat with that seat's result. A candidate files an
/// affidavit per seat, and these almost always declare the same assets and
/// cases — then the figures are shown once, on the year's line; when they
/// differ, each seat shows its own.
class _ElectionGroup extends StatelessWidget {
  final List<CandidatePersonContest> contests;
  final AppColorScheme colors;
  final bool showType;
  final ValueChanged<CandidatePersonContest> onTap;
  const _ElectionGroup({
    required this.contests,
    required this.colors,
    required this.showType,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final first = contests.first;
    final shared = contests.every(
      (c) =>
          c.totalAssets == first.totalAssets &&
          c.criminalCaseCount == first.criminalCaseCount,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _HistoryRow(
          colors: colors,
          year: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${first.electionYear}',
                style: AppTypography.headline(colors.ink, size: 16),
              ),
              if (showType)
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    _electionTypeShort(first.electionType),
                    style: AppTypography.caption(colors.inkSoft),
                  ),
                ),
            ],
          ),
          result: Text(
            trf('{n} seats', {'n': '${contests.length}'}),
            style: AppTypography.caption(colors.inkSoft),
          ),
          assets: shared
              ? _AssetsCell(value: first.totalAssets, colors: colors)
              : const SizedBox.shrink(),
          cases: shared
              ? _CasesCell(value: first.criminalCaseCount, colors: colors)
              : const SizedBox.shrink(),
        ),
        for (final c in contests)
          InkWell(
            onTap: () => onTap(c),
            child: Container(
              margin: const EdgeInsets.only(left: 2),
              padding: const EdgeInsets.only(left: 10),
              decoration: BoxDecoration(
                border: Border(
                  left: BorderSide(color: colors.border, width: 2),
                ),
              ),
              child: _HistoryRow(
                colors: colors,
                year: Text(
                  c.constituencyName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodyMed(colors.ink, size: 13),
                ),
                result: _ResultPill(result: c.result, colors: colors),
                assets: shared
                    ? const SizedBox.shrink()
                    : _AssetsCell(value: c.totalAssets, colors: colors),
                cases: shared
                    ? const SizedBox.shrink()
                    : _CasesCell(value: c.criminalCaseCount, colors: colors),
                trailing: _CircleChevron(color: colors.inkSoft, size: 24),
              ),
            ),
          ),
      ],
    );
  }
}

class _ResultPill extends StatelessWidget {
  final String result;
  final AppColorScheme colors;
  const _ResultPill({required this.result, required this.colors});

  @override
  Widget build(BuildContext context) {
    final color = _resultColor(result, colors);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        _resultShortLabel(result),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTypography.bodyMed(color, size: 12.5),
      ),
    );
  }
}

class _AssetsCell extends StatelessWidget {
  final double? value;
  final AppColorScheme colors;
  const _AssetsCell({required this.value, required this.colors});

  @override
  Widget build(BuildContext context) => Text(
    value == null ? '—' : inrCompact(value),
    style: AppTypography.headline(colors.ink, size: 14),
  );
}

/// Declared cases; any at all stand out, none do not.
class _CasesCell extends StatelessWidget {
  final int? value;
  final AppColorScheme colors;
  const _CasesCell({required this.value, required this.colors});

  @override
  Widget build(BuildContext context) {
    final cases = value;
    return Text(
      cases == null ? '—' : '$cases',
      style: AppTypography.headline(
        cases != null && cases > 0 ? colors.disputed : colors.ink,
        size: 14,
      ),
    );
  }
}

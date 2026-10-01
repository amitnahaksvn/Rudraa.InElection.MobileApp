import 'package:flutter/material.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/party_colors.dart';
import '../../../../core/utils/inr_format.dart';
import '../../../../core/widgets/detail_widgets.dart';
import '../../data/repositories/candidate_repository.dart';
import '../../domain/entities/candidate_summary.dart';
import 'candidate_detail_page.dart';
import 'person_profile_page.dart';

import '../../../../core/widgets/civic_directory.dart';
import '../../../../core/widgets/civic_widgets.dart';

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
  @override
  Widget build(BuildContext context) => CivicDirectory<CandidateSummary>(
    requestKey: _electionId,
    searchScope: widget.electionId == null
        ? null
        : Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
            child: Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  _allElections
                      ? 'Across all elections'
                      : 'Within this election',
                  style: AppTypography.caption(civicColors(context).inkSoft),
                ),
                TextButton(
                  onPressed: () =>
                      setState(() => _allElections = !_allElections),
                  child: Text(
                    _allElections
                        ? 'Back to this election'
                        : 'Search all elections',
                  ),
                ),
              ],
            ),
          ),
    title: 'Candidates',
    subtitle:
        (_electionId == null ? null : widget.electionName) ??
        'Know the person, the contest and the declared record.',
    searchHint: 'Search a name or constituency',
    emptyMessage: _electionId == null
        ? 'Try another name, constituency or result filter.'
        : 'No matches in this election. Try another name or search all elections.',
    filters: const {'all': 'All candidates', 'winners': 'Elected'},
    load: (query, filter, offset, limit) =>
        CandidateRepository(ApiClient()).getCandidates(
          search: query,
          electionId: _electionId,
          winnersOnly: filter == 'winners' ? true : null,
          offset: offset,
          limit: limit,
        ),
    itemBuilder: (context, candidate, index) =>
        CandidateListTile(candidate: candidate, colors: civicColors(context)),
  );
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
      if (c.stateName != null) c.stateName!,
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
                          message: 'Open public profile',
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
                                      c.partyLabel,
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
                        Pill('${c.electionYear} election', colors.inkSoft),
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
                      child: IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              child: _Declared(
                                colors: colors,
                                icon: Icons.account_balance_wallet_rounded,
                                value: c.totalAssets == null
                                    ? '—'
                                    : inrCompact(c.totalAssets),
                                label: c.totalAssets == null
                                    ? 'Assets not recorded'
                                    : 'Declared assets',
                              ),
                            ),
                            VerticalDivider(width: 21, color: colors.border),
                            Expanded(
                              child: _Declared(
                                colors: colors,
                                icon: Icons.gavel_rounded,
                                value: cases == null ? '—' : '$cases',
                                label: cases == null
                                    ? 'Cases not recorded'
                                    : 'Declared cases',
                                // A declared case stands out; none does not.
                                tone: cases != null && cases > 0
                                    ? colors.disputed
                                    : null,
                              ),
                            ),
                          ],
                        ),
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
String _resultLabel(String result) =>
    result.toLowerCase() == 'pending' ? 'Result not recorded' : result;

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

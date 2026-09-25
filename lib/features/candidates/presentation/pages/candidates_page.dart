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
    introduction: const CivicHelp(
      title: 'How to read a candidate record',
      text:
          'Each record describes one election contest. Open a candidate for their affidavit, or tap their portrait for their public profile.',
    ),
    itemBuilder: (context, candidate, index) =>
        CandidateListTile(candidate: candidate, colors: civicColors(context)),
  );
}

/// A tappable candidate row for global browse/search lists — person-first, with
/// party, contest, result and the two "MyNeta" badges (assets, criminal cases).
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
    final accent = partyBrandColor(
      c.partyColors,
      fallback: partyFallbackColor(c.partyCode ?? 'IND'),
    );
    final resultColor = _resultColor(c.result, colors);
    final where = [
      c.constituencyName,
      if (c.stateName != null) c.stateName!,
    ].join(' · ');

    return InfoCard(
      colors: colors,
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
                  child: Avatar(
                    photoUrl: c.photoImageUrl,
                    name: c.personName,
                    accent: accent,
                    size: 58,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      c.personName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.headline(colors.ink, size: 18),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      c.partyLabel,
                      style: AppTypography.bodyMed(colors.inkSoft, size: 13),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: colors.inkSoft,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.location_on_outlined, size: 16, color: colors.inkSoft),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  where,
                  style: AppTypography.caption(colors.inkSoft),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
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
          const SizedBox(height: 16),
          Divider(height: 1, color: colors.border),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: CivicMetric(
                  value: c.totalAssets == null
                      ? '—'
                      : inrCompact(c.totalAssets),
                  label: c.totalAssets == null
                      ? 'Assets not recorded'
                      : 'Declared assets',
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: CivicMetric(
                  value: c.criminalCaseCount == null
                      ? '—'
                      : '${c.criminalCaseCount}',
                  label: c.criminalCaseCount == null
                      ? 'Cases not recorded'
                      : 'Declared cases',
                ),
              ),
            ],
          ),
        ],
      ),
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

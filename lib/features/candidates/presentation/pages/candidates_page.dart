import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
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

class CandidatesPage extends StatelessWidget {
  final int? electionId;
  final String? electionName;
  const CandidatesPage({super.key, this.electionId, this.electionName});
  @override
  Widget build(BuildContext context) => CivicDirectory<CandidateSummary>(
    title: 'Candidates',
    subtitle:
        electionName ?? 'Know the person, the contest and the declared record.',
    searchHint: 'Search a name or constituency',
    emptyMessage: 'Try another name, constituency or result filter.',
    filters: const {'all': 'All candidates', 'winners': 'Elected'},
    load: (query, filter, offset, limit) =>
        CandidateRepository(ApiClient()).getCandidates(
          search: query,
          electionId: electionId,
          winnersOnly: filter == 'winners' ? true : null,
          offset: offset,
          limit: limit,
        ),
    introduction: const CivicNote(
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
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Tapping the photo opens the person's full profile (designation,
          // bio, activity, timeline); tapping the row opens this one contest.
          // Without this the enriched profiles are only reachable for the few
          // candidates who also hold a party-leadership role.
          GestureDetector(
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
              size: 46,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  c.personName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodyMed(colors.ink, size: 14.5),
                ),
                const SizedBox(height: 2),
                Text(
                  '${c.partyLabel} · ${c.electionYear}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.robotoMono(fontSize: 11, color: accent),
                ),
                Text(
                  where,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.robotoMono(
                    fontSize: 10.5,
                    color: colors.inkFaint,
                  ),
                ),
                const SizedBox(height: 7),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    Pill(
                      c.result,
                      resultColor,
                      icon: c.isWinner ? Icons.emoji_events_outlined : null,
                    ),
                    if (c.totalAssets != null)
                      Pill(inrCompact(c.totalAssets), colors.inkSoft),
                    if (c.criminalCaseCount > 0)
                      Pill(
                        '${c.criminalCaseCount} case${c.criminalCaseCount == 1 ? '' : 's'}',
                        colors.disputed,
                        icon: Icons.gavel,
                      ),
                  ],
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right, size: 16, color: colors.inkFaint),
        ],
      ),
    );
  }
}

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

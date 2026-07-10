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
import '../../domain/entities/person_profile.dart';
import 'candidate_detail_page.dart';

/// A person's public profile: bio, party-leadership roles and full electoral
/// history. Each contest drills into the full [CandidateDetailPage]. Reached by
/// tapping a leader on the party page.
class PersonProfilePage extends StatefulWidget {
  final int personId;
  final String? previewName;
  final String? previewPhotoUrl;
  final Color? accent;

  const PersonProfilePage({
    super.key,
    required this.personId,
    this.previewName,
    this.previewPhotoUrl,
    this.accent,
  });

  @override
  State<PersonProfilePage> createState() => _PersonProfilePageState();
}

class _PersonProfilePageState extends State<PersonProfilePage> {
  final _repo = CandidateRepository(ApiClient());
  late Future<PersonProfile> _future;

  @override
  void initState() {
    super.initState();
    _future = _repo.getPerson(widget.personId);
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColorScheme.light;
    return FutureBuilder<PersonProfile>(
      future: _future,
      builder: (context, snap) {
        final accent = widget.accent ??
            (snap.hasData && snap.data!.leadershipRoles.isNotEmpty
                ? partyBrandColor(snap.data!.leadershipRoles.first.partyColors,
                    fallback: colors.accent)
                : colors.accent);
        final title = snap.data?.fullName ?? widget.previewName ?? 'Profile';

        Widget body;
        if (snap.connectionState == ConnectionState.waiting) {
          body = Center(child: CircularProgressIndicator(strokeWidth: 2, color: accent));
        } else if (snap.hasError) {
          body = EmptyState(
            icon: Icons.person_off_outlined,
            message: "Couldn't load this profile",
            sub: 'Please check your connection and try again.',
            colors: colors,
          );
        } else {
          body = _ProfileBody(profile: snap.data!, accent: accent, colors: colors);
        }
        return DetailScaffold(title: title, colors: colors, accent: accent, body: body);
      },
    );
  }
}

class _ProfileBody extends StatelessWidget {
  final PersonProfile profile;
  final Color accent;
  final AppColorScheme colors;
  const _ProfileBody({required this.profile, required this.accent, required this.colors});

  @override
  Widget build(BuildContext context) {
    final p = profile;
    final metaParts = <String>[
      if (p.gender != null) p.gender!,
      if (p.dateOfBirth != null) 'b. ${p.dateOfBirth!.year}',
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Avatar(photoUrl: p.photoImageUrl, name: p.fullName, accent: accent, size: 64),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p.fullName, style: AppTypography.headline(colors.ink, size: 22)),
                  if (metaParts.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(metaParts.join(' · '),
                        style: AppTypography.body(colors.inkSoft, size: 13)),
                  ],
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        StatStrip(
          colors: colors,
          tiles: [
            StatTile(value: '${p.contestsCount}', label: 'Contests', colors: colors, valueColor: accent),
            StatTile(value: '${p.winsCount}', label: 'Wins', colors: colors, valueColor: colors.verified),
            StatTile(
              value: p.contestsCount > 0
                  ? '${((p.winsCount / p.contestsCount) * 100).round()}%'
                  : '—',
              label: 'Strike rate',
              colors: colors,
            ),
          ],
        ),
        const SizedBox(height: 22),

        if (p.bio != null && p.bio!.trim().isNotEmpty) ...[
          SectionHeader('About', colors),
          InfoCard(
            colors: colors,
            child: Text(p.bio!, style: AppTypography.body(colors.inkSoft, size: 13.5)),
          ),
          const SizedBox(height: 22),
        ],

        if (p.leadershipRoles.isNotEmpty) ...[
          SectionHeader('Party roles', colors),
          InfoCard(
            colors: colors,
            child: Column(
              children: [
                for (var i = 0; i < p.leadershipRoles.length; i++) ...[
                  _RoleRow(role: p.leadershipRoles[i], colors: colors),
                  if (i < p.leadershipRoles.length - 1)
                    Divider(height: 14, color: colors.border),
                ],
              ],
            ),
          ),
          const SizedBox(height: 22),
        ],

        SectionHeader('Electoral history', colors),
        if (p.contests.isEmpty)
          EmptyState(
            icon: Icons.how_to_vote_outlined,
            message: 'No contests on record yet',
            sub: 'Affidavit and candidature data will appear here once ingested.',
            colors: colors,
          )
        else
          for (final c in p.contests)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: ContestTile(contest: c, colors: colors),
            ),
      ],
    );
  }
}

class _RoleRow extends StatelessWidget {
  final PersonLeadershipRole role;
  final AppColorScheme colors;
  const _RoleRow({required this.role, required this.colors});

  @override
  Widget build(BuildContext context) {
    final accent = partyBrandColor(role.partyColors, fallback: colors.accent);
    final roleLabel =
        role.stateName != null ? '${role.role} · ${role.stateName}' : role.role;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 7,
          height: 7,
          margin: const EdgeInsets.only(top: 6, right: 11),
          decoration: BoxDecoration(
            color: role.isCurrent ? accent : colors.inkFaint,
            shape: BoxShape.circle,
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(roleLabel, style: AppTypography.bodyMed(colors.ink, size: 13.5)),
              Text(
                [role.partyName, if (role.yearsLabel.isNotEmpty) role.yearsLabel].join(' · '),
                style: GoogleFonts.robotoMono(fontSize: 11, color: colors.inkFaint),
              ),
            ],
          ),
        ),
        if (role.isCurrent) Pill('Current', accent),
      ],
    );
  }
}

/// A tappable candidature row used in a person's electoral history (and reusable
/// wherever a list of candidatures is shown). Navigates to [CandidateDetailPage].
class ContestTile extends StatelessWidget {
  final CandidateSummary contest;
  final AppColorScheme colors;
  const ContestTile({super.key, required this.contest, required this.colors});

  @override
  Widget build(BuildContext context) {
    final accent =
        partyBrandColor(contest.partyColors, fallback: partyFallbackColor(contest.partyCode ?? 'IND'));
    final resultColor = _resultColor(contest.result, colors);
    return InfoCard(
      colors: colors,
      onTap: () => Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => CandidateDetailPage(
          candidateId: contest.id,
          previewName: contest.personName,
          previewPhotoUrl: contest.photoImageUrl,
          previewPartyColors: contest.partyColors,
          previewPartyCode: contest.partyCode,
        ),
      )),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 40,
            decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(2)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${contest.electionYear} · ${contest.electionType}',
                    style: AppTypography.bodyMed(colors.ink, size: 13.5)),
                const SizedBox(height: 2),
                Text(
                  [contest.constituencyName, contest.partyLabel].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.robotoMono(fontSize: 11, color: colors.inkFaint),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Pill(contest.result, resultColor,
                  icon: contest.isWinner ? Icons.emoji_events_outlined : null),
              if (contest.totalAssets != null) ...[
                const SizedBox(height: 4),
                Text(inrCompact(contest.totalAssets),
                    style: GoogleFonts.robotoMono(fontSize: 10.5, color: colors.inkFaint)),
              ],
            ],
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

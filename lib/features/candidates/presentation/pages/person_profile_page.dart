import '../../../../core/widgets/civic_widgets.dart';
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../../../core/widgets/full_screen_image_viewer.dart';
import 'package:in_election/core/theme/script_fonts.dart';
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
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/localization/names.dart';

/// A person's public profile: bio, party-leadership roles and full electoral
/// history. Each contest drills into the full [CandidateDetailPage]. Reached by
/// tapping a leader on the party page.
class PersonProfilePage extends StatefulWidget {
  final int personId;
  final CandidateRepository? repository;
  final String? previewName;
  final String? previewPhotoUrl;
  final Color? accent;

  const PersonProfilePage({
    super.key,
    required this.personId,
    this.repository,
    this.previewName,
    this.previewPhotoUrl,
    this.accent,
  });

  @override
  State<PersonProfilePage> createState() => _PersonProfilePageState();
}

class _PersonProfilePageState extends State<PersonProfilePage> {
  late final _repo =
      widget.repository ?? CandidateRepository(const ApiClient());
  late Future<PersonProfile> _future;

  @override
  void initState() {
    super.initState();
    _future = _repo.getPerson(widget.personId);
  }

  @override
  Widget build(BuildContext context) {
    final colors = civicColors(context);
    return FutureBuilder<PersonProfile>(
      future: _future,
      builder: (context, snap) {
        final accent =
            widget.accent ??
            (snap.hasData && snap.data!.leadershipRoles.isNotEmpty
                ? partyBrandColor(
                    snap.data!.leadershipRoles.first.partyColors,
                    fallback: colors.accent,
                  )
                : colors.accent);
        final title =
            snap.data?.fullName ?? widget.previewName ?? tr('Profile');

        Widget body;
        if (snap.connectionState == ConnectionState.waiting) {
          body = Center(
            child: CircularProgressIndicator(strokeWidth: 2, color: accent),
          );
        } else if (snap.hasError) {
          body = EmptyState(
            icon: Icons.person_off_outlined,
            message: "Couldn't load this profile",
            sub: tr('Please check your connection and try again.'),
            colors: colors,
          );
        } else {
          body = _ProfileBody(
            profile: snap.data!,
            accent: accent,
            colors: colors,
          );
        }
        return DetailScaffold(
          title: title,
          colors: colors,
          accent: accent,
          body: body,
        );
      },
    );
  }
}

class _ProfileBody extends StatelessWidget {
  final PersonProfile profile;
  final Color accent;
  final AppColorScheme colors;
  const _ProfileBody({
    required this.profile,
    required this.accent,
    required this.colors,
  });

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
        if (p.photoImageUrl?.trim().isNotEmpty == true) ...[
          Semantics(
            label: trf('View portrait of {name}', {'name': p.fullName}),
            button: true,
            child: InkWell(
              onTap: () => showFullScreenImage(
                context,
                p.photoImageUrl!,
                caption: p.fullName,
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: ColoredBox(
                  color: colors.surface2,
                  child: CachedNetworkImage(
                    imageUrl: p.photoImageUrl!,
                    width: double.infinity,
                    height: 260,
                    fit: BoxFit.contain,
                    errorWidget: (_, _, _) => Center(
                      child: Avatar(
                        photoUrl: null,
                        name: p.fullName,
                        accent: accent,
                        size: 96,
                      ),
                    ),
                    placeholder: (_, _) =>
                        const Center(child: CircularProgressIndicator()),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            p.photoCredit?.trim().isNotEmpty == true
                ? p.photoCredit!
                : tr('Tap portrait to enlarge'),
            style: AppTypography.caption(colors.inkSoft),
          ),
          const SizedBox(height: 20),
        ],
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (p.photoImageUrl?.trim().isNotEmpty != true) ...[
              Avatar(
                photoUrl: null,
                name: p.fullName,
                accent: accent,
                size: 76,
              ),
              const SizedBox(width: 14),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    p.fullName,
                    style: AppTypography.headline(colors.ink, size: 28),
                  ),
                  // Designation is the whole point of the card: "MP · Varanasi, Uttar Pradesh".
                  if (p.currentOffice != null) ...[
                    const SizedBox(height: 5),
                    Text(
                      p.currentOffice!.designationLine,
                      style: AppTypography.body(colors.ink, size: 13.5),
                    ),
                  ],
                  if (metaParts.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      metaParts.join(' · '),
                      style: AppTypography.body(colors.inkSoft, size: 13),
                    ),
                  ],
                  if (p.currentOffice != null) ...[
                    const SizedBox(height: 8),
                    _OfficeChips(office: p.currentOffice!, colors: colors),
                  ],
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        PersonProfileSections(profile: p, accent: accent, colors: colors),
      ],
    );
  }
}

/// Everything a public profile holds beyond the person's name and portrait:
/// their record at the polls, biography, parliamentary activity, timeline,
/// achievements, contacts, news, party roles and electoral history. Shown on
/// the profile page, and inside a candidate's record.
/// The sections of a public profile, so a page can show some and not others.
enum ProfilePart {
  stats,
  about,
  activity,
  timeline,
  achievements,
  contact,
  news,
  roles,
  history,
}

class PersonProfileSections extends StatelessWidget {
  final PersonProfile profile;
  final Color accent;
  final AppColorScheme colors;

  /// Draws a section's title; the plain header when null.
  final Widget Function(String title)? header;

  /// Which sections to show, for a page that places them among its own;
  /// all of them by default.
  final Set<ProfilePart> parts;

  const PersonProfileSections({
    super.key,
    required this.profile,
    required this.accent,
    required this.colors,
    this.header,
    this.parts = const {...ProfilePart.values},
  });

  bool _has(ProfilePart part) => parts.contains(part);

  Widget _header(String title) =>
      header?.call(title) ?? SectionHeader(title, colors);

  @override
  Widget build(BuildContext context) {
    final p = profile;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_has(ProfilePart.stats)) ...[
          StatStrip(
            colors: colors,
            tiles: [
              StatTile(
                value: '${p.contestsCount}',
                label: tr('Contests'),
                colors: colors,
                valueColor: accent,
              ),
              StatTile(
                value: '${p.winsCount}',
                label: tr('Wins'),
                colors: colors,
                valueColor: colors.verified,
              ),
              StatTile(
                value: p.contestsCount > 0
                    ? '${((p.winsCount / p.contestsCount) * 100).round()}%'
                    : '—',
                label: tr('Strike rate'),
                colors: colors,
              ),
            ],
          ),
          const SizedBox(height: 22),
        ],

        if (_has(ProfilePart.about) &&
            p.displayBio != null &&
            p.displayBio!.trim().isNotEmpty) ...[
          _header('About'),
          InfoCard(
            colors: colors,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  p.displayBio!,
                  style: AppTypography.body(colors.inkSoft, size: 13.5),
                ),
                // The long-form bio is worth keeping when it adds detail beyond
                // the composed one-liner.
                if (p.bioShort != null &&
                    p.bio != null &&
                    p.bio!.trim().isNotEmpty &&
                    p.bio!.trim() != p.bioShort!.trim()) ...[
                  const SizedBox(height: 10),
                  Text(
                    p.bio!,
                    style: AppTypography.body(colors.inkSoft, size: 13),
                  ),
                ],
                if (p.educationSummary != null ||
                    p.professionSummary != null) ...[
                  const SizedBox(height: 12),
                  if (p.educationSummary != null)
                    KeyValueRow(
                      label: tr('Education'),
                      value: p.educationSummary!,
                      colors: colors,
                    ),
                  if (p.professionSummary != null)
                    KeyValueRow(
                      label: tr('Occupation'),
                      value: _titleCase(p.professionSummary!),
                      colors: colors,
                    ),
                  if (p.birthPlace != null)
                    KeyValueRow(
                      label: tr('Birthplace'),
                      value: p.birthPlace!,
                      colors: colors,
                    ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 22),
        ],

        // ── Parliamentary activity ─────────────────────────────────────────
        // Absent for ministers by design: the API withholds those rows because a
        // zero question count beside a national average would imply inactivity.
        if (_has(ProfilePart.activity) && p.activities.isNotEmpty) ...[
          _header('Parliamentary activity'),
          _ActivityCard(
            activities: p.activities,
            accent: accent,
            colors: colors,
          ),
          const SizedBox(height: 22),
        ],

        // ── Year-wise timeline with nested child events ────────────────────
        if (_has(ProfilePart.timeline) && p.timeline.isNotEmpty) ...[
          _header('Timeline'),
          _TimelineCard(profile: p, accent: accent, colors: colors),
          const SizedBox(height: 22),
        ],

        if (_has(ProfilePart.achievements) && p.achievements.isNotEmpty) ...[
          _header('Key achievements'),
          InfoCard(
            colors: colors,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < p.achievements.length; i++) ...[
                  _AchievementRow(item: p.achievements[i], colors: colors),
                  if (i < p.achievements.length - 1)
                    Divider(height: 16, color: colors.border),
                ],
              ],
            ),
          ),
          const SizedBox(height: 22),
        ],

        if (_has(ProfilePart.contact) &&
            (p.contacts.isNotEmpty || p.socialHandles.isNotEmpty)) ...[
          _header('Contact'),
          InfoCard(
            colors: colors,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final c in p.contacts)
                  KeyValueRow(
                    label: c.label ?? c.kind,
                    value: c.value,
                    colors: colors,
                  ),
                if (p.socialHandles.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final s in p.socialHandles)
                        Pill(
                          '${s.platform} @${s.handle}',
                          colors.info,
                          icon: s.isPlatformVerified ? Icons.verified : null,
                        ),
                    ],
                  ),
                ],
                if (p.contacts.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    tr(
                      'Official office contacts only, as published in the members directory.',
                    ),
                    style: AppTypography.body(colors.inkFaint, size: 11.5),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 22),
        ],

        if (_has(ProfilePart.news) && p.newsMentions.isNotEmpty) ...[
          _header('In the news'),
          InfoCard(
            colors: colors,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < p.newsMentions.length; i++) ...[
                  Text(
                    p.newsMentions[i].headline,
                    style: AppTypography.body(colors.ink, size: 13),
                  ),
                  if (p.newsMentions[i].publisher != null)
                    Text(
                      p.newsMentions[i].publisher!,
                      style: AppTypography.body(colors.inkFaint, size: 11.5),
                    ),
                  if (i < p.newsMentions.length - 1)
                    Divider(height: 16, color: colors.border),
                ],
              ],
            ),
          ),
          const SizedBox(height: 22),
        ],

        if (_has(ProfilePart.roles) && p.leadershipRoles.isNotEmpty) ...[
          _header('Party roles'),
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

        if (_has(ProfilePart.history)) ...[
          _header('Electoral history'),
          if (p.contests.isEmpty)
            EmptyState(
              icon: Icons.how_to_vote_outlined,
              message: tr('No contests on record yet'),
              sub: tr(
                'Affidavit and candidature data will appear here once ingested.',
              ),
              colors: colors,
            )
          else
            for (final c in p.contests)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: ContestTile(contest: c, colors: colors),
              ),
        ],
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
    final roleLabel = role.stateName != null
        ? '${localRole(role.role)} · ${localName(role.stateName!)}'
        : localRole(role.role);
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
              Text(
                roleLabel,
                style: AppTypography.bodyMed(colors.ink, size: 13.5),
              ),
              Text(
                [
                  localName(role.partyName),
                  if (role.yearsLabel.isNotEmpty) role.yearsLabel,
                ].join(' · '),
                style: GoogleFonts.robotoMono(
                  fontSize: 11,
                  color: colors.inkFaint,
                ),
              ),
            ],
          ),
        ),
        if (role.isCurrent) Pill(tr('Current'), accent),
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
    final accent = partyBrandColor(
      contest.partyColors,
      fallback: partyFallbackColor(contest.partyCode ?? 'IND'),
    );
    final resultColor = _resultColor(contest.result, colors);
    return InfoCard(
      colors: colors,
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => CandidateDetailPage(
            candidateId: contest.id,
            previewName: contest.personName,
            previewPhotoUrl: contest.photoImageUrl,
            previewPartyColors: contest.partyColors,
            previewPartyCode: contest.partyCode,
          ),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 40,
            decoration: BoxDecoration(
              color: accent,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${contest.electionYear} · ${localElectionType(contest.electionType)}',
                  style: AppTypography.bodyMed(colors.ink, size: 13.5),
                ),
                const SizedBox(height: 2),
                Text(
                  [contest.constituencyName, contest.partyLabel].join(' · '),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.robotoMono(
                    fontSize: 11,
                    color: colors.inkFaint,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Pill(
                localResult(contest.result),
                resultColor,
                icon: contest.isWinner ? Icons.emoji_events_outlined : null,
              ),
              if (contest.totalAssets != null) ...[
                const SizedBox(height: 4),
                Text(
                  inrCompact(contest.totalAssets),
                  style: GoogleFonts.robotoMono(
                    fontSize: 10.5,
                    color: colors.inkFaint,
                  ),
                ),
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

/// Normalises shouty source values ("SOCIAL WORKER") without mangling the
/// separators the affidavit data uses ("Agriculturist / Engineer").
String _titleCase(String s) {
  return s
      .split(RegExp(r'(?<=[/,])|\s+'))
      .map((w) {
        final t = w.trim();
        if (t.isEmpty) return '';
        if (t == '/' || t == ',') return t;
        // Source values are often fully upper-case ("POLITICAL AND SOCIAL
        // WORKER"), so join words must be lowered before the acronym rule sees
        // them — otherwise "AND" survives as a fake acronym.
        const joiners = {
          'and',
          'or',
          'of',
          'the',
          'for',
          'in',
          'at',
          'to',
          'a',
          'an',
          'cum',
        };
        if (joiners.contains(t.toLowerCase())) return t.toLowerCase();
        // leave genuine acronyms alone
        if (t.length <= 3 &&
            t == t.toUpperCase() &&
            !RegExp(r'[a-z]').hasMatch(t)) {
          return t;
        }
        return t[0].toUpperCase() + t.substring(1).toLowerCase();
      })
      .where((w) => w.isNotEmpty)
      .join(' ')
      .replaceAll(' / ', ' / ')
      .replaceAll(' ,', ',');
}

/// Term, party and how well-sourced the office row is. Showing provenance is the
/// point of the product: a row backed by one source should not look like a row
/// corroborated by two.
class _OfficeChips extends StatelessWidget {
  final OfficeTerm office;
  final AppColorScheme colors;
  const _OfficeChips({required this.office, required this.colors});

  @override
  Widget build(BuildContext context) {
    final party = office.partyCode ?? office.partyName;
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        if (party != null)
          Pill(
            party,
            partyBrandColor(office.partyColors, fallback: colors.accent),
          ),
        if (office.termLabel != null) Pill(office.termLabel!, colors.inkSoft),
        if (office.isVerified)
          Pill(
            office.sourceCount >= 2
                ? trf('{n} sources', {'n': '${office.sourceCount}'})
                : tr('Verified'),
            colors.verified,
            icon: Icons.verified_outlined,
          )
        else
          Pill(tr('Unverified'), colors.disputed, icon: Icons.help_outline),
      ],
    );
  }
}

/// Headline metrics first, then the per-session attendance breakdown.
class _ActivityCard extends StatelessWidget {
  final List<PersonActivity> activities;
  final Color accent;
  final AppColorScheme colors;
  const _ActivityCard({
    required this.activities,
    required this.accent,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    final headline = activities.where((a) => !a.isSessionBreakdown).toList();
    final sessions = activities.where((a) => a.isSessionBreakdown).toList();
    final source = activities
        .map((a) => a.sourceName)
        .firstWhere((s) => s != null && s.isNotEmpty, orElse: () => null);

    return InfoCard(
      colors: colors,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final a in headline)
            KeyValueRow(
              label: a.title,
              value: a.valueLabel,
              colors: colors,
              valueColor: accent,
            ),
          if (sessions.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              tr('Attendance by session'),
              style: AppTypography.bodyMed(colors.inkSoft, size: 12.5),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final s in sessions)
                  Pill(
                    '${s.title.split('—').last.trim()} · ${s.valueLabel}',
                    colors.info,
                  ),
              ],
            ),
          ],
          if (source != null) ...[
            const SizedBox(height: 12),
            Text(
              trf('Source: {url}', {'url': source}),
              style: AppTypography.body(colors.inkFaint, size: 11.5),
            ),
          ],
        ],
      ),
    );
  }
}

/// Year-grouped timeline. Child events are indented under their parent, which is
/// the nesting the profile spec asked for.
class _TimelineCard extends StatelessWidget {
  final PersonProfile profile;
  final Color accent;
  final AppColorScheme colors;
  const _TimelineCard({
    required this.profile,
    required this.accent,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    final groups = profile.timelineByYear;
    return InfoCard(
      colors: colors,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var g = 0; g < groups.length; g++) ...[
            Row(
              children: [
                Text(
                  '${groups[g].year}',
                  style: AppTypography.headline(accent, size: 15),
                ),
                const SizedBox(width: 10),
                Expanded(child: Divider(color: colors.border, height: 1)),
              ],
            ),
            const SizedBox(height: 8),
            for (final node in groups[g].nodes) ...[
              _TimelineNodeRow(node: node, colors: colors, indent: 0),
              for (final child in node.children)
                _TimelineNodeRow(node: child, colors: colors, indent: 1),
            ],
            if (g < groups.length - 1) const SizedBox(height: 16),
          ],
        ],
      ),
    );
  }
}

class _TimelineNodeRow extends StatelessWidget {
  final PersonTimelineNode node;
  final AppColorScheme colors;
  final int indent;
  const _TimelineNodeRow({
    required this.node,
    required this.colors,
    this.indent = 0,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(left: indent * 16.0, bottom: 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 5, right: 8),
          child: Icon(
            indent == 0 ? Icons.circle : Icons.subdirectory_arrow_right,
            size: indent == 0 ? 8 : 13,
            color: indent == 0 ? colors.accent : colors.inkFaint,
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                node.title,
                style: AppTypography.bodyMed(colors.ink, size: 13),
              ),
              if (node.description != null &&
                  node.description!.trim().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    node.description!,
                    style: AppTypography.body(colors.inkSoft, size: 12),
                  ),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _AchievementRow extends StatelessWidget {
  final PersonAchievement item;
  final AppColorScheme colors;
  const _AchievementRow({required this.item, required this.colors});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              item.title,
              style: AppTypography.bodyMed(colors.ink, size: 13),
            ),
          ),
          if (item.year != null) ...[
            const SizedBox(width: 8),
            Pill('${item.year}', colors.inkSoft),
          ],
        ],
      ),
      if (item.description != null && item.description!.trim().isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 3),
          child: Text(
            item.description!,
            style: AppTypography.body(colors.inkSoft, size: 12),
          ),
        ),
      if (item.amountInr != null)
        Padding(
          padding: const EdgeInsets.only(top: 3),
          child: Text(
            inrFull(item.amountInr!),
            style: AppTypography.body(colors.inkFaint, size: 11.5),
          ),
        ),
    ],
  );
}

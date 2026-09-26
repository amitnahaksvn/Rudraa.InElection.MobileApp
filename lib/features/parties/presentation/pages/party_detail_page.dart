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

class _PartyDetailPageState extends State<PartyDetailPage> {
  PartyDetail? _detail;
  bool _failed = false, _loading = true;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final detail =
          await (widget.repository ?? PartyRepository(const ApiClient()))
              .getPartyDetail(widget.party.partyCode);
      if (mounted) setState(() => _detail = detail);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = civicColors(context), p = widget.party, d = _detail;
    final accent = partyBrandColor(
      d?.colors ?? p.colors,
      fallback: partyFallbackColor(p.partyCode),
    );
    final about = d?.description ?? p.description;
    final highlights = d?.leadershipHighlights;
    final leaders = <PartyLeader>[
      ...?d?.leaders,
      if (highlights?.partyChief != null) highlights!.partyChief!,
      if (highlights?.lokSabhaLeader != null) highlights!.lokSabhaLeader!,
      if (highlights?.rajyaSabhaLeader != null) highlights!.rajyaSabhaLeader!,
    ];
    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(title: const Text('Party profile')),
      body: CivicViewport(
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              _ProfileHeader(
                party: p,
                detail: d,
                partyColor: accent,
                colors: c,
                logoUrl: d?.logoImageUrl ?? p.logoImageUrl,
              ),
              if (_loading) const LinearProgressIndicator(minHeight: 2),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_failed) ...[
                      Text(
                        'The party profile could not load. Showing available summary information.',
                        style: AppTypography.body(c.inkSoft),
                      ),
                      TextButton(
                        onPressed: _load,
                        child: const Text('Retry profile'),
                      ),
                    ],
                    if (about?.trim().isNotEmpty == true) ...[
                      Text(
                        'About',
                        style: AppTypography.headline(c.ink, size: 20),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        about!,
                        maxLines: 5,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.body(c.inkSoft),
                      ),
                      const SizedBox(height: 24),
                    ],
                    ProfileFacts(
                      facts: {
                        if ((d?.headquarters)?.trim().isNotEmpty == true)
                          'Headquarters': (d?.headquarters)!,
                        if ((d?.electionSymbolName ?? p.electionSymbolName)
                                ?.trim()
                                .isNotEmpty ==
                            true)
                          'Election symbol':
                              (d?.electionSymbolName ?? p.electionSymbolName)!,
                        if (d?.currentPresident?.trim().isNotEmpty == true)
                          'Party president': d!.currentPresident!,
                      },
                    ),
                    if (leaders.isNotEmpty) ...[
                      const SizedBox(height: 24),
                      Text(
                        'Leadership',
                        style: AppTypography.headline(c.ink, size: 20),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Current roles first, followed by seniority and recent service.',
                        style: AppTypography.caption(c.inkSoft),
                      ),
                      const SizedBox(height: 12),
                      _LeadershipSection(
                        leaders: leaders,
                        partyColor: accent,
                        colors: c,
                      ),
                    ],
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

class _ProfileHeader extends StatelessWidget {
  final Party party;
  final PartyDetail? detail;
  final Color partyColor;
  final AppColorScheme colors;
  final String? logoUrl;
  const _ProfileHeader({
    required this.party,
    required this.detail,
    required this.partyColor,
    required this.colors,
    required this.logoUrl,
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
        return comparePartyLeaders(a.primary, b.primary);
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
          TextButton(
            onPressed: () => setState(() => _showAll = !_showAll),
            child: Text(
              _showAll
                  ? 'Show fewer leaders'
                  : 'Show all ${groups.length} leaders',
            ),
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
          return comparePartyLeaders(a, b);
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

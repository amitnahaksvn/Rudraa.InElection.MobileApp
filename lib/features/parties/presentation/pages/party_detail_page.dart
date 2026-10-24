import 'dart:math' as math;

import '../../../../core/widgets/source_link.dart';
import '../../../../core/widgets/civic_widgets.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/party_colors.dart';
import '../../../candidates/presentation/pages/person_profile_page.dart';
import '../../data/repositories/party_repository.dart';
import '../../domain/entities/party.dart';
import '../../domain/entities/party_detail.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/localization/names.dart';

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

/// Seats in each house of Parliament, for drawing the chamber.
const _lokSabhaSeats = 543;
const _rajyaSabhaSeats = 245;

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
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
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
    final symbol = d?.electionSymbolName ?? p.electionSymbolName;
    final position = d?.politicalPosition ?? p.politicalPosition;
    final facts = <_Fact>[
      if (symbol?.trim().isNotEmpty == true)
        _Fact(
          Icons.how_to_vote_outlined,
          tr('Election symbol'),
          symbol!,
          imageUrl: d?.electionSymbolImageUrl ?? p.electionSymbolImageUrl,
        ),
      if (d?.currentPresident?.trim().isNotEmpty == true)
        _Fact(
          Icons.person_outline_rounded,
          tr('Party president'),
          d!.currentPresident!,
        ),
      if (position?.trim().isNotEmpty == true)
        _Fact(Icons.balance_rounded, tr('Political position'), position!),
    ];
    final ideologies = d?.ideologies ?? const <String>[];
    final ls = d?.lokSabhaSeatsCurrentCount ?? p.lokSabhaSeatsCurrentCount;
    final rs = d?.rajyaSabhaSeatsCurrentCount ?? p.rajyaSabhaSeatsCurrentCount;

    return Scaffold(
      backgroundColor: c.page,
      body: CivicViewport(
        child: Stack(
          children: [
            RefreshIndicator(
              color: c.accent,
              backgroundColor: c.surface,
              onRefresh: _load,
              child: ListView(
                controller: _scroll,
                padding: EdgeInsets.zero,
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  _Hero(
                    party: p,
                    detail: d,
                    partyColor: accent,
                    colors: c,
                    logoUrl: d?.logoImageUrl ?? p.logoImageUrl,
                  ),
                  if (_loading)
                    LinearProgressIndicator(
                      minHeight: 2,
                      color: c.accent,
                      backgroundColor: Colors.transparent,
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 40),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _Reveal(
                          order: 0,
                          child: _Parliament(
                            lokSabha: ls,
                            rajyaSabha: rs,
                            partyColor: accent,
                            colors: c,
                          ),
                        ),
                        if (_failed) ...[
                          const SizedBox(height: 16),
                          _Notice(
                            colors: c,
                            text:
                                tr('The party profile could not load. Showing available summary information.'),
                            action: TextButton(
                              onPressed: _load,
                              child: Text(tr('Retry profile')),
                            ),
                          ),
                        ],
                        if (ideologies.isNotEmpty)
                          _Reveal(
                            order: 1,
                            children: [
                              _Label(tr('Ideology'), c, accent),
                              _IdeologyRows(
                                ideologies: ideologies,
                                partyColor: accent,
                                colors: c,
                              ),
                            ],
                          ),
                        if (about?.trim().isNotEmpty == true)
                          _Reveal(
                            order: 2,
                            children: [
                              _Label(tr('About'), c, accent),
                              _About(
                                text: about!.trim(),
                                partyColor: accent,
                                colors: c,
                              ),
                            ],
                          ),
                        if (facts.isNotEmpty)
                          _Reveal(
                            order: 3,
                            children: [
                              _Label(tr('Key facts'), c, accent),
                              _Facts(
                                facts: facts,
                                partyColor: accent,
                                colors: c,
                              ),
                            ],
                          ),
                        if (leaders.isNotEmpty) ...[
                          _Label(tr('Leadership'), c, accent),
                          Padding(
                            padding: const EdgeInsets.only(bottom: 14),
                            child: Text(
                              tr('Current roles first, followed by seniority and recent service.'),
                              style: GoogleFonts.publicSans(
                                color: c.inkSoft,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          _Leadership(
                            leaders: leaders,
                            partyColor: accent,
                            colors: c,
                          ),
                        ],
                        // The address last, where people look for it.
                        if (d?.headquarters?.trim().isNotEmpty == true) ...[
                          _Label(tr('Headquarters'), c, accent),
                          _Address(
                            text: d!.headquarters!.trim(),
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
            // Once the hero scrolls away, keep the cover and the whole logo
            // at the top.
            _PinnedHeader(
              scroll: _scroll,
              party: p,
              detail: d,
              partyColor: accent,
              colors: c,
            ),
          ],
        ),
      ),
    );
  }
}

/// A compact header that fades in once the hero has scrolled away: a strip
/// of the cover photo, the full logo, the name and the way back.
class _PinnedHeader extends StatelessWidget {
  final ScrollController scroll;
  final Party party;
  final PartyDetail? detail;
  final Color partyColor;
  final AppColorScheme colors;

  const _PinnedHeader({
    required this.scroll,
    required this.party,
    required this.detail,
    required this.partyColor,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    final c = colors;
    final top = MediaQuery.paddingOf(context).top;
    final cover = detail?.coverImageUrl ?? party.coverImageUrl;
    final logo = detail?.logoImageUrl ?? party.logoImageUrl;
    final abbr = detail?.abbreviation ?? party.abbreviation ?? party.partyCode;
    final name = localName(detail?.name ?? party.name);
    return AnimatedBuilder(
      animation: scroll,
      builder: (context, child) {
        final offset = scroll.hasClients ? scroll.offset : 0.0;
        final t = ((offset - 300) / 90).clamp(0.0, 1.0);
        if (t == 0) return const SizedBox.shrink();
        return Opacity(opacity: t, child: child);
      },
      child: SizedBox(
        height: top + 118,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (cover?.trim().isNotEmpty == true)
              CachedNetworkImage(
                imageUrl: cover!,
                fit: BoxFit.cover,
                alignment: const Alignment(0, -0.3),
                errorWidget: (_, _, _) => ColoredBox(color: partyColor),
              )
            else
              ColoredBox(color: partyColor.withValues(alpha: 0.5)),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.2),
                    c.bg.withValues(alpha: 0.92),
                  ],
                ),
                border: Border(bottom: BorderSide(color: c.border)),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(8, top + 6, 16, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  IconButton(
                    tooltip: tr('Back'),
                    onPressed: () => Navigator.of(context).maybePop(),
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.black.withValues(alpha: 0.35),
                    ),
                    icon: const Icon(
                      Icons.arrow_back_ios_new,
                      size: 17,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    width: 62,
                    height: 62,
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      color: c.bg,
                      borderRadius: BorderRadius.circular(17),
                      border: Border.all(color: partyColor, width: 2),
                    ),
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      padding: const EdgeInsets.all(6),
                      child: logo?.trim().isNotEmpty == true
                          ? CachedNetworkImage(
                              imageUrl: logo!,
                              fit: BoxFit.contain,
                              errorWidget: (_, _, _) =>
                                  _AbbrText(abbr: abbr, color: partyColor),
                            )
                          : _AbbrText(abbr: abbr, color: partyColor),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.lora(
                            color: c.ink,
                            fontSize: 19,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          abbr,
                          style: GoogleFonts.publicSans(
                            color: c.inkSoft,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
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
    );
  }
}

class _AbbrText extends StatelessWidget {
  final String abbr;
  final Color color;
  const _AbbrText({required this.abbr, required this.color});

  @override
  Widget build(BuildContext context) => Center(
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        abbr,
        style: GoogleFonts.publicSans(
          color: color,
          fontSize: 16,
          fontWeight: FontWeight.w800,
        ),
      ),
    ),
  );
}

/// The party's headquarters address, set as an address.
class _Address extends StatelessWidget {
  final String text;
  final Color partyColor;
  final AppColorScheme colors;
  const _Address({
    required this.text,
    required this.partyColor,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) => _Panel(
    partyColor: partyColor,
    colors: colors,
    child: Row(
      children: [
        _IconBadge(icon: Icons.location_on_rounded, partyColor: partyColor),
        const SizedBox(width: 12),
        Expanded(
          child: SelectableText(
            text,
            style: GoogleFonts.publicSans(
              color: colors.ink,
              fontSize: 15,
              height: 1.5,
            ),
          ),
        ),
      ],
    ),
  );
}

/// The top of the page: the party's cover photo, lit in its own colour, with
/// its abbreviation watermarked large behind the name.
class _Hero extends StatelessWidget {
  final Party party;
  final PartyDetail? detail;
  final Color partyColor;
  final AppColorScheme colors;
  final String? logoUrl;
  const _Hero({
    required this.party,
    required this.detail,
    required this.partyColor,
    required this.colors,
    required this.logoUrl,
  });

  @override
  Widget build(BuildContext context) {
    final c = colors;
    final abbr = detail?.abbreviation ?? party.abbreviation ?? party.partyCode;
    final name = localName(detail?.name ?? party.name);
    final founded = detail?.foundedYear ?? party.foundedDate?.year;
    final recognition = _shortRecognition(
      detail?.recognitionStatus ?? party.recognitionStatus,
    );
    final website = detail?.officialWebsite ?? party.officialWebsite;
    final cover = detail?.coverImageUrl ?? party.coverImageUrl;
    final hasCover = cover?.trim().isNotEmpty == true;
    final ruling = detail?.isRulingAtCentre ?? party.isRulingAtCentre;
    final meta = [abbr, ?recognition, if (founded != null) trf('Est. {year}', {'year': '$founded'})];
    final top = MediaQuery.paddingOf(context).top;
    final watermark = abbr.replaceAll(RegExp(r'[^A-Za-z]'), '');

    final back = IconButton(
      tooltip: tr('Back'),
      onPressed: () => Navigator.of(context).maybePop(),
      style: IconButton.styleFrom(
        backgroundColor: Colors.black.withValues(alpha: 0.35),
      ),
      icon: const Icon(Icons.arrow_back_ios_new, size: 17, color: Colors.white),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (hasCover)
          // The whole cover, edge to edge at its own shape, fading into the
          // page at the bottom.
          Stack(
            children: [
              Padding(
                padding: EdgeInsets.only(top: top),
                child: CachedNetworkImage(
                  imageUrl: cover!,
                  width: double.infinity,
                  fit: BoxFit.fitWidth,
                  placeholder: (_, _) => AspectRatio(
                    aspectRatio: 2.4,
                    child: ColoredBox(color: partyColor.withValues(alpha: 0.3)),
                  ),
                  errorWidget: (_, _, _) => const SizedBox(height: 120),
                ),
              ),
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: const [0, 0.55, 1],
                      colors: [
                        partyColor.withValues(alpha: 0.35),
                        Colors.transparent,
                        c.bg,
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(left: 12, top: top + 4, child: back),
            ],
          )
        else
          Container(
            padding: EdgeInsets.fromLTRB(12, top + 4, 12, 0),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [partyColor.withValues(alpha: 0.5), c.bg],
              ),
            ),
            alignment: Alignment.centerLeft,
            height: top + 110,
            child: Align(alignment: Alignment.topLeft, child: back),
          ),
        Stack(
          clipBehavior: Clip.none,
          children: [
            // The party's abbreviation, huge and faint, behind the name.
            if (watermark.isNotEmpty)
              Positioned(
                right: -8,
                top: 10,
                child: Text(
                  watermark,
                  style: GoogleFonts.lora(
                    fontSize: 140,
                    fontWeight: FontWeight.w700,
                    height: 1,
                    color: partyColor.withValues(alpha: 0.09),
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // The logo sits across the bottom edge of the cover.
                  SizedBox(
                    height: 50,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Positioned(
                          left: 0,
                          bottom: 0,
                          child: Container(
                            width: 92,
                            height: 92,
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              color: c.bg,
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(color: partyColor, width: 2.5),
                              boxShadow: [
                                BoxShadow(
                                  color: partyColor.withValues(alpha: 0.4),
                                  blurRadius: 26,
                                ),
                              ],
                            ),
                            child: Container(
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              padding: const EdgeInsets.all(10),
                              child: logoUrl?.trim().isNotEmpty == true
                                  ? CachedNetworkImage(
                                      imageUrl: logoUrl!,
                                      fit: BoxFit.contain,
                                      errorWidget: (_, _, _) =>
                                          _logoFallback(abbr),
                                    )
                                  : _logoFallback(abbr),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    name,
                    style: GoogleFonts.lora(
                      color: c.ink,
                      fontSize: 28,
                      fontWeight: FontWeight.w600,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    meta.join(' · '),
                    style: GoogleFonts.publicSans(
                      color: c.inkSoft,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  if (ruling || website?.trim().isNotEmpty == true) ...[
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (ruling)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: c.accentSoft,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.account_balance_rounded,
                                  size: 14,
                                  color: c.accent,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  tr('Ruling at centre'),
                                  style: GoogleFonts.publicSans(
                                    color: c.accent,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        if (website?.trim().isNotEmpty == true)
                          SourceLink(
                            source: website!,
                            label: tr('Official website'),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _logoFallback(String abbr) => Center(
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        abbr,
        textAlign: TextAlign.center,
        style: GoogleFonts.publicSans(
          color: partyColor,
          fontSize: 18,
          fontWeight: FontWeight.w800,
        ),
      ),
    ),
  );

  static String? _shortRecognition(String? s) {
    if (s == null) return null;
    final t = s.toLowerCase();
    if (t.contains('national')) return tr('National party');
    if (t.contains('unrecognised') || t.contains('unrecognized')) {
      return tr('Unrecognised');
    }
    if (t.contains('state')) return tr('State party');
    if (t.contains('registered')) return tr('Registered');
    return s;
  }
}

/// Both houses of Parliament, side by side, each drawn as a small chamber
/// with the party's seats lit in its colour.
class _Parliament extends StatelessWidget {
  final int? lokSabha;
  final int? rajyaSabha;
  final Color partyColor;
  final AppColorScheme colors;
  const _Parliament({
    required this.lokSabha,
    required this.rajyaSabha,
    required this.partyColor,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    final c = colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Label(tr('In Parliament'), c, partyColor),
        _Panel(
          partyColor: partyColor,
          colors: c,
          padding: const EdgeInsets.fromLTRB(14, 16, 14, 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _Chamber(
                  name: tr('Lok Sabha'),
                  total: _lokSabhaSeats,
                  seats: lokSabha,
                  rows: 12,
                  partyColor: partyColor,
                  colors: c,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _Chamber(
                  name: tr('Rajya Sabha'),
                  total: _rajyaSabhaSeats,
                  seats: rajyaSabha,
                  rows: 8,
                  partyColor: partyColor,
                  colors: c,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Chamber extends StatelessWidget {
  final String name;
  final int total;
  final int? seats;
  final int rows;
  final Color partyColor;
  final AppColorScheme colors;

  const _Chamber({
    required this.name,
    required this.total,
    required this.seats,
    required this.rows,
    required this.partyColor,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    final c = colors;
    final share = seats == null ? null : seats! / total * 100;
    final shareText = share == null
        ? tr('Not recorded')
        : seats == 0
        ? tr('No seats')
        : share >= 1
        ? trf('{pct}% of {total}', {'pct': '${share.round()}', 'total': '$total'})
        : trf('Under 1% of {total}', {'total': '$total'});
    return Semantics(
      label: seats == null
          ? trf('{house} seats not recorded', {'house': name})
          : trf('{house}: {n} of {total} seats', {'house': name, 'n': '$seats', 'total': '$total'}),
      child: ExcludeSemantics(
        child: Column(
          children: [
            AspectRatio(
              aspectRatio: 2,
              // The party's seats light up, and the count climbs with them,
              // as the chamber appears.
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 1100),
                curve: Curves.easeOutCubic,
                builder: (context, t, _) {
                  final lit = ((seats ?? 0) * t).round();
                  return Stack(
                    alignment: Alignment.bottomCenter,
                    children: [
                      Positioned.fill(
                        child: CustomPaint(
                          painter: _HemicyclePainter(
                            total: total,
                            filled: lit,
                            rows: rows,
                            fill: partyColor,
                            empty: c.surface2,
                          ),
                        ),
                      ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          seats == null ? '—' : '$lit',
                          style: GoogleFonts.lora(
                            color: c.ink,
                            fontSize: 22,
                            fontWeight: FontWeight.w600,
                            height: 1,
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
            const SizedBox(height: 8),
            Text(
              name,
              textAlign: TextAlign.center,
              style: GoogleFonts.publicSans(
                color: c.ink,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              shareText,
              textAlign: TextAlign.center,
              style: GoogleFonts.publicSans(color: c.inkSoft, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}

/// A parliament chart: every seat a dot on concentric arcs, and the first
/// [filled] seats — read left to right across all rows — in the party colour,
/// so a party's share shows as one wedge.
class _HemicyclePainter extends CustomPainter {
  final int total;
  final int filled;
  final int rows;
  final Color fill;
  final Color empty;

  _HemicyclePainter({
    required this.total,
    required this.filled,
    required this.rows,
    required this.fill,
    required this.empty,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final outer = math.min(size.width / 2, size.height);
    final inner = outer * 0.42;
    final step = (outer - inner) / rows;

    // Seats per row in proportion to its length, so the spacing is even.
    final radii = [for (var i = 0; i < rows; i++) inner + step * (i + 0.5)];
    final sum = radii.reduce((a, b) => a + b);
    final counts = [for (final r in radii) (total * r / sum).round()];
    counts[rows - 1] += total - counts.reduce((a, b) => a + b);

    // A dot fits both the gap between rows and the gap along its row.
    final along = math.pi * radii.first / math.max(counts.first - 1, 1);
    final dot = math.min(step, along) * 0.4;
    final center = Offset(size.width / 2, size.height - dot);

    final seats = <({double angle, Offset at})>[];
    for (var i = 0; i < rows; i++) {
      final n = counts[i];
      for (var j = 0; j < n; j++) {
        final angle = n == 1 ? math.pi / 2 : math.pi - math.pi * j / (n - 1);
        seats.add((
          angle: angle,
          at: center + Offset(math.cos(angle), -math.sin(angle)) * radii[i],
        ));
      }
    }
    seats.sort((a, b) => b.angle.compareTo(a.angle));

    final lit = Paint()..color = fill;
    final dim = Paint()..color = empty;
    for (var k = 0; k < seats.length; k++) {
      canvas.drawCircle(seats[k].at, dot, k < filled ? lit : dim);
    }
  }

  @override
  bool shouldRepaint(_HemicyclePainter old) =>
      old.filled != filled ||
      old.total != total ||
      old.fill != fill ||
      old.empty != empty;
}

/// Lets a section rise into place as the page opens, each a beat after the
/// one above it. Still, where the reader has asked for less motion.
class _Reveal extends StatelessWidget {
  final int order;
  final Widget? child;
  final List<Widget>? children;
  const _Reveal({required this.order, this.child, this.children});

  @override
  Widget build(BuildContext context) {
    final section =
        child ??
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: children!,
        );
    if (MediaQuery.disableAnimationsOf(context)) return section;
    const rise = 420;
    final wait = order * 110;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: wait + rise),
      curve: Interval(wait / (wait + rise), 1, curve: Curves.easeOutCubic),
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, 18 * (1 - t)),
          child: child,
        ),
      ),
      child: section,
    );
  }
}

/// A section's name, behind a short bar of the party's colour.
class _Label extends StatelessWidget {
  final String text;
  final AppColorScheme colors;
  final Color partyColor;
  const _Label(this.text, this.colors, this.partyColor);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(2, 28, 2, 14),
    child: Row(
      children: [
        Container(
          width: 18,
          height: 4,
          decoration: BoxDecoration(
            color: partyColor,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text.toUpperCase(),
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

/// A card for a section, edged and lit from its corner in the party's colour.
class _Panel extends StatelessWidget {
  final Color partyColor;
  final AppColorScheme colors;
  final EdgeInsetsGeometry padding;
  final Widget child;
  const _Panel({
    required this.partyColor,
    required this.colors,
    this.padding = const EdgeInsets.all(14),
    required this.child,
  });

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(20),
      gradient: LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        colors: [
          partyColor.withValues(alpha: 0.85),
          colors.border,
          colors.border,
        ],
      ),
      boxShadow: [
        BoxShadow(
          color: partyColor.withValues(alpha: 0.12),
          blurRadius: 18,
          offset: const Offset(0, 6),
        ),
      ],
    ),
    padding: const EdgeInsets.all(1.3),
    child: Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18.7),
      ),
      clipBehavior: Clip.antiAlias,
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
                      partyColor.withValues(alpha: 0.2),
                      partyColor.withValues(alpha: 0),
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

/// Every ideology as a small tag, wrapped.
class _IdeologyRows extends StatelessWidget {
  final List<String> ideologies;
  final Color partyColor;
  final AppColorScheme colors;
  const _IdeologyRows({
    required this.ideologies,
    required this.partyColor,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 6,
    runSpacing: 6,
    children: [
      for (final i in ideologies)
        _Chip(text: i, partyColor: partyColor, colors: colors),
    ],
  );
}

class _Chip extends StatelessWidget {
  final String text;
  final Color partyColor;
  final AppColorScheme colors;
  const _Chip({
    required this.text,
    required this.partyColor,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(8, 5, 10, 5),
    decoration: BoxDecoration(
      color: Color.alphaBlend(partyColor.withValues(alpha: 0.18), colors.bg),
      borderRadius: BorderRadius.circular(999),
      border: Border.all(color: partyColor.withValues(alpha: 0.6)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: partyColor, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            text,
            style: GoogleFonts.publicSans(
              color: colors.ink,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    ),
  );
}

class _Notice extends StatelessWidget {
  final AppColorScheme colors;
  final String text;
  final Widget action;
  const _Notice({
    required this.colors,
    required this.text,
    required this.action,
  });

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(16, 14, 8, 6),
    decoration: BoxDecoration(
      color: colors.surface,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: colors.border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          text,
          style: GoogleFonts.publicSans(
            color: colors.inkSoft,
            fontSize: 14,
            height: 1.45,
          ),
        ),
        action,
      ],
    ),
  );
}

/// The party's description as open text, folded to five lines until asked
/// for more.
class _About extends StatefulWidget {
  final String text;
  final Color partyColor;
  final AppColorScheme colors;
  const _About({
    required this.text,
    required this.partyColor,
    required this.colors,
  });

  @override
  State<_About> createState() => _AboutState();
}

class _AboutState extends State<_About> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final c = widget.colors;
    final style = GoogleFonts.publicSans(
      color: c.ink.withValues(alpha: 0.86),
      fontSize: 15,
      height: 1.6,
    );
    return _Panel(
      partyColor: widget.partyColor,
      colors: c,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: _body(c, style),
    );
  }

  Widget _body(AppColorScheme c, TextStyle style) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final painter = TextPainter(
          text: TextSpan(text: widget.text, style: style),
          maxLines: 5,
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
        )..layout(maxWidth: constraints.maxWidth);
        final long = painter.didExceedMaxLines;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.text,
              style: style,
              maxLines: _open ? null : 5,
              overflow: _open ? null : TextOverflow.ellipsis,
            ),
            if (long)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: OutlinedButton.icon(
                  onPressed: () => setState(() => _open = !_open),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: c.accent,
                    backgroundColor: c.accent.withValues(alpha: 0.08),
                    side: BorderSide(color: c.accent, width: 1.4),
                    shape: const StadiumBorder(),
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 7,
                    ),
                  ),
                  icon: Icon(
                    _open
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    size: 18,
                  ),
                  label: Text(
                    _open ? tr('Show less') : tr('Read more'),
                    style: GoogleFonts.publicSans(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _Fact {
  final IconData icon;
  final String label;
  final String value;
  final String? imageUrl;
  const _Fact(this.icon, this.label, this.value, {this.imageUrl});
}

/// Key facts as a grid of tiles, each lit in the party's colour.
class _Facts extends StatelessWidget {
  final List<_Fact> facts;
  final Color partyColor;
  final AppColorScheme colors;
  const _Facts({
    required this.facts,
    required this.partyColor,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns =
            constraints.maxWidth < 300 ||
                MediaQuery.textScalerOf(context).scale(1) > 1.2
            ? 1
            : 2;
        const gap = 10.0;
        final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final (i, f) in facts.indexed)
              SizedBox(
                // An odd one out at the end takes the whole row.
                width: columns == 2 && facts.length.isOdd && i == facts.length - 1
                    ? constraints.maxWidth
                    : width,
                child: _FactTile(
                  fact: f,
                  partyColor: partyColor,
                  colors: colors,
                ),
              ),
          ],
        );
      },
    );
  }
}

/// An icon in white on a tile of the party's colour, lit from above.
class _IconBadge extends StatelessWidget {
  final IconData icon;
  final Color partyColor;
  const _IconBadge({required this.icon, required this.partyColor});

  @override
  Widget build(BuildContext context) => Container(
    width: 38,
    height: 38,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(12),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color.lerp(partyColor, Colors.white, 0.18)!,
          Color.lerp(partyColor, Colors.black, 0.18)!,
        ],
      ),
      boxShadow: [
        BoxShadow(
          color: partyColor.withValues(alpha: 0.4),
          blurRadius: 10,
          offset: const Offset(0, 4),
        ),
      ],
    ),
    child: Icon(icon, color: onBrandColor(partyColor), size: 20),
  );
}

class _FactTile extends StatelessWidget {
  final _Fact fact;
  final Color partyColor;
  final AppColorScheme colors;
  const _FactTile({
    required this.fact,
    required this.partyColor,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    final c = colors;
    final image = fact.imageUrl?.trim().isNotEmpty == true
        ? fact.imageUrl
        : null;
    return _Panel(
      partyColor: partyColor,
      colors: c,
      // Tiles in a row keep to one height, with or without a symbol.
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 100),
        child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _IconBadge(icon: fact.icon, partyColor: partyColor),
              const Spacer(),
              if (image != null)
                Container(
                  width: 46,
                  height: 46,
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: CachedNetworkImage(
                    imageUrl: image,
                    fit: BoxFit.contain,
                    errorWidget: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            fact.label.toUpperCase(),
            style: GoogleFonts.publicSans(
              color: c.inkSoft,
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            fact.value,
            style: GoogleFonts.lora(
              color: c.ink,
              fontSize: 17,
              fontWeight: FontWeight.w600,
              height: 1.25,
            ),
          ),
        ],
      ),
      ),
    );
  }
}

/// Leaders as a grid of portraits: three across (two on narrow phones), the
/// first six until asked for all.
class _Leadership extends StatefulWidget {
  final List<PartyLeader> leaders;
  final Color partyColor;
  final AppColorScheme colors;

  const _Leadership({
    required this.leaders,
    required this.partyColor,
    required this.colors,
  });

  @override
  State<_Leadership> createState() => _LeadershipState();
}

class _LeadershipState extends State<_Leadership> {
  bool _showAll = false;

  @override
  Widget build(BuildContext context) {
    // The API returns one row per (person, role), so a leader who has held
    // several positions — e.g. President, Founder and Notable leader — appears
    // multiple times. Collapse those into a single entry per person, then
    // order current leaders first and the rest by display order.
    final groups = _groupLeaders(widget.leaders)
      ..sort((a, b) {
        if (a.isCurrent != b.isCurrent) return a.isCurrent ? -1 : 1;
        return comparePartyLeaders(a.primary, b.primary);
      });
    final visible = _showAll ? groups : groups.take(6).toList();
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns =
            constraints.maxWidth < 330 ||
                MediaQuery.textScalerOf(context).scale(1) > 1.2
            ? 2
            : 3;
        const gap = 12.0;
        final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
        return Column(
          children: [
            Wrap(
              spacing: gap,
              runSpacing: 18,
              children: [
                for (final g in visible)
                  _LeaderPortrait(
                    group: g,
                    width: width,
                    partyColor: widget.partyColor,
                    colors: widget.colors,
                  ),
              ],
            ),
            if (groups.length > 6)
              Padding(
                padding: const EdgeInsets.only(top: 14),
                child: OutlinedButton.icon(
                  onPressed: () => setState(() => _showAll = !_showAll),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: widget.colors.accent,
                    backgroundColor: widget.colors.accent.withValues(
                      alpha: 0.08,
                    ),
                    side: BorderSide(color: widget.colors.accent, width: 1.4),
                    shape: const StadiumBorder(),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 9,
                    ),
                  ),
                  icon: Icon(
                    _showAll
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    size: 18,
                  ),
                  label: Text(
                    _showAll
                        ? tr('Show fewer leaders')
                        : trf('Show all {n} leaders', {'n': '${groups.length}'}),
                    style: GoogleFonts.publicSans(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
          ],
        );
      },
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

class _LeaderPortrait extends StatelessWidget {
  final _LeaderGroup group;
  final double width;
  final Color partyColor;
  final AppColorScheme colors;

  const _LeaderPortrait({
    required this.group,
    required this.width,
    required this.partyColor,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    final c = colors;
    final photo = group.photoImageUrl;
    final role = group.roleLabels.take(2).join(' · ');
    final size = math.min(width - 16, 88.0);
    return SizedBox(
      width: width,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => _openLeaderProfile(
          context,
          personId: group.primary.personId,
          name: group.fullName,
          photoUrl: group.photoImageUrl,
          accent: partyColor,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            children: [
              Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.bottomCenter,
                children: [
                  Container(
                    width: size,
                    height: size,
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: group.isCurrent ? partyColor : c.border,
                        width: 2.5,
                      ),
                    ),
                    child: Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: partyColor.withValues(alpha: 0.15),
                      ),
                      clipBehavior: Clip.antiAlias,
                      alignment: Alignment.center,
                      child: photo != null
                          ? CachedNetworkImage(
                              imageUrl: photo,
                              fit: BoxFit.cover,
                              width: size,
                              height: size,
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
                  ),
                  if (group.isCurrent)
                    Positioned(
                      bottom: -8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: c.accent,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: c.bg, width: 2),
                        ),
                        child: Text(
                          tr('Current'),
                          style: GoogleFonts.publicSans(
                            fontSize: 10.5,
                            color: c.onAccent,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                group.fullName,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.publicSans(
                  color: c.ink,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  height: 1.25,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                role,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.publicSans(
                  color: c.inkSoft,
                  fontSize: 12,
                  height: 1.3,
                ),
              ),
            ],
          ),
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
    style: GoogleFonts.lora(
      fontSize: 26,
      fontWeight: FontWeight.w700,
      color: partyColor,
    ),
  );
}

// ─── Coalition (alliance date-range history) ──────────────────────────────────

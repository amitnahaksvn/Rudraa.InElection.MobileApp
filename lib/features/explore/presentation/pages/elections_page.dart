import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/party_colors.dart';
import '../../../../core/widgets/civic_widgets.dart';
import '../../../map/presentation/pages/political_map_page.dart';
import '../../../candidates/presentation/pages/candidates_page.dart';
import '../../../parties/data/repositories/party_repository.dart';
import '../../data/election_repository.dart';
import '../../domain/election.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/widgets/equal_height_row.dart';
import '../../../../core/localization/english_date.dart';
import '../../../../core/localization/names.dart';

/// The colours of the journey through the elections, from the first (blue) to
/// the latest (gold), as on the map's timeline.
const _journey = [
  Color(0xFF3B82F6),
  Color(0xFF8B5CF6),
  Color(0xFFEC4899),
  Color(0xFFF97316),
  Color(0xFFFACC15),
];

Color _journeyAt(double t) {
  final scaled = t.clamp(0.0, 1.0) * (_journey.length - 1);
  final i = scaled.floor().clamp(0, _journey.length - 2);
  return Color.lerp(_journey[i], _journey[i + 1], scaled - i)!;
}

/// Independents are grey; a party without a recorded colour gets a steady
/// one of its own, so no two blocks of seats blur into each other.
Color _partyColor(ElectionPartyResult r) {
  final key = (r.partyCode ?? r.partyName).trim();
  final k = key.toUpperCase();
  if (k == 'IND' || k == 'IND.' || k.startsWith('INDEPENDENT')) {
    return const Color(0xFF9AA0A6);
  }
  return partyBrandColor(r.partyColors, fallback: partyFallbackColor(key));
}

String _logoKey(String? partyCode) => (partyCode ?? '').trim().toUpperCase();

/// A party's logo on white inside a ring of its colour.
class _PartyLogo extends StatelessWidget {
  final String url;
  final Color color;
  final double size;
  const _PartyLogo({
    required this.url,
    required this.color,
    required this.size,
  });

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    padding: EdgeInsets.all(size * 0.14),
    decoration: BoxDecoration(
      color: Colors.white,
      shape: BoxShape.circle,
      border: Border.all(color: color, width: size * 0.08),
    ),
    child: ClipOval(
      child: CachedNetworkImage(
        imageUrl: url,
        fit: BoxFit.contain,
        fadeInDuration: const Duration(milliseconds: 120),
        errorWidget: (ctx, url, err) => const SizedBox.shrink(),
      ),
    ),
  );
}

String _ordinal(int n) {
  final mod100 = n % 100;
  if (mod100 >= 11 && mod100 <= 13) return '${n}th';
  return switch (n % 10) {
    1 => '${n}st',
    2 => '${n}nd',
    3 => '${n}rd',
    _ => '${n}th',
  };
}

class ElectionsPage extends StatefulWidget {
  final ElectionRepository? repository;
  final PartyRepository? partyRepository;
  const ElectionsPage({super.key, this.repository, this.partyRepository});
  @override
  State<ElectionsPage> createState() => _ElectionsPageState();
}

class _ElectionsPageState extends State<ElectionsPage> {
  late Future<List<ElectionRecord>> _future;
  late final _repo = widget.repository ?? ElectionRepository(const ApiClient());
  late final _partyRepo =
      widget.partyRepository ?? PartyRepository(const ApiClient());

  /// Each party's logo, by party code. Until these arrive, and for a party
  /// without one, results show the party's colour alone.
  Map<String, String> _logos = const {};
  String _query = '';

  /// The search box is hidden for now; flip to bring it back.
  static const _showSearch = false;
  @override
  void initState() {
    super.initState();
    _future = _repo.getElections();
    _loadLogos();
  }

  Future<void> _loadLogos() async {
    try {
      final parties = await _partyRepo.getParties();
      if (!mounted) return;
      setState(() {
        _logos = {
          for (final p in parties)
            if (p.logoImageUrl != null && p.logoImageUrl!.isNotEmpty)
              _logoKey(p.partyCode): p.logoImageUrl!,
        };
      });
    } catch (_) {
      // The results read fine without logos.
    }
  }

  void _reload() => setState(() {
    _future = _repo.getElections();
  });
  @override
  Widget build(BuildContext context) {
    final c = civicColors(context);
    return Scaffold(
      backgroundColor: c.page,
      body: SafeArea(
        child: CivicViewport(
          child: Column(
            children: [
              CivicHeader(
                title: tr('India General Elections'),
                subtitle: tr('Your guide to Lok Sabha contests and results.'),
              ),
              if (_showSearch)
                CivicSearch(
                  hint: tr('Search a general election or year'),
                  onChanged: (v) => setState(() => _query = v),
                ),
              Expanded(
                child: FutureBuilder<List<ElectionRecord>>(
                  future: _future,
                  builder: (context, snap) {
                    if (snap.connectionState != ConnectionState.done) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (snap.hasError) {
                      return CivicMessage(
                        title: tr('Elections could not load'),
                        message: tr('Check your connection and try again.'),
                        onRetry: _reload,
                      );
                    }
                    final all = snap.data ?? [];
                    // Every general election, oldest first: its place here
                    // is which Lok Sabha it elected.
                    final general =
                        all.where((e) => e.isGeneralElection).toList()
                          ..sort((a, b) => a.year.compareTo(b.year));
                    final items =
                        general
                            .where(
                              (e) => '${e.name} ${e.stateName ?? ''} ${e.year}'
                                  .toLowerCase()
                                  .contains(_query.trim().toLowerCase()),
                            )
                            .toList()
                          ..sort((a, b) => b.year.compareTo(a.year));
                    if (items.isEmpty) {
                      return CivicMessage(
                        title: tr('No contests found'),
                        message: tr('Try another election name or year.'),
                      );
                    }
                    // Where an election sits on the journey, 0 at the first
                    // and 1 at the latest.
                    double at(ElectionRecord e) => general.length < 2
                        ? 1
                        : general.indexOf(e) / (general.length - 1);
                    return RefreshIndicator(
                      onRefresh: () async {
                        _reload();
                        await _future;
                      },
                      child: ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
                        children: [
                          _Overview(
                            colors: c,
                            count: items.length,
                            marks: [for (final e in items.reversed) at(e)],
                            firstYear: items.last.year,
                            lastYear: items.first.year,
                            onMap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const PoliticalMapPage(),
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          for (var i = 0; i < items.length; i++)
                            _JourneyStop(
                              colors: c,
                              election: items[i],
                              logos: _logos,
                              // The year is named once, above its first
                              // contest.
                              heading:
                                  i == 0 || items[i].year != items[i - 1].year,
                              ordinal: general.indexOf(items[i]) + 1,
                              color: _journeyAt(at(items[i])),
                              next: i + 1 < items.length
                                  ? _journeyAt(at(items[i + 1]))
                                  : null,
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The list at a glance: how many contests, the years they span, each one a
/// bead on a wave, and the way to the map.
class _Overview extends StatelessWidget {
  final AppColorScheme colors;
  final int count;

  /// Each contest's place on the journey, oldest first.
  final List<double> marks;
  final int firstYear;
  final int lastYear;
  final VoidCallback onMap;

  const _Overview({
    required this.colors,
    required this.count,
    required this.marks,
    required this.firstYear,
    required this.lastYear,
    required this.onMap,
  });

  @override
  Widget build(BuildContext context) {
    final c = colors;
    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: c.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          // A soft light from each end of the journey: blue where it began,
          // gold where it has reached.
          for (final (corner, glow) in [
            (const Alignment(-1, 1), _journey.first),
            (const Alignment(1, -1), _journey.last),
          ])
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: corner,
                      radius: 1.2,
                      colors: [
                        glow.withValues(alpha: 0.2),
                        glow.withValues(alpha: 0),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 12,
                  runSpacing: 10,
                  children: [
                    Semantics(
                      label: trf('{n} contests, {years}', {
                        'n': '$count',
                        'years': years,
                      }),
                      excludeSemantics: true,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // The count, in the journey's colours.
                          ShaderMask(
                            blendMode: BlendMode.srcIn,
                            shaderCallback: (bounds) => const LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: _journey,
                            ).createShader(bounds),
                            child: Text(
                              '$count',
                              style:
                                  AppTypography.headline(
                                    Colors.white,
                                    size: 42,
                                  ).copyWith(
                                    fontWeight: FontWeight.w800,
                                    height: 1,
                                  ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                tr('contests'),
                                style: AppTypography.bodyMed(c.ink, size: 15),
                              ),
                              const SizedBox(height: 1),
                              Text(
                                years,
                                style: AppTypography.body(
                                  c.inkSoft,
                                  size: 12.5,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Material(
                      color: c.accent.withValues(alpha: 0.1),
                      shape: StadiumBorder(
                        side: BorderSide(color: c.accent, width: 1.4),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: onMap,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(13, 8, 11, 8),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.map_outlined,
                                size: 17,
                                color: c.accent,
                              ),
                              const SizedBox(width: 7),
                              Flexible(
                                child: Text(
                                  tr('Lok Sabha map'),
                                  style: AppTypography.bodyMed(
                                    c.accent,
                                    size: 13,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                Icons.arrow_forward_rounded,
                                size: 15,
                                color: c.accent,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ExcludeSemantics(
                  child: SizedBox(
                    height: 30,
                    width: double.infinity,
                    child: CustomPaint(
                      painter: _WavePainter(marks: marks, ring: c.surface),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String get years =>
      firstYear == lastYear ? '$firstYear' : '$firstYear – $lastYear';
}

/// One bead per contest on a gentle wave, coloured along the journey.
class _WavePainter extends CustomPainter {
  final List<double> marks;
  final Color ring;
  _WavePainter({required this.marks, required this.ring});

  @override
  void paint(Canvas canvas, Size size) {
    const pad = 8.0;
    final mid = size.height / 2;
    final amp = size.height / 2 - 7;
    Offset at(double t) => Offset(
      pad + t * (size.width - pad * 2),
      mid - math.sin(2 * math.pi * 1.4 * t - math.pi / 2) * amp,
    );
    final path = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 1; i <= 60; i++) {
      final p = at(i / 60);
      path.lineTo(p.dx, p.dy);
    }
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..shader = const LinearGradient(
        colors: _journey,
      ).createShader(Offset.zero & size);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6)
        ..shader = LinearGradient(
          colors: [for (final c in _journey) c.withValues(alpha: 0.45)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(path, line);
    for (final t in marks) {
      final p = at(t);
      canvas.drawCircle(p, 5, Paint()..color = ring);
      canvas.drawCircle(p, 3.6, Paint()..color = _journeyAt(t));
    }
  }

  @override
  bool shouldRepaint(_WavePainter old) =>
      old.ring != ring || old.marks.length != marks.length;
}

/// A contest hung on the journey's line: a glowing bead and the year where a
/// new year begins, and the contest's card beside the line.
class _JourneyStop extends StatelessWidget {
  static const _gutter = 26.0;

  final AppColorScheme colors;
  final ElectionRecord election;
  final Map<String, String> logos;
  final bool heading;
  final int ordinal;
  final Color color;

  /// The colour of the stop below, which the line runs on into; null at the
  /// last stop, where the line fades out.
  final Color? next;

  const _JourneyStop({
    required this.colors,
    required this.election,
    required this.logos,
    required this.heading,
    required this.ordinal,
    required this.color,
    required this.next,
  });

  @override
  Widget build(BuildContext context) {
    final c = colors;
    return Stack(
      children: [
        Positioned(
          left: 10,
          top: heading ? 12 : 0,
          bottom: 0,
          width: 2.5,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(2),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [color, next ?? color.withValues(alpha: 0)],
              ),
            ),
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (heading)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Container(
                      width: 22.5,
                      height: 22.5,
                      decoration: BoxDecoration(
                        color: c.page,
                        shape: BoxShape.circle,
                        border: Border.all(color: color, width: 3.5),
                        boxShadow: [
                          BoxShadow(
                            color: color.withValues(alpha: 0.65),
                            blurRadius: 12,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      '${election.year}',
                      style: AppTypography.headline(c.ink, size: 22),
                    ),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: color.withValues(alpha: 0.55),
                          ),
                        ),
                        child: Text(
                          trf('{nth} Lok Sabha', {
                            'nth': _ordinal(ordinal),
                            'n': '$ordinal',
                          }),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.bodyMed(c.ink, size: 11.5),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.only(left: _gutter),
              child: ElectionResultCard(election: election, logos: logos),
            ),
          ],
        ),
      ],
    );
  }
}

/// A contest as a compact tile: the house beside its name, the leading
/// parties beneath, and the full breakdown a tap away, in a sheet.
class ElectionResultCard extends StatelessWidget {
  final ElectionRecord election;

  /// Party logos by party code, where the page has them.
  final Map<String, String> logos;

  /// The link to a contest's candidates is hidden for now; flip to bring it
  /// back.
  static const _showCandidates = false;
  const ElectionResultCard({
    super.key,
    required this.election,
    this.logos = const {},
  });

  @override
  Widget build(BuildContext context) {
    final e = election, c = civicColors(context);
    final results = [...e.results]
      ..sort((a, b) => b.seatsWon.compareTo(a.seatsWon));
    final seats = results.fold<int>(0, (sum, r) => sum + r.seatsWon);
    final positive = results.where((r) => r.seatsWon > 0).toList();
    // The card takes its glow from the party that won the most seats.
    final lead = positive.isEmpty ? c.accent : _partyColor(positive.first);

    final heading = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  _label(
                    context,
                    e.type == 'LokSabha'
                        ? tr('Lok Sabha')
                        : e.type == 'Assembly'
                        ? tr('Assembly')
                        : e.type,
                    icon: Icons.account_balance_rounded,
                  ),
                  // A finished contest needs no badge; any other status is
                  // shown.
                  if (e.status != 'Completed')
                    _label(context, tr(e.status), icon: Icons.schedule_rounded),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        Text(
          localElectionName(e.name),
          style: AppTypography.headline(c.ink, size: 15.5),
        ),
        const SizedBox(height: 3),
        Text(
          '${e.stateName == null ? tr('India') : localName(e.stateName!)}${e.electionDate == null ? '' : ' • ${englishYearMonthDay().format(e.electionDate!)}'}',
          style: AppTypography.caption(c.inkSoft),
        ),
        if (seats <= 0) ...[
          const SizedBox(height: 6),
          Text(
            results.isEmpty
                ? tr('Party results not yet recorded')
                : tr('No seats in recorded party results'),
            style: AppTypography.body(c.inkSoft, size: 13),
          ),
        ],
      ],
    );

    final candidates = !_showCandidates
        ? null
        : _CardAction(
            colors: c,
            label: trf('View candidates ({n})', {'n': '${e.candidateCount}'}),
            trailing: Icons.arrow_forward_rounded,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) =>
                    CandidatesPage(electionId: e.id, electionName: e.name),
              ),
            ),
          );
    // The map covers general elections; this opens it on this one.
    final map = !e.isGeneralElection
        ? null
        : _CardAction(
            colors: c,
            label: tr('Show on map'),
            trailing: Icons.map_outlined,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => PoliticalMapPage(initialYear: e.year),
              ),
            ),
          );
    final breakdown = results.isEmpty
        ? null
        : _CardAction(
            colors: c,
            label: trf('Party results ({n})', {'n': '${results.length}'}),
            trailing: Icons.bar_chart_rounded,
            onTap: () => showModalBottomSheet(
              context: context,
              backgroundColor: c.surface,
              isScrollControlled: true,
              shape: const RoundedRectangleBorder(
                borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
              ),
              builder: (_) => _PartyResultsSheet(
                election: e,
                results: results,
                seats: seats,
                logos: logos,
              ),
            ),
          );
    final actions = [?breakdown, ?map, ?candidates];

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [lead.withValues(alpha: 0.85), c.border, c.border],
          ),
          boxShadow: [
            BoxShadow(
              color: lead.withValues(alpha: 0.14),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        padding: const EdgeInsets.all(1.3),
        child: Material(
          color: c.surface,
          borderRadius: BorderRadius.circular(18.7),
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
                          lead.withValues(alpha: 0.24),
                          lead.withValues(alpha: 0),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              // The year, huge and faint, behind the card's head.
              Positioned(
                right: -3,
                top: -10,
                child: IgnorePointer(
                  child: ExcludeSemantics(
                    child: Text(
                      '${e.year}',
                      textScaler: TextScaler.noScaling,
                      style: AppTypography.headline(
                        c.ink.withValues(alpha: 0.06),
                        size: 58,
                      ).copyWith(fontWeight: FontWeight.w800, height: 1),
                    ),
                  ),
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        if (seats <= 0) return heading;
                        // The house keeps to the side, smaller on a narrow
                        // card so the name still has room.
                        final house = (constraints.maxWidth * 0.34).clamp(
                          84.0,
                          108.0,
                        );
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                SizedBox(
                                  width: house,
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Semantics(
                                        label: tr(
                                          'Recorded seat distribution. Expand party results for the full breakdown.',
                                        ),
                                        child: _Hemicycle(
                                          colors: c,
                                          seats: seats,
                                          blocks: [
                                            for (final r in positive)
                                              (r.seatsWon, _partyColor(r)),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        tr('seats in recorded results'),
                                        textAlign: TextAlign.center,
                                        style: AppTypography.caption(
                                          c.inkSoft,
                                        ).copyWith(fontSize: 10.5, height: 1.2),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(child: heading),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                for (final r in positive.take(3))
                                  _SeatChip(
                                    colors: c,
                                    color: _partyColor(r),
                                    logo: logos[_logoKey(r.partyCode)],
                                    text:
                                        '${r.partyCode ?? r.partyName} ${r.seatsWon}',
                                  ),
                              ],
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                  if (actions.isNotEmpty) Divider(height: 1, color: c.border),
                  // Two side by side where both fit on a line; otherwise one
                  // above the other, as on a narrow card or at large text
                  // sizes.
                  LayoutBuilder(
                    builder: (context, constraints) {
                      if (actions.length == 2 &&
                          constraints.maxWidth >= 300 &&
                          MediaQuery.textScalerOf(context).scale(1) <= 1.15) {
                        return EqualHeightRow(
                          children: [
                            Expanded(child: actions[0]),
                            VerticalDivider(width: 1, color: c.border),
                            Expanded(child: actions[1]),
                          ],
                        );
                      }
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final (i, action) in actions.indexed) ...[
                            if (i > 0) Divider(height: 1, color: c.border),
                            action,
                          ],
                        ],
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _label(BuildContext context, String text, {required IconData icon}) {
    final c = civicColors(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(7, 3, 9, 3),
      decoration: BoxDecoration(
        color: c.surface2,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: c.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: c.accent),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              text,
              style: AppTypography.bodyMed(c.inkSoft, size: 10.5),
            ),
          ),
        ],
      ),
    );
  }
}

/// One of the two things a card leads to, along its foot.
class _CardAction extends StatelessWidget {
  final AppColorScheme colors;
  final String label;
  final IconData trailing;
  final VoidCallback onTap;
  const _CardAction({
    required this.colors,
    required this.label,
    required this.trailing,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = colors;
    return InkWell(
      onTap: onTap,
      child: Ink(
        color: c.accent.withValues(alpha: 0.07),
        padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: AppTypography.bodyMed(c.ink, size: 11.5),
              ),
            ),
            Icon(trailing, size: 18, color: c.accent),
          ],
        ),
      ),
    );
  }
}

/// Every party's result for one contest, as on the map: logo, name, seats
/// and vote share, over a bar of its share of the seats.
class _PartyResultsSheet extends StatelessWidget {
  final ElectionRecord election;

  /// Largest first.
  final List<ElectionPartyResult> results;
  final int seats;
  final Map<String, String> logos;
  const _PartyResultsSheet({
    required this.election,
    required this.results,
    required this.seats,
    required this.logos,
  });

  @override
  Widget build(BuildContext context) {
    final c = civicColors(context);
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      builder: (_, controller) => ListView(
        controller: controller,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(top: 10, bottom: 16),
              decoration: BoxDecoration(
                color: c.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      localElectionName(election.name),
                      style: AppTypography.headline(c.ink, size: 21),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      trf(
                        'Party results ({n}) · {seats} seats in recorded results',
                        {'n': '${results.length}', 'seats': '$seats'},
                      ),
                      style: AppTypography.body(c.inkSoft, size: 13),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: c.surface2,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${election.year}',
                  style: AppTypography.bodyMed(c.inkSoft, size: 12),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          for (final (i, r) in results.indexed) ...[
            _PartyLine(
              colors: c,
              rank: i + 1,
              result: r,
              logo: logos[_logoKey(r.partyCode)],
              seats: seats,
            ),
            const SizedBox(height: 12),
          ],
          Text(
            tr('Bars show seats won'),
            style: AppTypography.caption(c.inkFaint),
          ),
        ],
      ),
    );
  }
}

/// A party in the full breakdown: its logo, name, seats and vote share on a
/// line, over a bar of its share of the seats.
class _PartyLine extends StatelessWidget {
  final AppColorScheme colors;
  final int rank;
  final ElectionPartyResult result;
  final String? logo;
  final int seats;
  const _PartyLine({
    required this.colors,
    required this.rank,
    required this.result,
    required this.logo,
    required this.seats,
  });

  @override
  Widget build(BuildContext context) {
    final c = colors, r = result;
    final color = _partyColor(r);
    final vote = r.voteSharePercent;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            // The party's logo; its place in the result where it has none.
            ExcludeSemantics(
              child: logo != null
                  ? _PartyLogo(url: logo!, color: color, size: 30)
                  : Container(
                      width: 30,
                      height: 30,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.18),
                        shape: BoxShape.circle,
                        border: Border.all(color: color, width: 1.6),
                      ),
                      child: Text(
                        '$rank',
                        textScaler: TextScaler.noScaling,
                        style: AppTypography.bodyMed(c.ink, size: 11),
                      ),
                    ),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                r.partyName,
                style: AppTypography.bodyMed(c.ink, size: 14),
              ),
            ),
            const SizedBox(width: 10),
            Text(
              r.seatsWon == 1
                  ? tr('1 seat')
                  : trf('{n} seats', {'n': '${r.seatsWon}'}),
              style: AppTypography.body(c.ink, size: 13),
            ),
            if (vote != null) ...[
              const SizedBox(width: 10),
              Text(
                trf('{pct}% vote', {'pct': vote.toStringAsFixed(1)}),
                maxLines: 1,
                softWrap: false,
                style: AppTypography.body(c.inkSoft, size: 12),
              ),
            ],
          ],
        ),
        const SizedBox(height: 7),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: seats <= 0 ? 0 : (r.seatsWon / seats).clamp(0, 1),
            minHeight: 7,
            backgroundColor: c.surface2,
            valueColor: AlwaysStoppedAnimation(color),
          ),
        ),
      ],
    );
  }
}

/// A leading party and its seats, in a pill of the party's colour.
class _SeatChip extends StatelessWidget {
  final AppColorScheme colors;
  final Color color;
  final String? logo;
  final String text;
  const _SeatChip({
    required this.colors,
    required this.color,
    required this.logo,
    required this.text,
  });

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.fromLTRB(logo == null ? 8 : 4, 4, 10, 4),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(999),
      border: Border.all(color: color.withValues(alpha: 0.6)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (logo != null)
          _PartyLogo(url: logo!, color: color, size: 18)
        else
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            text,
            style: AppTypography.bodyMed(colors.ink, size: 11.5),
          ),
        ),
      ],
    ),
  );
}

/// The house as it sits: one dot for every recorded seat, in an arc, each
/// party's seats together and in its colour, with the number of seats at the
/// centre. The dots sweep in from the left when the card appears.
class _Hemicycle extends StatelessWidget {
  final AppColorScheme colors;
  final int seats;

  /// Seats and colour for each party, largest first.
  final List<(int, Color)> blocks;

  const _Hemicycle({
    required this.colors,
    required this.seats,
    required this.blocks,
  });

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = math.min(constraints.maxWidth, 340.0);
      final radius = width / 2;
      return Center(
        child: SizedBox(
          width: width,
          height: radius + 4,
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 900),
            curve: Curves.easeOutCubic,
            builder: (context, shown, child) => CustomPaint(
              painter: _HemicyclePainter(
                seats: seats,
                blocks: blocks,
                shown: shown,
              ),
              child: child,
            ),
            child: Align(
              alignment: Alignment.bottomCenter,
              child: SizedBox(
                width: radius * _HemicyclePainter.inner * 1.3,
                height: radius * _HemicyclePainter.inner * 0.7,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.bottomCenter,
                  child: Text(
                    '$seats',
                    style: AppTypography.headline(
                      colors.ink,
                      size: 30,
                    ).copyWith(height: 1),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _HemicyclePainter extends CustomPainter {
  /// The arc's inner edge, as a share of its radius; the middle is left for
  /// the number of seats.
  static const inner = 0.46;

  final int seats;
  final List<(int, Color)> blocks;

  /// How far the sweep has got, 0 to 1.
  final double shown;

  _HemicyclePainter({
    required this.seats,
    required this.blocks,
    required this.shown,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (seats <= 0) return;
    final rows = seats <= 20
        ? 2
        : seats <= 80
        ? 4
        : seats <= 250
        ? 6
        : 9;
    final outer = size.width / 2;
    final centre = Offset(size.width / 2, size.height - 2);
    final gap = outer * (1 - inner) / rows;
    // Rows from the inside out, each holding seats in proportion to its
    // length, so the dots are evenly spaced throughout.
    final radii = [
      for (var i = 0; i < rows; i++) outer * inner + gap * (i + 0.5),
    ];
    final sum = radii.fold<double>(0, (s, r) => s + r);
    final counts = [for (final r in radii) (seats * r / sum).floor()];
    var left = seats - counts.fold<int>(0, (s, n) => s + n);
    for (var i = rows - 1; left > 0; i = (i - 1 + rows) % rows) {
      counts[i]++;
      left--;
    }
    // Every seat, by how far round the arc it is.
    final dots = <(double, Offset)>[];
    var tightest = gap;
    for (var i = 0; i < rows; i++) {
      final n = counts[i];
      if (n == 0) continue;
      tightest = math.min(tightest, math.pi * radii[i] / n);
      for (var j = 0; j < n; j++) {
        final along = (j + 0.5) / n;
        final angle = math.pi * (1 - along);
        dots.add((
          along,
          centre +
              Offset(math.cos(angle) * radii[i], -math.sin(angle) * radii[i]),
        ));
      }
    }
    dots.sort((a, b) => a.$1.compareTo(b.$1));
    final dot = (tightest * 0.41).clamp(1.2, 6.0);

    var block = 0;
    var used = 0;
    final paint = Paint();
    for (final (along, at) in dots) {
      while (block < blocks.length - 1 && used >= blocks[block].$1) {
        block++;
        used = 0;
      }
      used++;
      if (along > shown) continue;
      paint.color = blocks[block].$2;
      canvas.drawCircle(at, dot, paint);
    }
  }

  @override
  bool shouldRepaint(_HemicyclePainter old) =>
      old.shown != shown || old.seats != seats || old.blocks != blocks;
}

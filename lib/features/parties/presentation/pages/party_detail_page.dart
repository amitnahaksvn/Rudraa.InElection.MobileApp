import 'dart:math' as math;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../data/repositories/party_repository.dart';
import '../../domain/entities/party.dart';
import '../../domain/entities/party_detail.dart';

class PartyDetailPage extends StatefulWidget {
  final Party party;
  const PartyDetailPage({super.key, required this.party});

  @override
  State<PartyDetailPage> createState() => _PartyDetailPageState();
}

class _PartyDetailPageState extends State<PartyDetailPage> {
  final _repo = PartyRepository(ApiClient());
  PartyDetail? _detail;
  bool _following = false;

  @override
  void initState() {
    super.initState();
    _loadDetail();
  }

  Future<void> _loadDetail() async {
    try {
      final d = await _repo.getPartyDetail(widget.party.partyCode);
      if (mounted) setState(() => _detail = d);
    } catch (_) {}
  }

  Color _partyColor() {
    final pos = widget.party.politicalPosition?.toLowerCase() ?? '';
    if (pos.contains('right') && pos.contains('centre')) return const Color(0xFFC8602E);
    if (pos.contains('left') && pos.contains('centre')) return const Color(0xFF2E6BC8);
    if (pos.contains('right')) return AppColors.leanRight;
    if (pos.contains('left')) return AppColors.leanLeft;
    return AppColors.leanCenter;
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColorScheme.light;
    final partyColor = _partyColor();
    final stub = _PartyStub.from(widget.party);
    final detail = _detail;

    return Scaffold(
      backgroundColor: colors.bg,
      body: CustomScrollView(
        slivers: [
          _PartyHeader(
            party: widget.party,
            partyColor: partyColor,
            colors: colors,
            following: _following,
            onFollow: () => setState(() => _following = !_following),
            stub: stub,
            logoImageUrl: detail?.logoImageUrl ?? widget.party.logoImageUrl,
            coverImageUrl: detail?.coverImageUrl ?? widget.party.coverImageUrl,
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 48),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // About
                  if (widget.party.description != null) ...[
                    _SectionLabel('About', colors),
                    const SizedBox(height: 8),
                    Text(
                      widget.party.description!,
                      style: AppTypography.body(colors.inkSoft),
                    ),
                    const SizedBox(height: 22),
                  ],

                  // Parliament seats
                  _SectionLabel('Parliament seats', colors),
                  const SizedBox(height: 10),
                  _SeatsCard(
                    party: widget.party,
                    partyColor: partyColor,
                    colors: colors,
                    stub: stub,
                    stateSeats: detail?.stateSeats,
                    realLokSabhaSeats: detail?.lokSabhaSeatsCurrentCount
                        ?? widget.party.lokSabhaSeatsCurrentCount,
                  ),
                  const SizedBox(height: 22),

                  // Approval rating
                  _SectionLabel('Approval rating', colors),
                  const SizedBox(height: 10),
                  _ApprovalCard(
                    partyColor: partyColor,
                    colors: colors,
                    stub: stub,
                  ),
                  const SizedBox(height: 22),

                  // Policy positions
                  _SectionLabel('Policy positions', colors),
                  const SizedBox(height: 10),
                  ...stub.policies.map((pol) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: _PolicyCard(
                          policy: pol,
                          partyColor: partyColor,
                          colors: colors,
                        ),
                      )),
                  const SizedBox(height: 14),

                  // Key figures — real leaders when available, else stub
                  _SectionLabel('Key figures', colors),
                  const SizedBox(height: 10),
                  if (detail != null && detail.leaders.isNotEmpty)
                    ...detail.leaders.map((leader) => Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: _LeaderCard(leader: leader, partyColor: partyColor, colors: colors),
                        ))
                  else
                    ...stub.figures.map((fig) => Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: _FigureCard(figure: fig, colors: colors),
                        )),
                  const SizedBox(height: 14),

                  // Track record — real election history when available, else stub
                  _SectionLabel('Track record', colors),
                  const SizedBox(height: 10),
                  if (detail != null && detail.electionHistory.isNotEmpty)
                    ...detail.electionHistory
                        .take(6)
                        .map((result) => Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: _ElectionResultCard(result: result, partyColor: partyColor, colors: colors),
                            ))
                  else
                    ...stub.records.map((rec) => Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: _RecordCard(record: rec, colors: colors),
                        )),

                  // Website
                  if (widget.party.officialWebsite != null) ...[
                    const SizedBox(height: 22),
                    _WebsiteRow(url: widget.party.officialWebsite!, colors: colors),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Header Sliver ────────────────────────────────────────────────────────────

class _PartyHeader extends StatelessWidget {
  final Party party;
  final Color partyColor;
  final AppColorScheme colors;
  final bool following;
  final VoidCallback onFollow;
  final _PartyStub stub;
  final String? logoImageUrl;
  final String? coverImageUrl;

  const _PartyHeader({
    required this.party,
    required this.partyColor,
    required this.colors,
    required this.following,
    required this.onFollow,
    required this.stub,
    this.logoImageUrl,
    this.coverImageUrl,
  });

  @override
  Widget build(BuildContext context) {
    final abbr = party.abbreviation ?? party.partyCode.substring(0, 2).toUpperCase();
    final topInset = MediaQuery.of(context).padding.top;
    final bannerHeight = topInset + 72.0;
    final contentTop = topInset + 36.0;

    return SliverToBoxAdapter(
      child: Stack(
        children: [
          // Banner
          Container(
            height: bannerHeight,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  partyColor,
                  colors.surface2,
                ],
              ),
            ),
            child: coverImageUrl != null
                ? CachedNetworkImage(
                    imageUrl: coverImageUrl!,
                    width: double.infinity,
                    height: bannerHeight,
                    fit: BoxFit.cover,
                    errorWidget: (ctx, url, err) => const SizedBox.shrink(),
                  )
                : null,
          ),
          // Back button — positioned below status bar, never overlaps avatar
          Positioned(
            top: topInset + 8,
            left: 8,
            child: GestureDetector(
              onTap: () => Navigator.of(context).pop(),
              child: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: colors.bg.withValues(alpha: 0.8),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.arrow_back_ios_new, size: 14, color: colors.ink),
              ),
            ),
          ),
          // Content below banner
          Padding(
            padding: EdgeInsets.only(top: contentTop),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Avatar / Logo
                  Container(
                    width: 68,
                    height: 68,
                    decoration: BoxDecoration(
                      color: partyColor,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: colors.surface, width: 3),
                    ),
                    clipBehavior: Clip.antiAlias,
                    alignment: Alignment.center,
                    child: logoImageUrl != null
                        ? CachedNetworkImage(
                            imageUrl: logoImageUrl!,
                            fit: BoxFit.cover,
                            errorWidget: (ctx, url, err) => _AbbrText(abbr: abbr, colors: colors),
                          )
                        : _AbbrText(abbr: abbr, colors: colors),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              party.name,
                              style: GoogleFonts.publicSans(
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                                color: colors.ink,
                                letterSpacing: -0.01 * 22,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              [
                                abbr,
                                if (party.foundedDate != null)
                                  'Founded ${party.foundedDate!.year}',
                                if (party.politicalPosition != null)
                                  party.politicalPosition!,
                              ].join(' · '),
                              style: GoogleFonts.robotoMono(
                                fontSize: 12,
                                color: colors.inkSoft,
                              ),
                            ),
                            const SizedBox(height: 6),
                            RichText(
                              text: TextSpan(
                                style: GoogleFonts.robotoMono(
                                  fontSize: 12.5,
                                  color: colors.inkSoft,
                                ),
                                children: [
                                  TextSpan(
                                    text: stub.followers,
                                    style: GoogleFonts.robotoMono(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: colors.ink,
                                    ),
                                  ),
                                  const TextSpan(text: ' followers'),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      GestureDetector(
                        onTap: onFollow,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          height: 36,
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                          decoration: BoxDecoration(
                            color: following ? Colors.transparent : partyColor,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: following ? colors.border : partyColor,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            following ? 'Following' : 'Follow',
                            style: GoogleFonts.publicSans(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: following ? colors.inkSoft : Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Abbreviation fallback text ───────────────────────────────────────────────

class _AbbrText extends StatelessWidget {
  final String abbr;
  final AppColorScheme colors;
  const _AbbrText({required this.abbr, required this.colors});

  @override
  Widget build(BuildContext context) => Text(
        abbr.length > 2 ? abbr.substring(0, 2) : abbr,
        style: GoogleFonts.publicSans(
          fontSize: 22,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
      );
}

// ─── Seats Card ───────────────────────────────────────────────────────────────

class _SeatsCard extends StatelessWidget {
  final Party party;
  final Color partyColor;
  final AppColorScheme colors;
  final _PartyStub stub;
  final List<StateSeat>? stateSeats;
  final int? realLokSabhaSeats;

  const _SeatsCard({
    required this.party,
    required this.partyColor,
    required this.colors,
    required this.stub,
    this.stateSeats,
    this.realLokSabhaSeats,
  });

  @override
  Widget build(BuildContext context) {
    const totalSeats = 543;
    final seats = realLokSabhaSeats ?? stub.seats;
    final pct = seats / totalSeats;
    final hasRealStateData = stateSeats != null && stateSeats!.isNotEmpty;

    // Sort real state seats descending by won count, take top 8
    final lsSeats = hasRealStateData
        ? (stateSeats!
              .where((s) => s.house == 'LokSabha')
              .toList()
            ..sort((a, b) => b.seatsWon.compareTo(a.seatsWon)))
            .take(8)
            .toList()
        : <StateSeat>[];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                '$seats',
                style: GoogleFonts.publicSans(
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  color: partyColor,
                ),
              ),
              const Spacer(),
              Text(
                'of $totalSeats seats',
                style: GoogleFonts.robotoMono(
                  fontSize: 12,
                  color: colors.inkFaint,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: SizedBox(
              height: 10,
              child: LinearProgressIndicator(
                value: pct.clamp(0.0, 1.0),
                backgroundColor: colors.surface2,
                valueColor: AlwaysStoppedAnimation<Color>(partyColor),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'STATE STRONGHOLDS',
            style: AppTypography.monoLabel(colors.inkFaint, size: 11),
          ),
          const SizedBox(height: 10),
          if (hasRealStateData)
            ...lsSeats.map((ss) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 110,
                        child: Text(
                          ss.stateName,
                          style: AppTypography.body(colors.inkSoft, size: 12.5),
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: SizedBox(
                            height: 6,
                            child: LinearProgressIndicator(
                              value: (ss.seatsWon / totalSeats).clamp(0.0, 1.0),
                              backgroundColor: colors.surface2,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                partyColor.withValues(alpha: 0.75),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 20,
                        child: Text(
                          '${ss.seatsWon}',
                          style: GoogleFonts.robotoMono(
                            fontSize: 11.5,
                            color: colors.inkSoft,
                          ),
                          textAlign: TextAlign.right,
                        ),
                      ),
                    ],
                  ),
                ))
          else
            ...stub.stateSeats.map((ss) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 110,
                        child: Text(
                          ss.state,
                          style: AppTypography.body(colors.inkSoft, size: 12.5),
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: SizedBox(
                            height: 6,
                            child: LinearProgressIndicator(
                              value: ss.seats / stub.totalSeats,
                              backgroundColor: colors.surface2,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                partyColor.withValues(alpha: 0.75),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 20,
                        child: Text(
                          '${ss.seats}',
                          style: GoogleFonts.robotoMono(
                            fontSize: 11.5,
                            color: colors.inkSoft,
                          ),
                          textAlign: TextAlign.right,
                        ),
                      ),
                    ],
                  ),
                )),
        ],
      ),
    );
  }
}

// ─── Approval Chart ───────────────────────────────────────────────────────────

class _ApprovalCard extends StatelessWidget {
  final Color partyColor;
  final AppColorScheme colors;
  final _PartyStub stub;

  const _ApprovalCard({
    required this.partyColor,
    required this.colors,
    required this.stub,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                '12-month trend',
                style: AppTypography.body(colors.inkSoft, size: 13),
              ),
              const Spacer(),
              Text(
                stub.approvalCurrent,
                style: GoogleFonts.publicSans(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: colors.verified,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 72,
            child: CustomPaint(
              painter: _SparklinePainter(
                series: stub.approvalSeries,
                lineColor: partyColor,
                fillColor: partyColor.withValues(alpha: 0.1),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text("Jul '24", style: GoogleFonts.robotoMono(fontSize: 10.5, color: colors.inkFaint)),
              Text("Jan '25", style: GoogleFonts.robotoMono(fontSize: 10.5, color: colors.inkFaint)),
              Text("Jun '25", style: GoogleFonts.robotoMono(fontSize: 10.5, color: colors.inkFaint)),
            ],
          ),
        ],
      ),
    );
  }
}

class _SparklinePainter extends CustomPainter {
  final List<double> series;
  final Color lineColor;
  final Color fillColor;

  _SparklinePainter({
    required this.series,
    required this.lineColor,
    required this.fillColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (series.length < 2) return;
    final minV = series.reduce(math.min);
    final maxV = series.reduce(math.max);
    final range = (maxV - minV) == 0 ? 1.0 : maxV - minV;
    final n = series.length;

    List<Offset> pts = List.generate(n, (i) {
      final x = i * size.width / (n - 1);
      final y = size.height - ((series[i] - minV) / range) * size.height * 0.85 - size.height * 0.075;
      return Offset(x, y);
    });

    // Fill
    final fillPath = Path()..moveTo(pts.first.dx, size.height);
    for (final p in pts) { fillPath.lineTo(p.dx, p.dy); }
    fillPath.lineTo(pts.last.dx, size.height);
    fillPath.close();
    canvas.drawPath(fillPath, Paint()..color = fillColor);

    // Line
    final linePaint = Paint()
      ..color = lineColor
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    final linePath = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (int i = 1; i < pts.length; i++) { linePath.lineTo(pts[i].dx, pts[i].dy); }
    canvas.drawPath(linePath, linePaint);
  }

  @override
  bool shouldRepaint(covariant _SparklinePainter old) =>
      old.series != series || old.lineColor != lineColor;
}

// ─── Policy Card ──────────────────────────────────────────────────────────────

class _PolicyCard extends StatelessWidget {
  final _Policy policy;
  final Color partyColor;
  final AppColorScheme colors;

  const _PolicyCard({
    required this.policy,
    required this.partyColor,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: partyColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            alignment: Alignment.center,
            child: Text(
              policy.abbr,
              style: GoogleFonts.robotoMono(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: partyColor,
                letterSpacing: 0.02 * 10,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  policy.area.toUpperCase(),
                  style: GoogleFonts.robotoMono(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: partyColor,
                    letterSpacing: 0.05 * 10.5,
                  ),
                ),
                const SizedBox(height: 4),
                Text(policy.stance, style: AppTypography.body(colors.ink, size: 13)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Figure Card ──────────────────────────────────────────────────────────────

class _FigureCard extends StatelessWidget {
  final _Figure figure;
  final AppColorScheme colors;

  const _FigureCard({required this.figure, required this.colors});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: figure.avatarColor,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Text(
              figure.initials,
              style: GoogleFonts.publicSans(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(figure.name, style: AppTypography.bodyMed(colors.ink, size: 14)),
                Text(
                  figure.role,
                  style: GoogleFonts.robotoMono(fontSize: 11.5, color: colors.inkFaint),
                ),
              ],
            ),
          ),
          SizedBox(
            width: 56,
            height: 30,
            child: CustomPaint(
              painter: _MiniSparklinePainter(
                series: figure.spark,
                color: colors.accent,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniSparklinePainter extends CustomPainter {
  final List<double> series;
  final Color color;
  _MiniSparklinePainter({required this.series, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    if (series.length < 2) return;
    final minV = series.reduce(math.min);
    final maxV = series.reduce(math.max);
    final range = (maxV - minV) == 0 ? 1.0 : maxV - minV;
    final n = series.length;
    final pts = List.generate(n, (i) => Offset(
          i * size.width / (n - 1),
          size.height - ((series[i] - minV) / range) * size.height * 0.8 - size.height * 0.1,
        ));
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (int i = 1; i < pts.length; i++) { path.lineTo(pts[i].dx, pts[i].dy); }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(covariant _MiniSparklinePainter old) => false;
}

// ─── Record Card ──────────────────────────────────────────────────────────────

class _RecordCard extends StatelessWidget {
  final _Record record;
  final AppColorScheme colors;

  const _RecordCard({required this.record, required this.colors});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(record.name, style: AppTypography.bodyMed(colors.ink, size: 14)),
                const SizedBox(height: 2),
                Text(
                  record.date,
                  style: GoogleFonts.robotoMono(fontSize: 11.5, color: colors.inkFaint),
                ),
              ],
            ),
          ),
          Text(
            record.shift,
            style: GoogleFonts.robotoMono(fontSize: 12, color: colors.verified),
          ),
          const SizedBox(width: 8),
          Icon(Icons.chevron_right, size: 16, color: colors.inkFaint),
        ],
      ),
    );
  }
}

// ─── Leader Card (real data) ──────────────────────────────────────────────────

class _LeaderCard extends StatelessWidget {
  final PartyLeader leader;
  final Color partyColor;
  final AppColorScheme colors;

  const _LeaderCard({
    required this.leader,
    required this.partyColor,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: partyColor.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            clipBehavior: Clip.antiAlias,
            alignment: Alignment.center,
            child: leader.photoImageUrl != null
                ? CachedNetworkImage(
                    imageUrl: leader.photoImageUrl!,
                    fit: BoxFit.cover,
                    width: 40,
                    height: 40,
                    errorWidget: (ctx, url, err) => _LeaderInitials(
                      initials: leader.initials,
                      partyColor: partyColor,
                    ),
                  )
                : _LeaderInitials(initials: leader.initials, partyColor: partyColor),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(leader.fullName, style: AppTypography.bodyMed(colors.ink, size: 14)),
                Text(
                  leader.isCurrent
                      ? leader.role
                      : '${leader.role} (${leader.tenure})',
                  style: GoogleFonts.robotoMono(fontSize: 11.5, color: colors.inkFaint),
                ),
              ],
            ),
          ),
          if (leader.isCurrent)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: partyColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                'Current',
                style: GoogleFonts.robotoMono(
                  fontSize: 10,
                  color: partyColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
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
        style: GoogleFonts.publicSans(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: partyColor,
        ),
      );
}

// ─── Election Result Card (real data) ─────────────────────────────────────────

class _ElectionResultCard extends StatelessWidget {
  final ElectionResult result;
  final Color partyColor;
  final AppColorScheme colors;

  const _ElectionResultCard({
    required this.result,
    required this.partyColor,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    final voteStr = result.voteSharePercent != null
        ? '${result.voteSharePercent!.toStringAsFixed(1)}%'
        : null;
    final contestedStr = result.seatsContested != null
        ? '${result.seatsWon}/${result.seatsContested} seats'
        : '${result.seatsWon} seats';

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(result.electionName, style: AppTypography.bodyMed(colors.ink, size: 14)),
                const SizedBox(height: 2),
                Text(
                  '${result.year} · $contestedStr',
                  style: GoogleFonts.robotoMono(fontSize: 11.5, color: colors.inkFaint),
                ),
              ],
            ),
          ),
          if (voteStr != null)
            Text(
              voteStr,
              style: GoogleFonts.robotoMono(fontSize: 12, color: partyColor),
            ),
          const SizedBox(width: 8),
          Icon(Icons.chevron_right, size: 16, color: colors.inkFaint),
        ],
      ),
    );
  }
}

// ─── Website Row ──────────────────────────────────────────────────────────────

class _WebsiteRow extends StatelessWidget {
  final String url;
  final AppColorScheme colors;

  const _WebsiteRow({required this.url, required this.colors});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.accentSoft,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.accent.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          Icon(Icons.language, size: 18, color: colors.accent),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              url,
              style: AppTypography.body(colors.accent, size: 13),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Icon(Icons.open_in_new, size: 14, color: colors.accent),
        ],
      ),
    );
  }
}

// ─── Section label ────────────────────────────────────────────────────────────

class _SectionLabel extends StatelessWidget {
  final String text;
  final AppColorScheme colors;
  const _SectionLabel(this.text, this.colors);

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: AppTypography.monoLabel(colors.inkFaint, size: 11),
    );
  }
}

// ─── Stub data models & generator ────────────────────────────────────────────

class _StateSeats {
  final String state;
  final int seats;
  const _StateSeats(this.state, this.seats);
}

class _Policy {
  final String area;
  final String abbr;
  final String stance;
  const _Policy(this.area, this.abbr, this.stance);
}

class _Figure {
  final String name;
  final String initials;
  final String role;
  final Color avatarColor;
  final List<double> spark;
  const _Figure(this.name, this.initials, this.role, this.avatarColor, this.spark);
}

class _Record {
  final String name;
  final String date;
  final String shift;
  const _Record(this.name, this.date, this.shift);
}

class _PartyStub {
  final int seats;
  final int totalSeats;
  final String approvalCurrent;
  final List<double> approvalSeries;
  final List<_StateSeats> stateSeats;
  final List<_Policy> policies;
  final List<_Figure> figures;
  final List<_Record> records;
  final String followers;

  const _PartyStub({
    required this.seats,
    required this.totalSeats,
    required this.approvalCurrent,
    required this.approvalSeries,
    required this.stateSeats,
    required this.policies,
    required this.figures,
    required this.records,
    required this.followers,
  });

  static _PartyStub from(Party party) {
    // Deterministically vary stubs based on party code hash
    final h = party.partyCode.codeUnits.fold(0, (a, b) => a + b) % 5;
    final seatCounts = [142, 98, 47, 187, 69];
    final approvalPcts = [65, 58, 51, 68, 56];
    final followerCounts = ['1.2M', '980k', '640k', '1.5M', '820k'];

    final seats = seatCounts[h];
    final approval = approvalPcts[h];

    final baseStates = [
      [
        const _StateSeats('Maharashtra', 28),
        const _StateSeats('Gujarat', 21),
        const _StateSeats('Karnataka', 19),
      ],
      [
        const _StateSeats('West Bengal', 22),
        const _StateSeats('Tamil Nadu', 18),
        const _StateSeats('Odisha', 14),
      ],
      [
        const _StateSeats('Kerala', 14),
        const _StateSeats('Jharkhand', 9),
        const _StateSeats('Chhattisgarh', 8),
      ],
      [
        const _StateSeats('Uttar Pradesh', 38),
        const _StateSeats('Bihar', 26),
        const _StateSeats('Madhya Pradesh', 22),
      ],
      [
        const _StateSeats('Haryana', 11),
        const _StateSeats('Himachal Pradesh', 8),
        const _StateSeats('Uttarakhand', 6),
      ],
    ];

    // Build policies from party data
    final stanceBase = party.ideologySummary ??
        'Stable governance, coalition-driven consensus, reform agenda';
    final policies = [
      _Policy('Economy', 'ECO', stanceBase),
      _Policy('Social', 'SOC', _socialStub(party.politicalPosition)),
      _Policy('Foreign', 'FOR', _foreignStub(party.politicalPosition)),
    ];

    // Key figures from currentPresident
    final president = party.currentPresident;
    final figures = <_Figure>[
      if (president != null)
        _Figure(
          president,
          _initials(president),
          'Party President',
          const Color(0xFFC8602E),
          [3.0, 4.0, 5.0, 6.0, 5.0, 7.0, 8.0, 7.0],
        ),
      _Figure(
        'Party Secretary',
        'PS',
        'General Secretary',
        const Color(0xFF2E6BC8),
        [5.0, 4.0, 6.0, 5.0, 7.0, 6.0, 8.0, 7.0],
      ),
    ];

    final records = [
      _Record('Electoral Reform Bill', 'Mar 2025', '+6 net'),
      _Record('State Budget Allocation', 'Nov 2024', '+11 net'),
    ];

    final approvalSeries = List.generate(
      12,
      (i) => (approval - 13 + i * 1.2 + (i % 3) * 0.8).clamp(30.0, 90.0),
    );

    return _PartyStub(
      seats: seats,
      totalSeats: 543,
      approvalCurrent: '$approval%',
      approvalSeries: approvalSeries,
      stateSeats: baseStates[h],
      policies: policies,
      figures: figures,
      records: records,
      followers: followerCounts[h],
    );
  }

  static String _initials(String name) {
    final parts = name.trim().split(' ');
    if (parts.length >= 2) return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    return name.substring(0, math.min(2, name.length)).toUpperCase();
  }

  static String _socialStub(String? pos) {
    final p = pos?.toLowerCase() ?? '';
    if (p.contains('right')) return 'National identity, defence spending, cultural values';
    if (p.contains('left')) return 'Welfare expansion, reservation policy, healthcare access';
    return 'Stability-first governance, centrist on identity issues';
  }

  static String _foreignStub(String? pos) {
    final p = pos?.toLowerCase() ?? '';
    if (p.contains('right')) return 'Strategic autonomy, defence partnerships, hard power';
    if (p.contains('left')) return 'Non-alignment, bilateral diplomacy, South-South cooperation';
    return 'Multi-alignment, regional leadership in South Asia';
  }
}

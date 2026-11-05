import '../../../../core/widgets/source_link.dart';
import '../../../../core/widgets/civic_widgets.dart';
import 'package:flutter/material.dart';
import 'package:in_election/core/theme/script_fonts.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/inr_format.dart';
import '../../../../core/widgets/detail_widgets.dart';
import '../../data/repositories/finance_repository.dart';
import '../../domain/entities/party_finance.dart';
import 'donor_detail_page.dart';

class PartyFinancePage extends StatelessWidget {
  final String partyCode, partyName;
  const PartyFinancePage({
    super.key,
    required this.partyCode,
    required this.partyName,
  });
  @override
  Widget build(BuildContext context) {
    final c = civicColors(context);
    return DetailScaffold(
      title: partyName,
      colors: c,
      accent: c.accent,
      body: PartyFinanceTab(partyCode: partyCode, accent: c.accent),
    );
  }
}

/// The "Finance" tab body for the party detail page: annual financial reports,
/// top donors (each linking to a donor profile), donations and electoral bonds.
/// A [CustomScrollView] so it nests inside the party page's NestedScrollView the
/// same way the other tab bodies do.
class PartyFinanceTab extends StatefulWidget {
  final String partyCode;
  final Color accent;
  const PartyFinanceTab({
    super.key,
    required this.partyCode,
    required this.accent,
  });

  @override
  State<PartyFinanceTab> createState() => _PartyFinanceTabState();
}

class _PartyFinanceTabState extends State<PartyFinanceTab>
    with AutomaticKeepAliveClientMixin {
  final _repo = FinanceRepository(ApiClient());
  late Future<PartyFinance> _future;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _future = _repo.getPartyFinance(widget.partyCode);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final colors = civicColors(context);
    return FutureBuilder<PartyFinance>(
      future: _future,
      builder: (context, snap) {
        final List<Widget> children;
        if (snap.connectionState == ConnectionState.waiting) {
          children = [
            Padding(
              padding: const EdgeInsets.only(top: 60),
              child: Center(
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: widget.accent,
                ),
              ),
            ),
          ];
        } else if (snap.hasError) {
          children = [
            EmptyState(
              icon: Icons.account_balance_outlined,
              message: "Couldn't load finance data",
              sub: 'Please check your connection and try again.',
              colors: colors,
            ),
          ];
        } else {
          children = _content(snap.data!, colors);
        }
        return CustomScrollView(
          key: PageStorageKey('finance-${widget.partyCode}'),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 48),
              sliver: SliverList(delegate: SliverChildListDelegate(children)),
            ),
          ],
        );
      },
    );
  }

  List<Widget> _content(PartyFinance f, AppColorScheme colors) {
    if (f.isEmpty) {
      return [
        EmptyState(
          icon: Icons.savings_outlined,
          message: 'No finance data yet',
          sub:
              'Donations, electoral bonds and audited reports will appear here once ingested.',
          colors: colors,
        ),
      ];
    }
    return [
      StatStrip(
        colors: colors,
        tiles: [
          StatTile(
            value: inrCompact(f.totalDonationsInr),
            label: 'Donations',
            colors: colors,
            valueColor: widget.accent,
          ),
          StatTile(
            value: inrCompact(f.totalBondValueInr),
            label: 'Bonds',
            colors: colors,
          ),
          StatTile(
            value: '${f.reportsCount}',
            label: 'Reports',
            colors: colors,
          ),
        ],
      ),
      const SizedBox(height: 22),

      if (f.financialReports.isNotEmpty) ...[
        SectionHeader('Annual reports', colors),
        for (final r in f.financialReports)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _ReportCard(
              report: r,
              accent: widget.accent,
              colors: colors,
            ),
          ),
        const SizedBox(height: 12),
      ],

      if (f.topDonors.isNotEmpty) ...[
        SectionHeader('Top donors', colors),
        InfoCard(
          colors: colors,
          child: Column(
            children: [
              for (var i = 0; i < f.topDonors.length; i++) ...[
                _TopDonorRow(
                  donor: f.topDonors[i],
                  accent: widget.accent,
                  colors: colors,
                ),
                if (i < f.topDonors.length - 1)
                  Divider(height: 14, color: colors.border),
              ],
            ],
          ),
        ),
        const SizedBox(height: 22),
      ],

      const CivicNote(
        'Donation and bond records may describe the same contribution. Do not add the two totals.',
      ),
      const SizedBox(height: 20),
      if (f.electoralBonds.isNotEmpty) ...[
        SectionHeader(
          'Electoral bonds',
          colors,
          trailing: Pill('${f.bondsCount}', colors.info),
        ),
        Text(
          'Showing ${f.electoralBonds.length} of ${f.bondsCount} records, largest first',
          style: AppTypography.caption(colors.inkSoft),
        ),
        const SizedBox(height: 12),
        for (final b in f.electoralBonds)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _MoneyRow(
              title: b.donorName ?? 'Undisclosed purchaser',
              sub: [
                if (b.encashmentDate != null)
                  'Encashed ${_fmtDate(b.encashmentDate!)}',
                if (b.issuingBranch != null) b.issuingBranch!,
              ].join(' · '),
              amount: b.denominationInr,
              sourceUrl: b.sourceUrl,
              donorId: b.donorId,
              colors: colors,
            ),
          ),
        const SizedBox(height: 22),
      ],

      if (f.donations.isNotEmpty) ...[
        SectionHeader(
          'Donations',
          colors,
          trailing: Pill('${f.donationsCount}', colors.info),
        ),
        Text(
          'Showing ${f.donations.length} of ${f.donationsCount} records, largest first',
          style: AppTypography.caption(colors.inkSoft),
        ),
        const SizedBox(height: 12),
        for (final dn in f.donations)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _MoneyRow(
              title: dn.donorName,
              sub: [
                if (dn.donationDate != null) _fmtDate(dn.donationDate!),
                dn.mode,
              ].where((s) => s.isNotEmpty).join(' · '),
              amount: dn.amountInr,
              sourceUrl: dn.sourceUrl,
              donorId: dn.donorId,
              colors: colors,
            ),
          ),
      ],
    ];
  }
}

class _ReportCard extends StatelessWidget {
  final PartyFinancialReport report;
  final Color accent;
  final AppColorScheme colors;
  const _ReportCard({
    required this.report,
    required this.accent,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) => InfoCard(
    colors: colors,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'FY ${report.financialYear}',
              style: AppTypography.bodyMed(colors.ink, size: 14),
            ),
            const Spacer(),
            if (report.totalIncomeInr != null)
              Text(
                inrCompact(report.totalIncomeInr),
                style: AppTypography.data(accent, size: 13),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (report.totalExpenditureInr != null)
          KeyValueRow(
            label: 'Expenditure',
            value: inrFull(report.totalExpenditureInr),
            colors: colors,
            dense: true,
          ),
        if (report.electoralBondIncomeInr != null)
          KeyValueRow(
            label: 'From bonds',
            value: inrFull(report.electoralBondIncomeInr),
            colors: colors,
            dense: true,
          ),
        if (report.donationsIncomeInr != null)
          KeyValueRow(
            label: 'From donations',
            value: inrFull(report.donationsIncomeInr),
            colors: colors,
            dense: true,
          ),
        if (report.sourceUrl != null)
          SourceLink(source: report.sourceUrl!, label: 'Read financial report'),
      ],
    ),
  );
}

class _TopDonorRow extends StatelessWidget {
  final TopDonor donor;
  final Color accent;
  final AppColorScheme colors;
  const _TopDonorRow({
    required this.donor,
    required this.accent,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    final tappable = donor.donorId != null;
    return GestureDetector(
      onTap: tappable
          ? () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => DonorDetailPage(
                  donorId: donor.donorId!,
                  previewName: donor.donorName,
                ),
              ),
            )
          : null,
      behavior: HitTestBehavior.opaque,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  donor.donorName,
                  style: AppTypography.bodyMed(colors.ink, size: 13.5),
                ),
                if (donor.contributions > 1)
                  Text(
                    '${donor.contributions} contributions',
                    style: GoogleFonts.robotoMono(
                      fontSize: 10.5,
                      color: colors.inkFaint,
                    ),
                  ),
              ],
            ),
          ),
          Text(
            inrCompact(donor.totalInr),
            style: AppTypography.data(accent, size: 12.5),
          ),
          if (tappable)
            Icon(Icons.chevron_right, size: 16, color: colors.inkFaint),
        ],
      ),
    );
  }
}

class _MoneyRow extends StatelessWidget {
  final String title;
  final String sub;
  final String? sourceUrl;
  final double amount;
  final int? donorId;
  final AppColorScheme colors;
  const _MoneyRow({
    required this.title,
    required this.sub,
    this.sourceUrl,
    required this.amount,
    this.donorId,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) => InfoCard(
    colors: colors,
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    onTap: donorId != null
        ? () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) =>
                  DonorDetailPage(donorId: donorId!, previewName: title),
            ),
          )
        : null,
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: AppTypography.bodyMed(colors.ink, size: 13.5)),
              if (sourceUrl != null) SourceLink(source: sourceUrl!),
              if (sub.isNotEmpty)
                Text(
                  sub,
                  style: GoogleFonts.robotoMono(
                    fontSize: 10.5,
                    color: colors.inkFaint,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Text(
          inrFull(amount),
          style: AppTypography.data(colors.ink, size: 12.5),
        ),
        if (donorId != null)
          Icon(Icons.chevron_right, size: 16, color: colors.inkFaint),
      ],
    ),
  );
}

String _fmtDate(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

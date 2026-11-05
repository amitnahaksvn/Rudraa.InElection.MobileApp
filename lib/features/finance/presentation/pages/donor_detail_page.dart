import '../../../../core/widgets/source_link.dart';
import 'party_finance_page.dart';
import '../../../../core/widgets/civic_widgets.dart';
import 'package:flutter/material.dart';
import 'package:in_election/core/theme/script_fonts.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/party_colors.dart';
import '../../../../core/utils/inr_format.dart';
import '../../../../core/widgets/detail_widgets.dart';
import '../../data/repositories/finance_repository.dart';
import '../../domain/entities/donor_detail.dart';

/// A contributor's profile: identity, per-party contribution breakdown, recorded
/// donations and purchased electoral bonds. Reached by tapping a donor on the
/// party finance tab.
class DonorDetailPage extends StatefulWidget {
  final int donorId;
  final String? previewName;

  const DonorDetailPage({super.key, required this.donorId, this.previewName});

  @override
  State<DonorDetailPage> createState() => _DonorDetailPageState();
}

class _DonorDetailPageState extends State<DonorDetailPage> {
  final _repo = FinanceRepository(ApiClient());
  late Future<DonorDetail> _future;

  @override
  void initState() {
    super.initState();
    _future = _repo.getDonor(widget.donorId);
  }

  @override
  Widget build(BuildContext context) {
    final colors = civicColors(context);
    final accent = colors.accent;
    return FutureBuilder<DonorDetail>(
      future: _future,
      builder: (context, snap) {
        final title = snap.data?.name ?? widget.previewName ?? 'Donor';
        Widget body;
        if (snap.connectionState == ConnectionState.waiting) {
          body = Center(
            child: CircularProgressIndicator(strokeWidth: 2, color: accent),
          );
        } else if (snap.hasError) {
          body = CivicMessage(
            title: 'Could not load this contributor',
            message: 'Check your connection and try again.',
            onRetry: () =>
                setState(() => _future = _repo.getDonor(widget.donorId)),
          );
        } else {
          body = _DonorBody(donor: snap.data!, accent: accent, colors: colors);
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

class _DonorBody extends StatelessWidget {
  final DonorDetail donor;
  final Color accent;
  final AppColorScheme colors;
  const _DonorBody({
    required this.donor,
    required this.accent,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    final d = donor;
    final metaParts = <String>[
      d.kind,
      if (d.industrySector != null) d.industrySector!,
      if (d.city != null) d.city!,
      if (d.stateName != null) d.stateName!,
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
              ),
              alignment: Alignment.center,
              child: Icon(_kindIcon(d.kind), size: 26, color: accent),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    d.name,
                    style: AppTypography.headline(colors.ink, size: 20),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    metaParts.join(' · '),
                    style: AppTypography.body(colors.inkSoft, size: 12.5),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        StatStrip(
          colors: colors,
          tiles: [
            StatTile(
              value: inrCompact(d.totalDonationsInr),
              label: 'Donations',
              colors: colors,
              valueColor: accent,
            ),
            StatTile(
              value: inrCompact(d.totalBondValueInr),
              label: 'Bonds',
              colors: colors,
            ),
            StatTile(
              value: '${d.partiesFundedCount}',
              label: 'Parties',
              colors: colors,
            ),
          ],
        ),
        const SizedBox(height: 22),

        const CivicNote(
          'Donation records and electoral bonds can describe the same contribution. These totals are shown separately and should not be added.',
        ),
        const SizedBox(height: 20),
        if (d.partyBreakdown.isNotEmpty) ...[
          SectionHeader('Parties funded', colors),
          InfoCard(
            colors: colors,
            child: Column(
              children: [
                for (var i = 0; i < d.partyBreakdown.length; i++) ...[
                  _PartyBreakdownRow(
                    item: d.partyBreakdown[i],
                    colors: colors,
                    total: d.totalDonationsInr,
                  ),
                  if (i < d.partyBreakdown.length - 1)
                    Divider(height: 14, color: colors.border),
                ],
              ],
            ),
          ),
          const SizedBox(height: 22),
        ],

        if (d.electoralBonds.isNotEmpty) ...[
          SectionHeader(
            'Electoral bonds',
            colors,
            trailing: Pill('${d.bondsCount}', colors.info),
          ),
          Text(
            'Showing ${d.electoralBonds.length} of ${d.bondsCount} records, largest first',
            style: AppTypography.caption(colors.inkSoft),
          ),
          const SizedBox(height: 12),
          for (final b in d.electoralBonds)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _BondRow(
                party: b.partyName ?? 'Unknown party',
                partyColors: b.partyColors,
                partyCode: b.partyCode,
                amount: b.denominationInr,
                sourceUrl: b.sourceUrl,
                date: b.encashmentDate ?? b.purchaseDate,
                colors: colors,
              ),
            ),
          const SizedBox(height: 22),
        ],

        if (d.donations.isNotEmpty) ...[
          SectionHeader(
            'Donations',
            colors,
            trailing: Pill('${d.donationsCount}', colors.info),
          ),
          Text(
            'Showing ${d.donations.length} of ${d.donationsCount} records, largest first',
            style: AppTypography.caption(colors.inkSoft),
          ),
          const SizedBox(height: 12),
          for (final dn in d.donations)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _BondRow(
                party: dn.partyName,
                partyColors: dn.partyColors,
                partyCode: dn.partyCode,
                amount: dn.amountInr,
                sourceUrl: dn.sourceUrl,
                date: dn.donationDate,
                mode: dn.mode,
                colors: colors,
              ),
            ),
        ],

        if (d.partyBreakdown.isEmpty &&
            d.electoralBonds.isEmpty &&
            d.donations.isEmpty)
          EmptyState(
            icon: Icons.receipt_long_outlined,
            message: 'No contributions on record yet',
            colors: colors,
          ),
      ],
    );
  }

  IconData _kindIcon(String kind) {
    switch (kind.toLowerCase()) {
      case 'individual':
        return Icons.person_outline;
      case 'company':
        return Icons.apartment_outlined;
      case 'trust':
        return Icons.account_balance_outlined;
      default:
        return Icons.business_outlined;
    }
  }
}

class _PartyBreakdownRow extends StatelessWidget {
  final DonorPartyBreakdown item;
  final AppColorScheme colors;
  final double total;
  const _PartyBreakdownRow({
    required this.item,
    required this.colors,
    required this.total,
  });
  @override
  Widget build(BuildContext context) {
    final accent = partyBrandColor(item.partyColors, fallback: colors.accent);
    return InkWell(
      onTap: item.partyCode == null
          ? null
          : () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => PartyFinancePage(
                  partyCode: item.partyCode!,
                  partyName: item.partyName,
                ),
              ),
            ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    item.partyName,
                    style: AppTypography.bodyMed(colors.ink, size: 13.5),
                  ),
                ),
                Text(
                  inrCompact(item.totalInr),
                  style: AppTypography.bodyMed(colors.ink, size: 13),
                ),
                const Icon(Icons.chevron_right, size: 18),
              ],
            ),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: total <= 0 ? 0 : (item.totalInr / total).clamp(0, 1),
              color: accent,
              backgroundColor: colors.surface2,
              minHeight: 6,
              borderRadius: BorderRadius.circular(4),
            ),
          ],
        ),
      ),
    );
  }
}

class _BondRow extends StatelessWidget {
  final String party;
  final String? partyColors;
  final String? partyCode;
  final double amount;
  final DateTime? date;
  final String? mode;
  final String? sourceUrl;
  final AppColorScheme colors;
  const _BondRow({
    required this.party,
    this.partyColors,
    this.partyCode,
    required this.amount,
    this.date,
    this.mode,
    this.sourceUrl,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    final accent = partyBrandColor(
      partyColors,
      fallback: partyFallbackColor(partyCode ?? party),
    );
    return InfoCard(
      colors: colors,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 34,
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
                  party,
                  style: AppTypography.bodyMed(colors.ink, size: 13.5),
                ),
                if (sourceUrl != null) SourceLink(source: sourceUrl!),
                Text(
                  [if (date != null) _fmtDate(date!), ?mode].join(' · '),
                  style: GoogleFonts.robotoMono(
                    fontSize: 10.5,
                    color: colors.inkFaint,
                  ),
                ),
              ],
            ),
          ),
          Text(
            inrFull(amount),
            style: AppTypography.data(colors.ink, size: 12.5),
          ),
        ],
      ),
    );
  }
}

String _fmtDate(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/inr_format.dart';
import '../../../../core/widgets/detail_widgets.dart';
import '../../data/repositories/finance_repository.dart';
import '../../domain/entities/donor_summary.dart';
import 'donor_detail_page.dart';

import '../../../../core/widgets/civic_directory.dart';
import '../../../../core/widgets/civic_widgets.dart';

class DonorsPage extends StatelessWidget {
  const DonorsPage({super.key});
  @override
  Widget build(BuildContext context) => CivicDirectory<DonorSummary>(
    title: 'Political funding',
    subtitle: 'Follow the recorded money from contributors to parties.',
    searchHint: 'Search a company, trust or individual',
    emptyMessage: 'Try another contributor name or select all contributors.',
    filters: const {
      'all': 'All contributors',
      'Company': 'Companies',
      'Individual': 'Individuals',
      'Trust': 'Trusts',
      'Firm': 'Firms',
    },
    load: (query, filter, offset, limit) =>
        FinanceRepository(ApiClient()).getDonors(
          search: query,
          kind: filter == 'all' ? null : filter,
          offset: offset,
          limit: limit,
        ),
    introduction: const CivicNote(
      'Ranked by recorded donations. Open a contributor to inspect recipient parties and electoral bonds separately; these records may overlap.',
    ),
    itemBuilder: (context, donor, index) => _DonorListTile(
      donor: donor,
      rank: index + 1,
      colors: civicColors(context),
    ),
  );
}

class _DonorListTile extends StatelessWidget {
  final DonorSummary donor;
  final int rank;
  final AppColorScheme colors;
  const _DonorListTile({
    required this.donor,
    required this.rank,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    final d = donor;
    final accent = colors.accent;
    final sub = d.subtitle;
    return InfoCard(
      colors: colors,
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => DonorDetailPage(donorId: d.id, previewName: d.name),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 26,
            child: Text(
              '$rank',
              textAlign: TextAlign.center,
              style: GoogleFonts.robotoMono(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: colors.inkFaint,
              ),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  d.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodyMed(colors.ink, size: 14),
                ),
                const SizedBox(height: 3),
                Text(
                  [
                    d.kind,
                    if (d.partiesFundedCount > 0)
                      '${d.partiesFundedCount} part${d.partiesFundedCount == 1 ? 'y' : 'ies'} funded',
                    ?sub,
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.robotoMono(
                    fontSize: 10.5,
                    color: colors.inkFaint,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                inrCompact(d.totalDonationsInr),
                style: AppTypography.data(accent, size: 13.5),
              ),
              Text(
                'donations',
                style: AppTypography.monoLabel(colors.inkFaint, size: 9),
              ),
            ],
          ),
          Icon(Icons.chevron_right, size: 16, color: colors.inkFaint),
        ],
      ),
    );
  }
}

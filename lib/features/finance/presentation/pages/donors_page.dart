import 'package:flutter/material.dart';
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
    introduction: const CivicHelp(
      title: 'How funding records are counted',
      text:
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
    return InfoCard(
      colors: colors,
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => DonorDetailPage(donorId: d.id, previewName: d.name),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                decoration: BoxDecoration(
                  color: colors.surface2,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '$rank',
                  style: AppTypography.bodyMed(colors.inkSoft, size: 12),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      d.name,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodyMed(colors.ink, size: 15),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      [d.kind, ?d.subtitle].join(' • '),
                      style: AppTypography.caption(colors.inkSoft),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          Text(
            inrCompact(d.totalDonationsInr),
            style: AppTypography.headline(colors.ink, size: 28),
          ),
          const SizedBox(height: 5),
          Text(
            'Recorded donations',
            style: AppTypography.caption(colors.inkSoft),
          ),
          const SizedBox(height: 18),
          Divider(height: 1, color: colors.border),
          const SizedBox(height: 14),
          Row(
            children: [
              Icon(Icons.account_balance_outlined, color: accent, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${d.partiesFundedCount} recipient part${d.partiesFundedCount == 1 ? 'y' : 'ies'}',
                  style: AppTypography.bodyMed(colors.inkSoft, size: 13),
                ),
              ),
              Icon(Icons.arrow_forward_rounded, color: accent, size: 18),
            ],
          ),
        ],
      ),
    );
  }
}

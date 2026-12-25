import 'package:flutter/material.dart';
import 'package:in_election/core/theme/script_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/civic_widgets.dart';

/// Official Election Commission of India (ECI) voter service links — opened
/// directly on ECI's own portals rather than scraping or duplicating forms.
class OfficialVoterResource {
  final String title;
  final String subtitle;
  final String url;
  final IconData icon;

  const OfficialVoterResource({
    required this.title,
    required this.subtitle,
    required this.url,
    required this.icon,
  });
}

const List<OfficialVoterResource> kOfficialVoterResources = [
  OfficialVoterResource(
    title: 'Check your name on the electoral roll',
    subtitle: 'Search by EPIC number, details, or mobile on ECI Electoral Search',
    url: 'https://electoralsearch.eci.gov.in/',
    icon: Icons.how_to_reg_rounded,
  ),
  OfficialVoterResource(
    title: 'ECI Voter Services Portal (ECINET)',
    subtitle: 'Find your polling station, download e-EPIC, or submit Form 6/8',
    url: 'https://voters.eci.gov.in/',
    icon: Icons.where_to_vote_outlined,
  ),
  OfficialVoterResource(
    title: 'Report violations (cVIGIL)',
    subtitle: 'Report Model Code of Conduct violations directly to the ECI',
    url: 'https://www.eci.gov.in/cVIGIL-Appp',
    icon: Icons.report_outlined,
  ),
  OfficialVoterResource(
    title: 'Accessible voting assistance (Saksham)',
    subtitle: 'ECI portal for Persons with Disabilities (PwD) & home-voting info',
    url: 'https://www.eci.gov.in/saksham-app',
    icon: Icons.accessible_forward_rounded,
  ),
];

/// ECI-approved voter photo identification documents accepted at polling booths
/// (EPIC plus standard ECI alternative photo IDs).
const List<String> kAcceptedVoterIds = [
  'Voter ID Card (EPIC / e-EPIC)',
  'Aadhaar Card',
  'Passport',
  'Driving Licence',
  'PAN Card',
  'Passbook with photograph (Bank / Post Office)',
  'MGNREGA Job Card',
  'Health Insurance Smart Card (Ministry of Labour)',
  'Service Identity Card (Central / State Govt / PSU)',
  'Pension Document with photograph',
];

/// Opens the official Voter Readiness sheet for [stateName].
Future<void> showVoterReadinessSheet(
  BuildContext context, {
  required String stateName,
  String? expectedDate,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  backgroundColor: civicColors(context).surface,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
  ),
  builder: (_) => VoterReadinessSheet(
    stateName: stateName,
    expectedDate: expectedDate,
  ),
);

/// Factual, non-partisan voter checklist & verified ECI links for a state
/// election page.
class VoterReadinessSheet extends StatelessWidget {
  final String stateName;
  final String? expectedDate;

  const VoterReadinessSheet({
    super.key,
    required this.stateName,
    this.expectedDate,
  });

  static const Key sheetKey = ValueKey('voterReadinessSheet');

  Future<void> _openUrl(BuildContext context, String rawUrl) async {
    final uri = Uri.tryParse(rawUrl);
    if (uri == null) return;
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('Could not open the link. Please try again.'))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = civicColors(context);
    return DraggableScrollableSheet(
      key: sheetKey,
      expand: false,
      initialChildSize: 0.72,
      minChildSize: 0.45,
      maxChildSize: 0.92,
      builder: (context, scrollController) => SafeArea(
        top: false,
        child: ListView(
          controller: scrollController,
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          children: [
            Text(
              tr('Voter checklist'),
              style: GoogleFonts.lora(
                color: c.ink,
                fontSize: 22,
                fontWeight: FontWeight.w600,
                height: 1.2,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              expectedDate != null && expectedDate!.trim().isNotEmpty
                  ? '$stateName · $expectedDate'
                  : stateName,
              style: GoogleFonts.inter(
                color: c.inkSoft,
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              tr('Official ECI services'),
              style: GoogleFonts.inter(
                color: c.inkFaint,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
              ),
            ),
            const SizedBox(height: 8),
            for (final item in kOfficialVoterResources) ...[
              _ResourceTile(
                item: item,
                colors: c,
                onTap: () => _openUrl(context, item.url),
              ),
              const SizedBox(height: 8),
            ],
            const SizedBox(height: 12),
            Text(
              tr('Accepted photo IDs at the polling booth'),
              style: GoogleFonts.inter(
                color: c.inkFaint,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: c.surface2,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: c.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < kAcceptedVoterIds.length; i++) ...[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.check_circle_outline_rounded,
                          size: 16,
                          color: c.accent,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            tr(kAcceptedVoterIds[i]),
                            style: GoogleFonts.inter(
                              color: c.ink,
                              fontSize: 13,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (i < kAcceptedVoterIds.length - 1)
                      const SizedBox(height: 6),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              tr(
                'Links open official Election Commission of India (eci.gov.in) portals in your browser. Verify polling dates and booth details on the official electoral roll before voting day.',
              ),
              style: GoogleFonts.inter(
                color: c.inkFaint,
                fontSize: 11.5,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ResourceTile extends StatelessWidget {
  final OfficialVoterResource item;
  final AppColorScheme colors;
  final VoidCallback onTap;

  const _ResourceTile({
    required this.item,
    required this.colors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: colors.surface2,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: colors.border),
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: colors.accentSoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(item.icon, size: 20, color: colors.accent),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tr(item.title),
                      style: GoogleFonts.inter(
                        color: colors.ink,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      tr(item.subtitle),
                      style: GoogleFonts.inter(
                        color: colors.inkSoft,
                        fontSize: 12,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(Icons.open_in_new_rounded, size: 17, color: colors.inkFaint),
            ],
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/civic_widgets.dart';
import '../../../../core/branding/app_brand.dart';

/// A concise overview; individual records retain their source attribution.
class TermsPage extends StatelessWidget {
  const TermsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = civicColors(context);
    return Scaffold(
      backgroundColor: c.page,
      appBar: AppBar(title: const Text('Terms & Data Sources')),
      body: CivicViewport(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 36),
          children: [
            Text(
              'Read with context',
              style: AppTypography.headline(c.ink, size: 26),
            ),
            const SizedBox(height: 12),
            Text(
              '$kAppName brings public election records and news together. It is an independent information service. It is not affiliated with, endorsed by or acting for the Election Commission of India or any government body, and is not an official record or an endorsement of any party or candidate.',
              style: AppTypography.body(c.inkSoft),
            ),
            const SizedBox(height: 28),
            for (final section in const {
              'Using this information':
                  'Records may be incomplete or out of date. Check the credited source for the full record. A pending criminal case is an allegation, not a conviction.',
              'Election and public records':
                  'Sources include the Election Commission of India, nomination affidavits, Parliament and state assembly portals, MyNeta / ADR and PRS Legislative Research. Government information also draws on official releases.',
              'Profiles and photographs':
                  'Biographical information and imagery draw on official party websites, Wikidata and Wikipedia. These are reference sources, not substitutes for election filings.',
              'News and summaries':
                  'Publishers are credited with their reports and retain rights to their reporting. Machine-generated summaries may omit context; use the source controls to read the original coverage.',
            }.entries) ...[
              Text(section.key, style: AppTypography.bodyMed(c.ink, size: 17)),
              const SizedBox(height: 8),
              Text(section.value, style: AppTypography.body(c.inkSoft)),
              const SizedBox(height: 24),
            ],
          ],
        ),
      ),
    );
  }
}

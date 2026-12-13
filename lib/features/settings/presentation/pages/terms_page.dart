import 'package:flutter/material.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/civic_widgets.dart';
import '../../../../core/widgets/source_link.dart';
import '../../../../core/branding/app_brand.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/widgets/app_back_button.dart';

/// Official sources for the government information the app shows. Play's
/// Misleading Claims policy requires a working link to each, so they are
/// listed here as well as in the store description.
final officialSources = {
  'Election Commission of India': 'https://www.eci.gov.in',
  'Election results (ECI)': 'https://results.eci.gov.in',
  'Candidate affidavits (ECI)': 'https://affidavit.eci.gov.in',
  'Lok Sabha': 'https://sansad.in/ls',
  'Rajya Sabha': 'https://sansad.in/rs',
  'National Portal of India': 'https://www.india.gov.in',
};

/// A concise overview; individual records retain their source attribution.
class TermsPage extends StatelessWidget {
  const TermsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = civicColors(context);
    return Scaffold(
      backgroundColor: c.page,
      appBar: AppBar(
        leading: appBarBack(context),
        title: Text(tr('Terms & Data Sources')),
      ),
      body: CivicViewport(
        child: ListView(
          padding: EdgeInsets.fromLTRB(20, 12, 20, 36),
          children: [
            Text(
              tr('Read with context'),
              style: AppTypography.headline(c.ink, size: 26),
            ),
            SizedBox(height: 12),
            Text(
              trf(
                '{app} brings public election records and news together. It is an independent information service and does not represent any government entity. It is not affiliated with, endorsed by or acting for the Election Commission of India or any government body, and is not an official record or an endorsement of any party or candidate.',
                {'app': kAppName},
              ),
              style: AppTypography.body(c.inkSoft),
            ),
            SizedBox(height: 28),
            for (final section in {
              tr('Using this information'): tr(
                'Records may be incomplete or out of date. Check the credited source for the full record. A pending criminal case is an allegation, not a conviction.',
              ),
              tr('Election and public records'): tr(
                'Sources include the Election Commission of India, nomination affidavits, Parliament and state assembly portals, MyNeta / ADR and PRS Legislative Research. Government information also draws on official releases.',
              ),
              tr('Profiles and photographs'): tr(
                'Biographical information and imagery draw on official party websites, Wikidata and Wikipedia. These are reference sources, not substitutes for election filings.',
              ),
              tr('News and summaries'): tr(
                'Publishers are credited with their reports and retain rights to their reporting. Machine-generated summaries may omit context; use the source controls to read the original coverage.',
              ),
            }.entries) ...[
              Text(section.key, style: AppTypography.bodyMed(c.ink, size: 17)),
              const SizedBox(height: 8),
              Text(section.value, style: AppTypography.body(c.inkSoft)),
              const SizedBox(height: 24),
            ],
            Text(
              tr('Official sources'),
              style: AppTypography.bodyMed(c.ink, size: 17),
            ),
            const SizedBox(height: 8),
            Text(
              tr(
                'Election results, affidavits and parliamentary information come from these official sources. Check them for the authoritative record.',
              ),
              style: AppTypography.body(c.inkSoft),
            ),
            const SizedBox(height: 4),
            for (final source in officialSources.entries)
              Align(
                alignment: Alignment.centerLeft,
                child: SourceLink(source: source.value, label: source.key),
              ),
          ],
        ),
      ),
    );
  }
}

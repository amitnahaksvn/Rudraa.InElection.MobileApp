import 'package:flutter/material.dart';
import 'package:in_election/core/theme/script_fonts.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/civic_widgets.dart';
import '../../domain/entities/news_article.dart';
import '../pages/article_web_page.dart';

/// Neutral institutional grouping for comparing how different kinds of
/// publishers cover the same event — strictly factual by outlet type, never
/// partisan labels.
enum SourceKind {
  official,
  national,
  business,
  regional;

  String get label => switch (this) {
    official => tr('Official & public'),
    national => tr('National & wire'),
    business => tr('Business & legal'),
    regional => tr('Regional & other'),
  };
}

/// Classifies a [NewsArticleSource] purely from its publisher host.
SourceKind classifySourceKind(NewsArticleSource source) {
  final host = (source.host ?? '').toLowerCase();
  if (host.endsWith('.gov.in') ||
      host.endsWith('.nic.in') ||
      host == 'sansad.in' ||
      host.endsWith('.sansad.in') ||
      host == 'rbi.org.in' ||
      host == 'ddnews.gov.in' ||
      host == 'newsonair.gov.in') {
    return SourceKind.official;
  }
  const businessHosts = {
    'livemint.com',
    'economictimes.indiatimes.com',
    'business-standard.com',
    'moneycontrol.com',
    'financialexpress.com',
    'thehindubusinessline.com',
    'bloomberg.com',
    'ft.com',
    'barandbench.com',
    'livelaw.in',
    'prsindia.org',
    'cnbctv18.com',
    'bqprime.com',
    'ndtvprofit.com',
  };
  if (businessHosts.any((h) => host == h || host.endsWith('.$h'))) {
    return SourceKind.business;
  }
  const nationalHosts = {
    'thehindu.com',
    'indianexpress.com',
    'hindustantimes.com',
    'timesofindia.indiatimes.com',
    'ndtv.com',
    'indiatoday.in',
    'news18.com',
    'scroll.in',
    'theprint.in',
    'thewire.in',
    'deccanherald.com',
    'telegraphindia.com',
    'firstpost.com',
    'wionews.com',
    'aninews.in',
    'ptinews.com',
    'outlookindia.com',
    'theweek.in',
    'bbc.com',
    'bbc.co.uk',
    'reuters.com',
    'apnews.com',
    'aljazeera.com',
  };
  if (nationalHosts.any((h) => host == h || host.endsWith('.$h'))) {
    return SourceKind.national;
  }
  return SourceKind.regional;
}

/// Counts unique outlets per [SourceKind] for a story's sources.
Map<SourceKind, int> countSourceKinds(Iterable<NewsArticleSource> sources) {
  final counts = <SourceKind, int>{};
  for (final s in sources) {
    final kind = classifySourceKind(s);
    counts[kind] = (counts[kind] ?? 0) + 1;
  }
  return counts;
}

/// Deduplicates sources by outlet name (or host), preserving order and keeping
/// entries that carry their own headline first.
List<NewsArticleSource> distinctSources(Iterable<NewsArticleSource> sources) {
  final seen = <String>{};
  final out = <NewsArticleSource>[];
  for (final s in sources) {
    final key = (s.name.isNotEmpty ? s.name : (s.host ?? s.url))
        .trim()
        .toLowerCase();
    if (key.isEmpty || !seen.add(key)) continue;
    out.add(s);
  }
  return out;
}

/// Opens the "Beyond the headlines" multi-source comparison bottom sheet for
/// [article].
Future<void> showSourceComparisonSheet(
  BuildContext context,
  NewsArticle article,
) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  backgroundColor: civicColors(context).surface,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
  ),
  builder: (_) => SourceComparisonSheet(article: article),
);

/// Displays every outlet's own headline for an event side-by-side along with a
/// factual breakdown of outlet types (official, national/wire, business/legal,
/// regional), letting the reader open any outlet's report directly.
class SourceComparisonSheet extends StatelessWidget {
  final NewsArticle article;

  const SourceComparisonSheet({super.key, required this.article});

  static const Key sheetKey = ValueKey('sourceComparisonSheet');

  void _openSource(BuildContext context, NewsArticleSource source) {
    if (source.url.isEmpty) return;
    final colors = civicColors(context);
    final navigator = Navigator.of(context);
    navigator.pop();
    navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => ArticleWebPage(
          url: source.url,
          source: source.name.isNotEmpty
              ? source.name
              : (source.host ?? tr('Source')),
          colors: colors,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = civicColors(context);
    final sources = distinctSources(article.sources);
    final counts = countSourceKinds(sources);
    return DraggableScrollableSheet(
      key: sheetKey,
      expand: false,
      initialChildSize: 0.7,
      minChildSize: 0.4,
      maxChildSize: 0.92,
      builder: (context, scrollController) => SafeArea(
        top: false,
        child: ListView(
          controller: scrollController,
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          children: [
            Text(
              tr('Compare coverage'),
              style: GoogleFonts.lora(
                color: c.ink,
                fontSize: 22,
                fontWeight: FontWeight.w600,
                height: 1.2,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              trf('How {n} outlets reported this development', {
                'n': '${sources.length}',
              }),
              style: GoogleFonts.inter(
                color: c.inkSoft,
                fontSize: 13.5,
                height: 1.35,
              ),
            ),
            if (counts.isNotEmpty) ...[
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final kind in SourceKind.values)
                    if ((counts[kind] ?? 0) > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: kind == SourceKind.official
                              ? c.accentSoft
                              : c.surface2,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: kind == SourceKind.official
                                ? c.accent.withValues(alpha: 0.45)
                                : c.border,
                          ),
                        ),
                        child: Text(
                          '${kind.label} · ${counts[kind]}',
                          style: GoogleFonts.inter(
                            color: kind == SourceKind.official
                                ? c.accent
                                : c.inkSoft,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            for (final source in sources) ...[
              _SourceHeadlineCard(
                source: source,
                kind: classifySourceKind(source),
                colors: c,
                onTap: () => _openSource(context, source),
              ),
              const SizedBox(height: 10),
            ],
          ],
        ),
      ),
    );
  }
}

class _SourceHeadlineCard extends StatelessWidget {
  final NewsArticleSource source;
  final SourceKind kind;
  final AppColorScheme colors;
  final VoidCallback onTap;

  const _SourceHeadlineCard({
    required this.source,
    required this.kind,
    required this.colors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final headline = source.title.trim();
    return Material(
      color: colors.surface2,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: colors.border),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            source.name.isNotEmpty
                                ? source.name
                                : (source.host ?? tr('Source')),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              color: colors.accent,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '· ${kind.label}',
                          style: GoogleFonts.inter(
                            color: colors.inkFaint,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                    if (headline.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        headline,
                        style: GoogleFonts.inter(
                          color: colors.ink,
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                Icons.chevron_right_rounded,
                color: colors.inkFaint,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

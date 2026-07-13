import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/detail_widgets.dart';
import '../../../reels/presentation/bloc/reel_bloc.dart';
import '../../../reels/presentation/bloc/reel_state.dart';
import '../../domain/entities/news_article.dart';

/// Full read view for a single news article: cover photo, headline, the AI
/// summary, source metadata, and a button out to the original article. Follows
/// the main feed's light/dark theme.
class NewsDetailPage extends StatelessWidget {
  final NewsArticle article;

  /// Near-duplicate / same-story articles folded into this one in the feed.
  final List<NewsArticle> related;

  const NewsDetailPage({
    super.key,
    required this.article,
    this.related = const [],
  });

  Future<void> _openArticle(BuildContext context) async {
    final uri = Uri.tryParse(article.url);
    if (uri == null || article.url.isEmpty) return;
    // Open inside the app (SFSafariViewController on iOS / Custom Tabs on
    // Android) — the Twitter/Inshorts-style in-app reader, not the system
    // browser. Fall back to the external browser if that isn't available.
    var ok = await launchUrl(uri, mode: LaunchMode.inAppBrowserView);
    if (!ok) {
      ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open the article')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ReelBloc, ReelState>(
      buildWhen: (prev, curr) => prev.isDark != curr.isDark,
      builder: (context, state) {
        final colors = state.isDark ? AppColorScheme.dark : AppColorScheme.light;
        final a = article;
        final hasImage = a.imageUrl != null && a.imageUrl!.trim().isNotEmpty;
        final time = newsTimeAgo(a.displayTime);

        return Scaffold(
          backgroundColor: colors.bg,
          body: CustomScrollView(
            slivers: [
              SliverAppBar(
                pinned: true,
                expandedHeight: hasImage ? 280 : 0,
                backgroundColor: colors.bg,
                surfaceTintColor: colors.bg,
                iconTheme: IconThemeData(color: colors.ink),
                leading: IconButton(
                  icon: const Icon(Icons.arrow_back_ios_new, size: 18),
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
                flexibleSpace: hasImage
                    ? FlexibleSpaceBar(
                        background: Stack(
                          fit: StackFit.expand,
                          children: [
                            CachedNetworkImage(
                              imageUrl: a.imageUrl!,
                              fit: BoxFit.cover,
                              memCacheWidth: (MediaQuery.sizeOf(context).width *
                                      MediaQuery.devicePixelRatioOf(context))
                                  .round(),
                              placeholder: (_, _) =>
                                  Container(color: colors.surface2),
                              errorWidget: (_, _, _) =>
                                  Container(color: colors.surface2),
                            ),
                            // Scrim so the back button stays visible on the photo.
                            Align(
                              alignment: Alignment.topCenter,
                              child: Container(
                                height: 120,
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Colors.black.withValues(alpha: 0.35),
                                      Colors.transparent,
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      )
                    : null,
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 40),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            a.source,
                            style: GoogleFonts.robotoMono(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: colors.accent,
                            ),
                          ),
                          if (time.isNotEmpty)
                            Text(
                              '  ·  $time',
                              style: GoogleFonts.robotoMono(
                                fontSize: 12,
                                color: colors.inkFaint,
                              ),
                            ),
                          const Spacer(),
                          if (a.isAiProcessed)
                            Icon(Icons.auto_awesome, size: 15, color: colors.ai),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        a.title,
                        style: AppTypography.headline(colors.ink, size: 24)
                            .copyWith(height: 1.25),
                      ),
                      if (a.summary.trim().isNotEmpty) ...[
                        const SizedBox(height: 16),
                        Text(
                          a.summary,
                          style: AppTypography.body(colors.inkSoft, size: 15.5)
                              .copyWith(height: 1.55),
                        ),
                      ],
                      const SizedBox(height: 18),
                      Wrap(
                        spacing: 7,
                        runSpacing: 7,
                        children: [
                          Pill(a.category, colors.accent),
                          if (a.country != null && a.country!.isNotEmpty)
                            Pill(a.country!, colors.inkSoft, icon: Icons.public),
                          if (a.language != null && a.language!.isNotEmpty)
                            Pill(a.language!.toUpperCase(), colors.inkSoft),
                          for (final tag in a.tags.take(4))
                            Pill('#$tag', colors.inkFaint),
                        ],
                      ),
                      const SizedBox(height: 24),
                      _ReadButton(
                        colors: colors,
                        onTap: () => _openArticle(context),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Opens the original article at ${_host(a.url)}',
                        style: AppTypography.caption(colors.inkFaint),
                      ),
                      if (related.isNotEmpty) ...[
                        const SizedBox(height: 30),
                        Text(
                          'RELATED COVERAGE · ${related.length}',
                          style: AppTypography.monoLabel(colors.inkFaint,
                              size: 10.5),
                        ),
                        const SizedBox(height: 12),
                        for (final r in related) ...[
                          _RelatedRow(article: r, colors: colors),
                          const SizedBox(height: 10),
                        ],
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  String _host(String url) {
    final uri = Uri.tryParse(url);
    return uri?.host.replaceFirst('www.', '') ?? 'the source';
  }
}

/// A compact related-article row: thumbnail, headline, source · time. Tapping
/// opens that article's own detail view.
class _RelatedRow extends StatelessWidget {
  final NewsArticle article;
  final AppColorScheme colors;

  const _RelatedRow({required this.article, required this.colors});

  @override
  Widget build(BuildContext context) {
    final a = article;
    final hasImage = a.imageUrl != null && a.imageUrl!.trim().isNotEmpty;
    final time = newsTimeAgo(a.displayTime);
    final meta = [a.source, if (time.isNotEmpty) time].join(' · ');

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => NewsDetailPage(article: a)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(
              width: 68,
              height: 68,
              child: hasImage
                  ? CachedNetworkImage(
                      imageUrl: a.imageUrl!,
                      fit: BoxFit.cover,
                      memCacheWidth: 200,
                      placeholder: (_, _) => Container(color: colors.surface2),
                      errorWidget: (_, _, _) => Container(
                        color: colors.surface2,
                        child: Icon(Icons.article_outlined,
                            size: 20, color: colors.inkFaint),
                      ),
                    )
                  : Container(
                      color: colors.surface2,
                      child: Icon(Icons.article_outlined,
                          size: 20, color: colors.inkFaint),
                    ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  a.title,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodyMed(colors.ink, size: 13.5)
                      .copyWith(height: 1.3),
                ),
                const SizedBox(height: 4),
                Text(
                  meta,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.robotoMono(
                      fontSize: 10.5, color: colors.inkFaint),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ReadButton extends StatelessWidget {
  final AppColorScheme colors;
  final VoidCallback onTap;

  const _ReadButton({required this.colors, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        width: double.infinity,
        height: 52,
        decoration: BoxDecoration(
          color: colors.accent,
          borderRadius: BorderRadius.circular(14),
        ),
        alignment: Alignment.center,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Read full article',
              style: GoogleFonts.publicSans(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: colors.onAccent,
              ),
            ),
            const SizedBox(width: 8),
            Icon(Icons.open_in_new, size: 18, color: colors.onAccent),
          ],
        ),
      ),
    );
  }
}

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/detail_widgets.dart';
import '../../../reels/presentation/bloc/reel_bloc.dart';
import '../../../reels/presentation/bloc/reel_state.dart';
import '../../domain/entities/news_article.dart';
import '../article_actions.dart';
import '../widgets/story_timeline_sheet.dart';
import 'article_web_page.dart';

/// Full read view for a single news article: cover photo, headline, the AI
/// summary and source metadata. Follows the main feed's light/dark theme.
///
/// Offers the publisher link, sharing, and the incident timeline alongside
/// the complete summary.
class NewsDetailPage extends StatelessWidget {
  final NewsArticle article;

  /// Near-duplicate / same-story articles folded into this one in the feed.
  final List<NewsArticle> related;

  const NewsDetailPage({
    super.key,
    required this.article,
    this.related = const [],
  });

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ReelBloc, ReelState>(
      builder: (context, state) {
        final colors = state.isDark
            ? AppColorScheme.dark
            : AppColorScheme.light;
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
                actions: [
                  Builder(
                    builder: (buttonContext) => IconButton(
                      tooltip: 'Share article',
                      icon: const Icon(Icons.ios_share),
                      onPressed: () => shareArticle(buttonContext, a),
                    ),
                  ),
                ],
                flexibleSpace: hasImage
                    ? FlexibleSpaceBar(
                        background: Stack(
                          fit: StackFit.expand,
                          children: [
                            CachedNetworkImage(
                              imageUrl: a.imageUrl!,
                              fit: BoxFit.cover,
                              memCacheWidth:
                                  (MediaQuery.sizeOf(context).width *
                                          MediaQuery.devicePixelRatioOf(
                                            context,
                                          ))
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
                            Icon(
                              Icons.auto_awesome,
                              size: 15,
                              color: colors.ai,
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        a.title,
                        style: AppTypography.headline(
                          colors.ink,
                          size: 24,
                        ).copyWith(height: 1.25),
                      ),
                      if (a.summary.trim().isNotEmpty) ...[
                        const SizedBox(height: 16),
                        Text(
                          a.summary,
                          style: AppTypography.body(
                            colors.inkSoft,
                            size: 15.5,
                          ).copyWith(height: 1.55),
                        ),
                      ],
                      const SizedBox(height: 18),
                      Wrap(
                        spacing: 7,
                        runSpacing: 7,
                        children: [
                          Pill(a.category, colors.accent),
                          if (a.country != null && a.country!.isNotEmpty)
                            Pill(
                              a.country!,
                              colors.inkSoft,
                              icon: Icons.public,
                            ),
                          if (a.language != null && a.language!.isNotEmpty)
                            Pill(a.language!.toUpperCase(), colors.inkSoft),
                          for (final tag in a.tags.take(4))
                            Pill('#$tag', colors.inkFaint),
                        ],
                      ),
                      const SizedBox(height: 24),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          FilledButton.icon(
                            onPressed: () => openArticleUrl(
                              context,
                              url: a.url,
                              source: a.source,
                              colors: colors,
                            ),
                            icon: const Icon(Icons.open_in_new, size: 18),
                            label: const Text('Read at source'),
                          ),
                          IconButton(
                            tooltip: state.isLiked(a.id) ? 'Unlike' : 'Like',
                            icon: Icon(
                              state.isLiked(a.id)
                                  ? Icons.favorite
                                  : Icons.favorite_border,
                            ),
                            onPressed: () =>
                                interactWithArticle(context, a, save: false),
                          ),
                          IconButton(
                            tooltip: state.isSaved(a.id) ? 'Unsave' : 'Save',
                            icon: Icon(
                              state.isSaved(a.id)
                                  ? Icons.bookmark
                                  : Icons.bookmark_border,
                            ),
                            onPressed: () =>
                                interactWithArticle(context, a, save: true),
                          ),
                        ],
                      ),
                      if (a.incidentId != null)
                        TextButton.icon(
                          onPressed: () => showStoryTimeline(context, a),
                          icon: const Icon(Icons.timeline),
                          label: const Text('Story so far'),
                        ),
                      const SizedBox(height: 16),
                      _SourceNote(source: a.source, colors: colors),
                      if (related.isNotEmpty) ...[
                        const SizedBox(height: 30),
                        Text(
                          'RELATED COVERAGE · ${related.length}',
                          style: AppTypography.monoLabel(
                            colors.inkFaint,
                            size: 10.5,
                          ),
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
      onTap: () => Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (_) => NewsDetailPage(article: a))),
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
                        child: Icon(
                          Icons.article_outlined,
                          size: 20,
                          color: colors.inkFaint,
                        ),
                      ),
                    )
                  : Container(
                      color: colors.surface2,
                      child: Icon(
                        Icons.article_outlined,
                        size: 20,
                        color: colors.inkFaint,
                      ),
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
                  style: AppTypography.bodyMed(
                    colors.ink,
                    size: 13.5,
                  ).copyWith(height: 1.3),
                ),
                const SizedBox(height: 4),
                Text(
                  meta,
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
        ],
      ),
    );
  }
}

/// Credits the publisher without offering a way out of the app. The full
/// register of outlets and datasets lives on the Terms & Data Sources screen.
class _SourceNote extends StatelessWidget {
  final String source;
  final AppColorScheme colors;

  const _SourceNote({required this.source, required this.colors});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surface2,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, size: 16, color: colors.inkFaint),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Summarised from reporting by $source. Settings › Terms & data '
              'sources lists every outlet this feed aggregates.',
              style: AppTypography.caption(
                colors.inkFaint,
              ).copyWith(height: 1.45),
            ),
          ),
        ],
      ),
    );
  }
}

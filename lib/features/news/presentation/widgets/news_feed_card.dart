import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/full_screen_image_viewer.dart';
import '../../domain/entities/news_article.dart';
import '../pages/article_web_page.dart';
import 'article_parts.dart';
import '../article_actions.dart';

/// An article as a card in a scrolling list.
///
/// The main feed shows one article per screen ([NewsArticleView]); this is the
/// list form, used by the Saved and Liked screens where the point is to scan
/// several at once.
///
/// Tap targets are split the same way in both: the photo opens the full-screen
/// viewer, the headline and summary open the publisher's page.
class NewsFeedCard extends StatelessWidget {
  final NewsArticle article;
  final AppColorScheme colors;
  final bool isLiked;
  final bool isSaved;
  final VoidCallback onLike;
  final VoidCallback onSave;

  /// Summary word budget. Long enough to be a real read, short enough that cards
  /// stay comparable in height as you scroll.

  /// Total horizontal margin the list applies around each card, subtracted when
  /// working out the photo's decode width.
  static const double listHorizontalInset = 28;

  const NewsFeedCard({
    super.key,
    required this.article,
    required this.colors,
    required this.isLiked,
    required this.isSaved,
    required this.onLike,
    required this.onSave,
  });

  @override
  Widget build(BuildContext context) {
    final a = article;
    final hasImage = a.imageUrl != null && a.imageUrl!.trim().isNotEmpty;
    final summary = articleDisplaySummary(a);

    void openArticle() =>
        openArticleUrl(context, url: a.url, source: a.source, colors: colors);

    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.border),
      ),
      // So the photo's corners follow the card's radius.
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (hasImage)
            ArticleCoverPhoto(
              // The small thumbnail for the card; the full picture is only fetched on tap, below.
              imageUrl: a.cardImageUrl!,
              previewUrl: a.thumbnailUrl,
              colors: colors,
              displayWidth:
                  MediaQuery.sizeOf(context).width - listHorizontalInset,
              onTap: () => showFullScreenImage(
                context,
                a.imageUrl!,
                previewUrl: a.thumbnailUrl,
                caption: a.title,
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ArticleEyebrow(article: a, colors: colors),
                const SizedBox(height: 10),
                GestureDetector(
                  onTap: openArticle,
                  behavior: HitTestBehavior.opaque,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        a.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.headline(
                          colors.ink,
                          size: 17.5,
                        ).copyWith(height: 1.28),
                      ),
                      if (summary.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        // Full ink + medium weight, not the soft/regular body tone - see
                        // NewsArticleView's matching treatment for why.
                        Text(
                          summary,
                          style: AppTypography.bodyMed(
                            colors.ink,
                            size: 14.5,
                          ).copyWith(height: 1.52, fontWeight: FontWeight.w500),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                ArticleActionRow(
                  colors: colors,
                  isLiked: isLiked,
                  isSaved: isSaved,
                  onLike: onLike,
                  onSave: onSave,
                  onShare: () => shareArticle(context, a),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

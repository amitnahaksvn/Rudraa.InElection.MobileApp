import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/full_screen_image_viewer.dart';
import '../../domain/entities/news_article.dart';
import '../pages/article_web_page.dart';
import 'article_parts.dart';

/// One article filling one screen of the feed's vertical pager.
///
/// Deliberately *not* the old full-bleed treatment where the headline sat on top
/// of the photo. The photo keeps a 16:9 band at the top and all text sits below
/// it on flat background colour — that's what keeps the category chip and meta
/// row legible regardless of the image, and stops the photo being magnified to
/// fill a portrait frame.
///
/// The whole article fits the screen without scrolling: an inner scroll view
/// would fight the pager for the same vertical drag. Instead the summary takes
/// whatever height is left and clips to the last line that fits, and the
/// headline tap opens the publisher's full text.
class NewsArticleView extends StatelessWidget {
  final NewsArticle article;
  final AppColorScheme colors;
  final bool isLiked;
  final bool isSaved;
  final VoidCallback onLike;
  final VoidCallback onSave;

  /// Word budget for the summary. The display is additionally bounded by the
  /// space actually available, so on a small screen it clips sooner than this.

  const NewsArticleView({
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (hasImage)
          ArticleCoverPhoto(
            imageUrl: a.imageUrl!,
            previewUrl: a.thumbnailUrl,
            colors: colors,
            displayWidth: MediaQuery.sizeOf(context).width,
            onTap: () => showFullScreenImage(
              context,
              a.imageUrl!,
              previewUrl: a.thumbnailUrl,
              caption: a.title,
            ),
          ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ArticleEyebrow(article: a, colors: colors),
                const SizedBox(height: 12),

                // Headline and summary are one tap target: both open the
                // publisher's page, so treating them as one region avoids a dead
                // gap between them that swallows taps.
                Expanded(
                  child: GestureDetector(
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
                            size: 20,
                          ).copyWith(height: 1.26),
                        ),
                        if (summary.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Expanded(
                            child: _FittedSummary(
                              text: summary,
                              colors: colors,
                            ),
                          ),
                        ] else
                          const Spacer(),
                      ],
                    ),
                  ),
                ),
                ArticleActionRow(
                  colors: colors,
                  isLiked: isLiked,
                  isSaved: isSaved,
                  onLike: onLike,
                  onSave: onSave,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// The summary, clipped to however many whole lines fit the space left over.
///
/// A fixed `maxLines` can't work here: the room left after the photo, headline
/// and action row depends on the device. Computing the line count from the actual
/// constraints means the text always ends with a proper ellipsis on a line
/// boundary instead of being cut off mid-glyph or overflowing the page.
class _FittedSummary extends StatelessWidget {
  final String text;
  final AppColorScheme colors;

  const _FittedSummary({required this.text, required this.colors});

  static const double _fontSize = 15;
  static const double _lineHeight = 1.5;

  @override
  Widget build(BuildContext context) {
    // Full ink, not the soft/muted body tone, and bodyMed's weight rather than plain body: this
    // is the hook that makes someone stop on the story, not a footnote - it needs to read as a
    // deliberate second line under the headline, not a grey afterthought (confirmed live: at the
    // old inkSoft/w400 treatment it disappeared next to the headline instead of selling the story).
    final style = AppTypography.bodyMed(
      colors.ink,
      size: _fontSize,
    ).copyWith(height: _lineHeight, fontWeight: FontWeight.w500);

    return LayoutBuilder(
      builder: (context, constraints) {
        final linePx = _fontSize * _lineHeight;
        final fits = constraints.maxHeight.isFinite
            ? (constraints.maxHeight / linePx).floor()
            : 6;
        return Text(
          text,
          maxLines: fits.clamp(1, 40),
          overflow: TextOverflow.ellipsis,
          style: style,
        );
      },
    );
  }
}

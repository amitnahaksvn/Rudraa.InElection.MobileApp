import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/full_screen_image_viewer.dart';
import '../../domain/entities/news_article.dart';
import '../pages/article_web_page.dart';

/// One story in the news feed.
///
/// A discrete card on the page background rather than a full-bleed photo behind
/// text. Two reasons: every label sits on flat surface colour so chips and icons
/// can't wash out against an unpredictable photo, and the cover photo gets a
/// fixed 16:9 box that matches the aspect ratio news images actually arrive in,
/// so it's never upscaled to fill a tall frame.
///
/// Tap targets are deliberately split: the photo opens the full-screen viewer,
/// the headline and summary open the publisher's page.
class NewsFeedCard extends StatelessWidget {
  final NewsArticle article;
  final AppColorScheme colors;
  final bool isLiked;
  final bool isSaved;
  final VoidCallback onLike;
  final VoidCallback onSave;

  /// Summary word budget. Long enough to be a real read, short enough that
  /// cards stay comparable in height as you scroll.
  static const int summaryWordLimit = 100;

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
    final summary = clipToWords(a.summary, summaryWordLimit);

    void openArticle() => openArticleUrl(
          context,
          url: a.url,
          source: a.source,
          colors: colors,
        );

    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.border),
      ),
      // clipBehavior so the photo's corners follow the card's radius.
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (hasImage)
            _CoverPhoto(
              imageUrl: a.imageUrl!,
              colors: colors,
              onTap: () => showFullScreenImage(
                context,
                a.imageUrl!,
                caption: a.title,
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Eyebrow(article: a, colors: colors),
                const SizedBox(height: 10),

                // Headline and summary share one tap target — both open the
                // publisher's page, so treating them as one region avoids a
                // dead gap between them that swallows taps.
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
                        style: AppTypography.headline(colors.ink, size: 17.5)
                            .copyWith(height: 1.28),
                      ),
                      if (summary.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          summary,
                          style: AppTypography.body(colors.inkSoft, size: 14.5)
                              .copyWith(height: 1.52),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                _ActionRow(
                  colors: colors,
                  isLiked: isLiked,
                  isSaved: isSaved,
                  onLike: onLike,
                  onSave: onSave,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The cover photo, in a 16:9 box.
///
/// News images are overwhelmingly landscape, so a 16:9 frame displays them at
/// roughly their native shape — `BoxFit.cover` then crops a few pixels instead
/// of magnifying the image to fill a portrait frame, which is what made feed
/// photos look soft next to the same photo on the detail page.
class _CoverPhoto extends StatelessWidget {
  final String imageUrl;
  final AppColorScheme colors;
  final VoidCallback onTap;

  const _CoverPhoto({
    required this.imageUrl,
    required this.colors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    // Decode to the card's real pixel width — wide enough to stay crisp,
    // bounded so a list of full-width photos doesn't pile up in memory.
    final cardWidth = MediaQuery.sizeOf(context).width - 28;
    final decodeWidth =
        (cardWidth * MediaQuery.devicePixelRatioOf(context)).round();

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: Stack(
          fit: StackFit.expand,
          children: [
            CachedNetworkImage(
              imageUrl: imageUrl,
              fit: BoxFit.cover,
              memCacheWidth: decodeWidth,
              fadeInDuration: const Duration(milliseconds: 200),
              placeholder: (_, _) => Container(color: colors.surface2),
              errorWidget: (_, _, _) => Container(
                color: colors.surface2,
                child: Icon(Icons.image_not_supported_outlined,
                    size: 22, color: colors.inkFaint),
              ),
            ),
            // Hints that the photo itself is tappable.
            Positioned(
              right: 8,
              bottom: 8,
              child: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.42),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.zoom_out_map,
                    size: 13, color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Category chip + source · time. On flat surface colour, so unlike the old
/// over-photo placement the contrast is fixed rather than depending on whatever
/// happened to be in the image behind it.
class _Eyebrow extends StatelessWidget {
  final NewsArticle article;
  final AppColorScheme colors;

  const _Eyebrow({required this.article, required this.colors});

  @override
  Widget build(BuildContext context) {
    final time = newsTimeAgo(article.displayTime);
    final meta = [article.source, if (time.isNotEmpty) time].join(' · ');

    return Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          decoration: BoxDecoration(
            color: colors.accentSoft,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            article.category.toUpperCase(),
            style: AppTypography.monoLabel(colors.accent, size: 9.5),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            softWrap: false,
          ),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Text(
            meta,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.mono(colors.inkFaint, size: 10.5),
          ),
        ),
        if (article.isAiProcessed)
          Padding(
            padding: const EdgeInsets.only(left: 6),
            child: Icon(Icons.auto_awesome, size: 13, color: colors.ai),
          ),
      ],
    );
  }
}

class _ActionRow extends StatelessWidget {
  final AppColorScheme colors;
  final bool isLiked;
  final bool isSaved;
  final VoidCallback onLike;
  final VoidCallback onSave;

  const _ActionRow({
    required this.colors,
    required this.isLiked,
    required this.isSaved,
    required this.onLike,
    required this.onSave,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _ActionButton(
          icon: isLiked ? Icons.favorite : Icons.favorite_border,
          label: 'Like',
          active: isLiked,
          activeColor: colors.falseColor,
          colors: colors,
          onTap: onLike,
        ),
        const SizedBox(width: 4),
        _ActionButton(
          icon: isSaved ? Icons.bookmark : Icons.bookmark_border,
          label: isSaved ? 'Saved' : 'Save',
          active: isSaved,
          activeColor: colors.accent,
          colors: colors,
          onTap: onSave,
        ),
      ],
    );
  }
}

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final Color activeColor;
  final AppColorScheme colors;
  final VoidCallback onTap;

  const _ActionButton({
    required this.icon,
    required this.label,
    required this.active,
    required this.activeColor,
    required this.colors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = active ? activeColor : colors.inkFaint;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        // Generous padding so the hit target clears the 44pt minimum even
        // though the icon and label are small.
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        child: Row(
          children: [
            Icon(icon, size: 19, color: color),
            const SizedBox(width: 6),
            Text(label, style: AppTypography.bodyMed(color, size: 12.5)),
          ],
        ),
      ),
    );
  }
}

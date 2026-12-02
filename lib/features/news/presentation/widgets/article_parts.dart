import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/loading_photo.dart';
import '../../domain/entities/news_article.dart';
import '../../../../core/localization/app_localizations.dart';

/// Pieces shared by the two ways an article is presented: one-per-screen in the
/// main feed ([NewsArticleView]) and as a card in a list (the Saved/Liked
/// screens use [NewsFeedCard]). Kept here so the eyebrow, cover photo and action
/// row can't drift apart between the two.

/// An article's cover photo in a 16:9 box.
///
/// News images are overwhelmingly landscape, so a 16:9 frame shows them at
/// roughly their native shape: `BoxFit.cover` crops a few pixels instead of
/// magnifying the photo to fill a portrait frame. That magnification is what
/// made feed photos look soft next to the same photo elsewhere in the app.
class ArticleCoverPhoto extends StatelessWidget {
  final String imageUrl;

  /// The small copy of the photograph, shown blurred until [imageUrl] arrives.
  final String? previewUrl;
  final AppColorScheme colors;
  final VoidCallback onTap;

  /// Width the photo will occupy, in logical pixels — used to bound the decode
  /// size so a feed of full-width photos doesn't pile up in memory.
  final double displayWidth;

  const ArticleCoverPhoto({
    super.key,
    required this.imageUrl,
    this.previewUrl,
    required this.colors,
    required this.onTap,
    required this.displayWidth,
  });

  @override
  Widget build(BuildContext context) {
    final decodeWidth = (displayWidth * MediaQuery.devicePixelRatioOf(context))
        .round();

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: Stack(
          fit: StackFit.expand,
          children: [
            LoadingPhoto(
              url: imageUrl,
              previewUrl: previewUrl,
              fit: BoxFit.cover,
              memCacheWidth: decodeWidth,
              ground: colors.surface2,
              errorBuilder: (_) => Container(
                color: colors.surface2,
                child: Icon(
                  Icons.image_not_supported_outlined,
                  size: 22,
                  color: colors.inkFaint,
                ),
              ),
            ),
            // Hints that the photo itself opens full-screen.
            Positioned(
              right: 8,
              bottom: 8,
              child: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.42),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.zoom_out_map,
                  size: 13,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Category chip + `source · time`, on flat surface colour.
///
/// Unlike the old over-photo placement, contrast here is fixed rather than
/// depending on whatever happened to be in the image behind it — that was why
/// these read as "not visible".
class ArticleEyebrow extends StatelessWidget {
  final NewsArticle article;
  final AppColorScheme colors;

  const ArticleEyebrow({
    super.key,
    required this.article,
    required this.colors,
  });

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

/// The Like / Save row.
class ArticleActionRow extends StatelessWidget {
  final AppColorScheme colors;
  final bool isLiked;
  final bool isSaved;
  final VoidCallback onLike;
  final VoidCallback onSave;
  final VoidCallback? onShare;

  const ArticleActionRow({
    super.key,
    required this.colors,
    required this.isLiked,
    required this.isSaved,
    required this.onLike,
    required this.onSave,
    this.onShare,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      children: [
        _ActionButton(
          icon: isLiked ? Icons.thumb_up : Icons.thumb_up_outlined,
          label: tr('Like'),
          active: isLiked,
          activeColor: colors.accent,
          colors: colors,
          onTap: onLike,
        ),
        const SizedBox(width: 4),
        _ActionButton(
          icon: isSaved ? Icons.bookmark : Icons.bookmark_border,
          label: isSaved ? tr('Saved') : tr('Save'),
          active: isSaved,
          activeColor: colors.accent,
          colors: colors,
          onTap: onSave,
        ),
        if (onShare != null)
          _ActionButton(
            icon: Icons.ios_share,
            label: tr('Share'),
            active: false,
            activeColor: colors.accent,
            colors: colors,
            onTap: onShare!,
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
        // Generous padding so the hit target clears the 44pt minimum even though
        // the icon and label are small.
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

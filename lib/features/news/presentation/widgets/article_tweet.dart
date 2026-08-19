import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/full_screen_image_viewer.dart';
import '../../domain/entities/news_article.dart';
import '../pages/article_web_page.dart';

/// An article laid out like a post in a social timeline: source avatar and handle
/// line at the top, the text below it, then rounded inline media, then a row of
/// icon actions.
///
/// The photo deliberately sits *inside* the text column rather than bleeding to
/// the screen edges, and every label sits on flat background colour. That's what
/// keeps the source line and category legible regardless of the image, and stops
/// a 16:9 news photo being magnified to fill a portrait frame.
///
/// Takes its natural height and is stacked in a continuously scrolling timeline —
/// the feed and the Saved/Liked lists all present it the same way.
class ArticleTweet extends StatelessWidget {
  final NewsArticle article;
  final AppColorScheme colors;
  final bool isLiked;
  final bool isSaved;
  final VoidCallback onLike;
  final VoidCallback onSave;

  /// Word budget for the summary — long enough to be a real read, short enough
  /// that posts stay comparable in height as you scroll.
  static const int summaryWordLimit = 100;

  /// Avatar diameter and the gap to the text column. The content below the header
  /// is indented by their sum so it lines up under the source name, as in a
  /// timeline post.
  static const double _avatarSize = 40;
  static const double _gutter = 12;
  static const double _indent = _avatarSize + _gutter;

  const ArticleTweet({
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
    final summary = articleDisplaySummary(a, maxWords: summaryWordLimit);

    void openArticle() => openArticleUrl(
          context,
          url: a.url,
          source: a.source,
          colors: colors,
        );

    // Headline and summary are one tap target: both open the publisher's page, so
    // treating them as a single region avoids a dead gap between them.
    final headline = Text(
      a.title,
      maxLines: 3,
      overflow: TextOverflow.ellipsis,
      style: AppTypography.bodyMed(colors.ink, size: 16.5).copyWith(height: 1.34),
    );

    final summaryStyle =
        AppTypography.body(colors.inkSoft, size: 15).copyWith(height: 1.45);

    final media = hasImage
        ? _TweetMedia(
            imageUrl: a.imageUrl!,
            colors: colors,
            // Image sits in the indented column, not edge-to-edge.
            displayWidth: MediaQuery.sizeOf(context).width - 40 - _indent,
            onTap: () =>
                showFullScreenImage(context, a.imageUrl!, caption: a.title),
          )
        : null;

    final actions = _TweetActions(
      colors: colors,
      isLiked: isLiked,
      isSaved: isSaved,
      onLike: onLike,
      onSave: onSave,
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _SourceAvatar(source: a.source, size: _avatarSize),
              const SizedBox(width: _gutter),
              Expanded(child: _SourceLine(article: a, colors: colors)),
            ],
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.only(left: _indent),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Headline and summary are one tap target: both open the
                // publisher's page, so treating them as a single region avoids a
                // dead gap between them.
                GestureDetector(
                  onTap: openArticle,
                  behavior: HitTestBehavior.opaque,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      headline,
                      if (summary.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(summary, style: summaryStyle),
                      ],
                    ],
                  ),
                ),
                if (media != null) ...[
                  const SizedBox(height: 12),
                  media,
                ],
                const SizedBox(height: 6),
                actions,
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A circular monogram for the publisher.
///
/// The crawler gives us no outlet logos, so the initials stand in. The colour is
/// derived from the source name, which means a given outlet always shows up in
/// the same colour and becomes recognisable at a glance while scrolling.
class _SourceAvatar extends StatelessWidget {
  final String source;
  final double size;

  const _SourceAvatar({required this.source, required this.size});

  static const List<Color> _palette = [
    Color(0xFF1D6FB8),
    Color(0xFF0E8A86),
    Color(0xFF8A5CF0),
    Color(0xFFC2410C),
    Color(0xFF15803D),
    Color(0xFFB91C6B),
    Color(0xFF0F766E),
    Color(0xFF7C3AED),
  ];

  /// Up to two initials: `The Hindu` → `TH`, `TimesOfIndia` → `TI` (camel-case
  /// boundaries count as word breaks, since crawled source names often arrive
  /// with the spaces stripped).
  String get _initials {
    final spaced = source.replaceAllMapped(
      RegExp(r'(?<=[a-z0-9])(?=[A-Z])'),
      (_) => ' ',
    );
    final words = spaced
        .split(RegExp(r'[^A-Za-z0-9]+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.isEmpty) return '?';
    if (words.length == 1) {
      final w = words.first;
      return (w.length == 1 ? w : w.substring(0, 2)).toUpperCase();
    }
    return (words[0][0] + words[1][0]).toUpperCase();
  }

  Color get _color {
    if (source.isEmpty) return _palette.first;
    var hash = 0;
    for (final unit in source.codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }
    return _palette[hash % _palette.length];
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: _color, shape: BoxShape.circle),
      child: Text(
        _initials,
        style: AppTypography.bodyMed(Colors.white, size: size * 0.36),
      ),
    );
  }
}

/// `Source  @handle · 2h ago` plus the category, in one line.
class _SourceLine extends StatelessWidget {
  final NewsArticle article;
  final AppColorScheme colors;

  const _SourceLine({required this.article, required this.colors});

  /// A plausible handle from the outlet name — the crawler doesn't give us real
  /// social handles, so this is presentational only.
  String get _handle =>
      '@${article.source.replaceAll(RegExp(r'[^A-Za-z0-9]'), '').toLowerCase()}';

  @override
  Widget build(BuildContext context) {
    final time = newsTimeAgo(article.displayTime);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Flexible(
              child: Text(
                article.source,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.bodyMed(colors.ink, size: 15),
              ),
            ),
            if (article.isAiProcessed)
              Padding(
                padding: const EdgeInsets.only(left: 4),
                child: Icon(Icons.auto_awesome, size: 13, color: colors.ai),
              ),
          ],
        ),
        const SizedBox(height: 1),
        Row(
          children: [
            Flexible(
              child: Text(
                _handle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.body(colors.inkFaint, size: 13),
              ),
            ),
            if (time.isNotEmpty)
              Text(
                ' · $time',
                maxLines: 1,
                style: AppTypography.body(colors.inkFaint, size: 13),
              ),
            const SizedBox(width: 8),
            _CategoryTag(category: article.category, colors: colors),
          ],
        ),
      ],
    );
  }
}

/// The category, kept from the previous design because it's real information the
/// team asked to be visible — styled down to a quiet tag so it doesn't fight the
/// source line.
class _CategoryTag extends StatelessWidget {
  final String category;
  final AppColorScheme colors;

  const _CategoryTag({required this.category, required this.colors});

  @override
  Widget build(BuildContext context) {
    if (category.trim().isEmpty) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: colors.accentSoft,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        category.toUpperCase(),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        softWrap: false,
        style: AppTypography.monoLabel(colors.accent, size: 8.5),
      ),
    );
  }
}

/// Inline media: rounded, bordered, 16:9.
///
/// 16:9 is roughly the shape news photos arrive in, so `BoxFit.cover` crops a few
/// pixels rather than magnifying the image to fill a taller frame.
class _TweetMedia extends StatelessWidget {
  final String imageUrl;
  final AppColorScheme colors;
  final double displayWidth;
  final VoidCallback onTap;

  const _TweetMedia({
    required this.imageUrl,
    required this.colors,
    required this.displayWidth,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final decodeWidth =
        (displayWidth * MediaQuery.devicePixelRatioOf(context)).round();

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: colors.border),
          ),
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: CachedNetworkImage(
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
          ),
        ),
      ),
    );
  }
}

/// Icon-only actions, spaced like a timeline post's action bar.
class _TweetActions extends StatelessWidget {
  final AppColorScheme colors;
  final bool isLiked;
  final bool isSaved;
  final VoidCallback onLike;
  final VoidCallback onSave;

  const _TweetActions({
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
        _IconAction(
          icon: isLiked ? Icons.favorite : Icons.favorite_border,
          tooltip: isLiked ? 'Unlike' : 'Like',
          active: isLiked,
          activeColor: colors.falseColor,
          colors: colors,
          onTap: onLike,
        ),
        const SizedBox(width: 34),
        _IconAction(
          icon: isSaved ? Icons.bookmark : Icons.bookmark_border,
          tooltip: isSaved ? 'Remove bookmark' : 'Save',
          active: isSaved,
          activeColor: colors.accent,
          colors: colors,
          onTap: onSave,
        ),
      ],
    );
  }
}

class _IconAction extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final bool active;
  final Color activeColor;
  final AppColorScheme colors;
  final VoidCallback onTap;

  const _IconAction({
    required this.icon,
    required this.tooltip,
    required this.active,
    required this.activeColor,
    required this.colors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Padding(
          // Keeps the tap target near 44pt even though the glyph is small.
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
          child: Icon(
            icon,
            size: 20,
            color: active ? activeColor : colors.inkFaint,
          ),
        ),
      ),
    );
  }
}

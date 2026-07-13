import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../../news/domain/entities/news_article.dart';
import '../../../../news/presentation/pages/news_detail_page.dart';
import '../../../domain/entities/news_card.dart';

/// Full-screen, photo-forward news card for the main feed. Mirrors the layout
/// of the editorial cards (background image, top eyebrow, bottom content) so
/// news flows through the same swipeable feed. Tapping anywhere opens the
/// [NewsDetailPage].
class NewsCardWidget extends StatelessWidget {
  final NewsCard card;
  final AppColorScheme colors;
  final bool isDark;
  final bool isActive;

  const NewsCardWidget({
    super.key,
    required this.card,
    required this.colors,
    required this.isDark,
    required this.isActive,
  });

  @override
  Widget build(BuildContext context) {
    final a = card.article;
    final topInset = MediaQuery.of(context).padding.top;
    final bottomInset = MediaQuery.of(context).padding.bottom;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => NewsDetailPage(article: a, related: card.related),
        ),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: _NewsBackground(
              imageUrl: a.imageUrl,
              isDark: isDark,
              colors: colors,
            ),
          ),
          Positioned(
            top: topInset + 62,
            left: 20,
            right: 20,
            child: _NewsEyebrow(article: a, colors: colors),
          ),
          Positioned(
            left: 22,
            right: 74,
            bottom: 148 + bottomInset,
            child: _NewsContent(article: a, colors: colors),
          ),
        ],
      ),
    );
  }
}

/// Cover photo with a gradient scrim that fades to the page background at the
/// bottom so the (dark-on-light / light-on-dark) headline stays legible.
class _NewsBackground extends StatelessWidget {
  final String? imageUrl;
  final bool isDark;
  final AppColorScheme colors;

  const _NewsBackground({
    required this.imageUrl,
    required this.isDark,
    required this.colors,
  });

  LinearGradient _placeholder() => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: isDark
            ? const [Color(0xFF1B2535), Color(0xFF0D131C), Color(0xFF070A0E)]
            : const [Color(0xFFDFE5EC), Color(0xFFECEEF2), Color(0xFFF4F5F8)],
        stops: const [0, 0.58, 1],
      );

  // Fades the (bounded) photo into the solid page background before the text
  // area begins, so the headline always sits on flat colour. The transparent
  // window (0.10–0.44) keeps the photo itself crisp.
  LinearGradient _overlay() => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          colors.bg.withValues(alpha: 0.38),
          colors.bg.withValues(alpha: 0.0),
          colors.bg.withValues(alpha: 0.0),
          colors.bg.withValues(alpha: 0.75),
          colors.bg,
          colors.bg,
        ],
        stops: const [0, 0.10, 0.44, 0.60, 0.66, 1],
      );

  @override
  Widget build(BuildContext context) {
    final hasImage = imageUrl != null && imageUrl!.trim().isNotEmpty;
    // Bound the photo to a top hero band instead of stretching a landscape news
    // image across the whole tall screen (which over-zooms and crops badly).
    final heroHeight = MediaQuery.sizeOf(context).height * 0.62;
    // Decode images no larger than the screen width — full-resolution network
    // photos across a PageView of full-screen cards otherwise pile up in memory
    // and can stall/crash the app as you scroll.
    final decodeWidth =
        (MediaQuery.sizeOf(context).width * MediaQuery.devicePixelRatioOf(context))
            .round();
    return Stack(
      fit: StackFit.expand,
      children: [
        Container(color: colors.bg),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: heroHeight,
          child: hasImage
              ? CachedNetworkImage(
                  imageUrl: imageUrl!,
                  fit: BoxFit.cover,
                  alignment: Alignment.topCenter,
                  memCacheWidth: decodeWidth,
                  fadeInDuration: const Duration(milliseconds: 220),
                  placeholder: (_, _) => Container(
                      decoration: BoxDecoration(gradient: _placeholder())),
                  errorWidget: (_, _, _) => Container(
                      decoration: BoxDecoration(gradient: _placeholder())),
                )
              : Container(decoration: BoxDecoration(gradient: _placeholder())),
        ),
        Positioned.fill(
          child: Container(decoration: BoxDecoration(gradient: _overlay())),
        ),
      ],
    );
  }
}

/// Category chip + source · time row, pinned below the top bar.
class _NewsEyebrow extends StatelessWidget {
  final NewsArticle article;
  final AppColorScheme colors;

  const _NewsEyebrow({required this.article, required this.colors});

  @override
  Widget build(BuildContext context) {
    final accent = colors.accent;
    final time = newsTimeAgo(article.displayTime);
    final meta = [article.source, if (time.isNotEmpty) time].join(' · ');
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            border: Border.all(color: accent.withValues(alpha: 0.5)),
            borderRadius: BorderRadius.circular(999),
            color: accent.withValues(alpha: 0.1),
          ),
          child: Text(
            article.category.toUpperCase(),
            style: AppTypography.monoLabel(accent, size: 10),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            softWrap: false,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            meta,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.mono(
              colors.ink.withValues(alpha: 0.72),
              size: 11,
            ),
          ),
        ),
      ],
    );
  }
}

class _NewsContent extends StatelessWidget {
  final NewsArticle article;
  final AppColorScheme colors;

  const _NewsContent({required this.article, required this.colors});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          article.title,
          maxLines: 4,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.display(colors.ink),
        ),
        if (article.summary.trim().isNotEmpty) ...[
          const SizedBox(height: 14),
          Text(
            article.summary,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.body(
              colors.ink.withValues(alpha: 0.76),
              size: 14,
            ).copyWith(height: 1.4),
          ),
        ],
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: colors.accent,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Read full story',
                style: GoogleFonts.publicSans(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: colors.onAccent,
                ),
              ),
              const SizedBox(width: 6),
              Icon(Icons.arrow_forward, size: 15, color: colors.onAccent),
            ],
          ),
        ),
      ],
    );
  }
}

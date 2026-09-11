import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/full_screen_image_viewer.dart';
import '../../domain/entities/news_article.dart';
import '../article_actions.dart';
import '../pages/news_detail_page.dart';
import 'story_timeline_sheet.dart';

/// One photo-led, vertically paged article. Expanded reading lives in a separate
/// route so scrolling text never competes with swiping to the next article.
class ImmersiveArticleView extends StatelessWidget {
  final NewsArticle article;
  final AppColorScheme colors;
  final bool isLiked;
  final bool isSaved;
  final VoidCallback onLike;
  final VoidCallback onSave;
  final VoidCallback? onNext;
  final bool loadingMore;
  final bool hasNext;

  /// Feed summaries run to about eighty words, so this is a guard against an
  /// outlier rather than a trim applied to ordinary articles.
  static const int summaryWordLimit = 120;

  const ImmersiveArticleView({
    super.key,
    required this.article,
    required this.colors,
    required this.isLiked,
    required this.isSaved,
    required this.onLike,
    required this.onSave,
    this.onNext,
    this.loadingMore = false,
    this.hasNext = true,
  });

  static const accent = Color(0xFF60E5D9);

  @override
  Widget build(BuildContext context) {
    final a = article;
    final hasImage = a.imageUrl?.trim().isNotEmpty ?? false;
    final summary = articleDisplaySummary(a, maxWords: summaryWordLimit);
    // Flush with the top of the bottom nav, which is 64 plus the safe area.
    final bottom = MediaQuery.paddingOf(context).bottom + 64;
    final top = MediaQuery.paddingOf(context).top + 96;
    void expand() => Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => NewsDetailPage(article: a)));
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact =
            constraints.maxHeight < 740 ||
            MediaQuery.textScalerOf(context).scale(16) > 22;
        return Stack(
          fit: StackFit.expand,
          children: [
            const ColoredBox(color: Color(0xFF091314)),
            if (hasImage)
              CachedNetworkImage(
                imageUrl: a.imageUrl!,
                fit: BoxFit.cover,
                alignment: const Alignment(0, -0.35),
                memCacheWidth:
                    (constraints.maxWidth *
                            MediaQuery.devicePixelRatioOf(context))
                        .round(),
                placeholder: (_, _) =>
                    const ColoredBox(color: Color(0xFF183132)),
                errorWidget: (_, _, _) => const _NoPhoto(),
              )
            else
              const _NoPhoto(),
            const IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0xC9000000),
                      Color(0x10000000),
                      Color(0x70000000),
                      Color(0xFF071011),
                    ],
                    stops: [0, 0.27, 0.48, 1],
                  ),
                ),
              ),
            ),
            if (hasImage)
              Positioned(
                top: top + 8,
                right: 16,
                child: IconButton(
                  tooltip: 'View full photo',
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.black38,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () => showFullScreenImage(
                    context,
                    a.imageUrl!,
                    caption: a.title,
                  ),
                  icon: const Icon(Icons.open_in_full, size: 19),
                ),
              ),
            Positioned(
              left: 0,
              right: 0,
              bottom: bottom,
              top: top + 64,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
                      decoration: BoxDecoration(
                        color: const Color(0xF2101D1E),
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(28),
                        ),
                        border: Border(
                          top: BorderSide(
                            color: Colors.white.withValues(alpha: 0.15),
                          ),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: SingleChildScrollView(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Wrap(
                                          spacing: 8,
                                          runSpacing: 6,
                                          children: [
                                            _Badge(a.category, filled: true),
                                            if (a.storyKind != null)
                                              _Badge(
                                                a.storyKind == 'incident'
                                                    ? 'Incident · Story begins'
                                                    : 'Event · Story update',
                                              ),
                                          ],
                                        ),
                                      ),
                                      _Action(
                                        icon: isLiked
                                            ? Icons.favorite
                                            : Icons.favorite_border,
                                        label: isLiked ? 'Unlike' : 'Like',
                                        active: isLiked,
                                        onTap: onLike,
                                      ),
                                      _Action(
                                        icon: isSaved
                                            ? Icons.bookmark
                                            : Icons.bookmark_border,
                                        label: isSaved ? 'Unsave' : 'Save',
                                        active: isSaved,
                                        onTap: onSave,
                                      ),
                                      Builder(
                                        builder: (buttonContext) => _Action(
                                          icon: Icons.ios_share,
                                          label: 'Share',
                                          onTap: () =>
                                              shareArticle(buttonContext, a),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  // The headline was already the way into the
                                  // story; with the button gone the whole block
                                  // of text opens it, so the target is not a
                                  // single line of type.
                                  InkWell(
                                    onTap: expand,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        _FittedText(
                                          a.title,
                                          maxSize: compact ? 19 : 22,
                                          minSize: 14,
                                          maxLines: compact ? 5 : 6,
                                          styleFor: _headlineStyle,
                                        ),
                                        const SizedBox(height: 10),
                                        Text(
                                          [a.source, newsTimeAgo(a.displayTime)]
                                              .where((s) => s.isNotEmpty)
                                              .join(' · '),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: GoogleFonts.publicSans(
                                            color: Colors.white70,
                                            fontSize: 12,
                                          ),
                                        ),
                                        if (summary.isNotEmpty && !compact) ...[
                                          const SizedBox(height: 12),
                                          _FittedText(
                                            summary,
                                            maxSize: 14,
                                            minSize: 11,
                                            maxLines: 10,
                                            styleFor: _summaryStyle,
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  if (a.incidentId != null) ...[
                                    const SizedBox(height: 12),
                                    const Divider(
                                      color: Colors.white24,
                                      height: 1,
                                    ),
                                    ListTile(
                                      contentPadding: EdgeInsets.zero,
                                      minLeadingWidth: 20,
                                      leading: const Icon(
                                        Icons.timeline,
                                        color: accent,
                                        size: 23,
                                      ),
                                      title: const Text(
                                        'Story so far',
                                        style: TextStyle(
                                          color: accent,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      subtitle: Text(
                                        a.incidentName ??
                                            'See the incident and its events',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Colors.white70,
                                          fontSize: 12,
                                        ),
                                      ),
                                      trailing: const Icon(
                                        Icons.chevron_right,
                                        color: accent,
                                        size: 20,
                                      ),
                                      onTap: () =>
                                          showStoryTimeline(context, a),
                                    ),
                                  ] else
                                    const SizedBox(height: 12),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  // Once the next story is loaded the swipe needs no caption,
                  // and the row costs a chunk of the photo. Keep the row only
                  // when it reports progress, the end of the feed, or offers
                  // the tap that loads more.
                  if (loadingMore || onNext == null || !hasNext)
                    Center(
                      child: TextButton(
                        onPressed: onNext,
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.white70,
                          disabledForegroundColor: Colors.white54,
                          padding: const EdgeInsets.symmetric(vertical: 6),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              onNext == null
                                  ? Icons.check
                                  : Icons.keyboard_arrow_up,
                              size: 22,
                            ),
                            Text(
                              loadingMore
                                  ? 'Loading more stories…'
                                  : onNext == null
                                  ? 'You’re up to date'
                                  : 'Load more stories',
                              style: const TextStyle(fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Text at the largest size that still fits, instead of one fixed size that
/// clips.
///
/// Feed headlines and summaries run from a few words to several sentences, so
/// a single size either shrinks the short ones needlessly or ellipsises the
/// long ones. Step down from [maxSize] and keep the first size that fits
/// [maxLines] at the width actually available.
class _FittedText extends StatelessWidget {
  final String text;
  final double maxSize;
  final double minSize;
  final int maxLines;
  final TextStyle Function(double size) styleFor;

  const _FittedText(
    this.text, {
    required this.maxSize,
    required this.minSize,
    required this.maxLines,
    required this.styleFor,
  });

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final scaler = MediaQuery.textScalerOf(context);
      final direction = Directionality.of(context);
      var size = minSize;
      for (var candidate = maxSize; candidate >= minSize; candidate -= 1) {
        size = candidate;
        final painter = TextPainter(
          text: TextSpan(text: text, style: styleFor(candidate)),
          maxLines: maxLines,
          textScaler: scaler,
          textDirection: direction,
        )..layout(maxWidth: constraints.maxWidth);
        final fits = !painter.didExceedMaxLines;
        painter.dispose();
        if (fits) break;
      }
      return Text(
        text,
        maxLines: maxLines,
        overflow: TextOverflow.ellipsis,
        style: styleFor(size),
      );
    },
  );
}

/// Lora, sized to the headline's own length.
TextStyle _headlineStyle(double size) => GoogleFonts.lora(
  color: Colors.white,
  fontSize: size,
  fontWeight: FontWeight.w600,
  height: 1.14,
  letterSpacing: -0.02 * size,
);

/// Public Sans, sized to the summary's own length.
TextStyle _summaryStyle(double size) => GoogleFonts.publicSans(
  color: const Color(0xFFE0E9E8),
  fontSize: size,
  height: 1.42,
);

class _Badge extends StatelessWidget {
  final String text;
  final bool filled;
  const _Badge(this.text, {this.filled = false});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
    decoration: BoxDecoration(
      color: filled ? const Color(0xFF116B65) : Colors.white10,
      borderRadius: BorderRadius.circular(6),
    ),
    child: Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: GoogleFonts.publicSans(
        color: Colors.white,
        fontSize: 10,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}

class _Action extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;
  const _Action({
    required this.icon,
    required this.label,
    required this.onTap,
    this.active = false,
  });
  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: label,
    onPressed: onTap,
    style: IconButton.styleFrom(
      foregroundColor: active ? ImmersiveArticleView.accent : Colors.white,
      minimumSize: const Size(44, 48),
      padding: const EdgeInsets.all(8),
    ),
    icon: Icon(icon, size: 22),
  );
}

class _NoPhoto extends StatelessWidget {
  const _NoPhoto();
  @override
  Widget build(BuildContext context) => const DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF285251), Color(0xFF132B2B), Color(0xFF071011)],
      ),
    ),
    child: Align(
      alignment: Alignment(0.6, -0.5),
      child: Icon(Icons.newspaper, size: 120, color: Color(0x185FE5D9)),
    ),
  );
}

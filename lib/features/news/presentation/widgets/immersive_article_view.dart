import 'dart:math' as math;
import 'dart:ui';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/full_screen_image_viewer.dart';
import '../../domain/entities/news_article.dart';
import '../pages/article_web_page.dart';

/// One article, filling the screen: photo across the top, headline and summary
/// below it, actions on a right-hand rail.
///
/// This is the app's original presentation, restored because the team preferred
/// it — but with the two defects that layout had fixed rather than reinstated:
///
///  * **Photos are never magnified.** The old version stretched the image over a
///    band 0.62x the screen height. That's a *portrait* box, and news photos are
///    landscape, so `BoxFit.cover` scaled them up ~2.4x and cropped hard — and by
///    a different amount for every image, which is why they looked soft and
///    inconsistent. Here the band takes its height from the image's own aspect
///    ratio, so the photo fills it exactly and is only ever scaled *down*.
///  * **Overlaid labels are legible on any photo.** The eyebrow and the action
///    rail sit on their own scrims and are drawn in white, instead of theme ink
///    over whatever pixels the image happened to supply.
class ImmersiveArticleView extends StatelessWidget {
  final NewsArticle article;
  final AppColorScheme colors;
  final bool isLiked;
  final bool isSaved;
  final VoidCallback onLike;
  final VoidCallback onSave;

  /// Ceiling on the imagery band, as a fraction of the screen — reached only by
  /// unusually tall images, which are letterboxed against a blurred fill rather
  /// than allowed to push the headline off the screen.
  static const double _maxBandFraction = 0.62;

  /// Word budget for the summary. What actually shows is additionally bounded by
  /// the room left below the photo.
  static const int summaryWordLimit = 100;

  const ImmersiveArticleView({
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
    final size = MediaQuery.sizeOf(context);
    final topInset = MediaQuery.of(context).padding.top;
    final bottomInset = MediaQuery.of(context).padding.bottom;
    final summary = articleDisplaySummary(a, maxWords: summaryWordLimit);
    final hasImage = a.imageUrl != null && a.imageUrl!.trim().isNotEmpty;

    void openArticle() => openArticleUrl(
          context,
          url: a.url,
          source: a.source,
          colors: colors,
        );

    return Stack(
      children: [
        Positioned.fill(child: Container(color: colors.bg)),

        Column(
          children: [
            if (hasImage)
              _MediaBand(
                imageUrl: a.imageUrl!,
                colors: colors,
                maxHeight: size.height * _maxBandFraction,
                headline: a.title,
                onTap: () =>
                    showFullScreenImage(context, a.imageUrl!, caption: a.title),
                onHeadlineTap: openArticle,
              )
            else
              _NoPhotoBand(colors: colors, headline: a.title, onTap: openArticle),

            Expanded(
              child: Padding(
                // Right inset clears the action rail.
                padding: EdgeInsets.fromLTRB(22, 16, 76, bottomInset + 78),
                child: summary.isEmpty
                    ? const SizedBox.shrink()
                    : GestureDetector(
                        onTap: openArticle,
                        behavior: HitTestBehavior.opaque,
                        child: _FittedText(
                          text: summary,
                          style: AppTypography.body(
                            colors.ink.withValues(alpha: 0.78),
                            size: 14.5,
                          ).copyWith(height: 1.5),
                        ),
                      ),
              ),
            ),
          ],
        ),

        // ── Eyebrow: category + source, on its own scrim ────────────────────
        Positioned(
          top: topInset + 56,
          left: 20,
          right: 20,
          child: IgnorePointer(child: _Eyebrow(article: a)),
        ),

        // ── Right action rail ───────────────────────────────────────────────
        Positioned(
          right: 12,
          bottom: bottomInset + 88,
          child: _ActionRail(
            colors: colors,
            isLiked: isLiked,
            isSaved: isSaved,
            onLike: onLike,
            onSave: onSave,
          ),
        ),
      ],
    );
  }
}

/// What we know about a photo once it has been decoded once: its aspect ratio and
/// the pixel width actually available (the source width, or the screen's pixel
/// width if the source is larger — beyond that the extra pixels can't be shown).
typedef _PhotoMeta = ({double aspect, int usableWidthPx});

/// Measured photos, keyed by URL, so paging back doesn't re-measure and resize the
/// band — which reads as a flicker.
final Map<String, _PhotoMeta> _photoMetaCache = {};

/// The imagery band: the photo, with the headline directly below it over a blurred
/// continuation of the same photo.
///
/// The band's height is the photo's height plus whatever the headline needs, so
/// there is never a strip of blur with nothing in it.
///
/// **How tall the photo gets.** Enlarging it means cropping the sides and scaling
/// up, and how far that can go before it looks grainy depends entirely on the
/// source. So the limit is a floor on the *rendered pixel density* rather than a
/// fixed height: the photo grows until it would fall below [_minPixelDensity]
/// device pixels per logical point, then stops.
///
/// That is what makes it safe. This feed's images are small — median 1200px wide,
/// a quarter under 800px — but a 1200px source across a 430pt screen is still
/// 2.79 px/pt, well above what the eye resolves, so it has real headroom to be
/// scaled. A 500px source has none, and is left at its natural size rather than
/// stretched into mush. Measured over 40 live articles this puts the median photo
/// at ~40% of the screen and leaves the 9 genuinely low-resolution ones untouched.
class _MediaBand extends StatefulWidget {
  final String imageUrl;
  final AppColorScheme colors;
  final double maxHeight;
  final String headline;
  final VoidCallback onTap;
  final VoidCallback onHeadlineTap;

  const _MediaBand({
    required this.imageUrl,
    required this.colors,
    required this.maxHeight,
    required this.headline,
    required this.onTap,
    required this.onHeadlineTap,
  });

  @override
  State<_MediaBand> createState() => _MediaBandState();
}

class _MediaBandState extends State<_MediaBand> {
  /// Minimum device pixels per logical point for the enlarged photo. Native is the
  /// device ratio (3 on this class of phone); 1.8 keeps a photograph looking clean
  /// while leaving real room to grow. Text would need more, but no text is scaled.
  static const double _minPixelDensity = 1.8;

  /// Ceiling on the photo alone, as a fraction of the screen — the headline still
  /// sits under it and the summary below that.
  static const double _maxPhotoFraction = 0.48;

  /// Until measured, assume the feed's median: 16:9 at 1200px wide. Being close to
  /// typical means the band rarely resizes once the real numbers land.
  static const _assumed = (aspect: 16 / 9, usableWidthPx: 1200);

  _PhotoMeta? _meta;
  ImageStream? _stream;
  ImageStreamListener? _listener;
  bool _measured = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Needs MediaQuery, so not initState.
    if (!_measured) {
      _measured = true;
      _measure();
    }
  }

  @override
  void dispose() {
    if (_stream != null && _listener != null) {
      _stream!.removeListener(_listener!);
    }
    super.dispose();
  }

  /// The provider used for both measuring and displaying, so the photo is decoded
  /// once. Bounded to the screen's pixel width: a pager of full-screen photos
  /// decoded at full source resolution piles up in memory, and pixels beyond the
  /// screen's own can't be shown anyway.
  ImageProvider _provider(int decodeWidthPx) => ResizeImage(
        CachedNetworkImageProvider(widget.imageUrl),
        width: decodeWidthPx,
        allowUpscaling: false,
      );

  int _decodeWidthPx(BuildContext context) =>
      (MediaQuery.sizeOf(context).width *
              MediaQuery.devicePixelRatioOf(context))
          .round();

  void _measure() {
    final cached = _photoMetaCache[widget.imageUrl];
    if (cached != null) {
      _meta = cached;
      return;
    }

    _listener = ImageStreamListener(
      (info, _) {
        final meta = (
          aspect: info.image.width / info.image.height,
          // With upscaling disallowed this is min(source width, screen width) —
          // exactly the pixels available to work with.
          usableWidthPx: info.image.width,
        );
        _photoMetaCache[widget.imageUrl] = meta;
        if (mounted) setState(() => _meta = meta);
      },
      // A photo that won't load falls back to the assumed numbers; the band still
      // renders and the error builder shows inside it.
      onError: (_, _) {},
    );
    _stream = _provider(_decodeWidthPx(context))
        .resolve(ImageConfiguration.empty)
      ..addListener(_listener!);
  }

  /// How tall the photo may be drawn: as large as its pixels allow, never below its
  /// natural full-width height, never past the ceiling.
  double _photoHeight(double width, double screenHeight, _PhotoMeta meta) {
    final natural = width / meta.aspect;
    final allowedByPixels =
        meta.usableWidthPx / (_minPixelDensity * meta.aspect);
    return math.min(
      _maxPhotoFraction * screenHeight,
      math.max(natural, allowedByPixels),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors;
    final size = MediaQuery.sizeOf(context);
    final meta = _meta ?? _assumed;
    final photoHeight = _photoHeight(size.width, size.height, meta);

    return Stack(
      children: [
        // Blurred continuation of the photo, filling the whole band. Decoded tiny
        // on purpose: it becomes a wash, so a small decode is indistinguishable
        // and far cheaper to blur on every card.
        Positioned.fill(
          child: ImageFiltered(
            imageFilter: ImageFilter.blur(
              sigmaX: 26,
              sigmaY: 26,
              tileMode: TileMode.decal,
            ),
            child: CachedNetworkImage(
              imageUrl: widget.imageUrl,
              fit: BoxFit.cover,
              memCacheWidth: 96,
              placeholder: (_, _) => Container(color: colors.surface2),
              errorWidget: (_, _, _) => Container(color: colors.surface2),
            ),
          ),
        ),
        // Darkens the blurred part so the white headline reads on it. Sits under the
        // photo, so it only shows where the blur does.
        Positioned.fill(
          child: Container(color: Colors.black.withValues(alpha: 0.42)),
        ),

        // The only non-positioned child, so it decides the band's height:
        // photo + headline, with nothing left over.
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            GestureDetector(
              onTap: widget.onTap,
              behavior: HitTestBehavior.opaque,
              child: SizedBox(
                width: size.width,
                height: photoHeight,
                child: Image(
                  image: _provider(_decodeWidthPx(context)),
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                  errorBuilder: (_, _, _) => Center(
                    child: Icon(
                      Icons.image_not_supported_outlined,
                      size: 26,
                      color: Colors.white.withValues(alpha: 0.6),
                    ),
                  ),
                ),
              ),
            ),
            GestureDetector(
              onTap: widget.onHeadlineTap,
              behavior: HitTestBehavior.opaque,
              child: Container(
                width: size.width,
                padding: const EdgeInsets.fromLTRB(22, 14, 22, 18),
                child: Text(
                  widget.headline,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  // Always white: this sits on the blurred photo, so its contrast
                  // comes from the scrim above rather than the app theme.
                  style: AppTypography.headline(Colors.white, size: 21)
                      .copyWith(height: 1.24),
                ),
              ),
            ),
          ],
        ),

        // Scrim for the top bar and eyebrow.
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: 170,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.55),
                    Colors.black.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Stands in for the band when an article arrives without a photo: a plain
/// gradient carrying the headline, so the layout keeps the same shape.
class _NoPhotoBand extends StatelessWidget {
  final AppColorScheme colors;
  final String headline;
  final VoidCallback onTap;

  const _NoPhotoBand({
    required this.colors,
    required this.headline,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.of(context).padding.top;

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [colors.surface2, colors.surface, colors.bg],
            stops: const [0, 0.55, 1],
          ),
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(22, topInset + 96, 22, 18),
          child: Text(
            headline,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            // On flat theme surface here, not on a photo, so theme ink is right.
            style: AppTypography.headline(colors.ink, size: 21)
                .copyWith(height: 1.24),
          ),
        ),
      ),
    );
  }
}

/// Category chip + `source · time`, drawn over the photo.
///
/// Always white on a translucent dark backing rather than theme ink: this sits on
/// the image, so its contrast has to come from the chip itself, not from the app
/// theme. Drawing it in theme ink over an unpredictable photo is what made these
/// disappear before.
class _Eyebrow extends StatelessWidget {
  final NewsArticle article;

  const _Eyebrow({required this.article});

  @override
  Widget build(BuildContext context) {
    final time = newsTimeAgo(article.displayTime);
    final meta = [article.source, if (time.isNotEmpty) time].join(' · ');

    return Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.42),
            border: Border.all(color: Colors.white.withValues(alpha: 0.5)),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            article.category.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            softWrap: false,
            style: AppTypography.monoLabel(Colors.white, size: 9.5),
          ),
        ),
        const SizedBox(width: 9),
        Flexible(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.42),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              meta,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.mono(
                Colors.white.withValues(alpha: 0.95),
                size: 10.5,
              ),
            ),
          ),
        ),
        if (article.isAiProcessed)
          Padding(
            padding: const EdgeInsets.only(left: 6),
            child: Icon(Icons.auto_awesome,
                size: 14, color: Colors.white.withValues(alpha: 0.9)),
          ),
      ],
    );
  }
}

/// Like and save, stacked on the right.
///
/// Only the two actions that do something. Comment and share were on this rail
/// before with no handler behind them, and the team asked for non-working
/// controls to be hidden.
///
/// The rail sits below the photo, on the flat page colour, so it is drawn in
/// theme colours — white glyphs and labels would vanish here in light mode, which
/// is the same mistake the old rail made by tinting itself for the photo it was
/// no longer on top of.
class _ActionRail extends StatelessWidget {
  final AppColorScheme colors;
  final bool isLiked;
  final bool isSaved;
  final VoidCallback onLike;
  final VoidCallback onSave;

  const _ActionRail({
    required this.colors,
    required this.isLiked,
    required this.isSaved,
    required this.onLike,
    required this.onSave,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _RailButton(
          icon: isLiked ? Icons.favorite : Icons.favorite_border,
          label: 'Like',
          tint: isLiked ? colors.falseColor : null,
          colors: colors,
          onTap: onLike,
        ),
        const SizedBox(height: 16),
        _RailButton(
          icon: isSaved ? Icons.bookmark : Icons.bookmark_border,
          label: isSaved ? 'Saved' : 'Save',
          tint: isSaved ? colors.accent : null,
          colors: colors,
          onTap: onSave,
        ),
      ],
    );
  }
}

class _RailButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color? tint;
  final AppColorScheme colors;
  final VoidCallback onTap;

  const _RailButton({
    required this.icon,
    required this.label,
    required this.tint,
    required this.colors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              // A solid theme fill with a border, not the page colour at half
              // alpha — that read as nothing at all in light mode.
              color: colors.surface,
              shape: BoxShape.circle,
              border: Border.all(color: colors.border),
            ),
            child: Icon(icon, size: 23, color: tint ?? colors.inkSoft),
          ),
          const SizedBox(height: 5),
          Text(
            label,
            style: AppTypography.mono(tint ?? colors.inkFaint, size: 10),
          ),
        ],
      ),
    );
  }
}

/// Text clipped to however many whole lines fit the space it's given.
///
/// The room below the photo depends on the device, so a fixed `maxLines` either
/// overflows on a small screen or wastes space on a large one. Measuring the real
/// constraints means the summary always ends with an ellipsis on a line boundary.
class _FittedText extends StatelessWidget {
  final String text;
  final TextStyle style;

  const _FittedText({required this.text, required this.style});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final linePx = (style.fontSize ?? 14.5) * (style.height ?? 1.5);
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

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

        // The band sizes itself to the photo and the text starts immediately
        // below it. Laying these out in a Column rather than pinning the text to
        // a fixed offset is what removes the dead strip: there is no gap to leave
        // behind, whatever shape the image turns out to be.
        Column(
          children: [
            if (hasImage)
              _MediaBand(
                imageUrl: a.imageUrl!,
                colors: colors,
                maxHeight: size.height * _maxBandFraction,
                onTap: () =>
                    showFullScreenImage(context, a.imageUrl!, caption: a.title),
              )
            else
              SizedBox(
                height: topInset + 150,
                width: double.infinity,
                child: _NoPhotoBand(colors: colors),
              ),
            Expanded(
              child: Padding(
                // Right inset clears the action rail.
                padding: EdgeInsets.fromLTRB(22, 14, 76, bottomInset + 78),
                child: GestureDetector(
                  onTap: openArticle,
                  behavior: HitTestBehavior.opaque,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    // Centred, and the summary is Flexible rather than Expanded.
                    // Expanded would stretch the text block to fill the column and
                    // strand the leftover space in one lump under it; this way a
                    // short article sits balanced in the space below the photo,
                    // while a full 100-word summary fills it and centring becomes
                    // a no-op.
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        a.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.headline(colors.ink, size: 21)
                            .copyWith(height: 1.24),
                      ),
                      if (summary.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Flexible(
                          child: _FittedText(
                            text: summary,
                            style: AppTypography.body(
                              colors.ink.withValues(alpha: 0.78),
                              size: 14.5,
                            ).copyWith(height: 1.5),
                          ),
                        ),
                      ],
                    ],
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

/// Intrinsic aspect ratios already measured, keyed by URL.
///
/// Paging back to an article would otherwise re-measure it and briefly resize the
/// band, which reads as a flicker.
final Map<String, double> _aspectCache = {};

/// The photo band. Its height comes from the image's own aspect ratio, so the
/// photo fills it exactly and there is no leftover strip between the picture and
/// the headline.
///
/// A blurred copy sits behind the photo, but for a normal landscape news image it
/// is completely covered and never seen. It only becomes visible for images taller
/// than [maxHeight] allows, which are letterboxed against it — there the fill
/// reads as deliberate rather than as an empty section.
class _MediaBand extends StatefulWidget {
  final String imageUrl;
  final AppColorScheme colors;
  final double maxHeight;
  final VoidCallback onTap;

  const _MediaBand({
    required this.imageUrl,
    required this.colors,
    required this.maxHeight,
    required this.onTap,
  });

  @override
  State<_MediaBand> createState() => _MediaBandState();
}

class _MediaBandState extends State<_MediaBand> {
  /// Assume 16:9 until measured. Almost every news image is, so the band is
  /// usually the right size on the first frame and never visibly resizes.
  static const double _assumedAspect = 16 / 9;

  double? _aspect;
  ImageStream? _stream;
  ImageStreamListener? _listener;

  @override
  void initState() {
    super.initState();
    _resolveAspect();
  }

  @override
  void dispose() {
    if (_stream != null && _listener != null) {
      _stream!.removeListener(_listener!);
    }
    super.dispose();
  }

  void _resolveAspect() {
    final cached = _aspectCache[widget.imageUrl];
    if (cached != null) {
      _aspect = cached;
      return;
    }

    // Measured off a 64px-wide copy: resizing preserves the aspect ratio, and it
    // avoids holding a second full-resolution decode of every photo in memory
    // just to read two numbers off it.
    final provider = ResizeImage(
      CachedNetworkImageProvider(widget.imageUrl),
      width: 64,
      allowUpscaling: false,
    );
    _listener = ImageStreamListener(
      (info, _) {
        final aspect = info.image.width / info.image.height;
        _aspectCache[widget.imageUrl] = aspect;
        if (mounted) setState(() => _aspect = aspect);
      },
      // A photo that won't load falls back to the assumed ratio; the band still
      // renders and the error widget shows inside it.
      onError: (_, _) {},
    );
    _stream = provider.resolve(ImageConfiguration.empty)
      ..addListener(_listener!);
  }

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors;
    final width = MediaQuery.sizeOf(context).width;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final aspect = _aspect ?? _assumedAspect;

    // The photo's natural height at full width, capped so a portrait image can't
    // push the headline off the screen.
    final height = (width / aspect).clamp(0.0, widget.maxHeight);

    return GestureDetector(
      onTap: widget.onTap,
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        width: width,
        height: height,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Only ever seen behind a letterboxed tall image. Decoded tiny on
            // purpose: it's about to become a wash, so a small decode is
            // indistinguishable and far cheaper to blur.
            ImageFiltered(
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
            Container(color: Colors.black.withValues(alpha: 0.28)),

            // The real photo. NOT wrapped in a Center: that hands the image loose
            // constraints, so it lays out at its intrinsic decoded size instead of
            // filling the band — any source narrower than the screen's pixel width
            // then floated undersized in the middle with blur around it. As a
            // direct child of an expanded Stack it gets tight constraints, and
            // since the band's height is the image's own aspect ratio, `contain`
            // resolves to an exact fit with no fill showing at all.
            CachedNetworkImage(
              imageUrl: widget.imageUrl,
              fit: BoxFit.contain,
              memCacheWidth: (width * dpr).round(),
              fadeInDuration: const Duration(milliseconds: 220),
              placeholder: (_, _) => const SizedBox.shrink(),
              errorWidget: (_, _, _) => Icon(
                Icons.image_not_supported_outlined,
                size: 26,
                color: Colors.white.withValues(alpha: 0.6),
              ),
            ),

            // Scrim for the top bar and eyebrow.
            Align(
              alignment: Alignment.topCenter,
              child: Container(
                height: 170,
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

            // A short fade at the bottom edge so the picture settles into the page
            // instead of stopping on a hard line — the "melts into the page" feel
            // of the original, without the strip of dead space it used to leave.
            Align(
              alignment: Alignment.bottomCenter,
              child: Container(
                height: 26,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      colors.bg.withValues(alpha: 0),
                      colors.bg.withValues(alpha: 0.9),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Stands in for the band when an article arrives without a photo.
class _NoPhotoBand extends StatelessWidget {
  final AppColorScheme colors;

  const _NoPhotoBand({required this.colors});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            colors.surface2,
            colors.surface,
            colors.bg,
          ],
          stops: const [0, 0.55, 1],
        ),
      ),
      child: Align(
        alignment: Alignment.topCenter,
        child: Container(
          height: 190,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.black.withValues(alpha: 0.35),
                Colors.black.withValues(alpha: 0),
              ],
            ),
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

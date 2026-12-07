import 'dart:ui' show ImageFilter;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

// How a story's photograph arrives, on every screen that shows one: its small
// copy blurred, a light passing over it, then the photograph fading in. This
// file is the only place that decides it, so a change here changes every
// screen. A new screen shows its photographs with [LoadingPhoto].

/// Marks what stands where a photograph is still downloading.
const Key photoLoadingKey = ValueKey('photoLoading');

/// Marks the blurred small copy shown meanwhile.
const Key photoPreviewKey = ValueKey('photoPreview');

/// How long the loading layer takes to give way to the photograph, and how: it
/// lies on top and holds while the photograph arrives under it. With the
/// default curves both were half clear at once and the ground showed through.
const Duration _reveal = Duration(milliseconds: 450);
const Curve _revealIn = Curves.easeOutCubic;
const Curve _revealOut = Curves.easeInCubic;

/// The width the small copy is decoded at: it is only ever seen blurred.
const int _previewWidth = 120;
const double _previewBlur = 18;

/// One pass of the light across the frame, and the light itself: faint over a
/// dark ground, stronger over a light one, where a faint one would not be seen.
const Duration _sweep = Duration(milliseconds: 1800);
const Color _lightOnDark = Color(0x2EFFFFFF);
const Color _lightOnLight = Color(0xCCFFFFFF);

/// A story's photograph from the network, loading the app's way.
class LoadingPhoto extends StatelessWidget {
  final String url;

  /// The small copy of [url], shown blurred until [url] has arrived. A list row
  /// that draws the small copy itself passes it all the same: there is nothing
  /// to preview then, and it is left out.
  final String? previewUrl;

  final BoxFit? fit;

  /// Where the photograph sits in its frame; the preview sits there too, so it
  /// does not shift as it sharpens.
  final Alignment alignment;

  final int? memCacheWidth;

  /// What lies under the light; leave out where the frame has a dark ground of
  /// its own.
  final Color? ground;

  /// Draws the photograph once it has arrived, in place of [fit].
  final ImageWidgetBuilder? imageBuilder;

  /// What stands in for a photograph that cannot be had.
  final WidgetBuilder? errorBuilder;

  const LoadingPhoto({
    super.key,
    required this.url,
    this.previewUrl,
    this.fit,
    this.alignment = Alignment.center,
    this.memCacheWidth,
    this.ground,
    this.imageBuilder,
    this.errorBuilder,
  });

  /// A small copy as it is drawn while loading, for fetching it ahead of its
  /// story.
  static ImageProvider previewImage(String url) => ResizeImage.resizeIfNeeded(
    _previewWidth,
    null,
    CachedNetworkImageProvider(url),
  );

  @override
  Widget build(BuildContext context) => CachedNetworkImage(
    imageUrl: url,
    fit: fit,
    alignment: alignment,
    memCacheWidth: memCacheWidth,
    imageBuilder: imageBuilder,
    placeholder: (_, _) => _Loading(
      previewUrl: previewUrl == url ? null : previewUrl,
      alignment: alignment,
      ground: ground,
    ),
    fadeInDuration: _reveal,
    fadeOutDuration: _reveal,
    fadeInCurve: _revealIn,
    fadeOutCurve: _revealOut,
    errorWidget: (context, _, _) =>
        errorBuilder?.call(context) ??
        ColoredBox(color: ground ?? Colors.transparent),
    // A file that downloaded but would not decode stays in the disk cache for
    // its max-age, a year for library photos, so replacing it on the server
    // fixed nothing on a phone that had already fetched it. A JPEG XL saved as
    // ".jpg" decoded on iPhone and never on Android.
    errorListener: (_) => CachedNetworkImage.evictFromCache(url),
  );
}

/// The same light on its own, for a frame whose photograph is not known yet:
/// the card of a story that is still being fetched.
class PhotoLoading extends StatelessWidget {
  final Color? ground;

  const PhotoLoading({super.key, this.ground});

  @override
  Widget build(BuildContext context) =>
      _Loading(previewUrl: null, alignment: Alignment.center, ground: ground);
}

/// What stands where the photograph is downloading: its small copy, blurred,
/// under a passing light, and the light alone where there is no small copy.
class _Loading extends StatelessWidget {
  final String? previewUrl;
  final Alignment alignment;
  final Color? ground;

  const _Loading({
    required this.previewUrl,
    required this.alignment,
    required this.ground,
  });

  @override
  Widget build(BuildContext context) {
    final preview = previewUrl?.trim() ?? '';
    final under = ground;
    final onLight = under != null && under.computeLuminance() > 0.5;
    final layer = ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (preview.isNotEmpty)
            // Its own layer, so the light above does not redo the blur on
            // every frame.
            RepaintBoundary(
              // Drawn a little large: a blur thins out towards its edges.
              child: Transform.scale(
                scale: 1.15,
                child: ImageFiltered(
                  imageFilter: ImageFilter.blur(
                    sigmaX: _previewBlur,
                    sigmaY: _previewBlur,
                  ),
                  child: CachedNetworkImage(
                    key: photoPreviewKey,
                    imageUrl: preview,
                    fit: BoxFit.cover,
                    alignment: alignment,
                    memCacheWidth: _previewWidth,
                    fadeInDuration: const Duration(milliseconds: 120),
                    placeholder: (_, _) => const SizedBox.shrink(),
                    errorWidget: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
              ),
            ),
          // Over a blurred photograph the faint light is the one that reads.
          _Light(
            color: onLight && preview.isEmpty ? _lightOnLight : _lightOnDark,
          ),
        ],
      ),
    );
    return IgnorePointer(
      key: photoLoadingKey,
      child: under == null ? layer : ColoredBox(color: under, child: layer),
    );
  }
}

/// A soft band of light crossing the frame, left to right, over and over.
/// Nothing at all for a reader who has asked the phone for less motion.
class _Light extends StatefulWidget {
  final Color color;

  const _Light({required this.color});

  @override
  State<_Light> createState() => _LightState();
}

class _LightState extends State<_Light> with SingleTickerProviderStateMixin {
  late final AnimationController _travel = AnimationController(
    vsync: this,
    duration: _sweep,
  );
  bool _still = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.disableAnimationsOf(context);
    if (_still) {
      _travel.stop();
    } else if (!_travel.isAnimating) {
      _travel.repeat();
    }
  }

  @override
  void dispose() {
    _travel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_still) return const SizedBox.shrink();
    final clear = widget.color.withValues(alpha: 0);
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _travel,
        builder: (_, band) => FractionalTranslation(
          translation: Offset(_travel.value * 2 - 1, 0),
          child: band,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: const Alignment(-1, -0.3),
              end: const Alignment(1, 0.3),
              colors: [clear, widget.color, clear],
              stops: const [0.3, 0.5, 0.7],
            ),
          ),
        ),
      ),
    );
  }
}

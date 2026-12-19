import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/widgets.dart';

import '../data/pulse_event.dart';

/// A Pulse picture: the smaller copy the storage makes of it, kept on the
/// device. Where no copy can be had, the picture itself.
class PulsePhoto extends StatelessWidget {
  final String imageUrl;
  final BoxFit? fit;
  final Alignment alignment;
  final double? width, height;
  final Duration fadeInDuration;
  final Duration? fadeOutDuration;
  final PlaceholderWidgetBuilder? placeholder;
  final LoadingErrorWidgetBuilder? errorWidget;

  const PulsePhoto({
    super.key,
    required this.imageUrl,
    this.fit,
    this.alignment = Alignment.center,
    this.width,
    this.height,
    this.fadeInDuration = const Duration(milliseconds: 150),
    this.fadeOutDuration = const Duration(milliseconds: 150),
    this.placeholder,
    this.errorWidget,
  });

  /// Small copies that could not be had since the app started. Asked for again,
  /// each made the picture blink back to loading on every visit.
  static final Set<String> _missing = {};

  Widget _image(String url, LoadingErrorWidgetBuilder? onError) =>
      CachedNetworkImage(
        imageUrl: url,
        fit: fit,
        alignment: alignment,
        width: width,
        height: height,
        // Decoded no larger than a card needs, so that pictures already seen
        // stay in memory and are drawn at once.
        memCacheWidth: 1080,
        fadeInDuration: fadeInDuration,
        fadeOutDuration: fadeOutDuration,
        placeholder: placeholder,
        errorWidget: onError,
      );

  @override
  Widget build(BuildContext context) {
    if (imageUrl.startsWith('assets/')) {
      return Image.asset(
        imageUrl, fit: fit, alignment: alignment, width: width, height: height,
        errorBuilder: (context, error, stack) =>
            errorWidget?.call(context, imageUrl, error) ?? const SizedBox.shrink(),
      );
    }
    final small = pulsePhoto(imageUrl);
    return small == imageUrl || _missing.contains(small)
        ? _image(imageUrl, errorWidget)
        : _image(small, (_, _, _) {
            _missing.add(small);
            return _image(imageUrl, errorWidget);
          });
  }
}

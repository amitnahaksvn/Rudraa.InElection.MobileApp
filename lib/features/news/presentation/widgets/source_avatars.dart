import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:in_election/core/theme/script_fonts.dart';
import 'package:image/image.dart' as img;

import '../../domain/entities/news_article.dart';
import '../../../../core/localization/app_localizations.dart';

/// The publishers that reported an event, as overlapping circles.
///
/// A row of channel marks says how widely something was covered faster than a
/// number does, and it says *who* covered it — which, for political news, is
/// most of what a reader wants to know before they pick a report to read.
class SourceAvatars extends StatelessWidget {
  final List<NewsArticleSource> sources;

  /// Circle diameter. The overlap is a third of this.
  final double size;

  /// How many marks to draw before the rest become a count.
  final int maxShown;

  /// Whether to caption the row with the number of publishers. Off where the
  /// row stands beside a publisher's name, which already says who it is.
  final bool showCount;
  final Color? countColor;
  final ValueChanged<NewsArticleSource>? onSourceTap;

  const SourceAvatars({
    super.key,
    required this.sources,
    this.size = 22,
    this.maxShown = 4,
    this.showCount = true,
    this.countColor,
    this.onSourceTap,
  });

  @override
  Widget build(BuildContext context) {
    if (sources.isEmpty) return const SizedBox.shrink();
    final shown = sources.take(maxShown).toList();
    final overlap = size / 3;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: size,
          width: size + (shown.length - 1) * (size - overlap),
          child: Stack(
            children: [
              // Drawn right to left so each mark laps over the one after it,
              // which puts the first publisher on top rather than buried.
              for (var i = shown.length - 1; i >= 0; i--)
                Positioned(
                  left: i * (size - overlap),
                  child: onSourceTap == null
                      ? _Avatar(source: shown[i], size: size)
                      : Tooltip(
                          message: shown[i].name.isEmpty
                              ? (shown[i].host ?? tr('Source'))
                              : shown[i].name,
                          child: Semantics(
                            button: true,
                            label: trf('Read {source}', {
                              'source': shown[i].name,
                            }),
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => onSourceTap!(shown[i]),
                              child: _Avatar(source: shown[i], size: size),
                            ),
                          ),
                        ),
                ),
            ],
          ),
        ),
        if (showCount) ...[
          const SizedBox(width: 8),
          Text(
            sources.length == 1
                ? tr('1 source')
                : trf('{n} sources', {'n': '${sources.length}'}),
            style: GoogleFonts.inter(
              color: countColor ?? Colors.white60,
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ],
    );
  }
}

/// One publisher's mark: its own favicon where it serves one, otherwise its
/// initial on a colour derived from its name.
///
/// The favicon comes from the publisher's own domain rather than from a
/// favicon-fetching service, which would mean telling a third party which
/// political outlets this reader is looking at.
class _Avatar extends StatelessWidget {
  final NewsArticleSource source;
  final double size;

  /// A rounded square rather than a circle, for a row of marks that are each
  /// their own button rather than one overlapping cluster.
  final bool square;

  const _Avatar({
    required this.source,
    required this.size,
    this.square = false,
  });

  @override
  Widget build(BuildContext context) {
    final host = source.host;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: square ? BoxShape.rectangle : BoxShape.circle,
        borderRadius: square ? BorderRadius.circular(size * 0.22) : null,
        color: _tint(source.name),
        border: square
            ? null
            : Border.all(color: const Color(0xFF101D1E), width: 1.5),
      ),
      clipBehavior: Clip.antiAlias,
      child: host == null
          ? _Initial(name: source.name, size: size)
          : _Favicon(host: host, name: source.name, size: size),
    );
  }
}

/// One publisher's mark on its own, as a rounded square: its favicon, or its
/// initial on the same colour it has everywhere else in the app.
class SourceMark extends StatelessWidget {
  final NewsArticleSource source;
  final double size;

  const SourceMark({super.key, required this.source, this.size = 40});

  @override
  Widget build(BuildContext context) =>
      _Avatar(source: source, size: size, square: true);
}

/// A publisher's mark, decoded from its favicon before falling back to its
/// initial.
///
/// `/favicon.ico` is usually a genuine Windows icon container, a format
/// `dart:ui`'s image codec can't decode — it renders blank instead of
/// raising a catchable error. [img.decodeImage] reads the container
/// ourselves; the PNG it's re-encoded to is then something Flutter can
/// display. A few publishers' favicons decode fine but are themselves
/// empty (fully transparent), so those are treated the same as a decode
/// failure rather than shown as a blank square.
class _Favicon extends StatelessWidget {
  final String host;
  final String name;
  final double size;

  const _Favicon({required this.host, required this.name, required this.size});

  // Keyed by host and reused across rebuilds: FutureBuilder resets to its
  // waiting state — the initial-letter fallback — whenever it's handed a new
  // Future instance, so a fresh Future on every build made the mark flicker
  // between letter and image each time the surrounding list rebuilt.
  static final _cache = <String, Future<Uint8List?>>{};

  static Future<Uint8List?> _load(String host) =>
      _cache.putIfAbsent(host, () => _fetch(host));

  static Future<Uint8List?> _fetch(String host) async {
    try {
      final file = await DefaultCacheManager().getSingleFile(
        'https://$host/favicon.ico',
      );
      final decoded = img.decodeImage(await file.readAsBytes());
      if (decoded == null) return null;
      // An .ico embedding several sizes decodes as an "animation" — one frame
      // per size, each a different width and height. Encoding that whole
      // animated, inconsistently-sized object as a PNG produced a file
      // Flutter's codec couldn't play back cleanly: it rendered as flickering
      // noise instead of a still icon. The largest size is what a favicon is
      // for, so only that frame is kept.
      final frame = decoded.hasAnimation
          ? img.Image.from(
              decoded.frames.reduce(
                (a, b) => a.width * a.height >= b.width * b.height ? a : b,
              ),
              noAnimation: true,
            )
          : decoded;
      if (_looksLikeAnIcon(frame) && _hasVisibleContent(frame)) {
        return img.encodePng(frame);
      }
    } catch (_) {
      // Falls through to the initial-letter mark below.
    }
    return null;
  }

  /// False for dimensions no real favicon has — the shape a truncated or
  /// otherwise corrupt download decodes into, since a partial file can still
  /// parse as a tiny or wildly non-square "image" instead of failing outright.
  static bool _looksLikeAnIcon(img.Image decoded) {
    final w = decoded.width, h = decoded.height;
    if (w < 8 || h < 8 || w > 1024 || h > 1024) return false;
    return w <= h * 2 && h <= w * 2;
  }

  /// False for an icon that decodes but is itself essentially blank — a
  /// placeholder some publishers serve rather than an omitted favicon.
  static bool _hasVisibleContent(img.Image decoded) {
    var opaque = 0;
    final threshold = decoded.width * decoded.height * 0.02;
    for (final pixel in decoded) {
      if (pixel.a > 10 && ++opaque > threshold) return true;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Uint8List?>(
    future: _load(host),
    builder: (context, snapshot) {
      final bytes = snapshot.data;
      if (bytes == null) return _Initial(name: name, size: size);
      return Image.memory(
        bytes,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _Initial(name: name, size: size),
      );
    },
  );
}

class _Initial extends StatelessWidget {
  final String name;
  final double size;

  const _Initial({required this.name, required this.size});

  @override
  Widget build(BuildContext context) => Center(
    child: Text(
      name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase(),
      style: GoogleFonts.inter(
        color: Colors.white,
        fontSize: size * 0.5,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

/// A stable colour per publisher, so the same outlet keeps the same mark down
/// the timeline instead of changing colour between events.
Color _tint(String name) {
  const palette = [
    Color(0xFF2F6F68),
    Color(0xFF4A5C86),
    Color(0xFF7A4F63),
    Color(0xFF5E6B3C),
    Color(0xFF7A5C36),
    Color(0xFF3F5F7A),
  ];
  var hash = 0;
  for (final unit in name.codeUnits) {
    hash = (hash * 31 + unit) & 0x7fffffff;
  }
  return palette[hash % palette.length];
}

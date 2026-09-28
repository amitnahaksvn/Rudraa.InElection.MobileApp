import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../domain/entities/news_article.dart';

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
                              ? (shown[i].host ?? 'Source')
                              : shown[i].name,
                          child: Semantics(
                            button: true,
                            label: 'Read ${shown[i].name}',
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
            sources.length == 1 ? '1 source' : '${sources.length} sources',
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
          : CachedNetworkImage(
              imageUrl: 'https://$host/favicon.ico',
              fit: BoxFit.cover,
              placeholder: (_, _) => _Initial(name: source.name, size: size),
              errorWidget: (_, _, _) => _Initial(name: source.name, size: size),
            ),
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

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../domain/entities/news_article.dart';
import 'story_timeline_sheet.dart';

/// The way into a story's chronology as a card: how many developments there
/// are, and pictures from a few of them.
///
/// It is as tall with no pictures as with them, so that the story above does not
/// move when they arrive.
class StorySoFarCard extends StatelessWidget {
  final NewsArticle article;
  final List<String> photos;
  final bool dark;
  final Color accent;

  /// Set closer, on a short screen.
  final bool compact;

  /// Sits beside the card, outside the tap that opens the chronology.
  final Widget? trailing;

  const StorySoFarCard({
    super.key,
    required this.article,
    required this.photos,
    required this.dark,
    required this.accent,
    this.compact = false,
    this.trailing,
  });

  /// How much of each picture the next one leaves showing.
  static const double _step = 0.68;

  @override
  Widget build(BuildContext context) {
    final photoSize = compact ? 30.0 : 36.0;
    final ink = dark ? Colors.white : const Color(0xFF0B2A3A);
    final onAccent = dark ? const Color(0xFF04212C) : Colors.white;
    final card = Material(
      // Filled and edged as the Pulse tiles are.
      color: accent.withValues(alpha: dark ? 0.16 : 0.08),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: accent.withValues(alpha: dark ? 0.6 : 0.35)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => showStoryTimeline(context, article),
        child: Padding(
          padding: EdgeInsets.fromLTRB(12, compact ? 5 : 7, 8, compact ? 5 : 7),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      tr('STORY SO FAR'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: accent,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.7,
                      ),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(
                        trf('{n} developments', {'n': '${article.eventCount}'}),
                        maxLines: 1,
                        style: TextStyle(
                          color: ink,
                          fontSize: 12.5,
                          height: 1.2,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: photos.isEmpty
                    ? 0
                    : photoSize * (1 + _step * (photos.length - 1)),
                height: photoSize,
                child: Stack(
                  children: [
                    // Laid down from the last, so the newest lies on top.
                    for (var i = photos.length - 1; i >= 0; i--)
                      Positioned(
                        left: photoSize * _step * i,
                        child: _photo(photos[i], photoSize),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: accent,
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.chevron_right, size: 20, color: onAccent),
              ),
            ],
          ),
        ),
      ),
    );
    return Padding(
      padding: EdgeInsets.only(top: compact ? 4 : 8),
      child: Row(
        children: [
          Expanded(child: card),
          if (trailing != null) ...[const SizedBox(width: 10), trailing!],
        ],
      ),
    );
  }

  Widget _photo(String url, double size) {
    final ground = dark ? const Color(0xFF012A40) : Colors.white;
    return Container(
      width: size,
      height: size,
      // The ring that parts one picture from the next.
      padding: const EdgeInsets.all(1.5),
      decoration: BoxDecoration(
        color: ground,
        borderRadius: BorderRadius.circular(10),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8.5),
        child: CachedNetworkImage(
          imageUrl: url,
          fit: BoxFit.cover,
          memCacheWidth: 180,
          placeholder: (_, _) =>
              ColoredBox(color: accent.withValues(alpha: 0.2)),
          errorWidget: (_, _, _) =>
              ColoredBox(color: accent.withValues(alpha: 0.2)),
        ),
      ),
    );
  }
}

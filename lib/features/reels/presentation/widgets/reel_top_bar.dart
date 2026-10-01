import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';

class ReelTopBar extends StatelessWidget {
  final bool isDark;
  final AppColorScheme colors;
  final bool overPhoto;
  final VoidCallback onSearchTap;
  static const double contentHeight = 88;

  const ReelTopBar({
    super.key,
    required this.isDark,
    required this.colors,
    required this.overPhoto,
    required this.onSearchTap,
    this.onSummaryTap,
    this.refreshing = false,
  });

  /// Opens the week's politics summary; no pill when null.
  final VoidCallback? onSummaryTap;

  /// Whether the feed is reloading behind this bar.
  final bool refreshing;

  /// One row, not two: the week's summary and search.
  ///
  /// The app's own name used to take a row of its own above the tab. It told a
  /// reader looking at the app which app they had open, and it did it over the
  /// top third of every photograph. The "For you" tab went the same way: with
  /// no other tab beside it, it named the only feed there is.
  @override
  Widget build(BuildContext context) {
    // White only reads against the article photo's dark scrim. While the feed
    // is still loading, or when nothing with a photo sits behind the bar, the
    // background is the theme's own, so the chrome takes the theme's ink.
    final chrome = overPhoto ? Colors.white : colors.ink;
    final progress = overPhoto ? const Color(0xFF86E6F2) : colors.accent;
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 4, 12, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (onSummaryTap != null)
                  _SummaryPill(
                    color: chrome,
                    overPhoto: overPhoto,
                    onTap: onSummaryTap!,
                  ),
                const Spacer(),
                IconButton(
                  tooltip: 'Search the feed',
                  onPressed: onSearchTap,
                  icon: Icon(Icons.search, color: chrome, size: 26),
                ),
              ],
            ),
            // A hairline while the feed reloads, so a Home tap is visibly doing
            // something during the fetch instead of appearing to do nothing and
            // then replacing the screen.
            SizedBox(
              height: 2,
              child: refreshing
                  ? LinearProgressIndicator(
                      minHeight: 2,
                      backgroundColor: Colors.transparent,
                      valueColor: AlwaysStoppedAnimation(progress),
                    )
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}

/// "This Week", outlined, opening the weekly politics summary.
class _SummaryPill extends StatelessWidget {
  final Color color;
  final bool overPhoto;
  final VoidCallback onTap;

  const _SummaryPill({
    required this.color,
    required this.overPhoto,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Semantics(
      button: true,
      label: 'This week in politics',
      excludeSemantics: true,
      child: Material(
        color: overPhoto ? const Color(0x40001A28) : Colors.transparent,
        shape: StadiumBorder(
          side: BorderSide(color: color.withValues(alpha: 0.7)),
        ),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 7, 14, 7),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.auto_awesome_rounded, color: color, size: 17),
                const SizedBox(width: 6),
                Text(
                  'This Week',
                  style: TextStyle(
                    color: color,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    height: 1.1,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

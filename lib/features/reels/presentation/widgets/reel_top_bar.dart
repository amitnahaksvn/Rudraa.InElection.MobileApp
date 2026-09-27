import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';

class ReelTopBar extends StatelessWidget {
  final bool isDark;
  final AppColorScheme colors;
  final bool overPhoto;
  final int activeTab;
  final ValueChanged<int> onTabChanged;
  final VoidCallback onSearchTap;
  static const double contentHeight = 88;

  const ReelTopBar({
    super.key,
    required this.isDark,
    required this.colors,
    required this.overPhoto,
    required this.activeTab,
    required this.onTabChanged,
    required this.onSearchTap,
    this.refreshing = false,
  });

  /// Whether the feed is reloading behind this bar.
  final bool refreshing;

  /// One row, not two.
  ///
  /// The app's own name used to take a row of its own above the tab. It told a
  /// reader looking at the app which app they had open, and it did it over the
  /// top third of every photograph — so the tab and the search button now share
  /// that row and the picture keeps the height.
  @override
  Widget build(BuildContext context) {
    // White only reads against the article photo's dark scrim. While the feed
    // is still loading, or when nothing with a photo sits behind the bar, the
    // background is the theme's own, so the chrome takes the theme's ink.
    final chrome = overPhoto ? Colors.white : colors.ink;
    final underline = overPhoto ? const Color(0xFF60E5D9) : colors.accent;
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
                InkWell(
                  onTap: () => onTabChanged(0),
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'For you',
                          style: AppTypography.bodyMed(chrome, size: 14),
                        ),
                        const SizedBox(height: 6),
                        Container(width: 44, height: 2, color: underline),
                      ],
                    ),
                  ),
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
                      valueColor: AlwaysStoppedAnimation(underline),
                    )
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../news/domain/entities/feed_tab.dart';

class ReelTopBar extends StatelessWidget {
  final bool isDark;
  final AppColorScheme colors;
  final bool overPhoto;

  /// Opens the feed's search; no search button when null.
  final VoidCallback? onSearchTap;

  /// Opens the notification inbox; no bell when null. [inboxUnread] puts a
  /// dot on it.
  final VoidCallback? onInboxTap;
  final bool inboxUnread;

  /// Key of the bell, for tests and the tour.
  static const inboxKey = ValueKey('feed-inbox-button');

  /// The feed tab on screen, and what choosing one does. No tabs when
  /// [onTabSelected] is null.
  final FeedTab tab;
  final ValueChanged<FeedTab>? onTabSelected;
  static const double contentHeight = 88;

  const ReelTopBar({
    super.key,
    required this.isDark,
    required this.colors,
    required this.overPhoto,
    this.onSearchTap,
    this.onInboxTap,
    this.inboxUnread = false,
    this.refreshing = false,
    this.tab = FeedTab.forYou,
    this.onTabSelected,
  });

  /// Whether the feed is reloading behind this bar.
  final bool refreshing;

  /// One row, not two. The week's summary moved to the bottom menu's middle
  /// button.
  ///
  /// The app's own name used to take a row of its own above the tabs. It told
  /// a reader looking at the app which app they had open, and it did it over
  /// the top third of every photograph. The tabs are the row: For You,
  /// Following, Top Stories and Good News, scrolling sideways where a long
  /// language does not fit them across.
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
        padding: EdgeInsets.fromLTRB(onTabSelected == null ? 22 : 8, 4, 12, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (onTabSelected != null)
                  Expanded(
                    child: _FeedTabs(
                      selected: tab,
                      chrome: chrome,
                      indicator: overPhoto ? Colors.white : colors.accent,
                      onSelected: onTabSelected!,
                    ),
                  )
                else
                  const Spacer(),
                if (onSearchTap != null)
                  IconButton(
                    tooltip: tr('Search news'),
                    onPressed: onSearchTap,
                    visualDensity: VisualDensity.compact,
                    constraints: const BoxConstraints.tightFor(
                      width: 40,
                      height: 44,
                    ),
                    padding: EdgeInsets.zero,
                    icon: Icon(Icons.search, color: chrome, size: 25),
                  ),
                if (onInboxTap != null)
                  IconButton(
                    key: inboxKey,
                    tooltip: tr('Notifications'),
                    onPressed: onInboxTap,
                    visualDensity: VisualDensity.compact,
                    constraints: const BoxConstraints.tightFor(
                      width: 40,
                      height: 44,
                    ),
                    padding: EdgeInsets.zero,
                    icon: Badge(
                      isLabelVisible: inboxUnread,
                      smallSize: 9,
                      backgroundColor: const Color(0xFFE5484D),
                      child: Icon(
                        Icons.notifications_none_rounded,
                        color: chrome,
                        size: 25,
                      ),
                    ),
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

/// The feed's tabs: the chosen one bold and underlined, as on X. All of them
/// always show whole: where the labels are wider than the bar (Telugu on a
/// small phone) the row is scaled down to fit rather than cut off at the edge.
class _FeedTabs extends StatelessWidget {
  final FeedTab selected;
  final Color chrome;
  final Color indicator;
  final ValueChanged<FeedTab> onSelected;

  const _FeedTabs({
    required this.selected,
    required this.chrome,
    required this.indicator,
    required this.onSelected,
  });

  static Key keyOf(FeedTab tab) => ValueKey('feedTab-${tab.name}');

  @override
  Widget build(BuildContext context) {
    // Over a photograph, a soft shadow keeps the words legible on a bright sky.
    final shadows = chrome == Colors.white
        ? const [
            Shadow(color: Color(0xB3000000), blurRadius: 3),
            Shadow(color: Color(0x80000000), blurRadius: 10),
          ]
        : null;
    return SizedBox(
      height: 44,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.bottomLeft,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final tab in FeedTab.values)
              Semantics(
                selected: tab == selected,
                button: true,
                child: InkWell(
                  key: keyOf(tab),
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => onSelected(tab),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          tab.label,
                          maxLines: 1,
                          softWrap: false,
                          style: TextStyle(
                            color: tab == selected
                                ? chrome
                                : chrome.withValues(alpha: 0.92),
                            fontSize: 16,
                            fontWeight: tab == selected
                                ? FontWeight.w800
                                : FontWeight.w600,
                            shadows: shadows,
                          ),
                        ),
                        const SizedBox(height: 6),
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          height: 3,
                          width: tab == selected ? 28 : 0,
                          decoration: BoxDecoration(
                            color: indicator,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        const SizedBox(height: 4),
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

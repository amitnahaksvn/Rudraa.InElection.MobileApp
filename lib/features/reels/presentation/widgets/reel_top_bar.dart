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

  /// The week's summary moved to the bottom menu's middle
  /// button.
  ///
  /// The app's own name used to take a row of its own above the tabs. It told
  /// a reader looking at the app which app they had open, and it did it over
  /// the top third of every photograph. The tabs share one row with search and
  /// the bell, and scroll sideways under them.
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
            // One row: the tabs scroll, search and the bell stay put.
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

/// The feed's tabs: the chosen one bold and underlined, as on X. They scroll
/// sideways, and the chosen one is brought into view however it was chosen (a
/// tap or a swipe across the page).
class _FeedTabs extends StatefulWidget {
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
  State<_FeedTabs> createState() => _FeedTabsState();
}

class _FeedTabsState extends State<_FeedTabs> {
  final _keys = {for (final tab in FeedTab.values) tab: GlobalKey()};

  @override
  void initState() {
    super.initState();
    _reveal(Duration.zero);
  }

  @override
  void didUpdateWidget(_FeedTabs old) {
    super.didUpdateWidget(old);
    if (old.selected != widget.selected) {
      _reveal(const Duration(milliseconds: 220));
    }
  }

  void _reveal(Duration duration) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final context = _keys[widget.selected]?.currentContext;
      if (context == null || !context.mounted) return;
      Scrollable.ensureVisible(context, alignment: 0.5, duration: duration);
    });
  }

  @override
  Widget build(BuildContext context) {
    final chrome = widget.chrome;
    // Over a photograph, a soft shadow keeps the words legible on a bright sky.
    final shadows = chrome == Colors.white
        ? const [
            Shadow(color: Color(0xB3000000), blurRadius: 3),
            Shadow(color: Color(0x80000000), blurRadius: 10),
          ]
        : null;
    return SizedBox(
      height: 44,
      // A tab half out of view fades away rather than ending mid-letter.
      child: ShaderMask(
        blendMode: BlendMode.dstIn,
        shaderCallback: (bounds) => const LinearGradient(
          colors: [
            Color(0x00000000),
            Color(0xFF000000),
            Color(0xFF000000),
            Color(0x00000000),
          ],
          stops: [0, 0.05, 0.95, 1],
        ).createShader(bounds),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final tab in FeedTab.values)
                Semantics(
                  key: _keys[tab],
                  selected: tab == widget.selected,
                  button: true,
                  child: InkWell(
                    key: _FeedTabs.keyOf(tab),
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => widget.onSelected(tab),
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
                              color: tab == widget.selected
                                  ? chrome
                                  : chrome.withValues(alpha: 0.92),
                              fontSize: 16,
                              fontWeight: tab == widget.selected
                                  ? FontWeight.w800
                                  : FontWeight.w600,
                              shadows: shadows,
                            ),
                          ),
                          const SizedBox(height: 6),
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            height: 3,
                            width: tab == widget.selected ? 28 : 0,
                            decoration: BoxDecoration(
                              color: widget.indicator,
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
      ),
    );
  }
}

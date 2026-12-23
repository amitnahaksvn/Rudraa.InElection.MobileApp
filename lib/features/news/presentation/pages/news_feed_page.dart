import 'dart:async';
import '../../../../core/analytics/analytics.dart';
import 'dart:math';
import '../../../vitals/presentation/vitals_view.dart';
import '../../../watch/presentation/watch_next_view.dart';
import '../../../../core/storage/token_storage.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../reels/domain/entities/news_card.dart';
import '../../../reels/domain/entities/reel_card.dart';
import '../../../reels/presentation/bloc/reel_bloc.dart';
import '../../../reels/presentation/bloc/reel_event.dart';
import '../../../reels/presentation/bloc/reel_state.dart';
import '../../../reels/presentation/widgets/reel_top_bar.dart';
import '../../data/story_follows.dart';
import '../../data/story_photos.dart';
import '../../domain/entities/feed_tab.dart';
import '../../domain/entities/news_article.dart';
import '../article_actions.dart';
import '../deep_link_listener.dart';
import '../photo_prefetch.dart';
import '../widgets/immersive_article_view.dart';
import 'news_search_page.dart';
import '../../../ads/data/ads_config.dart';
import '../../../ads/data/direct_ads.dart';
import '../../../ads/data/feed_ad_layout.dart';
import '../../../ads/data/feed_ad_pool.dart';
import '../../../ads/data/story_badge_ads.dart';
import '../../../ads/presentation/feed_ad_page.dart';
import '../../../ads/presentation/story_ad_badge.dart';
import '../../../../core/notifications/push_notifications.dart';
import '../../../notifications/data/notification_inbox.dart';
import '../../../notifications/presentation/notification_inbox_page.dart';
import '../../../../core/widgets/civic_widgets.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/widgets/swipe_hint.dart';
import '../../data/around_you.dart';
import '../widgets/around_you_widgets.dart';
import '../../../../core/localization/names.dart';
import '../../../pulse/data/feed_pulse_plan.dart';
import '../../../pulse/data/pulse_event.dart';
import '../../../pulse/presentation/feed_pulse_page.dart';

/// Whether the feed's header offers search (the whole archive, served by
/// /api/NewsFeed/search). Flip to false to hide it again.
const bool kFeedSearchEnabled = true;

/// The app's home screen: one article filling the screen, swipe up for the next.
///
/// A full-bleed presentation only works one article at a time — a screen-filling
/// photo leaves no room for a second — so this pages rather than scrolls freely.
/// [PageView]'s own physics do the paging; the article's tap targets (photo,
/// headline, rail buttons) are discrete, so the gesture arena separates a tap from
/// a drag without the hand-rolled overlay this feed used to carry.
class NewsFeedPage extends StatefulWidget {
  static const standbyInterval = Duration(minutes: 30);
  final DateTime Function()? now;
  const NewsFeedPage({super.key, this.now});

  @override
  State<NewsFeedPage> createState() => _NewsFeedPageState();
}

class _NewsFeedPageState extends State<NewsFeedPage>
    with WidgetsBindingObserver {
  DateTime? _backgroundedAt;

  /// Whether the pager is on an ad page (the header then has no photo behind it).
  final ValueNotifier<bool?> _adPhoto = ValueNotifier(null);

  /// Whether the page on screen has the whole of it: an ad or a Pulse topic,
  /// with the feed's tabs out of the way.
  final ValueNotifier<bool> _fullScreen = ValueNotifier(false);

  /// [DeepLinkListener.opens] when the app went to the background.
  int _opensAtBackground = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    NotificationInbox.refresh();
    PushNotifications.receivedWhileOpen.addListener(_alertArrived);
  }

  // The API records an alert before sending it, so asking now finds it.
  void _alertArrived() => NotificationInbox.refresh();

  @override
  void dispose() {
    PushNotifications.receivedWhileOpen.removeListener(_alertArrived);
    _adPhoto.dispose();
    _fullScreen.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final now = (widget.now ?? DateTime.now)();
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      if (_backgroundedAt == null) {
        _backgroundedAt = now;
        _opensAtBackground = DeepLinkListener.opens;
      }
    } else if (state == AppLifecycleState.resumed) {
      NotificationInbox.refresh();
      if (TokenStorage.token != null && !TokenStorage.isAuthenticated) {
        TokenStorage.clear(expired: true);
      }
      final since = _backgroundedAt;
      _backgroundedAt = null;
      context.read<ReelBloc>().add(const ReelResumed());
      if (since == null ||
          now.difference(since) < NewsFeedPage.standbyInterval) {
        return;
      }
      // Away this long, the other tabs are stale too: they load afresh when
      // next opened rather than coming back where the reader left them.
      context.read<ReelBloc>().add(const ReelLeftTabsExpired());
      // A tapped alert or link that brought the app back has already been
      // opened, just before this resume. A story is already the first card of
      // a fresh For You; a page is kept, and only the feed underneath is
      // brought up to date.
      if (DeepLinkListener.opens != _opensAtBackground) {
        if (!DeepLinkListener.lastOpenedStory) {
          context.read<ReelBloc>().add(const ReelNewsRequested());
        }
        return;
      }
      final feedRoute = ModalRoute.of(context);
      if (feedRoute == null) return;
      Navigator.of(
        context,
      ).popUntil((route) => route == feedRoute || route.isFirst);
      context.read<ReelBloc>().add(const ReelHomeReselected());
    }
  }

  Future<void> _refresh() async {
    final bloc = context.read<ReelBloc>();
    final finished =
        (bloc.state.refreshing
                ? bloc.stream
                : bloc.stream.skipWhile((state) => !state.refreshing))
            .firstWhere((state) => !state.refreshing);
    bloc.add(const ReelHomeReselected());
    await finished;
  }

  /// Switches tab. A tab already fetched has its first photo decoded first, so
  /// it draws on the first frame instead of the loading effect playing over the
  /// switch; the wait is capped so a slow photo never holds the tab back.
  Future<void> _selectTab(FeedTab tab) async {
    final bloc = context.read<ReelBloc>();
    final first = bloc.readyFirstStory(tab);
    if (first != null && first.hasFetchableImage) {
      await Future.any<void>([
        precachePhotos(context, [first.imageUrl]),
        Future<void>.delayed(const Duration(milliseconds: 150)),
      ]);
    }
    if (!mounted) return;
    // The page being left no longer says how the header reads.
    _adPhoto.value = null;
    _fullScreen.value = false;
    bloc.add(ReelFeedTabChanged(tab));
  }

  void _openSearch(ReelState state, AppColorScheme colors) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            NewsSearchPage(articles: _loadedArticles(state), colors: colors),
      ),
    );
  }

  /// Whether the card currently under the header is an article with a photo —
  /// the only case that paints a dark scrim for white chrome to read against.
  bool _articleBehindHeaderHasPhoto(ReelState state) {
    // `activeCard` indexes into `cards`, so it can't be read on an empty feed.
    if (state.cards.isEmpty) return false;
    final card = state.activeCard;
    if (card is! NewsCard) return false;
    return card.article.hasFetchableImage;
  }

  List<NewsArticle> _loadedArticles(ReelState state) => state.cards
      .whereType<NewsCard>()
      .map((c) => c.article)
      .toList(growable: false);

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ReelBloc, ReelState>(
      listener: (context, state) {
        final error = state.interactionError;
        if (error != null) {
          final colors = civicColors(context);
          ScaffoldMessenger.of(context)
            ..clearSnackBars()
            ..showSnackBar(
              SnackBar(
                content: Text(
                  error,
                  style: AppTypography.body(colors.onAccent, size: 13.5),
                ),
                backgroundColor: colors.ink,
                behavior: SnackBarBehavior.floating,
                duration: const Duration(seconds: 3),
              ),
            );
          context.read<ReelBloc>().add(const ReelInteractionErrorCleared());
        }
      },
      builder: (context, state) {
        final colors = civicColors(context);
        MixedFeedAdPool.dark = Theme.of(context).brightness == Brightness.dark;

        return ValueListenableBuilder<bool?>(
          valueListenable: _adPhoto,
          builder: (context, onAd, _) {
            // On an ad page the ad's own photo decides, not the story before it.
            final overPhoto = onAd ?? _articleBehindHeaderHasPhoto(state);
            return AnnotatedRegion<SystemUiOverlayStyle>(
              value:
                  ((Theme.of(context).brightness == Brightness.dark) ||
                              overPhoto
                          ? SystemUiOverlayStyle.light
                          : SystemUiOverlayStyle.dark)
                      .copyWith(
                        statusBarColor: Colors.transparent,
                        systemNavigationBarColor: colors.bg,
                        systemNavigationBarIconBrightness:
                            (Theme.of(context).brightness == Brightness.dark)
                            ? Brightness.light
                            : Brightness.dark,
                      ),
              child: Scaffold(
                backgroundColor: colors.page,
                body: Stack(
                  children: [
                    // The article runs edge to edge, behind the header. The bottom
                    // menu is the app shell's, below this page.
                    Positioned.fill(
                      child: RefreshIndicator(
                        onRefresh: _refresh,
                        edgeOffset: MediaQuery.paddingOf(context).top + 90,
                        color: colors.accent,
                        backgroundColor: colors.surface,
                        // A page of its own has nothing to pull for.
                        notificationPredicate: (n) =>
                            state.feedTab.isFeed &&
                            defaultScrollNotificationPredicate(n),
                        child: FeedTabSwipe(
                          tab: state.feedTab,
                          onTab: _selectTab,
                          child: _page(context, state, colors),
                        ),
                      ),
                    ),

                    // A soft dark fade under the tabs, so they read on a bright
                    // photograph. Only over a photo: elsewhere they take the
                    // theme's ink on the theme's page.
                    if (overPhoto)
                      Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        height: MediaQuery.paddingOf(context).top + 120,
                        child: _AwayOnFullScreen(
                          fullScreen: _fullScreen,
                          child: const IgnorePointer(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Color(0x8C000000),
                                    Color(0x00000000),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      child: _AwayOnFullScreen(
                        fullScreen: _fullScreen,
                        child: ValueListenableBuilder<bool>(
                          valueListenable: NotificationInbox.unread,
                          builder: (context, unread, _) => ReelTopBar(
                            isDark:
                                (Theme.of(context).brightness ==
                                Brightness.dark),
                            colors: colors,
                            // White chrome only reads against the article's own top scrim.
                            // Where there's no imagery behind the header — an empty
                            // feed, a user's own post, or an article that arrived
                            // without a photo — there's no scrim either, so it falls
                            // back to theme colours.
                            overPhoto: overPhoto,
                            refreshing: state.refreshing,
                            onSearchTap: kFeedSearchEnabled
                                ? () => _openSearch(state, colors)
                                : null,
                            onInboxTap: () =>
                                NotificationInboxPage.push(context),
                            inboxUnread: unread,
                            tab: state.feedTab,
                            onTabSelected: _selectTab,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  /// What fills the tab on screen.
  Widget _page(BuildContext context, ReelState state, AppColorScheme colors) {
    // Just under the header's one row.
    final topInset = MediaQuery.paddingOf(context).top + 58;
    return TabSlide(
      tab: state.feedTab,
      child: switch (state.feedTab) {
        FeedTab.vitals => VitalsView(topInset: topInset),
        FeedTab.watchNext => WatchNextView(topInset: topInset),
        _ => _body(state, colors),
      },
    );
  }

  /// The feed, cross-faded whenever it is replaced rather than appended to.
  ///
  /// A reload hands back a different list of stories and a different place in
  /// it. Scrolling the existing pager back to the top to meet it meant watching
  /// the old feed rewind and then seeing the stories change underneath — the
  /// "previous items, then the refreshed items" that made a Home tap look
  /// broken. Each generation of the feed instead gets its own pager, already at
  /// its first story, and the switcher dissolves one into the other.
  Widget _body(ReelState state, AppColorScheme colors) {
    return AnimatedSwitcher(
      // Another tab gets a switcher of its own, so it is not cross-faded here:
      // faded, the two tabs' photos and words showed through each other as a
      // flash. [TabSlide] moves one out and the other in.
      key: ValueKey(state.feedTab),
      duration: const Duration(milliseconds: 280),
      // Otherwise the outgoing feed is sized by the incoming one mid-fade,
      // which relays out every article on screen.
      layoutBuilder: (current, previous) =>
          Stack(fit: StackFit.expand, children: [...previous, ?current]),
      child: state.cards.isEmpty
          ? LayoutBuilder(
              key: const ValueKey('empty'),
              builder: (context, constraints) => SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                child: SizedBox(
                  height: constraints.maxHeight,
                  child: _EmptyFeed(
                    colors: colors,
                    tab: state.feedTab,
                    loading: state.loading || state.loadingMore,
                    failed: state.loadFailed,
                    hasMore: state.hasMore,
                  ),
                ),
              ),
            )
          : _FeedPager(
              key: ValueKey('feed-${state.feedToken}'),
              state: state,
              colors: colors,
              adPhoto: _adPhoto,
              fullScreen: _fullScreen,
            ),
    );
  }
}

/// Slides [child] up out of the way while a page has the whole screen.
class _AwayOnFullScreen extends StatelessWidget {
  final ValueNotifier<bool> fullScreen;
  final Widget child;

  const _AwayOnFullScreen({required this.fullScreen, required this.child});

  static const _duration = Duration(milliseconds: 220);

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: fullScreen,
    child: child,
    // Out of sight is out of reach too, for a finger and a screen reader.
    builder: (context, away, child) => IgnorePointer(
      ignoring: away,
      child: ExcludeSemantics(
        excluding: away,
        child: AnimatedSlide(
          offset: Offset(0, away ? -1 : 0),
          duration: _duration,
          curve: Curves.easeOut,
          child: AnimatedOpacity(
            opacity: away ? 0 : 1,
            duration: _duration,
            child: child,
          ),
        ),
      ),
    ),
  );
}

/// One generation of the feed, with the pager position that belongs to it.
///
/// Owns its own [PageController] so that a replaced feed cannot inherit the
/// scroll position of the feed it replaced, and so the outgoing pager keeps a
/// live controller for as long as it is still being drawn during the fade.
class _FeedPager extends StatefulWidget {
  final ReelState state;
  final AppColorScheme colors;

  /// Null on a story page; on an ad page, whether the ad has a photo.
  final ValueNotifier<bool?> adPhoto;

  /// Set on a page that hides the header.
  final ValueNotifier<bool> fullScreen;

  const _FeedPager({
    super.key,
    required this.state,
    required this.colors,
    required this.adPhoto,
    required this.fullScreen,
  });

  @override
  State<_FeedPager> createState() => _FeedPagerState();
}

class _FeedPagerState extends State<_FeedPager> {
  // At the story the bloc has active: the first for a fresh feed, the one the
  // reader left for a tab they come back to.
  late final PageController _pager = PageController(
    initialPage: widget.state.activeIndex,
  );

  /// How many stories ahead of the one on screen have their photo downloaded.
  static const int _photosAhead = 3;

  /// How many of those are also decoded; each holds a few MB of memory.
  static const int _photosDecodedAhead = 2;

  late int _current = widget.state.activeIndex;

  /// The pager's page, which differs from [_current] (a story index) once ad
  /// pages sit between stories.
  late int _page = widget.state.activeIndex;

  /// The pages between stories: ads, and on For You one Pulse topic at a time.
  /// Null while there are neither. See [FeedAdLayout].
  FeedAdLayout<Object>? _between;

  /// The ads ready to fill them; null on a tab without ads or while ads are off.
  FeedAdPool? _adPool;

  /// A Pulse page this many swipes away is built, off the screen, so that its
  /// data and pictures are in by the time it is swiped to.
  static const int _pulseBuiltAhead = 2;

  /// Whether the pager last built was keeping such a page.
  bool _builtNear = false;

  /// The topics already seen on the feed that starts with [_pulseFeed], so that
  /// coming back to the tab goes on with the next one.
  static String? _pulseFeed;
  static final Set<String> _pulseSeen = {};

  /// AdMob's small ads for stories with room for a badge.
  StoryBadgeAds? _adMobBadges;

  @override
  void initState() {
    super.initState();
    _prefetchAhead();
    AdsConfig.current.addListener(_setUpAds);
    _setUpAds();
    _placePulse();
    // A new feed opens on a story: not on the page the last one was left on.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      widget.adPhoto.value = null;
      widget.fullScreen.value = false;
    });
  }

  /// Puts the Pulse topics between For You's stories, once they are read.
  Future<void> _placePulse() async {
    if (widget.state.feedTab != FeedTab.forYou) return;
    final List<PulseEvent> all;
    try {
      all = await PulseEvent.load();
    } catch (_) {
      return;
    }
    if (!mounted || widget.state.cards.isEmpty) return;
    final feed = widget.state.cards.first.id;
    if (feed != _pulseFeed) {
      _pulseFeed = feed;
      _pulseSeen.clear();
    }
    final topics = [
      for (final event in FeedPulsePlan.pick(all))
        if (!_pulseSeen.contains(event.incidentId)) event,
    ];
    if (topics.isEmpty) return;
    final layout = _between ??= FeedAdLayout<Object>(
      AdsConfig.current.value.everyN,
      less: FeedAdLayout.varied,
    );
    final slots = FeedPulsePlan.slots(
      topics.length,
      Random(),
      from: _current,
      // Never where an ad is, or is going to be.
      taken: (story) =>
          layout.has(story) || (_adPool != null && layout.isSlot(story)),
    );
    setState(() {
      for (var i = 0; i < slots.length; i++) {
        layout.place(slots[i], topics[i]);
      }
    });
  }

  /// Starts ads for this feed once the configuration allows them on its tab.
  /// A feed already running keeps its layout; a later config change applies
  /// to the next feed (a refresh or a tab change).
  void _setUpAds() {
    if (_adPool != null) return;
    final config = AdsConfig.current.value;
    if (!config.showsOn(widget.state.feedTab)) return;
    (_between ??= FeedAdLayout<Object>(
      config.everyN,
      less: FeedAdLayout.varied,
    )).everyN = config.everyN;
    _adPool = FeedAdPool.create(config)..addListener(_placeAds);
    _adPool!.fill();
    if (config.adMobEnabled) {
      _adMobBadges = StoryBadgeAds(config)..addListener(_rebuild);
      _prepareBadges();
    }
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  /// Loads small ads for the stories here and just ahead; each shows its own
  /// only if its panel has the room.
  void _prepareBadges() {
    final cards = widget.state.cards;
    _adMobBadges?.prepare([
      for (var i = _current; i <= _current + 2 && i < cards.length; i++)
        if (cards[i] is NewsCard) i,
    ], _current);
  }

  Widget? _badgeWidget(int index) {
    final ad = _adMobBadges?.at(index);
    return ad == null ? null : AdMobStoryBadge(ad: ad);
  }

  /// Gives the next open slot ahead of the reader an ad, if one is ready.
  void _placeAds() {
    final ads = _between;
    final pool = _adPool;
    if (ads == null || pool == null || !mounted) return;
    final slot = ads.nextOpenSlot(widget.state.cards.length, _page);
    if (slot == null) return;
    final ad = pool.take();
    if (ad == null) return;
    setState(() => ads.place(slot, ad));
    // Several slots may be open (a page of stories just arrived).
    scheduleMicrotask(_placeAds);
  }

  /// The ad page last counted as seen, so settling on it twice is one view.
  int? _countedAdPage;

  /// Counts a direct ad as seen once the pager comes to rest on it: passing
  /// halfway through a drag (when [PageView.onPageChanged] fires) is not a view.
  void _countImpression() {
    if (!_pager.hasClients) return;
    final page = _pager.page?.round();
    if (page == null || page == _countedAdPage) return;
    final slot = _slotAt(page);
    _countedAdPage = slot.isAd ? page : null;
    if (slot.ad case DirectFeedAd(:final ad)) DirectAds.impression(ad);
  }

  /// Moves one page on (1) or back (-1).
  void _turn(int by) {
    const duration = Duration(milliseconds: 280);
    if (by > 0) {
      _pager.nextPage(duration: duration, curve: Curves.easeOut);
    } else {
      _pager.previousPage(duration: duration, curve: Curves.easeOut);
    }
  }

  bool _pulseNear(int page) {
    for (
      var p = max(0, page - _pulseBuiltAhead);
      p <= page + _pulseBuiltAhead && p < _pageCount;
      p++
    ) {
      if (_slotAt(p).ad is PulseEvent) return true;
    }
    return false;
  }

  int get _pageCount =>
      _between?.pageCount(widget.state.cards.length) ??
      widget.state.cards.length;

  FeedSlot<Object> _slotAt(int page) =>
      _between?.slotAt(page, widget.state.cards.length) ?? FeedSlot.story(page);

  @override
  void didUpdateWidget(covariant _FeedPager oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The next page of the feed arrived: its first stories are now "ahead".
    if (oldWidget.state.cards.length != widget.state.cards.length) {
      _prefetchAhead();
      WidgetsBinding.instance.addPostFrameCallback((_) => _placeAds());
    }
  }

  /// Starts the photos of the next few stories downloading while the reader
  /// is still on this one.
  void _prefetchAhead() {
    final cards = widget.state.cards;
    prefetchPhotos([
      for (
        var i = _current + 1;
        i <= _current + _photosAhead && i < cards.length;
        i++
      )
        // The preview first, being tiny, then the full photograph the story is drawn with.
        if (cards[i] case NewsCard(:final article)) ...[
          article.thumbnailUrl,
          article.imageUrl,
        ],
    ]);
    _prepareStoryPhotos();
    // After this frame: at the first story there is no screen size to read yet.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      precachePhotos(context, [
        for (
          var i = _current + 1;
          i <= _current + _photosDecodedAhead && i < cards.length;
          i++
        )
          if (cards[i] case NewsCard(:final article)) article.imageUrl,
      ]);
    });
  }

  /// Reads the pictures for the "Story so far" cards here and just ahead.
  void _prepareStoryPhotos() {
    final cards = widget.state.cards;
    for (var i = _current; i <= _current + 2 && i < cards.length; i++) {
      if (cards[i] case NewsCard(:final article)) {
        StoryPhotos.load(article).then((found) {
          if (!found || !mounted) return;
          prefetchPhotos(StoryPhotos.of(article));
          setState(() {});
        });
      }
    }
  }

  @override
  void dispose() {
    _adMobBadges?.dispose();
    AdsConfig.current.removeListener(_setUpAds);
    _adPool?.removeListener(_placeAds);
    _adPool?.dispose();
    for (final placed in _between?.placed ?? const <MapEntry<int, Object>>[]) {
      if (placed.value case final FeedAd ad) ad.dispose();
    }
    _pager.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    _builtNear = _pulseNear(_page);
    return Stack(
      children: [
        NotificationListener<ScrollEndNotification>(
          onNotification: (_) {
            _countImpression();
            return false;
          },
          child: PageView.builder(
            controller: _pager,
            physics: const AlwaysScrollableScrollPhysics(),
            scrollDirection: Axis.vertical,
            itemCount: _pageCount,
            allowImplicitScrolling: _builtNear,
            scrollCacheExtent: _builtNear
                ? const ScrollCacheExtent.viewport(_pulseBuiltAhead + 0.0)
                : null,
            // A story page is reported to the bloc, which advances activeIndex and
            // prefetches the next page as the end approaches. An ad page is not a
            // story: the bloc stays on the one before it.
            onPageChanged: (page) {
              _page = page;
              if (_pulseNear(page) != _builtNear) setState(() {});
              final slot = _slotAt(page);
              widget.adPhoto.value = switch (slot.ad) {
                PulseEvent() => true,
                final FeedAd ad => FeedAdPage.hasPhoto(ad),
                _ => null,
              };
              widget.fullScreen.value = slot.isAd;
              if (slot.ad case final PulseEvent event) {
                _pulseSeen.add(event.incidentId);
                Analytics.pulseView(event.incidentId, from: 'feed');
              }
              if (slot.card case final card?) {
                _current = card;
                _prefetchAhead();
                _prepareBadges();
                context.read<ReelBloc>().add(ReelPageChanged(card));
              }
              _placeAds();
            },
            itemBuilder: (context, page) {
              final slot = _slotAt(page);
              return switch (slot.ad) {
                final PulseEvent event => FeedPulsePage(
                  event: event,
                  onPast: _turn,
                ),
                final FeedAd ad => FeedAdPage(ad: ad, colors: widget.colors),
                _ => _articleFor(state.cards[slot.card!]),
              };
            },
          ),
        ),
        // First launch only: shows that the next story is a swipe up.
        if (state.cards.length > 1)
          Positioned(
            // Just above the summary button, which rides on the bottom menu.
            left: 0,
            right: 0,
            bottom: 14,
            child: Center(
              child: SwipeHint(
                id: 'swipe_feed',
                color: widget.colors.accent,
                direction: SwipeHintDirection.up,
                dismissOn: _pager,
              ),
            ),
          ),
      ],
    );
  }

  Widget _articleFor(ReelCard card) {
    final state = widget.state;
    if (card is NewsCard) {
      final article = card.article;
      final index = state.cards.indexOf(card);
      final hasNext = index < state.cards.length - 1;
      return ImmersiveArticleView(
        adBadge: _badgeWidget(index),
        storyPhotos: StoryPhotos.offered(article)
            ? StoryPhotos.of(article)
            : null,
        article: article,
        colors: widget.colors,
        isLiked: state.isLiked(article.id),
        isSaved: state.isSaved(article.id),
        isDisliked: state.isDisliked(article.id),
        likeCount: state.likeCount(article.id),
        dislikeCount: state.dislikeCount(article.id),
        onLike: () => interactWithArticle(context, article, save: false),
        onDislike: () =>
            interactWithArticle(context, article, save: false, dislike: true),
        onSave: () => interactWithArticle(context, article, save: true),
        onNext: hasNext
            ? () => _pager.nextPage(
                duration: const Duration(milliseconds: 280),
                curve: Curves.easeOut,
              )
            : state.hasMore
            ? () => context.read<ReelBloc>().add(const ReelNewsLoadMore())
            : null,
        hasNext: hasNext,
        loadingMore: state.loadingMore && index == state.cards.length - 1,
        goodNewsTab: state.feedTab == FeedTab.goodNews,
        aroundYou: state.feedTab == FeedTab.aroundYou,
      );
    }
    // Something the user composed — not a crawled article, so no photo, source
    // or link, just their text.
    return _UserPostPage(card: card, colors: widget.colors);
  }
}

/// A full-screen page for a post the user wrote via the compose button.
class _UserPostPage extends StatelessWidget {
  final ReelCard card;
  final AppColorScheme colors;

  const _UserPostPage({required this.card, required this.colors});

  @override
  Widget build(BuildContext context) {
    final text = card is HookCard ? (card as HookCard).hook : '';
    final topInset = MediaQuery.of(context).padding.top;

    return Padding(
      padding: EdgeInsets.fromLTRB(22, topInset + 96, 22, 110),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: colors.accentSoft,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  'YOUR POST',
                  style: AppTypography.monoLabel(colors.accent, size: 9.5),
                ),
              ),
              const SizedBox(width: 9),
              Text(
                card.topic,
                style: AppTypography.mono(colors.inkFaint, size: 10.5),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(
            child: Text(
              text,
              style: AppTypography.body(
                colors.ink,
                size: 17,
              ).copyWith(height: 1.5),
            ),
          ),
        ],
      ),
    );
  }
}

/// Shown before the first article arrives, or when the load failed and there's
/// nothing to display.
class _EmptyFeed extends StatelessWidget {
  final AppColorScheme colors;
  final FeedTab tab;
  final bool loading;
  final bool failed;
  final bool hasMore;

  const _EmptyFeed({
    required this.colors,
    this.tab = FeedTab.forYou,
    required this.loading,
    required this.failed,
    required this.hasMore,
  });

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return Center(
        child: CircularProgressIndicator(strokeWidth: 2, color: colors.accent),
      );
    }

    if (tab == FeedTab.aroundYou && AroundYou.state.value == null && !failed) {
      return AroundYouAsk(topInset: MediaQuery.paddingOf(context).top + 58);
    }

    // A tab with nothing in it is not an error: say what fills it.
    if (!failed && !hasMore && tab != FeedTab.forYou) {
      final (icon, title, body) = switch (tab) {
        FeedTab.following => (
          Icons.notifications_none_rounded,
          StoryFollows.follows.value.isEmpty
              ? tr('Follow a story to see it here')
              : tr('No new updates on the stories you follow'),
          tr(
            'Tap the bell on any story to follow it. Its new developments appear in this tab.',
          ),
        ),
        FeedTab.aroundYou => (
          Icons.place_outlined,
          trf('No news from {state} yet', {
            'state': localName(AroundYou.state.value ?? ''),
          }),
          tr('New stories appear here as they come in.'),
        ),
        FeedTab.top => (
          Icons.star_rounded,
          tr('No top stories right now'),
          tr('The biggest stories and what is trending now appear here.'),
        ),
        _ => (
          Icons.wb_sunny_outlined,
          tr('No good news yet'),
          tr('Stories that are good for people appear here as they come in.'),
        ),
      };
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 36,
                color: colors.inkFaint.withValues(alpha: 0.7),
              ),
              const SizedBox(height: 14),
              Text(
                title,
                textAlign: TextAlign.center,
                style: AppTypography.bodyMed(colors.inkSoft, size: 15),
              ),
              const SizedBox(height: 6),
              Text(
                body,
                textAlign: TextAlign.center,
                style: AppTypography.body(colors.inkFaint, size: 13),
              ),
            ],
          ),
        ),
      );
    }
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.cloud_off_outlined,
              size: 36,
              color: colors.inkFaint.withValues(alpha: 0.7),
            ),
            const SizedBox(height: 14),
            Text(
              failed
                  ? tr('Couldn’t load the news feed')
                  : hasMore
                  ? tr('No main-feed stories in this batch')
                  : tr('You’re all caught up'),
              textAlign: TextAlign.center,
              style: AppTypography.bodyMed(colors.inkSoft, size: 15),
            ),
            const SizedBox(height: 6),
            Text(
              failed
                  ? tr('Check your connection and try again.')
                  : hasMore
                  ? tr('Load more to find earlier stories.')
                  : tr('New stories will appear here when they’re ready.'),
              textAlign: TextAlign.center,
              style: AppTypography.body(colors.inkFaint, size: 13),
            ),
            const SizedBox(height: 18),
            GestureDetector(
              onTap: () => context.read<ReelBloc>().add(
                !failed && hasMore
                    ? const ReelNewsLoadMore()
                    : const ReelNewsRequested(),
              ),
              behavior: HitTestBehavior.opaque,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 22,
                  vertical: 11,
                ),
                decoration: BoxDecoration(
                  color: colors.accent,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  !failed && hasMore ? tr('Load more stories') : tr('Retry'),
                  style: AppTypography.bodyMed(colors.onAccent, size: 14),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Eases its child in when it first appears; keyed by tab, so it plays on a
/// tab change and not on every rebuild.
/// Changing tab slides the new one in from the side it sits on, pushing the one
/// before it out: from the right for a later tab, from the left for an earlier
/// one. The two move edge to edge, so neither is ever seen through the other.
class TabSlide extends StatefulWidget {
  final FeedTab tab;
  final Widget child;

  const TabSlide({super.key, required this.tab, required this.child});

  static const Duration duration = Duration(milliseconds: 280);

  @override
  State<TabSlide> createState() => _TabSlideState();
}

class _TabSlideState extends State<TabSlide> {
  bool _forward = true;

  @override
  void didUpdateWidget(TabSlide old) {
    super.didUpdateWidget(old);
    if (old.tab != widget.tab) {
      final tabs = FeedTab.shown;
      _forward = tabs.indexOf(widget.tab) > tabs.indexOf(old.tab);
    }
  }

  @override
  Widget build(BuildContext context) => ClipRect(
    child: AnimatedSwitcher(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : TabSlide.duration,
      switchInCurve: Curves.easeOutCubic,
      // Played backwards on the way out, so it keeps pace with the one coming.
      switchOutCurve: Curves.easeOutCubic.flipped,
      layoutBuilder: (current, previous) =>
          Stack(fit: StackFit.expand, children: [...previous, ?current]),
      transitionBuilder: (child, animation) {
        final coming = child.key == ValueKey(widget.tab);
        return SlideTransition(
          position: Tween(
            begin: Offset(coming == _forward ? 1 : -1, 0),
            end: Offset.zero,
          ).animate(animation),
          child: child,
        );
      },
      child: KeyedSubtree(key: ValueKey(widget.tab), child: widget.child),
    ),
  );
}

/// A sideways swipe across the feed moves to the tab beside the current one:
/// right to left for the next, left to right for the one before, as on X.
///
/// A flick switches, rather than the tabs sliding under the finger: only the
/// current tab's stories are built, and the others would have to be loaded
/// and drawn alongside it to follow the finger. The new tab then slides in as a
/// tapped one does (see [TabSlide]). It stops at the first and the last tab.
///
/// A swipe that starts at the very edge of the screen is left alone: there it
/// is Android's back gesture, which on the feed would close the app. Up and
/// down are untouched, since the drag is only claimed once it runs sideways,
/// and the tag row's own sideways scroll, nearer the finger, wins over it.
class FeedTabSwipe extends StatefulWidget {
  final FeedTab tab;
  final ValueChanged<FeedTab> onTab;
  final Widget child;

  const FeedTabSwipe({
    super.key,
    required this.tab,
    required this.onTab,
    required this.child,
  });

  /// How far in from either edge a swipe has to start to count.
  static const double edge = 24;

  /// A swipe this fast switches however short it is.
  static const double flickVelocity = 350;

  /// A slower one has to cover this much of the width.
  static const double dragFraction = 0.22;

  @override
  State<FeedTabSwipe> createState() => _FeedTabSwipeState();
}

class _FeedTabSwipeState extends State<FeedTabSwipe> {
  double? _start;
  double _dx = 0;

  void _end(DragEndDetails details) {
    final start = _start;
    _start = null;
    if (start == null) return;
    final width = MediaQuery.sizeOf(context).width;
    final velocity = details.primaryVelocity ?? 0;
    final far = _dx.abs() >= width * FeedTabSwipe.dragFraction;
    final fast = velocity.abs() >= FeedTabSwipe.flickVelocity;
    if (!far && !fast) return;
    // The flick's direction, or the drag's where it was slow.
    final forward = fast ? velocity < 0 : _dx < 0;
    final tabs = FeedTab.shown;
    final next = tabs.indexOf(widget.tab) + (forward ? 1 : -1);
    if (next < 0 || next >= tabs.length) return;
    HapticFeedback.selectionClick();
    widget.onTab(tabs[next]);
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    // Where the finger came down, not where the drag was recognised a few
    // points on: the edge test needs the touch's real start.
    dragStartBehavior: DragStartBehavior.down,
    onHorizontalDragStart: (details) {
      final x = details.globalPosition.dx;
      final width = MediaQuery.sizeOf(context).width;
      final atEdge = x < FeedTabSwipe.edge || x > width - FeedTabSwipe.edge;
      _start = atEdge ? null : x;
      _dx = 0;
    },
    onHorizontalDragUpdate: (details) => _dx += details.delta.dx,
    onHorizontalDragEnd: _end,
    onHorizontalDragCancel: () => _start = null,
    child: widget.child,
  );
}

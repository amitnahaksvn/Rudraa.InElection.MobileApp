import '../../../../core/localization/app_localizations.dart';

/// Shows the Watch Next tab. Hidden for now; set it to true to bring it back.
const kWatchNextEnabled = false;

/// The tabs along the top of the feed, as on X: the whole feed, the stories
/// the reader follows, the top stories, and the good news. Top Stories is the
/// critical stories (the ones with the Top Story badge) and the latest of each
/// story trending now (the trending mark); Good News is the ones with the
/// good-news badge. Each is the same feed, newest first, filtered by the API
/// (`/api/NewsFeed?tab=`).
enum FeedTab {
  forYou(null),

  /// The stories of the reader's own state (see `AroundYou`).
  aroundYou('state'),

  following('following'),
  top('top'),
  goodNews('good'),

  /// Not a feed: the day's numbers and the week ahead (see `VitalsView`).
  vitals(null),

  /// Not a feed: films and shows new and coming (see `WatchNextView`).
  watchNext(null);

  /// Whether this tab is stories from the API, rather than a page of its own.
  bool get isFeed => this != vitals && this != watchNext;

  /// The tabs along the top, in order, and the ones a swipe moves between:
  /// all of them but those switched off in this build.
  static List<FeedTab> get shown => [
    for (final tab in values)
      if (tab != watchNext || kWatchNextEnabled) tab,
  ];

  /// The API's `tab=`; null for the whole feed.
  final String? apiValue;

  const FeedTab(this.apiValue);

  String get label => switch (this) {
    FeedTab.forYou => tr('For You'),
    FeedTab.aroundYou => tr('Around You'),
    // Its own key: the follow button's "Following" reads as a sentence in
    // Hindi ("फ़ॉलो कर रहे हैं"), too long and odd for a tab.
    FeedTab.following => AppLocalizations.current.t('feed.tabFollowing'),
    FeedTab.top => tr('Top Stories'),
    FeedTab.goodNews => tr('Good News'),
    FeedTab.vitals => tr('Vitals'),
    FeedTab.watchNext => tr('Watch Next'),
  };
}

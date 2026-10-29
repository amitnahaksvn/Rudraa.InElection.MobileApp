import '../../../../core/localization/app_localizations.dart';

/// The tabs along the top of the feed, as on X: the whole feed, the stories
/// the reader follows, the top stories, and the good news. Top Stories is the
/// critical stories (the ones with the Top Story badge) and the latest of each
/// story trending now (the trending mark); Good News is the ones with the
/// good-news badge. Each is the same feed, newest first, filtered by the API
/// (`/api/NewsFeed?tab=`).
enum FeedTab {
  forYou(null),
  following('following'),
  top('top'),
  goodNews('good');

  /// The API's `tab=`; null for the whole feed.
  final String? apiValue;

  const FeedTab(this.apiValue);

  String get label => switch (this) {
    FeedTab.forYou => tr('For You'),
    // Its own key: the follow button's "Following" reads as a sentence in
    // Hindi ("फ़ॉलो कर रहे हैं"), too long and odd for a tab.
    FeedTab.following => AppLocalizations.current.t('feed.tabFollowing'),
    FeedTab.top => tr('Top Stories'),
    FeedTab.goodNews => tr('Good News'),
  };
}

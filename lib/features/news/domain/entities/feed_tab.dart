import '../../../../core/localization/app_localizations.dart';

/// The tabs along the top of the feed, as on X: the whole feed, the stories
/// the reader follows, what is trending now, the good news, and the critical
/// stories (the ones with the Critical badge, as Good News is the ones with the
/// good-news badge and Trending the ones with the trending mark). Each is the
/// same feed, newest first, filtered by the API (`/api/NewsFeed?tab=`).
enum FeedTab {
  forYou(null),
  following('following'),
  trending('trending'),
  goodNews('good'),
  critical('critical');

  /// The API's `tab=`; null for the whole feed.
  final String? apiValue;

  const FeedTab(this.apiValue);

  String get label => switch (this) {
    FeedTab.forYou => tr('For You'),
    // Its own key: the follow button's "Following" reads as a sentence in
    // Hindi ("फ़ॉलो कर रहे हैं"), too long and odd for a tab.
    FeedTab.following => AppLocalizations.current.t('feed.tabFollowing'),
    FeedTab.trending => tr('Trending'),
    FeedTab.goodNews => tr('Good News'),
    FeedTab.critical => tr('Top Stories'),
  };
}

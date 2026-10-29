import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart';
import '../../../news/domain/entities/news_article.dart';
import '../../domain/entities/reel_card.dart';
import '../../../news/domain/entities/feed_tab.dart';

abstract class ReelEvent extends Equatable {
  const ReelEvent();

  @override
  List<Object?> get props => [];
}

class ReelPageChanged extends ReelEvent {
  final int index;
  const ReelPageChanged(this.index);

  @override
  List<Object?> get props => [index];
}

class ReelThemeModeChanged extends ReelEvent {
  final ThemeMode mode;
  const ReelThemeModeChanged(this.mode);
  @override
  List<Object?> get props => [mode];
}

class ReelThemeToggled extends ReelEvent {
  const ReelThemeToggled();
}

/// Toggle the like on an article. Carries the whole [NewsArticle] because the
/// API stores a snapshot of it rather than a reference — see
/// [NewsInteractionRepository].
class ReelLikeToggled extends ReelEvent {
  final NewsArticle article;
  const ReelLikeToggled(this.article);

  @override
  List<Object?> get props => [article.id];
}

/// Toggle the dislike on an article. A dislike replaces a like, and a like a
/// dislike.
class ReelDislikeToggled extends ReelEvent {
  final NewsArticle article;
  const ReelDislikeToggled(this.article);

  @override
  List<Object?> get props => [article.id];
}

/// Toggle the bookmark on an article. Carries the whole article for the same
/// reason as [ReelLikeToggled].
class ReelSaveToggled extends ReelEvent {
  final NewsArticle article;
  const ReelSaveToggled(this.article);

  @override
  List<Object?> get props => [article.id];
}

class ReelPollVoted extends ReelEvent {
  final String cardId;
  final String lean;
  const ReelPollVoted(this.cardId, this.lean);

  @override
  List<Object?> get props => [cardId, lean];
}

class ReelRevealToggled extends ReelEvent {
  final String cardId;
  const ReelRevealToggled(this.cardId);

  @override
  List<Object?> get props => [cardId];
}

class ReelSentimentReacted extends ReelEvent {
  final String cardId;
  final int emojiIndex;
  const ReelSentimentReacted(this.cardId, this.emojiIndex);

  @override
  List<Object?> get props => [cardId, emojiIndex];
}

class ReelBottomNavTapped extends ReelEvent {
  final int tabIndex;
  const ReelBottomNavTapped(this.tabIndex);

  @override
  List<Object?> get props => [tabIndex];
}

class ReelPostAdded extends ReelEvent {
  final ReelCard card;
  const ReelPostAdded(this.card);

  @override
  List<Object?> get props => [card];
}

/// Load (or reload) the first page of news into the main feed.
class ReelNewsRequested extends ReelEvent {
  const ReelNewsRequested();
}

/// Append the next page of news as the user nears the end of the feed.
class ReelNewsLoadMore extends ReelEvent {
  const ReelNewsLoadMore();
}

/// Load which articles the signed-in user has already liked, disliked and
/// saved, so the feed draws the right icons on first paint.
///
/// [pendingArticle] is what a guest tapped before signing in: saved when
/// [save], disliked when [dislike], liked otherwise.
class ReelInteractionsRequested extends ReelEvent {
  final NewsArticle? pendingArticle;
  final bool save;
  final bool dislike;
  const ReelInteractionsRequested({
    this.pendingArticle,
    this.save = false,
    this.dislike = false,
  });
  @override
  List<Object?> get props => [pendingArticle?.id, save, dislike];
}

/// Fetch the public like/dislike totals for these articles — the stories a
/// feed page just added.
class ReelCountsRequested extends ReelEvent {
  final List<String> articleIds;
  const ReelCountsRequested(this.articleIds);
  @override
  List<Object?> get props => [articleIds];
}

/// The Home tab was tapped. Reloads the feed from the top rather than restoring
/// the previous scroll position, so Home always means "latest news".
class ReelHomeReselected extends ReelEvent {
  const ReelHomeReselected();
}

/// The app came back to the foreground. What this account has liked, and how
/// many readers have liked the stories in view, may have changed meanwhile —
/// on another device, or by other readers — so both are read again.
class ReelResumed extends ReelEvent {
  const ReelResumed();
}

/// Clear the transient "couldn't save that" banner after it has been shown.
class ReelInteractionErrorCleared extends ReelEvent {
  const ReelInteractionErrorCleared();
}

/// A tab along the top of the feed was chosen: the feed shows that tab where
/// the reader left it, or loads it if they haven't opened it yet. Choosing the
/// tab already on screen reloads it from the top, as Home does.
class ReelFeedTabChanged extends ReelEvent {
  final FeedTab tab;
  const ReelFeedTabChanged(this.tab);
  @override
  List<Object?> get props => [tab];
}

/// The tabs the reader has left are out of date (the language changed, or the
/// app sat in the background for a long time): each loads afresh when it is
/// next opened instead of coming back where the reader left it.
class ReelLeftTabsExpired extends ReelEvent {
  const ReelLeftTabsExpired();
}

/// A tapped alert or a shared link named this article. It becomes the first
/// story of For You, with the latest feed after it, so the reader swipes on
/// from it instead of closing it to get to the feed.
class ReelArticleOpened extends ReelEvent {
  final String articleId;
  const ReelArticleOpened(this.articleId);
  @override
  List<Object?> get props => [articleId];
}

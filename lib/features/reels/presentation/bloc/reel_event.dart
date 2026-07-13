import 'package:equatable/equatable.dart';
import '../../domain/entities/reel_card.dart';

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

class ReelThemeToggled extends ReelEvent {
  const ReelThemeToggled();
}

class ReelLikeToggled extends ReelEvent {
  final String cardId;
  const ReelLikeToggled(this.cardId);

  @override
  List<Object?> get props => [cardId];
}

class ReelSaveToggled extends ReelEvent {
  final String cardId;
  const ReelSaveToggled(this.cardId);

  @override
  List<Object?> get props => [cardId];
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

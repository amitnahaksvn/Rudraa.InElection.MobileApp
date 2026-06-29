import 'package:flutter_bloc/flutter_bloc.dart';
import '../../data/datasources/reels_mock_data.dart';
import 'reel_event.dart';
import 'reel_state.dart';

class ReelBloc extends Bloc<ReelEvent, ReelState> {
  ReelBloc() : super(ReelState.initial(mockReelCards)) {
    on<ReelPageChanged>(_onPageChanged);
    on<ReelThemeToggled>(_onThemeToggled);
    on<ReelLikeToggled>(_onLikeToggled);
    on<ReelSaveToggled>(_onSaveToggled);
    on<ReelPollVoted>(_onPollVoted);
    on<ReelRevealToggled>(_onRevealToggled);
    on<ReelSentimentReacted>(_onSentimentReacted);
    on<ReelBottomNavTapped>(_onBottomNavTapped);
    on<ReelPostAdded>(_onPostAdded);
  }

  void _onPageChanged(ReelPageChanged event, Emitter<ReelState> emit) {
    emit(state.copyWith(activeIndex: event.index));
  }

  void _onThemeToggled(ReelThemeToggled event, Emitter<ReelState> emit) {
    emit(state.copyWith(isDark: !state.isDark));
  }

  void _onLikeToggled(ReelLikeToggled event, Emitter<ReelState> emit) {
    final updated = Set<String>.from(state.liked);
    if (updated.contains(event.cardId)) {
      updated.remove(event.cardId);
    } else {
      updated.add(event.cardId);
    }
    emit(state.copyWith(liked: updated));
  }

  void _onSaveToggled(ReelSaveToggled event, Emitter<ReelState> emit) {
    final updated = Set<String>.from(state.saved);
    if (updated.contains(event.cardId)) {
      updated.remove(event.cardId);
    } else {
      updated.add(event.cardId);
    }
    emit(state.copyWith(saved: updated));
  }

  void _onPollVoted(ReelPollVoted event, Emitter<ReelState> emit) {
    if (state.pollVotes.containsKey(event.cardId)) return;
    final updated = Map<String, String>.from(state.pollVotes);
    updated[event.cardId] = event.lean;
    emit(state.copyWith(pollVotes: updated));
  }

  void _onRevealToggled(ReelRevealToggled event, Emitter<ReelState> emit) {
    final updated = Set<String>.from(state.revealed);
    if (updated.contains(event.cardId)) {
      updated.remove(event.cardId);
    } else {
      updated.add(event.cardId);
    }
    emit(state.copyWith(revealed: updated));
  }

  void _onSentimentReacted(ReelSentimentReacted event, Emitter<ReelState> emit) {
    final updated = Map<String, int>.from(state.sentimentReacts);
    updated[event.cardId] = event.emojiIndex;
    emit(state.copyWith(sentimentReacts: updated));
  }

  void _onBottomNavTapped(ReelBottomNavTapped event, Emitter<ReelState> emit) {
    emit(state.copyWith(activeNavTab: event.tabIndex));
  }

  void _onPostAdded(ReelPostAdded event, Emitter<ReelState> emit) {
    final updated = [event.card, ...state.cards];
    emit(state.copyWith(cards: updated, activeIndex: 0));
  }
}

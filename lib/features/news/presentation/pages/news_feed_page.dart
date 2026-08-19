import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../reels/domain/entities/news_card.dart';
import '../../../reels/domain/entities/reel_card.dart';
import '../../../reels/presentation/bloc/reel_bloc.dart';
import '../../../reels/presentation/bloc/reel_event.dart';
import '../../../reels/presentation/bloc/reel_state.dart';
import '../../../reels/presentation/widgets/reel_bottom_nav.dart';
import '../../../reels/presentation/widgets/reel_top_bar.dart';
import '../widgets/news_feed_card.dart';

/// The app's home screen: the news feed as a vertically scrolling list of cards.
///
/// Replaces the earlier full-screen one-card-per-swipe pager. A list is what the
/// content wants — cards can be spaced and padded, headlines and summaries sit at
/// a readable size instead of filling a screen, and photos get a 16:9 box rather
/// than being stretched to a portrait frame.
class NewsFeedPage extends StatefulWidget {
  const NewsFeedPage({super.key});

  @override
  State<NewsFeedPage> createState() => _NewsFeedPageState();
}

class _NewsFeedPageState extends State<NewsFeedPage> {
  final ScrollController _scroll = ScrollController();

  /// Distance from the bottom (px) at which the next page is requested. Roughly
  /// two cards' worth, so the next batch is usually in place before the user
  /// reaches it.
  static const double _prefetchExtent = 1200;

  /// The [ReelState.homeResetToken] we last acted on, so a rebuild doesn't
  /// re-trigger the same jump-to-top.
  int _lastHomeResetToken = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scroll.removeListener(_onScroll);
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    final remaining = _scroll.position.maxScrollExtent - _scroll.position.pixels;
    if (remaining < _prefetchExtent) {
      context.read<ReelBloc>().add(const ReelNewsLoadMore());
    }
  }

  /// Pull-to-refresh. Resolves when the reload finishes so the spinner tracks the
  /// actual request rather than disappearing on a fixed timer.
  Future<void> _refresh() async {
    final bloc = context.read<ReelBloc>();
    bloc.add(const ReelNewsRequested());
    await bloc.stream.firstWhere((s) => !s.loading);
  }

  void _jumpToTop() {
    if (!_scroll.hasClients) return;
    _scroll.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ReelBloc, ReelState>(
      listener: (context, state) {
        // Home was re-tapped: the bloc has already kicked off a reload, so all
        // that's left here is to put the list back at the top.
        if (state.homeResetToken != _lastHomeResetToken) {
          _lastHomeResetToken = state.homeResetToken;
          _jumpToTop();
        }

        final error = state.interactionError;
        if (error != null) {
          final colors = state.isDark ? AppColorScheme.dark : AppColorScheme.light;
          ScaffoldMessenger.of(context)
            ..clearSnackBars()
            ..showSnackBar(SnackBar(
              content: Text(error,
                  style: AppTypography.body(colors.onAccent, size: 13.5)),
              backgroundColor: colors.ink,
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 3),
            ));
          context.read<ReelBloc>().add(const ReelInteractionErrorCleared());
        }
      },
      builder: (context, state) {
        final colors = state.isDark ? AppColorScheme.dark : AppColorScheme.light;

        return Scaffold(
          backgroundColor: colors.bg,
          body: Column(
            children: [
              ReelTopBar(colors: colors, isDark: state.isDark),
              Expanded(
                child: state.cards.isEmpty
                    ? _EmptyFeed(colors: colors, loading: state.loading)
                    : RefreshIndicator(
                        onRefresh: _refresh,
                        color: colors.accent,
                        backgroundColor: colors.surface,
                        child: _FeedList(
                          controller: _scroll,
                          state: state,
                          colors: colors,
                        ),
                      ),
              ),
            ],
          ),
          bottomNavigationBar: ReelBottomNav(colors: colors),
        );
      },
    );
  }
}

class _FeedList extends StatelessWidget {
  final ScrollController controller;
  final ReelState state;
  final AppColorScheme colors;

  const _FeedList({
    required this.controller,
    required this.state,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    final cards = state.cards;

    return ListView.separated(
      controller: controller,
      // Always scrollable so pull-to-refresh works even on a short feed.
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 20),
      // One extra slot for the trailing loading/end indicator.
      itemCount: cards.length + 1,
      // The gap between cards — what makes them read as separate stories.
      separatorBuilder: (_, _) => const SizedBox(height: 16),
      itemBuilder: (context, i) {
        if (i == cards.length) {
          return _FeedFooter(colors: colors, hasCards: cards.isNotEmpty);
        }
        return _cardFor(context, cards[i]);
      },
    );
  }

  Widget _cardFor(BuildContext context, ReelCard card) {
    if (card is NewsCard) {
      final article = card.article;
      return NewsFeedCard(
        article: article,
        colors: colors,
        isLiked: state.isLiked(article.id),
        isSaved: state.isSaved(article.id),
        onLike: () => context.read<ReelBloc>().add(ReelLikeToggled(article)),
        onSave: () => context.read<ReelBloc>().add(ReelSaveToggled(article)),
      );
    }
    // A post the user composed. Not a crawled article, so it has no photo,
    // source or link — just their text.
    return _UserPostCard(card: card, colors: colors);
  }
}

/// A card for something the user posted themselves via the compose button.
class _UserPostCard extends StatelessWidget {
  final ReelCard card;
  final AppColorScheme colors;

  const _UserPostCard({required this.card, required this.colors});

  @override
  Widget build(BuildContext context) {
    final text = card is HookCard ? (card as HookCard).hook : '';

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.border),
      ),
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
                child: Text('YOUR POST',
                    style: AppTypography.monoLabel(colors.accent, size: 9.5)),
              ),
              const SizedBox(width: 9),
              Text(card.topic,
                  style: AppTypography.mono(colors.inkFaint, size: 10.5)),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            text,
            style: AppTypography.body(colors.ink, size: 15).copyWith(height: 1.5),
          ),
        ],
      ),
    );
  }
}

/// Trailing row: a spinner while more stories are loading, or a quiet end-marker
/// once the feed is exhausted.
class _FeedFooter extends StatelessWidget {
  final AppColorScheme colors;
  final bool hasCards;

  const _FeedFooter({required this.colors, required this.hasCards});

  @override
  Widget build(BuildContext context) {
    if (!hasCards) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 26),
      child: Center(
        child: SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(strokeWidth: 2, color: colors.accent),
        ),
      ),
    );
  }
}

/// Shown before the first page arrives, or when it failed and there's nothing
/// to display.
class _EmptyFeed extends StatelessWidget {
  final AppColorScheme colors;
  final bool loading;

  const _EmptyFeed({required this.colors, required this.loading});

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return Center(
        child: CircularProgressIndicator(strokeWidth: 2, color: colors.accent),
      );
    }

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_outlined,
                size: 36, color: colors.inkFaint.withValues(alpha: 0.7)),
            const SizedBox(height: 14),
            Text(
              "Couldn't load the news feed",
              textAlign: TextAlign.center,
              style: AppTypography.bodyMed(colors.inkSoft, size: 15),
            ),
            const SizedBox(height: 6),
            Text(
              'Check your connection and try again.',
              textAlign: TextAlign.center,
              style: AppTypography.body(colors.inkFaint, size: 13),
            ),
            const SizedBox(height: 18),
            GestureDetector(
              onTap: () =>
                  context.read<ReelBloc>().add(const ReelNewsRequested()),
              behavior: HitTestBehavior.opaque,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 22, vertical: 11),
                decoration: BoxDecoration(
                  color: colors.accent,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  'Retry',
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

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
import '../../domain/entities/news_article.dart';
import '../widgets/immersive_article_view.dart';
import '../article_actions.dart';
import 'news_search_page.dart';

/// The app's home screen: one article filling the screen, swipe up for the next.
///
/// A full-bleed presentation only works one article at a time — a screen-filling
/// photo leaves no room for a second — so this pages rather than scrolls freely.
/// [PageView]'s own physics do the paging; the article's tap targets (photo,
/// headline, rail buttons) are discrete, so the gesture arena separates a tap from
/// a drag without the hand-rolled overlay this feed used to carry.
class NewsFeedPage extends StatefulWidget {
  const NewsFeedPage({super.key});

  @override
  State<NewsFeedPage> createState() => _NewsFeedPageState();
}

class _NewsFeedPageState extends State<NewsFeedPage> {
  final PageController _pager = PageController();

  /// 0 = For You, 1 = Following.
  int _tab = 0;

  /// The [ReelState.homeResetToken] we last acted on, so a rebuild doesn't
  /// re-trigger the same jump back to the first article.
  int _lastHomeResetToken = 0;

  @override
  void dispose() {
    _pager.dispose();
    super.dispose();
  }

  void _jumpToFirst() {
    if (_pager.hasClients) _pager.jumpToPage(0);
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
    final url = card.article.imageUrl;
    return url != null && url.trim().isNotEmpty;
  }

  List<NewsArticle> _loadedArticles(ReelState state) => state.cards
      .whereType<NewsCard>()
      .map((c) => c.article)
      .toList(growable: false);

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ReelBloc, ReelState>(
      listener: (context, state) {
        // Home was re-tapped: the bloc has already kicked off a reload, so all
        // that's left is to put the pager back on the first article.
        if (state.homeResetToken != _lastHomeResetToken) {
          _lastHomeResetToken = state.homeResetToken;
          _jumpToFirst();
          if (_tab != 0) setState(() => _tab = 0);
        }

        final error = state.interactionError;
        if (error != null) {
          final colors = AppColorScheme.dark;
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
        final colors = AppColorScheme.dark;

        return Scaffold(
          backgroundColor: colors.bg,
          body: Stack(
            children: [
              // The article runs edge to edge, behind the header and nav.
              Positioned.fill(child: _body(state, colors)),

              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: ReelTopBar(
                  isDark: state.isDark,
                  colors: colors,
                  // White chrome only reads against the article's own top scrim.
                  // Where there's no imagery behind the header — the Following
                  // tab, an empty feed, a user's own post, or an article that
                  // arrived without a photo — there's no scrim either, so it
                  // falls back to theme colours.
                  overPhoto: _tab == 0 && _articleBehindHeaderHasPhoto(state),
                  activeTab: _tab,
                  onTabChanged: (t) => setState(() => _tab = t),
                  onSearchTap: () => _openSearch(state, colors),
                ),
              ),

              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: ReelBottomNav(colors: colors),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _body(ReelState state, AppColorScheme colors) {
    if (_tab == 1) return _FollowingEmpty(colors: colors);
    if (state.cards.isEmpty) {
      return _EmptyFeed(
        colors: colors,
        loading: state.loading,
        failed: state.loadFailed,
      );
    }

    return PageView.builder(
      controller: _pager,
      scrollDirection: Axis.vertical,
      itemCount: state.cards.length,
      // Reported to the bloc, which advances activeIndex and prefetches the next
      // page as the end approaches.
      onPageChanged: (i) => context.read<ReelBloc>().add(ReelPageChanged(i)),
      itemBuilder: (context, i) => _articleFor(state, state.cards[i], colors),
    );
  }

  Widget _articleFor(ReelState state, ReelCard card, AppColorScheme colors) {
    if (card is NewsCard) {
      final article = card.article;
      return ImmersiveArticleView(
        article: article,
        colors: colors,
        isLiked: state.isLiked(article.id),
        isSaved: state.isSaved(article.id),
        onLike: () => interactWithArticle(context, article, save: false),
        onSave: () => interactWithArticle(context, article, save: true),
        onNext: state.cards.indexOf(card) < state.cards.length - 1
            ? () => _pager.nextPage(
                duration: const Duration(milliseconds: 280),
                curve: Curves.easeOut,
              )
            : state.hasMore
            ? () => context.read<ReelBloc>().add(const ReelNewsLoadMore())
            : null,
        hasNext: state.cards.indexOf(card) < state.cards.length - 1,
        loadingMore:
            state.loadingMore &&
            state.cards.indexOf(card) == state.cards.length - 1,
      );
    }
    // Something the user composed — not a crawled article, so no photo, source
    // or link, just their text.
    return _UserPostPage(card: card, colors: colors);
  }
}

/// The Following tab. There is no follow graph yet, so rather than a tab that
/// silently does nothing, it says plainly that there's nothing to show.
class _FollowingEmpty extends StatelessWidget {
  final AppColorScheme colors;

  const _FollowingEmpty({required this.colors});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.group_outlined,
              size: 34,
              color: colors.inkFaint.withValues(alpha: 0.8),
            ),
            const SizedBox(height: 14),
            Text(
              'Nothing here yet',
              textAlign: TextAlign.center,
              style: AppTypography.bodyMed(colors.inkSoft, size: 15),
            ),
            const SizedBox(height: 6),
            Text(
              "Following will show stories from sources and parties you follow. "
              "You aren't following anything yet.",
              textAlign: TextAlign.center,
              style: AppTypography.body(
                colors.inkFaint,
                size: 13,
              ).copyWith(height: 1.5),
            ),
          ],
        ),
      ),
    );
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
  final bool loading;
  final bool failed;

  const _EmptyFeed({
    required this.colors,
    required this.loading,
    required this.failed,
  });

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
            Icon(
              Icons.cloud_off_outlined,
              size: 36,
              color: colors.inkFaint.withValues(alpha: 0.7),
            ),
            const SizedBox(height: 14),
            Text(
              failed ? "Couldn't load the news feed" : "You’re all caught up",
              textAlign: TextAlign.center,
              style: AppTypography.bodyMed(colors.inkSoft, size: 15),
            ),
            const SizedBox(height: 6),
            Text(
              failed
                  ? 'Check your connection and try again.'
                  : 'New stories will appear here when they’re ready.',
              textAlign: TextAlign.center,
              style: AppTypography.body(colors.inkFaint, size: 13),
            ),
            const SizedBox(height: 18),
            GestureDetector(
              onTap: () =>
                  context.read<ReelBloc>().add(const ReelNewsRequested()),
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

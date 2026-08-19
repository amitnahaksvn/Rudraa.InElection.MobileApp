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
import '../widgets/article_tweet.dart';

/// The app's home screen: a continuously scrolling timeline of articles.
///
/// Posts are separated by a hairline rather than sitting in gapped cards, and
/// scroll freely — several are visible at once and the list pages in more as the
/// end approaches.
class NewsFeedPage extends StatefulWidget {
  const NewsFeedPage({super.key});

  @override
  State<NewsFeedPage> createState() => _NewsFeedPageState();
}

class _NewsFeedPageState extends State<NewsFeedPage> {
  final ScrollController _scroll = ScrollController();

  /// Distance from the bottom (px) at which the next page is requested — roughly
  /// two posts' worth, so the next batch is usually in place before the user
  /// reaches it.
  static const double _prefetchExtent = 1400;

  /// The [ReelState.homeResetToken] we last acted on, so a rebuild doesn't
  /// re-trigger the same jump back to the top.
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
  /// real request rather than a fixed timer.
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
                        child: ListView.separated(
                          controller: _scroll,
                          // Always scrollable so pull-to-refresh works even on a
                          // short feed.
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.only(top: 2, bottom: 24),
                          // One extra slot for the trailing loading indicator.
                          itemCount: state.cards.length + 1,
                          separatorBuilder: (_, _) => Divider(
                              height: 1, thickness: 1, color: colors.border),
                          itemBuilder: (context, i) {
                            if (i == state.cards.length) {
                              return _FeedFooter(colors: colors);
                            }
                            return _articleFor(
                                context, state, state.cards[i], colors);
                          },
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

  Widget _articleFor(
    BuildContext context,
    ReelState state,
    ReelCard card,
    AppColorScheme colors,
  ) {
    if (card is NewsCard) {
      final article = card.article;
      return ArticleTweet(
        article: article,
        colors: colors,
        isLiked: state.isLiked(article.id),
        isSaved: state.isSaved(article.id),
        onLike: () => context.read<ReelBloc>().add(ReelLikeToggled(article)),
        onSave: () => context.read<ReelBloc>().add(ReelSaveToggled(article)),
      );
    }
    // Something the user composed. Not a crawled article, so no photo, source or
    // link — just their text.
    return _UserPost(card: card, colors: colors);
  }
}

/// A post the user wrote via the compose button.
class _UserPost extends StatelessWidget {
  final ReelCard card;
  final AppColorScheme colors;

  const _UserPost({required this.card, required this.colors});

  @override
  Widget build(BuildContext context) {
    final text = card is HookCard ? (card as HookCard).hook : '';

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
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
          const SizedBox(height: 12),
          Text(
            text,
            style: AppTypography.body(colors.ink, size: 16).copyWith(height: 1.5),
          ),
        ],
      ),
    );
  }
}

/// Trailing row: a spinner while the next page of posts is on its way.
class _FeedFooter extends StatelessWidget {
  final AppColorScheme colors;

  const _FeedFooter({required this.colors});

  @override
  Widget build(BuildContext context) {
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

/// Shown before the first article arrives, or when the load failed and there's
/// nothing to display.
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

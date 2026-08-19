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
import '../widgets/news_article_view.dart';

/// The app's home screen: one article per screen, swipe vertically for the next.
///
/// Paging uses [PageView]'s own physics. The previous version of this feed
/// disabled them and hand-rolled drag handling on an overlay above the pager,
/// which was needed back when the whole card was one big tap target. Article
/// content now has discrete tap targets (photo, headline, Like, Save) that the
/// gesture arena resolves against a drag on its own, so the built-in physics —
/// with its standard fling behaviour and platform feel — is the better choice.
class NewsFeedPage extends StatefulWidget {
  const NewsFeedPage({super.key});

  @override
  State<NewsFeedPage> createState() => _NewsFeedPageState();
}

class _NewsFeedPageState extends State<NewsFeedPage> {
  final PageController _pager = PageController();

  /// The [ReelState.homeResetToken] we last acted on, so a rebuild doesn't
  /// re-trigger the same jump back to the first article.
  int _lastHomeResetToken = 0;

  @override
  void dispose() {
    _pager.dispose();
    super.dispose();
  }

  void _jumpToFirst() {
    if (!_pager.hasClients) return;
    _pager.jumpToPage(0);
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ReelBloc, ReelState>(
      listener: (context, state) {
        // Home was re-tapped: the bloc has already kicked off a reload, so all
        // that's left is to put the pager back on the first article.
        if (state.homeResetToken != _lastHomeResetToken) {
          _lastHomeResetToken = state.homeResetToken;
          _jumpToFirst();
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
                    : PageView.builder(
                        controller: _pager,
                        scrollDirection: Axis.vertical,
                        itemCount: state.cards.length,
                        // Reported to the bloc, which advances activeIndex and
                        // prefetches the next page as the end approaches.
                        onPageChanged: (i) =>
                            context.read<ReelBloc>().add(ReelPageChanged(i)),
                        itemBuilder: (context, i) =>
                            _articleFor(context, state, state.cards[i], colors),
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
      return NewsArticleView(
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
    return _UserPostPage(card: card, colors: colors);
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

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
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
          const SizedBox(height: 16),
          Expanded(
            child: Text(
              text,
              style:
                  AppTypography.body(colors.ink, size: 17).copyWith(height: 1.5),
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

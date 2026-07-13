import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../domain/entities/news_card.dart';
import '../../domain/entities/reel_card.dart';
import '../bloc/reel_bloc.dart';
import '../bloc/reel_event.dart';
import '../bloc/reel_state.dart';
import '../widgets/cards/hook_card.dart';
import '../widgets/cards/poll_card.dart';
import '../widgets/cards/blindspot_card.dart';
import '../widgets/cards/split_card.dart';
import '../widgets/cards/sentiment_card.dart';
import '../widgets/cards/news_card.dart';
import '../widgets/reel_action_rail.dart';
import '../widgets/reel_bottom_nav.dart';
import '../widgets/reel_progress_dots.dart';
import '../widgets/reel_top_bar.dart';

class ReelsPage extends StatefulWidget {
  const ReelsPage({super.key});

  @override
  State<ReelsPage> createState() => _ReelsPageState();
}

class _ReelsPageState extends State<ReelsPage> {
  late final PageController _pageController;

  // Velocity threshold (dp/s) required for a short swipe to still commit.
  static const double _flingVelocityThreshold = 250;
  // Fraction of screen height needed to commit when swipe is slow.
  static const double _dragCommitFraction = 0.25;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _onDragUpdate(DragUpdateDetails d) {
    if (!_pageController.hasClients) return;
    // Shift the scroll position opposite to finger movement (negative dy → scroll down/forward).
    final newPixels = _pageController.position.pixels - d.delta.dy;
    _pageController.position.jumpTo(
      newPixels.clamp(
        _pageController.position.minScrollExtent,
        _pageController.position.maxScrollExtent,
      ),
    );
  }

  void _onDragEnd(DragEndDetails d, int cardCount) {
    if (!_pageController.hasClients) return;

    final velocity = -(d.primaryVelocity ?? 0); // positive = swiping up (forward)
    final currentPage = _pageController.page ?? 0;
    final nearestPage = currentPage.round();
    final fractionalOffset = currentPage - nearestPage; // +ve = dragged toward next

    int target = nearestPage;

    if (velocity > _flingVelocityThreshold && nearestPage < cardCount - 1) {
      target = nearestPage + 1;
    } else if (velocity < -_flingVelocityThreshold && nearestPage > 0) {
      target = nearestPage - 1;
    } else if (fractionalOffset > _dragCommitFraction && nearestPage < cardCount - 1) {
      target = nearestPage + 1;
    } else if (fractionalOffset < -_dragCommitFraction && nearestPage > 0) {
      target = nearestPage - 1;
    }
    // else: snap back to nearestPage (already the value of `target`)

    _pageController.animateToPage(
      target,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ReelBloc, ReelState>(
      builder: (context, state) {
        final colors =
            state.isDark ? AppColorScheme.dark : AppColorScheme.light;

        // Before the first page of news arrives (or if it failed), the feed has
        // no cards — show a loading spinner or a retry prompt instead.
        if (state.cards.isEmpty) {
          return Scaffold(
            backgroundColor: colors.bg,
            body: SafeArea(
              child: Center(
                child: state.loading
                    ? CircularProgressIndicator(
                        strokeWidth: 2, color: colors.accent)
                    : _FeedError(colors: colors),
              ),
            ),
          );
        }

        return Scaffold(
          backgroundColor: colors.bg,
          body: Stack(
            children: [
              // ── Vertical paging (no built-in gesture handling) ────────────
              PageView.builder(
                controller: _pageController,
                scrollDirection: Axis.vertical,
                // Disable built-in scroll physics — gestures handled below.
                physics: const NeverScrollableScrollPhysics(),
                onPageChanged: (i) =>
                    context.read<ReelBloc>().add(ReelPageChanged(i)),
                itemCount: state.cards.length,
                itemBuilder: (context, i) {
                  final card = state.cards[i];
                  final isActive = state.activeIndex == i;
                  return _buildCard(card, colors, state.isDark, isActive);
                },
              ),

              // ── Gesture layer: sits above PageView, below nav overlays ────
              // translucent so taps fall through to cards beneath.
              GestureDetector(
                behavior: HitTestBehavior.translucent,
                onVerticalDragUpdate: _onDragUpdate,
                onVerticalDragEnd: (d) => _onDragEnd(d, state.cards.length),
              ),

              // ── Overlay: top bar ─────────────────────────────────────────
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: ReelTopBar(colors: colors, isDark: state.isDark),
              ),

              // ── Overlay: left progress dots ───────────────────────────────
              Positioned(
                left: 8,
                top: 0,
                bottom: 0,
                child: Center(
                  child: ReelProgressDots(
                    count: state.cards.length,
                    activeIndex: state.activeIndex,
                    colors: colors,
                  ),
                ),
              ),

              // ── Overlay: right action rail ───────────────────────────────
              Positioned(
                right: 11,
                bottom: 96,
                child: ReelActionRail(
                  card: state.activeCard,
                  colors: colors,
                ),
              ),

              // ── Overlay: bottom nav ───────────────────────────────────────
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

  Widget _buildCard(
    ReelCard card,
    AppColorScheme colors,
    bool isDark,
    bool isActive,
  ) {
    switch (card.type) {
      case CardType.hook:
        return HookCardWidget(
          card: card as HookCard,
          colors: colors,
          isDark: isDark,
          isActive: isActive,
        );
      case CardType.poll:
        return PollCardWidget(
          card: card as PollCard,
          colors: colors,
          isDark: isDark,
          isActive: isActive,
        );
      case CardType.blindspot:
        return BlindspotCardWidget(
          card: card as BlindspotCard,
          colors: colors,
          isDark: isDark,
          isActive: isActive,
        );
      case CardType.split:
        return SplitCardWidget(
          card: card as SplitCard,
          colors: colors,
          isDark: isDark,
          isActive: isActive,
        );
      case CardType.sentiment:
        return SentimentCardWidget(
          card: card as SentimentCard,
          colors: colors,
          isDark: isDark,
          isActive: isActive,
        );
      case CardType.news:
        return NewsCardWidget(
          card: card as NewsCard,
          colors: colors,
          isDark: isDark,
          isActive: isActive,
        );
    }
  }
}

/// Shown in place of the feed when the initial news load fails.
class _FeedError extends StatelessWidget {
  final AppColorScheme colors;
  const _FeedError({required this.colors});

  @override
  Widget build(BuildContext context) {
    return Padding(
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
    );
  }
}

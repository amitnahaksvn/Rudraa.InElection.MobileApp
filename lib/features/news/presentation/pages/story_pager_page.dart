import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../reels/presentation/bloc/reel_bloc.dart';
import '../../../reels/presentation/bloc/reel_state.dart';
import '../../data/repositories/news_repository.dart';
import '../../domain/entities/news_article.dart';
import '../article_actions.dart';
import '../widgets/immersive_article_view.dart';

/// One incident's developments, read one after another.
///
/// Reached by opening a development from the chronology. The feed owns the
/// vertical swipe — up is the next story — so this route takes the horizontal
/// one: left is earlier, right is later, the way a timeline is drawn. Where the
/// feed's article offers a way into "Story so far", this one offers the rail
/// through it instead; the reader has just come from that list, and it is still
/// underneath this route, one back-tap away.
class StoryPagerPage extends StatefulWidget {
  /// The chronology as the sheet holds it — newest development first.
  final List<NewsArticle> events;

  /// Which of them the reader opened.
  final int initialIndex;

  /// The chronology's cursor, so this route can keep fetching the earlier
  /// developments the sheet had not reached.
  final String? cursor;

  final String incidentId;

  /// Supplied only by tests; the route otherwise talks to the live feed.
  final NewsRepository? repository;

  const StoryPagerPage({
    super.key,
    required this.events,
    required this.initialIndex,
    required this.incidentId,
    this.cursor,
    this.repository,
  });

  @override
  State<StoryPagerPage> createState() => _StoryPagerPageState();
}

class _StoryPagerPageState extends State<StoryPagerPage> {
  late final NewsRepository _repository = widget.repository ?? NewsRepository();
  late final PageController _pager = PageController(
    initialPage: widget.initialIndex,
  );
  late final List<NewsArticle> _events = [...widget.events];
  late String? _cursor = widget.cursor;
  late int _index = widget.initialIndex;
  bool _loading = false;

  /// How close to the oldest loaded development the reader must get before the
  /// next page of the chronology is fetched. Two, so the swipe that needs it
  /// has somewhere to land while the request is in flight.
  static const int _prefetchThreshold = 2;

  /// How long a tapped step takes. The swipe sets the pace otherwise.
  static const Duration _step = Duration(milliseconds: 260);

  @override
  void dispose() {
    _pager.dispose();
    super.dispose();
  }

  /// The list runs newest first and the pager is reversed, so a higher index is
  /// further left and further back in time.
  bool get _hasEarlier => _index < _events.length - 1 || _cursor != null;
  bool get _hasLater => _index > 0;

  Future<void> _loadEarlier() async {
    if (_loading || _cursor == null) return;
    setState(() => _loading = true);
    try {
      final page = await _repository.getTimeline(
        widget.incidentId,
        before: _cursor,
      );
      if (!mounted) return;
      setState(() {
        final seen = _events.map((a) => a.id).toSet();
        // Appending puts them on the left, where they belong, and leaves every
        // index the reader is standing on unchanged.
        _events.addAll(page.items.where((a) => seen.add(a.id)));
        _cursor = page.nextCursor;
        _loading = false;
      });
    } catch (_) {
      // A failed fetch leaves the developments already loaded readable; the
      // rail simply stops at the oldest of them.
      if (mounted) setState(() => _loading = false);
    }
  }

  void _onPageChanged(int index) {
    setState(() => _index = index);
    if (index >= _events.length - 1 - _prefetchThreshold) _loadEarlier();
  }

  @override
  Widget build(BuildContext context) {
    const colors = AppColorScheme.dark;
    return Scaffold(
      backgroundColor: colors.bg,
      body: Stack(
        children: [
          PageView.builder(
            controller: _pager,
            // Index 0 is the latest development, so reversing the axis puts it
            // on the right and runs time left to right. It also means a fetched
            // page of earlier developments extends the list leftwards without
            // moving the page the reader is on.
            reverse: true,
            itemCount: _events.length,
            onPageChanged: _onPageChanged,
            itemBuilder: (context, index) {
              final article = _events[index];
              return BlocBuilder<ReelBloc, ReelState>(
                builder: (context, state) => ImmersiveArticleView(
                  article: article,
                  colors: colors,
                  isLiked: state.isLiked(article.id),
                  isSaved: state.isSaved(article.id),
                  onLike: () =>
                      interactWithArticle(context, article, save: false),
                  onSave: () =>
                      interactWithArticle(context, article, save: true),
                  // A place in a story, not in the feed: nothing to page up to
                  // and no feed progress to report.
                  inFeed: false,
                  onNext: null,
                  hasNext: false,
                  footer: _Rail(
                    hasEarlier: _hasEarlier,
                    hasLater: _hasLater,
                    loading: _loading,
                    onEarlier: () =>
                        _pager.nextPage(duration: _step, curve: Curves.easeOut),
                    onLater: () => _pager.previousPage(
                      duration: _step,
                      curve: Curves.easeOut,
                    ),
                  ),
                ),
              );
            },
          ),
          Positioned(
            top: MediaQuery.paddingOf(context).top + 4,
            left: 6,
            child: IconButton(
              tooltip: 'Back to the chronology',
              onPressed: () => Navigator.of(context).maybePop(),
              style: IconButton.styleFrom(
                backgroundColor: Colors.black45,
                foregroundColor: Colors.white,
              ),
              icon: const Icon(Icons.arrow_back_ios_new, size: 17),
            ),
          ),
        ],
      ),
    );
  }
}

/// The way through the incident, in the line the chronology link used to hold.
///
/// Two words and two chevrons rather than a position and a count: the reader's
/// place is knowable only among the developments loaded so far, and a "4 of 12"
/// that became "4 of 42" as the next page arrived would be worse than no
/// number. Which way is earlier, and whether there is anything that way, is
/// what the line has to say — and it teaches the swipe that does the same
/// thing.
class _Rail extends StatelessWidget {
  final bool hasEarlier;
  final bool hasLater;
  final bool loading;
  final VoidCallback onEarlier;
  final VoidCallback onLater;

  const _Rail({
    required this.hasEarlier,
    required this.hasLater,
    required this.loading,
    required this.onEarlier,
    required this.onLater,
  });

  static const Key key_ = ValueKey('storyRail');

  @override
  Widget build(BuildContext context) => Padding(
    key: key_,
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        _Step(
          label: 'Earlier',
          icon: Icons.chevron_left,
          enabled: hasEarlier && !loading,
          onTap: onEarlier,
        ),
        const Spacer(),
        if (loading)
          const SizedBox(
            width: 14,
            height: 14,
            child: CircularProgressIndicator(
              strokeWidth: 1.6,
              color: ImmersiveArticleView.accent,
            ),
          ),
        const Spacer(),
        _Step(
          label: 'Later',
          icon: Icons.chevron_right,
          enabled: hasLater,
          onTap: onLater,
          iconFirst: false,
        ),
      ],
    ),
  );
}

class _Step extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool enabled;
  final VoidCallback onTap;
  final bool iconFirst;

  const _Step({
    required this.label,
    required this.icon,
    required this.enabled,
    required this.onTap,
    this.iconFirst = true,
  });

  @override
  Widget build(BuildContext context) {
    // Kept in place when there is nothing that way, rather than removed: the
    // rail should not shift under the reader's thumb as they move through the
    // story.
    final color = enabled
        ? ImmersiveArticleView.accent
        : Colors.white.withValues(alpha: 0.28);
    final text = Text(
      label,
      style: TextStyle(color: color, fontSize: 12.5, height: 1.2),
    );
    return InkWell(
      onTap: enabled ? onTap : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 9),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: iconFirst
              ? [Icon(icon, color: color, size: 19), const SizedBox(width: 2), text]
              : [text, const SizedBox(width: 2), Icon(icon, color: color, size: 19)],
        ),
      ),
    );
  }
}

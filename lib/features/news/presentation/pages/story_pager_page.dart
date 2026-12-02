import 'package:flutter/material.dart';

import '../../data/repositories/news_repository.dart';
import '../../domain/entities/news_article.dart';
import '../photo_prefetch.dart';
import '../widgets/immersive_article_view.dart';
import '../widgets/sourced_article_view.dart';
import '../../../../core/widgets/civic_widgets.dart';
import '../../../../core/widgets/swipe_hint.dart';
import '../../../../core/localization/app_localizations.dart';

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

  /// The outlet's report the reader picked, when they picked one.
  ///
  /// A widely covered development has several accounts; a source tapped in the
  /// chronology stands in for the first outlet's report at [initialIndex], so
  /// the deck opens on the account the reader asked for while the
  /// developments either side stay the chronology's own.
  final NewsArticle? report;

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
    this.report,
    this.cursor,
    this.repository,
  });

  @override
  State<StoryPagerPage> createState() => _StoryPagerPageState();
}

class _StoryPagerPageState extends State<StoryPagerPage> {
  late final NewsRepository _repository = widget.repository ?? NewsRepository();

  /// The neighbours show at the edges, so a development is visibly one of a
  /// series rather than a screen that happens to move.
  static const double _viewport = 0.9;

  late final PageController _pager = PageController(
    initialPage: widget.initialIndex,
    viewportFraction: _viewport,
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

  @override
  void initState() {
    super.initState();
    _prefetchAround(widget.initialIndex);
  }

  /// Starts the photos of the developments either side of [index] downloading
  /// while the reader is still on this one.
  void _prefetchAround(int index) => prefetchPhotos([
    for (final i in [index + 1, index - 1, index + 2, index - 2])
      if (i >= 0 && i < _events.length) ...[
        _events[i].thumbnailUrl,
        _events[i].imageUrl,
      ],
  ]);

  void _onPageChanged(int index) {
    _prefetchAround(index);
    setState(() => _index = index);
    if (index >= _events.length - 1 - _prefetchThreshold) _loadEarlier();
  }

  @override
  Widget build(BuildContext context) {
    final colors = civicColors(context);
    return Scaffold(
      backgroundColor: colors.page,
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
              final event = _events[index];
              return _Card(
                pager: _pager,
                index: index,
                resting: widget.initialIndex.toDouble(),
                // Opens on the first outlet's report — or the one the reader
                // picked from the chronology — with every outlet that covered
                // the development a tap away along the bottom.
                child: SourcedArticleView(
                  key: ValueKey(event.id),
                  event: event,
                  report: index == widget.initialIndex ? widget.report : null,
                  colors: colors,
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
          // First visit only: shows that the developments are a swipe apart.
          if (_events.length > 1)
            Positioned(
              right: 4,
              top: 0,
              bottom: 0,
              child: Center(
                child: SwipeHint(
                  id: 'swipe_story',
                  color: colors.accent,
                  direction: SwipeHintDirection.sideways,
                  dismissOn: _pager,
                ),
              ),
            ),
          Positioned(
            top: MediaQuery.paddingOf(context).top + 16,
            left: 18,
            child: IconButton(
              tooltip: tr('Back to the chronology'),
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

/// One development, as a card in a deck.
///
/// The card is what makes the swipe legible: a development sits in a stack of
/// them, its neighbours showing at both edges, so the reader can see there is
/// something either side before they have touched anything.
///
/// The neighbours are set back — smaller and dimmer — rather than merely
/// clipped. Left flat they read as a seam down the edge of the screen, because
/// the panel below the photograph is one dark colour and a strip of it looks
/// like a rendering fault. Set back, the same strip reads as the card behind
/// this one.
///
/// It is a deck, not a Tinder hand: the swipe moves through a sequence and the
/// reader must be able to come back, so nothing is thrown away and nothing
/// rotates.
class _Card extends StatelessWidget {
  final PageController pager;
  final int index;

  /// Where the deck sits before the controller has been laid out and can
  /// report a page of its own.
  final double resting;

  final Widget child;

  const _Card({
    required this.pager,
    required this.index,
    required this.resting,
    required this.child,
  });

  /// How far back a neighbour sits, and how far it fades.
  static const double _setBack = 0.055;
  static const double _fade = 0.42;

  @override
  Widget build(BuildContext context) {
    final safeTop = MediaQuery.paddingOf(context).top;
    return AnimatedBuilder(
      animation: pager,
      builder: (context, card) {
        final page = pager.hasClients && pager.position.haveDimensions
            ? pager.page ?? resting
            : resting;
        // 0 while this card is the one being read, 1 once it is fully a
        // neighbour — and everything between, so the deck settles as the
        // reader drags rather than after they let go.
        final away = (page - index).abs().clamp(0.0, 1.0);
        return Transform.scale(
          scale: 1 - _setBack * away,
          child: Opacity(opacity: 1 - _fade * away, child: card),
        );
      },
      child: Padding(
        padding: EdgeInsets.fromLTRB(5, safeTop + 8, 5, 12),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            boxShadow: const [
              BoxShadow(
                color: Color(0x66000000),
                blurRadius: 22,
                offset: Offset(0, 8),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(26),
            // The card supplies its own top inset now, so the photograph must
            // not add the status bar's again inside it.
            child: MediaQuery.removePadding(
              context: context,
              removeTop: true,
              removeBottom: true,
              child: child,
            ),
          ),
        ),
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
          label: tr('Earlier'),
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
          label: tr('Later'),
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
        ? civicColors(context).accent
        : civicColors(context).inkFaint;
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
              ? [
                  Icon(icon, color: color, size: 19),
                  const SizedBox(width: 2),
                  text,
                ]
              : [
                  text,
                  const SizedBox(width: 2),
                  Icon(icon, color: color, size: 19),
                ],
        ),
      ),
    );
  }
}

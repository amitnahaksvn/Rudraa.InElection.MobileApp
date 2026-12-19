import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/widgets/app_back_button.dart';
import '../data/pulse_event.dart';
import '../data/pulse_story.dart';
import 'pulse_event_pages.dart';
import 'pulse_parts.dart';
import 'pulse_story_templates.dart';

// A Pulse topic as pages to swipe through. The first is always the topic's own
// dashboard, exactly as it has always been; the rest are editorial pages the
// server makes from the topic's record and articles. A floating capsule of
// dots, the dashboard's included, shows where the reader is and jumps to a
// page when one is tapped. A topic whose pages cannot be had (none made, or the
// network is down) shows the dashboard alone, as before.

/// Room kept under every page for the capsule of dots.
const _capsule = 52.0;

const _cyan = Color(0xFF22DCEE);

/// Opens [event] full screen, on its dashboard with its editorial pages beside it.
Future<void> openPulseReader(BuildContext context, PulseEvent event) =>
    Navigator.of(context).push(
      // Full screen, so the app's bottom menu steps aside for it.
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => PulseStoryReader(event: event),
      ),
    );

/// Takes the reader to the first editorial page, or opens one on the dashboard
/// when the call comes from somewhere with no reader around it (the Home feed).
Future<void> openPulseStory(BuildContext context, PulseEvent event) {
  final scope = PulseReaderScope.maybeOf(context);
  if (scope != null) {
    scope.goToStory();
    return Future.value();
  }
  return openPulseReader(context, event);
}

/// What the dashboard inside a reader can ask of it.
class PulseReaderScope extends InheritedWidget {
  final VoidCallback goToStory;
  const PulseReaderScope({
    super.key,
    required this.goToStory,
    required super.child,
  });

  static PulseReaderScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PulseReaderScope>();

  @override
  bool updateShouldNotify(PulseReaderScope old) => false;
}

class PulseStoryReader extends StatefulWidget {
  final PulseEvent event;
  const PulseStoryReader({super.key, required this.event});

  @override
  State<PulseStoryReader> createState() => _PulseStoryReaderState();
}

class _PulseStoryReaderState extends State<PulseStoryReader> {
  late final Future<PulseStory?> _story = _load();
  final _pages = PageController();
  int _page = 0;
  int _count = 1;

  /// How far a horizontal list inside a page has been dragged past its own end,
  /// which turns the page instead: a list never swallows the reader's swipe.
  double _past = 0;
  bool _turned = false;

  /// The editorial pages, or null when there are none or they cannot be had:
  /// the dashboard stands on its own then.
  Future<PulseStory?> _load() async {
    try {
      final story = await PulseStory.load(widget.event.incidentId);
      return story.cards.isEmpty ? null : story;
    } catch (_) {
      return null;
    }
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  bool _onScroll(ScrollNotification n) {
    // Only the lists inside a page (the reader's own PageView is at depth 0).
    if (n.depth == 0 || n.metrics.axis != Axis.horizontal) return false;
    if (n is ScrollStartNotification) {
      _past = 0;
      _turned = false;
    } else if (n is OverscrollNotification && n.dragDetails != null) {
      _past += n.overscroll;
      if (!_turned && _past.abs() > 28) {
        final to = _page + (_past > 0 ? 1 : -1);
        if (to >= 0 && to < _count) {
          _turned = true;
          _goTo(to);
        }
      }
    }
    return false;
  }

  void _goTo(int page) => _pages.animateToPage(
    page,
    duration: const Duration(milliseconds: 350),
    curve: Curves.easeOutCubic,
  );

  /// The next two pages' photographs are fetched while this one is read.
  void _warm(PulseStory story, int page) {
    for (var i = page; i < page + 2 && i < story.cards.length; i++) {
      final card = story.cards[i];
      final url = card.imageUrl ?? card.images.firstOrNull?.url;
      if (url != null) precacheImage(CachedNetworkImageProvider(url), context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return Scaffold(
      backgroundColor: pulseNight,
      body: FutureBuilder<PulseStory?>(
        future: _story,
        builder: (context, snap) {
          final story = snap.data;
          final count = 1 + (story?.cards.length ?? 0);
          _count = count;
          // With a story the dashboard leaves room for the capsule; alone it is
          // exactly as it was.
          final MediaQueryData inset = story == null
              ? media
              : media.copyWith(
                  padding: media.padding.copyWith(
                    bottom: media.padding.bottom + _capsule,
                  ),
                  viewPadding: media.viewPadding.copyWith(
                    bottom: media.viewPadding.bottom + _capsule,
                  ),
                );
          return PulseReaderScope(
            goToStory: () => story == null ? null : _goTo(1),
            child: Stack(
              fit: StackFit.expand,
              children: [
                NotificationListener<ScrollNotification>(
                  onNotification: _onScroll,
                  child: PageView.builder(
                    controller: _pages,
                    itemCount: count,
                    physics: story == null
                        ? const NeverScrollableScrollPhysics()
                        : const PageScrollPhysics(),
                    onPageChanged: (i) {
                      setState(() => _page = i);
                      if (story != null) _warm(story, i);
                    },
                    itemBuilder: (context, i) => _Keep(
                      child: MediaQuery(
                        data: inset,
                        child: i == 0
                            ? pulseDashboardPage(widget.event)
                            : StoryTemplatePage(
                                card: story!.cards[i - 1],
                                event: widget.event,
                                pad: inset.padding,
                                onExplore: () =>
                                    openPulseTimeline(context, widget.event),
                              ),
                      ),
                    ),
                  ),
                ),
                if (story != null) ...[
                  // Under the capsule, so text scrolling past it stays readable.
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: 150,
                    child: IgnorePointer(
                      child: AnimatedOpacity(
                        duration: const Duration(milliseconds: 200),
                        opacity: _page > 1 ? 1 : 0,
                        child: const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Color(0x00031622), Color(0xF2031622)],
                              stops: [0, 0.7],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  _Header(visible: _page > 0),
                  _Bubbles(page: _page, count: count, onTap: _goTo),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Keeps a page built while it is off screen, so the dashboard keeps its
/// scroll position and state when the reader swipes away and back.
class _Keep extends StatefulWidget {
  final Widget child;
  const _Keep({required this.child});

  @override
  State<_Keep> createState() => _KeepState();
}

class _KeepState extends State<_Keep> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

/// The way out and the name, over the editorial pages. The dashboard has its own.
class _Header extends StatelessWidget {
  final bool visible;
  const _Header({required this.visible});

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: IgnorePointer(
        ignoring: !visible,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 200),
          opacity: visible ? 1 : 0,
          child: DecoratedBox(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x99031622), Color(0x00031622)],
              ),
            ),
            child: Padding(
              padding: EdgeInsets.fromLTRB(8, top + 4, 8, 14),
              child: Row(
                children: [
                  const Padding(
                    padding: EdgeInsets.all(4),
                    child: AppBackButton(onPhoto: true),
                  ),
                  Expanded(
                    child: Center(
                      child: ExcludeSemantics(
                        child: Text.rich(
                          TextSpan(
                            text: 'CIVIX ',
                            children: [
                              TextSpan(
                                text: 'PULSE',
                                style: TextStyle(color: _cyan),
                              ),
                            ],
                          ),
                          style: pulseSans(
                            16,
                            color: Colors.white,
                            weight: FontWeight.w700,
                          ).copyWith(letterSpacing: 0.6),
                        ),
                      ),
                    ),
                  ),
                  // Balances the back button, so the name sits in the middle.
                  const SizedBox(width: 48),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The floating capsule of dots: small ones, a long cyan one where the reader
/// is. With many pages only the ones around the reader are drawn.
class _Bubbles extends StatelessWidget {
  final int page, count;
  final ValueChanged<int> onTap;
  const _Bubbles({
    required this.page,
    required this.count,
    required this.onTap,
  });

  static const _window = 11;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    final from = count <= _window
        ? 0
        : (page - _window ~/ 2).clamp(0, count - _window);
    final to = count <= _window ? count : from + _window;
    return Positioned(
      left: 0,
      right: 0,
      bottom: bottom + 10 - (bottom > 0 ? 4 : 0),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: const Color(0xCC07202C),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: Colors.white12),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = from; i < to; i++)
                Semantics(
                  button: true,
                  selected: i == page,
                  label: '${tr('Slide')} ${i + 1} ${tr('of')} $count',
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onTap(i),
                    // A large target around a small dot.
                    child: SizedBox(
                      width: 28,
                      height: 40,
                      child: Center(
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOut,
                          width: i == page ? 24 : 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: i == page ? _cyan : Colors.white54,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

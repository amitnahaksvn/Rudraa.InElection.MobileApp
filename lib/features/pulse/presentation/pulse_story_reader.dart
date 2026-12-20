import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/widgets/back_icon.dart';
import '../../../core/widgets/app_back_button.dart';
import '../../../core/widgets/civic_widgets.dart';
import '../data/pulse_event.dart';
import '../data/pulse_story.dart';
import '../data/static_pulses.dart';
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
  final Widget Function(BuildContext, String, double)? photoBuilder;
  const PulseStoryReader({super.key, required this.event, this.photoBuilder});

  @override
  State<PulseStoryReader> createState() => _PulseStoryReaderState();
}

class _PulseStoryReaderState extends State<PulseStoryReader> {
  late Future<PulseStory?> _story = _load();
  final _pages = PageController();
  int _page = 0;
  int _count = 1;
  bool _retrying = false;

  /// How far a horizontal list inside a page has been dragged past its own end,
  /// which turns the page instead: a list never swallows the reader's swipe.
  double _past = 0;
  bool _turned = false;

  /// The editorial pages, or null when there are none or they cannot be had:
  /// the dashboard stands on its own then.
  Future<PulseStory?> _load() async {
    final local = StaticPulses.storyFor(widget.event.incidentId);
    if (local != null) return local.cards.isEmpty ? null : local;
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

  void _goTo(int page) {
    if (!_pages.hasClients || page < 0 || page >= _count) return;
    _pages.animateToPage(
      page,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
    );
  }

  /// The next two pages' photographs are fetched while this one is read.
  void _warm(PulseStory story, int page) {
    for (var i = page; i < page + 2 && i < story.cards.length; i++) {
      final card = story.cards[i];
      final urls = <String>{
        if (card.imageUrl != null) card.imageUrl!,
        for (final image in card.images) image.url,
        for (final item in card.items)
          if (item.imageUrl != null) item.imageUrl!,
      };
      if (widget.photoBuilder == null) {
        for (final url in urls.take(3)) {
          final ImageProvider provider = url.startsWith('assets/')
              ? AssetImage(url)
              : CachedNetworkImageProvider(url);
          precacheImage(provider, context, onError: (_, _) {});
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return Scaffold(
      backgroundColor: storyBackground(context),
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
            goToStory: () {
              if (story != null) {
                _goTo(1);
              } else if (snap.connectionState == ConnectionState.done &&
                  !_retrying) {
                _retrying = true;
                final future = _load();
                setState(() => _story = future);
                future.then((loaded) {
                  if (!mounted) return;
                  _retrying = false;
                  if (loaded != null) {
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (mounted) _goTo(1);
                    });
                  }
                });
              }
            },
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
                                photoBuilder: widget.photoBuilder,
                                onExplore: () =>
                                    openPulseTimeline(context, widget.event),
                              ),
                      ),
                    ),
                  ),
                ),
                if (story != null) ...[
                  // Keep the editorial footer opaque; do not fade or obscure
                  // the bottom portion of the article.
                  if (_page > 0)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      height: media.padding.bottom + _capsule,
                      child: IgnorePointer(
                        child: ColoredBox(color: storyBackground(context)),
                      ),
                    ),
                  if (_page > 0 && _page < count)
                    // The photograph sits inside the card, below this
                    // header, so the name is set on the page itself.
                    const _Header(onPhoto: false),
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
  final bool onPhoto;
  const _Header({required this.onPhoto});

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink = onPhoto ? Colors.white : civicColors(context).ink;
    final accent = onPhoto ? const Color(0xFF22DDEB) : storyAccent(context);
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: onPhoto || dark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: onPhoto ? null : storyBackground(context),
            gradient: onPhoto
                ? const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xA0000000), Color(0x00000000)],
                  )
                : null,
          ),
          child: Padding(
            padding: EdgeInsets.fromLTRB(12, top + 2, 12, 8),
            child: Row(
              children: [
                AppBackButton(onPhoto: onPhoto),
                Expanded(
                  child: Center(
                    child: Text.rich(
                      TextSpan(
                        text: 'CIVIX ',
                        children: [
                          TextSpan(
                            text: 'PULSE',
                            style: TextStyle(color: accent),
                          ),
                        ],
                      ),
                      style: pulseSans(
                        17,
                        color: ink,
                        weight: FontWeight.w700,
                      ).copyWith(letterSpacing: 0.6),
                    ),
                  ),
                ),
                const SizedBox(width: 40),
              ],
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

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    final available = MediaQuery.sizeOf(context).width - 32;
    // Twelve dots fit typical phones. On a narrow device or a long story the
    // window follows the reader, rather than overflowing the screen.
    final window = ((available - 150) / 21).floor().clamp(1, 12).toInt();
    final from = count <= window
        ? 0
        : (page - window ~/ 2).clamp(0, count - window).toInt();
    final to = count <= window ? count : from + window;
    return Positioned(
      left: 0,
      right: 0,
      bottom: bottom + 10 - (bottom > 0 ? 4 : 0),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: Theme.of(context).brightness == Brightness.dark
                ? const Color(0xFF17252D)
                : civicColors(context).surface,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: civicColors(context).border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Where the reader is, in words as well as dots.
              Padding(
                padding: const EdgeInsets.only(left: 8, right: 2),
                child: Text(
                  '${page + 1} ${tr('of')} $count',
                  style: pulseSans(
                    12.5,
                    color: civicColors(context).inkSoft,
                    weight: FontWeight.w700,
                  ),
                ),
              ),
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
                      width: i == page ? 38 : 21,
                      height: 40,
                      child: Center(
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOut,
                          width: i == page ? 30 : 7,
                          height: i == page ? 11 : 7,
                          decoration: BoxDecoration(
                            color: i == page
                                ? storyAccent(context)
                                : (Theme.of(context).brightness ==
                                          Brightness.dark
                                      ? const Color(0xFFADB7BE)
                                      : civicColors(context).inkFaint),
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              // A clear way on for anyone who would rather tap than swipe.
              Semantics(
                button: true,
                enabled: page < count - 1,
                label: 'Next',
                child: InkResponse(
                  onTap: page < count - 1 ? () => onTap(page + 1) : null,
                  radius: 24,
                  child: SizedBox(
                    width: 40,
                    height: 40,
                    child: Icon(
                      Icons.chevron_right_rounded,
                      size: 24,
                      color: page < count - 1
                          ? storyAccent(context)
                          : civicColors(context).inkFaint,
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

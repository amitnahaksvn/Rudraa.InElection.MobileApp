import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/widgets/back_icon.dart';
import '../../../core/widgets/app_back_button.dart';
import '../data/pulse_event.dart';
import '../data/pulse_story.dart';
import '../data/static_pulses.dart';
import '../data/summit_insight_pages.dart';
import 'event_page.dart';
import 'pulse_event_pages.dart';
import 'pulse_insight.dart';
import 'pulse_parts.dart';
import 'pulse_story_templates.dart';
import 'summit_view.dart';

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

  /// The reader's own bookmark, as on the Pulse listing: a local mark.
  bool _saved = false;

  /// How far a horizontal list inside a page has been dragged past its own end,
  /// which turns the page instead: a list never swallows the reader's swipe.
  double _past = 0;
  bool _turned = false;

  /// The editorial pages, or null when there are none or they cannot be had:
  /// the dashboard stands on its own then.
  ///
  /// A summit always reads its generated insight pages after the
  /// dashboard, even where the server also sent generic story cards:
  /// those cards used to win, so G20 showed the cream templates and
  /// never the summit pages. The server story is still read for a
  /// summit, so its latest developments can be folded into the
  /// insight pages; where it cannot be had, the summit pages are made
  /// from the record alone. Every other topic reads the server story
  /// exactly as before.
  Future<PulseStory?> _load() async {
    final local = StaticPulses.storyFor(widget.event.incidentId);
    if (local != null) return local.cards.isEmpty ? null : local;
    PulseStory? server;
    try {
      final story = await PulseStory.load(widget.event.incidentId);
      if (story.cards.isNotEmpty) server = story;
    } catch (_) {
      // No server story: a summit still gets its insight pages, made
      // from its own record, after its dashboard first page.
    }
    if (widget.event.isSummit) {
      return summitInsightStory(widget.event, serverStory: server) ?? server;
    }
    return server;
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  /// How many pages the dashboard takes, ahead of the editorial ones.
  int get _lead => splitsDashboard(widget.event) ? summitDashboardParts : 1;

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
          final lead = _lead;
          final count = lead + (story?.cards.length ?? 0);
          _count = count;
          final paged = count > 1;
          // With a story the dashboard leaves room for the capsule; alone it is
          // exactly as it was.
          final MediaQueryData inset = !paged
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
                _goTo(lead);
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
                      if (mounted) _goTo(lead);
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
                    physics: !paged
                        ? const NeverScrollableScrollPhysics()
                        : const PageScrollPhysics(),
                    onPageChanged: (i) {
                      setState(() => _page = i);
                      if (story != null && i >= lead - 1) {
                        _warm(story, i - lead + 1);
                      }
                    },
                    itemBuilder: (context, i) => _Keep(
                      child: MediaQuery(
                        data: inset,
                        child: i < lead
                            ? lead == 1
                                  ? pulseDashboardPage(widget.event)
                                  : EventPage(
                                      event: widget.event,
                                      layout: EventLayout.summit,
                                      part: i,
                                    )
                            : StoryTemplatePage(
                                card: story!.cards[i - lead],
                                event: widget.event,
                                pad: inset.padding,
                                photoBuilder: widget.photoBuilder,
                                onExplore: () =>
                                    openPulseTimeline(context, widget.event),
                                onShare: () => sharePulse(context, [
                                  widget.event.name,
                                ], incidentId: widget.event.incidentId),
                              ),
                      ),
                    ),
                  ),
                ),
                if (paged) ...[
                  if (story != null && _page >= lead && _page < count)
                    // The header floats over the template's own ground:
                    // a dark hero or navy page, or the cream impact page.
                    _Header(template: story.cards[_page - lead].template),
                  _Bubbles(
                    page: _page,
                    count: count,
                    onTap: _goTo,
                    saved: _saved,
                    onSave: () => setState(() => _saved = !_saved),
                    onShare: () => sharePulse(context, [
                      widget.event.name,
                    ], incidentId: widget.event.incidentId),
                  ),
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

/// The way out, the name and which template this page is, floating over
/// the editorial pages. The dashboard has its own header.
class _Header extends StatelessWidget {
  final StoryTemplate template;
  const _Header({required this.template});

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    // Numbers, Timeline and the summit insight pages are dark grounds;
    // Editorial and Impact are cream. The header's ink follows the
    // ground it floats over, and a summit page carries the insight
    // brand mark beside the name.
    final summit = template == StoryTemplate.summit;
    final darkGround =
        summit ||
        template == StoryTemplate.numbers ||
        template == StoryTemplate.timeline;
    final ink = darkGround ? PulseInsight.cream : PulseInsight.inkOnCream;
    final accent = darkGround ? PulseInsight.cyan : PulseInsight.teal;
    final pillGround = darkGround ? PulseInsight.amber : PulseInsight.navy;
    final pillInk = darkGround ? PulseInsight.navy : PulseInsight.cream;
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: darkGround
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, top + 2, 25, 8),
          child: Row(
            children: [
              AppBackButton(onPhoto: darkGround),
              Expanded(
                child: Row(
                  // Summit insight pages carry the brand top-right, as
                  // on the reference pages; other templates centre it.
                  mainAxisAlignment: summit
                      ? MainAxisAlignment.end
                      : MainAxisAlignment.center,
                  children: [
                    if (summit) ...[
                      const Icon(
                        Icons.lightbulb_rounded,
                        size: 17,
                        color: PulseInsight.amber,
                      ),
                      const SizedBox(width: 5),
                    ],
                    Text.rich(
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
                        14.5,
                        color: ink,
                        weight: FontWeight.w800,
                      ).copyWith(letterSpacing: 0.6),
                    ),
                    if (summit) const SizedBox(width: 12),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: pillGround,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  template.name.toUpperCase(),
                  style: pulseSans(
                    10,
                    color: pillInk,
                    weight: FontWeight.w800,
                  ).copyWith(letterSpacing: 0.8),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The floating capsule: where the reader is in words and dots, a
/// bookmark, a share, and a chevron on. A dark navy pill on every page,
/// so it reads the same over cream, navy and photographs alike.
class _Bubbles extends StatelessWidget {
  final int page, count;
  final ValueChanged<int> onTap;
  final bool saved;
  final VoidCallback onSave, onShare;
  const _Bubbles({
    required this.page,
    required this.count,
    required this.onTap,
    required this.saved,
    required this.onSave,
    required this.onShare,
  });

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    final available = MediaQuery.sizeOf(context).width - 32;
    // Dots share the capsule with the count, bookmark, share and chevron.
    // On a narrow device or a long story the window follows the reader,
    // rather than overflowing the screen.
    final window = ((available - 195) / 18).floor().clamp(1, 12).toInt();
    final from = count <= window
        ? 0
        : (page - window ~/ 2).clamp(0, count - window).toInt();
    final to = count <= window ? count : from + window;
    Widget action({
      required String label,
      required IconData icon,
      required Color color,
      required VoidCallback? onTap,
    }) => Semantics(
      button: true,
      enabled: onTap != null,
      label: label,
      child: InkResponse(
        onTap: onTap,
        radius: 20,
        child: SizedBox(
          width: 34,
          height: 36,
          child: Icon(icon, size: 18, color: color),
        ),
      ),
    );
    return Positioned(
      left: 0,
      right: 0,
      bottom: bottom + 10 - (bottom > 0 ? 4 : 0),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: PulseInsight.navyDeep.withValues(alpha: 0.94),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: PulseInsight.cream.withValues(alpha: 0.16),
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x33031B2A),
                blurRadius: 18,
                offset: Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 8, right: 2),
                child: Text(
                  '${page + 1} ${tr('of')} $count',
                  style: pulseSans(
                    11.5,
                    color: PulseInsight.creamSoftText,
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
                      width: i == page ? 32 : 18,
                      height: 36,
                      child: Center(
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOut,
                          width: i == page ? 24 : 6,
                          height: i == page ? 9 : 6,
                          decoration: BoxDecoration(
                            color: i == page
                                ? PulseInsight.amber
                                : PulseInsight.cream.withValues(alpha: 0.4),
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              action(
                label: saved ? tr('Unsave') : tr('Save'),
                icon: saved ? Icons.bookmark : Icons.bookmark_border,
                color: saved ? PulseInsight.amber : PulseInsight.creamSoftText,
                onTap: onSave,
              ),
              action(
                label: tr('Share'),
                icon: Icons.ios_share_rounded,
                color: PulseInsight.creamSoftText,
                onTap: onShare,
              ),
              action(
                label: 'Next',
                icon: Icons.chevron_right_rounded,
                color: page < count - 1
                    ? PulseInsight.amber
                    : PulseInsight.cream.withValues(alpha: 0.35),
                onTap: page < count - 1 ? () => onTap(page + 1) : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

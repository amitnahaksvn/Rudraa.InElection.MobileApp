import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/navigation/app_shell.dart';
import '../../../../core/theme/app_backdrop.dart';
import '../../../../core/widgets/civic_widgets.dart';
import '../../../../core/widgets/swipe_hint.dart';
import '../../../news/data/repositories/news_repository.dart';
import '../../../news/domain/entities/news_article.dart';
import '../../../news/presentation/article_actions.dart';
import '../../../news/presentation/pages/article_web_page.dart';
import '../../../news/presentation/widgets/immersive_article_view.dart';
import '../../../reels/presentation/bloc/reel_bloc.dart';
import '../../../reels/presentation/bloc/reel_state.dart';
import '../../data/news_summary_repository.dart';
import '../../domain/news_summary.dart';
import '../widgets/summary_parts.dart';
import 'summary_event_page.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/localization/english_date.dart';

/// Daily or weekly politics, one period to a screen.
///
/// A swipe up or down moves to the period before or after. Within a period, the first screen is its summary and
/// swiping sideways walks its top events; tap an event for
/// the whole of it.
class NewsSummaryPage extends StatefulWidget {
  final SummaryKind initialKind;
  final NewsSummaryRepository? repository;

  /// Supplied only by tests; another outlet's report otherwise comes from the
  /// live feed.
  final NewsRepository? newsRepository;

  const NewsSummaryPage({
    super.key,
    this.initialKind = SummaryKind.day,
    this.repository,
    this.newsRepository,
  });

  /// The summary's place among the bottom menu's tabs: the middle, where its
  /// button is.
  static const int tab = 2;

  /// Opens the summary as a tab of its own, straight over Home, with the
  /// bottom menu still showing: like the menu's other pages, and without a
  /// slide. Does nothing when the summary is already the page on screen,
  /// unless [reopen] is set.
  ///
  /// A tapped summary alert sets [reopen]: it announces the newest period of
  /// its [kind], and the summary already on screen may be on another kind or
  /// scrolled back to an older period, so it is replaced by a fresh one.
  static Future<void> open(
    BuildContext context, {
    SummaryKind kind = SummaryKind.day,
    bool reopen = false,
  }) async {
    final navigator = Navigator.of(context);
    final name = AppTabObserver.routeName(tab);
    Route<dynamic>? top;
    // Reads the top route without popping it.
    navigator.popUntil((route) {
      top = route;
      return true;
    });
    if (!reopen && top?.settings.name == name) return;
    await navigator.pushAndRemoveUntil(
      PageRouteBuilder<void>(
        settings: RouteSettings(name: name),
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
        pageBuilder: (_, _, _) => NewsSummaryPage(initialKind: kind),
      ),
      (route) => route.isFirst,
    );
  }

  @override
  State<NewsSummaryPage> createState() => _NewsSummaryPageState();
}

class _NewsSummaryPageState extends State<NewsSummaryPage> {
  late final NewsSummaryRepository _repository =
      widget.repository ?? NewsSummaryRepository();

  /// The kind whose periods are on screen.
  late SummaryKind _kind = widget.initialKind;

  /// The kind chosen on the switch. It moves at once; the page follows when
  /// that kind's first periods arrive, so nothing blank shows in between.
  late final ValueNotifier<SummaryKind> _chosen = ValueNotifier(_kind);
  int _switching = 0;
  List<SummaryPeriod> _periods = [];
  String? _nextBefore;
  bool _loading = false;
  bool _exhausted = false;
  Object? _error;
  int _current = 0;

  PageController _vertical = PageController();

  /// Controllers of kinds switched away from: the page they drive is still
  /// on screen while it fades out, so they are let go with this one.
  final List<PageController> _retired = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _vertical.dispose();
    for (final controller in _retired) {
      controller.dispose();
    }
    _chosen.dispose();
    super.dispose();
  }

  Future<void> _load({bool reset = false}) async {
    if (_loading || (_exhausted && !reset)) return;
    setState(() {
      _loading = true;
      _error = null;
      if (reset) {
        _periods = [];
        _nextBefore = null;
        _exhausted = false;
        _current = 0;
        _vertical.dispose();
        _vertical = PageController();
      }
    });
    try {
      final page = await _repository.getPage(_kind, before: _nextBefore);
      if (!mounted) return;
      setState(() {
        _periods.addAll(page.items);
        _nextBefore = page.nextBefore;
        _exhausted = page.nextBefore == null;
      });
      _precache(_current + 1);
    } catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _precache(int index) {
    if (index < 0 || index >= _periods.length) return;
    final url = _periods[index].heroImageUrl;
    if (url != null) {
      precacheImage(CachedNetworkImageProvider(url), context).ignore();
    }
  }

  /// Daily to weekly, or back. The switch moves straight away; the periods
  /// on screen stay until the other kind's arrive, then give way to them in a
  /// short fade and slide.
  Future<void> _switchKind(SummaryKind kind) async {
    if (kind == _chosen.value) return;
    _chosen.value = kind;
    final request = ++_switching;
    if (kind == _kind) return; // Changed their mind before the other arrived.
    // Nothing on screen to keep: load as the page first did.
    if (_periods.isEmpty) {
      _kind = kind;
      _loading = false;
      return _load(reset: true);
    }
    try {
      final page = await _repository.getPage(kind);
      if (!mounted || request != _switching) return;
      setState(() {
        _kind = kind;
        _periods = List.of(page.items);
        _nextBefore = page.nextBefore;
        _exhausted = page.nextBefore == null;
        _loading = false;
        _error = null;
        _current = 0;
        _retired.add(_vertical);
        _vertical = PageController();
      });
      _precache(1);
    } catch (_) {
      if (!mounted || request != _switching) return;
      // The periods on screen are still good; say so and put the switch back.
      _chosen.value = _kind;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(
            kind == SummaryKind.week
                ? tr('The weekly summary couldn’t be loaded.')
                : tr('The daily summary couldn’t be loaded.'),
          ),
        ),
      );
    }
  }

  void _onPeriodChanged(int index) {
    setState(() => _current = index);
    _precache(index + 1);
    if (index >= _periods.length - 2) _load();
  }

  @override
  Widget build(BuildContext context) {
    final brightness = SummaryColors.apply(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value:
          (SummaryColors.dark
                  ? SystemUiOverlayStyle.light
                  : SystemUiOverlayStyle.dark)
              .copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        backgroundColor: SummaryColors.bg,
        // Keyed by the theme, so a change of theme while the summary is open
        // repaints every piece of it in the new palette.
        body: KeyedSubtree(key: ValueKey(brightness), child: _body()),
      ),
    );
  }

  Widget _body() {
    if (_periods.isEmpty) {
      return _StoryLoading(
        chosen: _chosen,
        onKind: _switchKind,
        // Bare shapes while it loads; a message where there is nothing to
        // wait for.
        message: _error != null
            ? _Problem(onRetry: () => _load(reset: true))
            : _loading
            ? null
            : const _Problem(empty: true),
      );
    }
    // Held here, so the kind fading out keeps its own periods and position
    // while the one fading in is built from the new ones.
    final more = !_exhausted;
    final kind = _kind;
    final periods = _periods;
    final controller = _vertical;
    // An up or down swipe changes the period from any of its stories: they
    // are read by swiping across, so up and down are free for it.
    final pager = PageView.builder(
      key: ValueKey(kind),
      controller: controller,
      scrollDirection: Axis.vertical,
      onPageChanged: _onPeriodChanged,
      itemCount: periods.length + (more ? 1 : 0),
      itemBuilder: (context, index) {
        if (index >= periods.length) {
          return _StoryLoading(
            chosen: _chosen,
            onKind: _switchKind,
            message: _error != null ? _Problem(onRetry: _load) : null,
          );
        }
        return _PeriodPager(
          key: ValueKey('${kind.name}-${periods[index].start}'),
          period: periods[index],
          chosen: _chosen,
          newsRepository: widget.newsRepository,
          onKind: _switchKind,
        );
      },
    );
    // The other kind fades in over the one on screen, which stays whole
    // beneath it until it is covered: nothing slides, and the page never
    // shows through between the two.
    final switcher = AnimatedSwitcher(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 280),
      switchInCurve: Curves.easeOut,
      transitionBuilder: (child, animation) => child.key == ValueKey(kind)
          ? FadeTransition(opacity: animation, child: child)
          : child,
      child: pager,
    );
    // First visit only: shows that the earlier summaries are a swipe up.
    return Stack(
      children: [
        Positioned.fill(child: switcher),
        if (periods.length > 1 || more)
          Positioned(
            left: 0,
            right: 0,
            bottom: 14,
            child: Center(
              child: SwipeHint(
                id: 'swipe_summary',
                color: SummaryColors.accent,
                direction: SwipeHintDirection.up,
                dismissOn: controller,
              ),
            ),
          ),
      ],
    );
  }
}

/// The theme's ground and skyline artwork.
class _Ground extends StatelessWidget {
  final Widget child;
  const _Ground({required this.child});

  @override
  Widget build(BuildContext context) => AppBackdrop(quiet: true, child: child);
}

/// What stands in for a story while the summary is fetched, set out as a story
/// is: the segments, the title and the switch, the photograph and the words,
/// as bare shapes. Where there is nothing to wait for, [message] stands in the
/// middle of the page instead of the words.
class _StoryLoading extends StatelessWidget {
  final ValueListenable<SummaryKind> chosen;
  final ValueChanged<SummaryKind> onKind;
  final Widget? message;

  const _StoryLoading({
    required this.chosen,
    required this.onKind,
    this.message,
  });

  @override
  Widget build(BuildContext context) {
    final dark = SummaryColors.dark;
    final size = MediaQuery.sizeOf(context);
    final photoHeight = math.min(size.height * 0.52, size.width * 1.05);
    final shape = dark
        ? Colors.white.withValues(alpha: 0.1)
        : SummaryColors.ink.withValues(alpha: 0.08);
    Widget block(double? width, double height, {double radius = 6}) =>
        Container(
          width: width,
          height: height,
          decoration: BoxDecoration(
            color: shape,
            borderRadius: BorderRadius.circular(radius),
          ),
        );
    return _Ground(
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: photoHeight,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [shape, shape.withValues(alpha: 0)],
                ),
              ),
            ),
          ),
          SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Row(
                    children: [
                      for (var i = 0; i < 10; i++)
                        Expanded(
                          child: Container(
                            height: 3,
                            margin: const EdgeInsets.symmetric(horizontal: 1.5),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(2),
                              color: shape,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            block(130, 14),
                            const SizedBox(height: 8),
                            block(92, 18),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      SizedBox(
                        width: 152,
                        child: _KindToggle(chosen: chosen, onKind: onKind),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (message != null)
            Center(child: message)
          else
            Positioned(
              top: photoHeight * 0.74,
              left: 0,
              right: 0,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    block(110, 26, radius: 13),
                    const SizedBox(height: 16),
                    block(double.infinity, 20),
                    const SizedBox(height: 8),
                    block(double.infinity, 20),
                    const SizedBox(height: 8),
                    block(200, 20),
                    const SizedBox(height: 18),
                    for (var i = 0; i < 3; i++) ...[
                      block(double.infinity, 13),
                      const SizedBox(height: 8),
                    ],
                    block(160, 13),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Problem extends StatelessWidget {
  final VoidCallback? onRetry;
  final bool empty;
  const _Problem({this.onRetry, this.empty = false});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 32),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.cloud_off_rounded, color: SummaryColors.inkSoft, size: 40),
        const SizedBox(height: 14),
        Text(
          empty
              ? tr('No summary is ready yet.')
              : tr('The summary couldn’t be loaded.'),
          textAlign: TextAlign.center,
          style: summarySans(16, weight: FontWeight.w600),
        ),
        if (onRetry != null) ...[
          const SizedBox(height: 16),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: SummaryColors.accent,
              foregroundColor: SummaryColors.onAccent,
            ),
            onPressed: onRetry,
            child: Text(tr('Try again')),
          ),
        ],
      ],
    ),
  );
}

/// One period: its summary, then its events, side by side.
class _PeriodPager extends StatefulWidget {
  final SummaryPeriod period;
  final ValueListenable<SummaryKind> chosen;
  final NewsRepository? newsRepository;
  final ValueChanged<SummaryKind> onKind;

  const _PeriodPager({
    super.key,
    required this.period,
    required this.chosen,
    required this.newsRepository,
    required this.onKind,
  });

  @override
  State<_PeriodPager> createState() => _PeriodPagerState();
}

class _PeriodPagerState extends State<_PeriodPager> {
  final PageController _pages = PageController();

  /// The story on screen. Held apart from the state, so a swipe rebuilds only
  /// what depends on it (the back button) and not every story's page.
  final ValueNotifier<int> _page = ValueNotifier(0);

  @override
  void initState() {
    super.initState();
    // The pictures of the stories on either side are ready before they are
    // swiped to, so a page does not stall as it slides in.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _warm(0);
    });
  }

  @override
  void dispose() {
    _page.dispose();
    _pages.dispose();
    super.dispose();
  }

  /// Loads and decodes the pictures of the stories around [page], at the sizes
  /// the pages draw them.
  void _warm(int page) {
    final events = widget.period.events;
    final width =
        (MediaQuery.sizeOf(context).width *
                MediaQuery.devicePixelRatioOf(context))
            .round();
    for (final i in [page - 1, page + 1, page + 2]) {
      if (i < 0 || i >= events.length) continue;
      final url = events[i].imageUrl;
      if (url == null || url.isEmpty) continue;
      final image = CachedNetworkImageProvider(url);
      for (final size in [width, _StoryPage.blurWidth]) {
        precacheImage(
          ResizeImage.resizeIfNeeded(size, null, image),
          context,
          onError: (_, _) {},
        );
      }
    }
  }

  /// Jumps rather than animates. From the cover, or from one event to a far
  /// one, sliding would scroll every story in between past the reader.
  void _go(int page) => _pages.jumpToPage(
    page.clamp(0, math.max(0, widget.period.events.length - 1)),
  );

  /// The story at its publisher, in the app's reader; its own page where the
  /// event names no link.
  /// A tap on a story cuts to the next, as a status does: no slide, which
  /// made every tap scroll the whole screen. A swipe still slides.
  void _next(int page) {
    if (page + 1 < widget.period.events.length) _pages.jumpToPage(page + 1);
  }

  /// A tap on a story's left third cuts back to the one before.
  void _previous(int page) {
    if (page > 0) _pages.jumpToPage(page - 1);
  }

  void _openStory(int page) {
    final event = widget.period.events[page];
    if (event.url.trim().isEmpty) {
      _openEvent(page + 1);
      return;
    }
    openArticleUrl(
      context,
      url: event.url,
      source: event.source,
      colors: civicColors(context),
    );
  }

  Future<void> _openEvent(int rank) async {
    final period = widget.period;
    final event = period.events[rank - 1];
    final moveTo = await Navigator.of(context).push<int>(
      // An ordinary page, so the bottom menu stays under it.
      MaterialPageRoute(
        builder: (_) => SummaryEventPage(period: period, event: event),
      ),
    );
    // A rank is one more than the page its event is on.
    if (moveTo != null && mounted) _go(moveTo - 1);
  }

  @override
  Widget build(BuildContext context) {
    final period = widget.period;
    // Back on an event — the Android back button or gesture — returns to the
    // cover the way the slide's own back arrow does, instead of leaving the
    // summary from the middle of it. On the cover, back leaves as usual.
    return ValueListenableBuilder<int>(
      valueListenable: _page,
      builder: (context, page, child) => PopScope(
        canPop: page == 0,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && page != 0) _go(0);
        },
        child: child!,
      ),
      child: PageView.builder(
        controller: _pages,
        // The stories next to the one on screen are built ahead, so the one
        // swiped to is already drawn as it slides in.
        allowImplicitScrolling: true,
        // The cover is the first story, so a swipe from it reaches the second.
        itemCount: math.max(1, period.events.length),
        onPageChanged: (page) {
          _page.value = page;
          _warm(page);
        },
        itemBuilder: (context, page) => _StoryPage(
          key: page < period.events.length
              ? ValueKey(period.events[page].eventId)
              : null,
          period: period,
          index: page,
          chosen: widget.chosen,
          onKind: widget.onKind,
          onOpen: () => _openStory(page),
          onNext: () => _next(page),
          onPrevious: () => _previous(page),
        ),
      ),
    );
  }
}

// ── The summary ────────────────────────────────────────────────────────────

/// Daily on the left, Weekly on the right. A filled thumb sits under the one
/// chosen and slides across when the other is.
class _KindToggle extends StatelessWidget {
  static const _kinds = [SummaryKind.day, SummaryKind.week];

  final ValueListenable<SummaryKind> chosen;
  final ValueChanged<SummaryKind> onKind;
  const _KindToggle({required this.chosen, required this.onKind});

  @override
  Widget build(BuildContext context) {
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 260);
    return Center(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 300),
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: SummaryColors.chipFill,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: SummaryColors.chipBorder),
        ),
        child: ValueListenableBuilder<SummaryKind>(
          valueListenable: chosen,
          builder: (context, kind, _) => Stack(
            children: [
              Positioned.fill(
                child: AnimatedAlign(
                  duration: duration,
                  curve: Curves.easeOutCubic,
                  alignment: kind == SummaryKind.day
                      ? Alignment.centerLeft
                      : Alignment.centerRight,
                  child: FractionallySizedBox(
                    widthFactor: 0.5,
                    heightFactor: 1,
                    child: DecoratedBox(
                      decoration: ShapeDecoration(
                        color: SummaryColors.accent,
                        shape: const StadiumBorder(),
                      ),
                    ),
                  ),
                ),
              ),
              Row(
                children: [
                  for (final k in _kinds)
                    Expanded(
                      child: Semantics(
                        button: true,
                        selected: k == kind,
                        child: Material(
                          type: MaterialType.transparency,
                          shape: const StadiumBorder(),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () => onKind(k),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 9),
                              child: AnimatedDefaultTextStyle(
                                duration: duration,
                                textAlign: TextAlign.center,
                                style: summarySans(
                                  14.5,
                                  weight: k == kind
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: k == kind
                                      ? SummaryColors.onAccent
                                      : SummaryColors.inkSoft,
                                  height: 1.2,
                                ),
                                child: Text(
                                  k == SummaryKind.day
                                      ? tr('Daily')
                                      : tr('Weekly'),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// What a day is called in its title: "Today", "Yesterday", then "Last
/// Monday" for the rest of the past seven days, and its date ("1 October")
/// for anything older.
///
/// "Today" is the calendar day on the device's clock, so it turns over at
/// midnight.
String dayTitle(DateTime day, {DateTime? now}) {
  final today = now ?? DateTime.now();
  final days = DateTime(
    today.year,
    today.month,
    today.day,
  ).difference(DateTime(day.year, day.month, day.day)).inDays;
  if (days == 0) return tr('Today');
  if (days == 1) return tr('Yesterday');
  if (days > 1 && days <= 7) {
    return trf('Last {day}', {'day': englishDate('EEEE').format(day)});
  }
  return englishDate('d MMMM').format(day);
}

/// The heading over a day's top stories: "Top stories today", "Top stories
/// last Thursday", or "Top stories on 25 September" for an older day. Whole
/// phrases, so each language can order them its own way.
String topStoriesTitle(DateTime day, {DateTime? now}) {
  final today = now ?? DateTime.now();
  final days = DateTime(
    today.year,
    today.month,
    today.day,
  ).difference(DateTime(day.year, day.month, day.day)).inDays;
  if (days == 0) return tr('Top stories today');
  if (days == 1) return tr('Top stories yesterday');
  if (days > 1 && days <= 7) {
    return trf('Top stories last {day}', {
      'day': englishDate('EEEE').format(day),
    });
  }
  return trf('Top stories on {date}', {
    'date': englishDate('d MMMM').format(day),
  });
}

/// The ISO week of the year [date] falls in.
int _isoWeek(DateTime date) {
  final day = DateTime.utc(date.year, date.month, date.day);
  final thursday = day.add(Duration(days: 4 - day.weekday));
  return 1 + thursday.difference(DateTime.utc(thursday.year)).inDays ~/ 7;
}

/// A week's title line: "This Week · 28 Sep – 4 Oct", "Last Week · 21 – 27
/// Sep", "Week 37 · 7 – 13 Sep" for anything older. While the week is still
/// in progress it runs to whichever day it actually last updated through,
/// never a future date: "This Week · 12 Oct – Today", "This Week · 12 – 14
/// Oct", or just "This Week · 12 Oct" on its first day.
String _weekTitle(SummaryPeriod period, {DateTime? now}) {
  final name = periodName(period, now: now);
  final label = name == 'The Week'
      ? trf('Week {n}', {'n': '${_isoWeek(period.start)}'})
      : tr(name);
  final range = dayRange(
    period.start,
    period.end,
    withYear: period.end.year != (now ?? DateTime.now()).year,
    endLabel: period.isComplete ? null : relativeDayLabel(period.end, now: now),
  );
  return '$label · $range';
}

/// [_weekTitle], for tests.
@visibleForTesting
String weekTitle(SummaryPeriod period, {DateTime? now}) =>
    _weekTitle(period, now: now);

/// One of a period's stories as a full-screen card, in the manner of a story:
/// the photograph fills the page, a segment for each of the period's stories
/// runs along the top, and the headline, the story in brief and why it matters
/// sit over the foot of the photograph.
///
/// Every story of the period is set this way. A swipe slides on to the next;
/// a tap cuts to it, as a status does, and a tap on the left third back to the
/// one before.
class _StoryPage extends StatelessWidget {
  /// The summary button rides on the bottom menu's top edge, half over the
  /// foot of the page; this keeps the page's last line clear of it.
  static const _footRoom = 40.0;

  /// The width the backdrop's blurred copy of the photograph is decoded at:
  /// it is blurred, so little is needed.
  static const blurWidth = 200;

  /// The warm accent, as it is on the dark theme, for the date and headings
  /// over the photograph in either theme.
  static const _gold = Color(0xFFF5B544);

  final SummaryPeriod period;

  /// Which of the period's events this is.
  final int index;
  final ValueListenable<SummaryKind> chosen;

  /// The switch between a day and a week, shown where this is given.
  final ValueChanged<SummaryKind>? onKind;

  /// Where the page is a category's rather than a period's: a way back, and
  /// the category's name, in place of the switch and the period's title.
  final VoidCallback? onClose;
  final String? heading;

  /// Opens the story at its source, from the link at the foot.
  final VoidCallback onOpen;

  /// A tap on the photograph or the words: on to the next story.
  final VoidCallback onNext;

  /// A tap on their left third: back to the story before.
  final VoidCallback onPrevious;

  /// How much of the page's width, from the left, a tap goes back from.
  static const _backZone = 1 / 3;

  const _StoryPage({
    super.key,
    required this.period,
    required this.index,
    required this.chosen,
    required this.onOpen,
    required this.onNext,
    required this.onPrevious,
    this.onKind,
    this.onClose,
    this.heading,
  });

  @override
  Widget build(BuildContext context) {
    final lead = index < period.events.length ? period.events[index] : null;
    final dark = SummaryColors.dark;
    final week = period.kind == SummaryKind.week;
    final name = week ? _weekTitle(period) : dayTitle(period.start);
    final size = MediaQuery.sizeOf(context);
    final titleSize = (size.width * 0.06).clamp(20.0, 25.0);
    final title = summarySerif(titleSize).copyWith(
      height: 1.1,
      color: Colors.white,
      fontWeight: FontWeight.w700,
      // Over a photograph that may be bright where the title is.
      shadows: const [
        Shadow(color: Color(0xB3000000), blurRadius: 10),
        Shadow(color: Color(0x66000000), blurRadius: 2),
      ],
    );
    final gold = title.copyWith(color: _gold, fontSize: titleSize - 5);
    // Where the tap landed on the screen, not on the photograph or the words,
    // so the back zone is the same third of the page wherever it is tapped.
    void open(TapUpDetails tap) =>
        tap.globalPosition.dx < size.width * _backZone
        ? onPrevious()
        : onNext();
    // The app's cyan over the dark page; a deeper one of it over the light, where
    // the pale one cannot be read.
    final sourceColor = dark
        ? const Color(0xFF5FC4D8)
        : const Color(0xFF0E8AA3);
    // Not the whole page: a landscape photograph stretched to a portrait
    // screen is magnified past clear. It is shown about square, fading into
    // the page under the words.
    final photoHeight = math.min(size.height * 0.52, size.width * 1.05);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: _Ground(
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (lead != null) ...[
              // A blur of the photograph colours the page behind and below it.
              // Clipped to the page: the clamped blur otherwise smears past
              // its edge and covers the neighbouring page as it slides in.
              ClipRect(
                child: ImageFiltered(
                  imageFilter: ui.ImageFilter.blur(
                    sigmaX: 28,
                    sigmaY: 28,
                    tileMode: TileMode.clamp,
                  ),
                  child: SummaryPhoto(
                    url: lead.imageUrl,
                    cacheWidth: blurWidth,
                  ),
                ),
              ),
              // The photograph, across the top of the page, fading out at its
              // foot into the page the words are set on.
              // Sunk a quarter of its height, clear of the title, with its foot
              // where it was, so the words below do not move.
              Positioned(
                top: photoHeight * 0.25,
                left: 0,
                right: 0,
                height: photoHeight * 0.75,
                child: GestureDetector(
                  onTapUp: open,
                  behavior: HitTestBehavior.opaque,
                  child: ShaderMask(
                    blendMode: BlendMode.dstIn,
                    shaderCallback: (r) => const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        Colors.black,
                        Colors.black,
                        Colors.transparent,
                      ],
                      stops: [0, 0.12, 0.62, 1],
                    ).createShader(r),
                    child: _StoryPhoto(url: lead.imageUrl),
                  ),
                ),
              ),
              // Dark at the top in either theme, where the controls sit over
              // the photograph; below it fades into the theme's own ground,
              // for the words to be read on.
              IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        const Color(0xCC000000),
                        const Color(0x66000000),
                        const Color(0x00000000),
                        dark
                            ? const Color(0xB3031C2B)
                            : const Color(0xB3F3F7F9),
                        dark
                            ? const Color(0xF5031C2B)
                            : const Color(0xF5F3F7F9),
                      ],
                      stops: const [0, 0.12, 0.26, 0.42, 0.58],
                    ),
                  ),
                ),
              ),
            ],
            SafeArea(
              child: ValueListenableBuilder<SummaryKind>(
                // While the other kind is being fetched the switch has
                // already moved: a line runs under it and the page beneath
                // dims, so the wait reads as work in hand, and nothing
                // changes size when the new page arrives.
                valueListenable: chosen,
                builder: (context, chosenKind, _) {
                  final waiting = chosenKind != period.kind;
                  Widget settle(Widget child) => IgnorePointer(
                    ignoring: waiting,
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 180),
                      opacity: waiting ? 0.3 : 1,
                      child: child,
                    ),
                  );
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 8),
                      settle(
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          child: _StorySegments(
                            count: period.events.length,
                            current: index,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      // The period's name at the start, and the switch
                      // between a day and a week at the end.
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: Row(
                          children: [
                            if (heading != null) ...[
                              IconButton(
                                tooltip: tr('Back to the summary'),
                                onPressed: onClose,
                                icon: const Icon(
                                  Icons.arrow_back_rounded,
                                  color: Colors.white,
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  heading!,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: title,
                                ),
                              ),
                            ] else
                              Expanded(
                                child: settle(
                                  Semantics(
                                    header: true,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          name,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: gold,
                                        ),
                                        Text(
                                          tr(' Highlights').trim(),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: title,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            if (onKind != null) ...[
                              const SizedBox(width: 12),
                              SizedBox(
                                width: 152,
                                child: _KindToggle(
                                  chosen: chosen,
                                  onKind: onKind!,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      SizedBox(
                        height: 10,
                        child: waiting
                            ? Center(
                                child: SizedBox(
                                  width: 120,
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(2),
                                    child: LinearProgressIndicator(
                                      minHeight: 2.5,
                                      color: SummaryColors.accent,
                                      backgroundColor: Colors.white24,
                                    ),
                                  ),
                                ),
                              )
                            : null,
                      ),
                    ],
                  );
                },
              ),
            ),
            // The words, from near the foot of the photograph down.
            Positioned(
              top: photoHeight * 0.6,
              left: 0,
              right: 0,
              bottom: _footRoom + MediaQuery.paddingOf(context).bottom,
              child: lead == null
                  ? const _Problem(empty: true)
                  : ValueListenableBuilder<SummaryKind>(
                      valueListenable: chosen,
                      builder: (context, chosenKind, _) => IgnorePointer(
                        ignoring: chosenKind != period.kind,
                        child: AnimatedOpacity(
                          duration: const Duration(milliseconds: 180),
                          opacity: chosenKind != period.kind ? 0.3 : 1,
                          child: _StoryText(
                            period: period,
                            event: lead,
                            onOpen: open,
                          ),
                        ),
                      ),
                    ),
            ),
            // The source, at the foot on the left, apart from the taps that
            // go on to the next story.
            if (lead != null && lead.url.trim().isNotEmpty)
              Positioned(
                left: 12,
                bottom: MediaQuery.paddingOf(context).bottom + 2,
                child: TextButton.icon(
                  onPressed: onOpen,
                  style: TextButton.styleFrom(
                    foregroundColor: sourceColor,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: const Size(44, 36),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  icon: const Icon(Icons.open_in_new_rounded, size: 16),
                  label: Text(
                    tr('Read source'),
                    style: summarySans(
                      13,
                      weight: FontWeight.w600,
                      color: sourceColor,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A story's photograph, fitted to the band it is given by its own shape, as
/// the feed fits one: a photo about as wide as the band fills it, and any other
/// is shown whole over a blurred fill of itself. A landscape photo is never
/// magnified to fill a portrait band, which made it soft and cut off the people
/// in it.
class _StoryPhoto extends StatelessWidget {
  final String? url;
  const _StoryPhoto({required this.url});

  @override
  Widget build(BuildContext context) {
    final link = url;
    if (link == null) return const SummaryPhoto(url: null);
    final pixels = MediaQuery.devicePixelRatioOf(context);
    return LayoutBuilder(
      builder: (context, frame) => CachedNetworkImage(
        imageUrl: link,
        fit: BoxFit.cover,
        memCacheWidth: (frame.maxWidth * pixels).round(),
        fadeInDuration: const Duration(milliseconds: 200),
        imageBuilder: (_, image) =>
            FramedPhoto(image: image, frame: frame.biggest),
        placeholder: (_, _) => const SizedBox.shrink(),
        errorWidget: (_, _, _) => const SummaryPhoto(url: null),
      ),
    );
  }
}

/// One segment for each of the period's stories, those up to [current] lit:
/// the cover is the first, and each story after it lights the next.
class _StorySegments extends StatelessWidget {
  final int count;
  final int current;
  const _StorySegments({required this.count, this.current = 0});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Row(
      children: [
        for (var i = 0; i < count; i++)
          Expanded(
            child: Container(
              height: 3,
              margin: const EdgeInsets.symmetric(horizontal: 1.5),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(2),
                color: i <= current ? Colors.white : Colors.white38,
              ),
            ),
          ),
      ],
    ),
  );
}

/// A story's words, set under its photograph and scaled down as a whole where
/// the screen is too short for them, so nothing scrolls.
class _StoryText extends StatelessWidget {
  final SummaryPeriod period;
  final SummaryEvent event;

  /// A tap on the words: on to the next story, or back from the left third.
  final GestureTapUpCallback onOpen;

  const _StoryText({
    required this.period,
    required this.event,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final category = event.category;
    final tag = category.isNotEmpty && category != 'Other'
        ? category
        : event.tags.firstOrNull;
    final (tagIcon, tagTone) = category == tag
        ? _categoryMark(category)
        : (_tagIcon(tag ?? ''), tagColor(tag ?? ''));
    // The category chip opens that category's stories, where the period's
    // breakdown names it.
    final opensCategory =
        category == tag && period.categoryBreakdown.isNotEmpty;
    final why = event.whyItMatters;
    final dark = SummaryColors.dark;
    final ink = dark ? Colors.white : SummaryColors.ink;

    // Set as the feed sets its "Good news" mark: a filled pill with a pale
    // edge and a soft glow, and a white icon and word. The topic's colour is
    // softened, so it tints the pill rather than shouting, and kept dark enough
    // for the white to be read on it.
    final hsl = HSLColor.fromColor(tagTone);
    final lightness = math.min(hsl.lightness, 0.42);
    final soft = hsl
        .withSaturation(hsl.saturation * 0.7)
        .withLightness(lightness)
        .toColor();
    final softer = hsl
        .withSaturation(hsl.saturation * 0.7)
        .withLightness(math.max(0, lightness - 0.1))
        .toColor();
    final chip = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [soft.withValues(alpha: 0.6), softer.withValues(alpha: 0.5)],
        ),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
        boxShadow: [
          BoxShadow(color: soft.withValues(alpha: 0.2), blurRadius: 8),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(9, 6, 12, 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 5,
          children: [
            Icon(tagIcon, size: 15, color: Colors.white),
            Flexible(
              child: Text(
                tr(tag ?? ''),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );

    final byline = [
      event.source,
      newsTimeAgo(event.date),
    ].where((part) => part.isNotEmpty).join(' · ');
    final summaryStyle = GoogleFonts.inter(
      color: dark ? const Color(0xF2FFFFFF) : SummaryColors.ink,
      fontSize: 15,
      height: 1.5,
      shadows: dark
          ? const [Shadow(color: Color(0x66000000), blurRadius: 4)]
          : null,
    );

    // Every story is set in full, with nothing cut and nothing to scroll: a
    // long one is scaled down as a whole to fit the room it has.
    final articleId = event.toArticle().id;
    return LayoutBuilder(
      builder: (context, box) {
        final room = box.maxHeight;
        return SizedBox(
          height: room,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
            child: _FitToHeight(
              child: GestureDetector(
                onTapUp: onOpen,
                behavior: HitTestBehavior.opaque,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // The topic at the start of the row, and like, save and share
                        // at its end.
                        Row(
                          children: [
                            Expanded(
                              child: Align(
                                alignment: AlignmentDirectional.centerStart,
                                child: tag == null
                                    ? const SizedBox.shrink()
                                    : opensCategory
                                    ? GestureDetector(
                                        onTap: () => Navigator.of(context).push(
                                          MaterialPageRoute(
                                            builder: (_) => CategoryEventsPage(
                                              period: period,
                                              category: category,
                                              categories:
                                                  period.categoryBreakdown,
                                            ),
                                          ),
                                        ),
                                        child: chip,
                                      )
                                    : chip,
                              ),
                            ),
                            _EventActions(
                              article: event.toArticle(),
                              bloc: context.read<ReelBloc?>(),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          event.headline,
                          style: GoogleFonts.lora(
                            color: ink,
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            height: 1.2,
                            letterSpacing: -0.1,
                            shadows: dark
                                ? const [
                                    Shadow(
                                      color: Color(0x80000000),
                                      blurRadius: 6,
                                    ),
                                  ]
                                : null,
                          ),
                        ),
                        // Whose report it is and how long ago, as under a headline in
                        // the feed.
                        if (byline.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(
                            byline,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              color: dark
                                  ? Colors.white70
                                  : SummaryColors.inkSoft,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                        if (event.summary.trim().isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 10),
                            child: Text(event.summary, style: summaryStyle),
                          ),
                      ],
                    ),
                    // "Why it matters" and the comment button at the foot, set
                    // whole.
                    if (why.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 14, bottom: 8),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              child: WhyItMattersCallout(
                                points: why,
                                whole: true,
                                dark: dark,
                                colors: civicColors(context),
                              ),
                            ),
                            if (articleId.isNotEmpty) ...[
                              const SizedBox(width: 8),
                              FeedCommentButton(
                                articleId: articleId,
                                filled: true,
                              ),
                            ],
                          ],
                        ),
                      )
                    else if (articleId.isNotEmpty)
                      Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: FeedCommentButton(
                          articleId: articleId,
                          besideWhy: false,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// The icon and colour that go with a category of event.
(IconData, Color) _categoryMark(String category) => switch (category) {
  'Parliament' => (Icons.account_balance_rounded, SummaryColors.blue),
  'States' => (Icons.groups_rounded, SummaryColors.coral),
  'Elections' => (Icons.how_to_vote_rounded, const Color(0xFF38BDF8)),
  'Judiciary' => (Icons.balance_rounded, const Color(0xFFB79CFF)),
  'Policy' => (Icons.description_rounded, SummaryColors.green),
  'Party Politics' => (Icons.flag_rounded, const Color(0xFFFB923C)),
  'Security' => (Icons.shield_rounded, const Color(0xFFF87171)),
  'International' => (Icons.public_rounded, const Color(0xFF60A5FA)),
  'Economy' => (Icons.trending_up_rounded, const Color(0xFF4ADE80)),
  'Social Issues' => (Icons.diversity_3_rounded, const Color(0xFFF472B6)),
  _ => (Icons.more_horiz_rounded, const Color(0xFF9B8CF2)),
};

/// One category's events from a period, read the way Explore reads them: a
/// swipe through the category's events first, then through the period's other
/// events. Opens on the category's first event.
class CategoryEventsPage extends StatefulWidget {
  final SummaryPeriod period;
  final String category;

  /// Every category the period's breakdown names. "Other" stands for the
  /// events in none of the named ones, as the API counts it.
  final List<SummaryCategory> categories;

  const CategoryEventsPage({
    super.key,
    required this.period,
    required this.category,
    required this.categories,
  });

  @override
  State<CategoryEventsPage> createState() => _CategoryEventsPageState();
}

class _CategoryEventsPageState extends State<CategoryEventsPage> {
  final _pages = PageController();

  /// The period's kind, which this page does not let the reader change.
  late final ValueNotifier<SummaryKind> _kind = ValueNotifier(
    widget.period.kind,
  );

  @override
  void dispose() {
    _kind.dispose();
    _pages.dispose();
    super.dispose();
  }

  String _categoryOf(SummaryEvent e) =>
      e.category.trim().isEmpty ? 'Other' : e.category;

  bool _inCategory(SummaryEvent e) {
    if (widget.category != 'Other') {
      return _categoryOf(e) == widget.category;
    }
    final named = widget.categories
        .map((c) => c.category)
        .where((c) => c != 'Other')
        .toSet();
    return !named.contains(_categoryOf(e));
  }

  /// The period as this page reads it: the category's events first.
  SummaryPeriod get _ordered {
    final period = widget.period;
    return SummaryPeriod(
      kind: period.kind,
      start: period.start,
      end: period.end,
      overview: period.overview,
      stats: period.stats,
      isComplete: period.isComplete,
      heroImageUrl: period.heroImageUrl,
      categoryBreakdown: period.categoryBreakdown,
      events: [
        for (final e in period.events)
          if (_inCategory(e)) e,
        for (final e in period.events)
          if (!_inCategory(e)) e,
      ],
    );
  }

  /// The story at its publisher, in the app's reader; its own page where the
  /// event names no link.
  /// Cuts to the next story, as the summary's own pager does.
  void _next(SummaryPeriod period, int page) {
    if (page + 1 < period.events.length) _pages.jumpToPage(page + 1);
  }

  void _previous(int page) {
    if (page > 0) _pages.jumpToPage(page - 1);
  }

  void _openStory(SummaryPeriod period, int page) {
    final event = period.events[page];
    if (event.url.trim().isEmpty) {
      _openEvent(period, page);
      return;
    }
    openArticleUrl(
      context,
      url: event.url,
      source: event.source,
      colors: civicColors(context),
    );
  }

  Future<void> _openEvent(SummaryPeriod period, int page) async {
    final moveTo = await Navigator.of(context).push<int>(
      MaterialPageRoute(
        builder: (_) =>
            SummaryEventPage(period: period, event: period.events[page]),
      ),
    );
    if (moveTo == null || !mounted) return;
    final index = period.events.indexWhere((e) => e.rank == moveTo);
    // Jumps, as the summary's own pager does: the story asked for can be
    // many slides away.
    if (index >= 0) _pages.jumpToPage(index);
  }

  @override
  Widget build(BuildContext context) {
    final period = _ordered;
    // The slides need the material ground that a Scaffold gives, as the
    // Explore pager has.
    return Scaffold(
      backgroundColor: SummaryColors.bg,
      body: AppBackdrop(
        quiet: true,
        child: PageView.builder(
          allowImplicitScrolling: true,
          controller: _pages,
          itemCount: period.events.length,
          itemBuilder: (context, page) => _StoryPage(
            key: ValueKey(period.events[page].eventId),
            period: period,
            index: page,
            chosen: _kind,
            heading: tr(widget.category),
            onClose: () => Navigator.of(context).maybePop(),
            onOpen: () => _openStory(period, page),
            onNext: () => _next(period, page),
            onPrevious: () => _previous(page),
          ),
        ),
      ),
    );
  }
}

// ── An event ───────────────────────────────────────────────────────────────

/// The icon that goes with an event's leading tag.
IconData _tagIcon(String tag) => switch (tag) {
  'Elections' => Icons.how_to_vote_outlined,
  'Parliament' || 'Assembly' => Icons.account_balance_outlined,
  'Courts' => Icons.balance_rounded,
  'Economy' => Icons.trending_up_rounded,
  'Diplomacy' => Icons.public_rounded,
  'Law & Order' => Icons.local_police_outlined,
  'Protest' => Icons.campaign_outlined,
  'Policy' => Icons.description_outlined,
  _ => Icons.place_outlined, // a state
};

/// Like, dislike, save and share for the story on screen, in a dark pill that
/// reads on any photograph: the feed's own buttons, doing what they do there.
class _EventActions extends StatelessWidget {
  final NewsArticle article;
  final ReelBloc? bloc;
  const _EventActions({required this.article, required this.bloc});

  Widget _button(
    IconData icon,
    String label,
    VoidCallback onTap, {
    bool active = false,
  }) => IconButton(
    tooltip: label,
    onPressed: onTap,
    style: IconButton.styleFrom(
      foregroundColor: active ? const Color(0xFF86E6F2) : Colors.white,
      minimumSize: const Size(42, 44),
      padding: const EdgeInsets.all(7),
    ),
    icon: Icon(icon, size: 21),
  );

  @override
  Widget build(BuildContext context) {
    final share = Builder(
      builder: (buttonContext) => _button(
        Icons.ios_share,
        tr('Share'),
        () => shareArticle(buttonContext, article),
      ),
    );
    final bloc = this.bloc;
    // Liking and saving need the report's own id, and the app's record of
    // them; sharing needs neither.
    final canKeep = bloc != null && article.id.isNotEmpty;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0x59000000),
        borderRadius: BorderRadius.circular(999),
      ),
      child: !canKeep
          ? share
          : BlocBuilder<ReelBloc, ReelState>(
              bloc: bloc,
              builder: (context, state) {
                final liked = state.isLiked(article.id);
                final disliked = state.isDisliked(article.id);
                final saved = state.isSaved(article.id);
                return Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _button(
                      liked ? Icons.thumb_up : Icons.thumb_up_outlined,
                      liked ? tr('Unlike') : tr('Like'),
                      () => interactWithArticle(context, article, save: false),
                      active: liked,
                    ),
                    _button(
                      disliked ? Icons.thumb_down : Icons.thumb_down_outlined,
                      disliked ? tr('Remove dislike') : tr('Dislike'),
                      () => interactWithArticle(
                        context,
                        article,
                        save: false,
                        dislike: true,
                      ),
                      active: disliked,
                    ),
                    _button(
                      saved ? Icons.bookmark : Icons.bookmark_border,
                      saved ? tr('Unsave') : tr('Save'),
                      () => interactWithArticle(context, article, save: true),
                      active: saved,
                    ),
                    share,
                  ],
                );
              },
            ),
    );
  }
}

/// Lays [child] out at its natural size and scales it down, as a whole, to the
/// height it is given, so a long story is shown whole instead of being cut or
/// scrolled. It is never scaled up, and not below [minScale].
class _FitToHeight extends SingleChildRenderObjectWidget {
  final double minScale;
  const _FitToHeight({required Widget child, this.minScale = 0.5})
    : super(child: child);

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderFitToHeight(minScale);

  @override
  void updateRenderObject(BuildContext context, _RenderFitToHeight render) =>
      render.minScale = minScale;
}

class _RenderFitToHeight extends RenderBox
    with RenderObjectWithChildMixin<RenderBox> {
  _RenderFitToHeight(this._minScale);

  double _minScale;
  double _scale = 1;

  set minScale(double value) {
    if (value == _minScale) return;
    _minScale = value;
    markNeedsLayout();
  }

  BoxConstraints _at(double scale, double width, double minHeight) =>
      BoxConstraints(
        minWidth: width / scale,
        maxWidth: width / scale,
        minHeight: minHeight,
      );

  double _heightAt(double scale, double width) {
    child!.layout(_at(scale, width, 0), parentUsesSize: true);
    return child!.size.height * scale;
  }

  @override
  void performLayout() {
    final width = constraints.maxWidth;
    final room = constraints.maxHeight;
    var scale = 1.0;
    if (_heightAt(1, width) > room) {
      var low = _minScale;
      var high = 1.0;
      for (var i = 0; i < 10; i++) {
        final mid = (low + high) / 2;
        if (_heightAt(mid, width) <= room) {
          low = mid;
        } else {
          high = mid;
        }
      }
      scale = low;
    }
    _scale = scale;
    // Laid out once more to the room, so what sits at the foot is held there.
    child!.layout(_at(scale, width, room / scale), parentUsesSize: true);
    size = constraints.constrain(Size(width, room));
  }

  Matrix4 get _transform => Matrix4.diagonal3Values(_scale, _scale, 1);

  @override
  void paint(PaintingContext context, Offset offset) {
    context.pushTransform(
      needsCompositing,
      offset,
      _transform,
      (context, offset) => context.paintChild(child!, offset),
    );
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) =>
      transform.multiply(_transform);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      result.addWithPaintTransform(
        transform: _transform,
        position: position,
        hitTest: (result, position) =>
            child!.hitTest(result, position: position),
      );

  @override
  double computeMinIntrinsicHeight(double width) => 0;
  @override
  double computeMaxIntrinsicHeight(double width) => 0;
  @override
  double computeMinIntrinsicWidth(double height) => 0;
  @override
  double computeMaxIntrinsicWidth(double height) => 0;
}

import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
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
import '../../../news/presentation/widgets/sourced_article_view.dart';
import '../../../reels/presentation/bloc/reel_bloc.dart';
import '../../../reels/presentation/bloc/reel_state.dart';
import '../../data/news_summary_repository.dart';
import '../../domain/news_summary.dart';
import '../widgets/summary_parts.dart';
import 'summary_event_page.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/widgets/equal_height_row.dart';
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

  /// Whether the period on screen is showing its summary rather than one of
  /// its events. Only then does an up or down swipe change the period: on an
  /// event, swiping up opens it.
  final ValueNotifier<bool> _onCover = ValueNotifier(true);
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
    _onCover.dispose();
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
        _onCover.value = true;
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
        _onCover.value = true;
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
      return _Ground(
        child: SafeArea(
          child: Column(
            children: [
              const SizedBox(height: 8),
              _KindToggle(chosen: _chosen, onKind: _switchKind),
              Expanded(
                child: Center(
                  child: _error != null
                      ? _Problem(onRetry: () => _load(reset: true))
                      : _loading
                      ? CircularProgressIndicator(color: SummaryColors.accent)
                      : const _Problem(empty: true),
                ),
              ),
            ],
          ),
        ),
      );
    }
    // Held here, so the kind fading out keeps its own periods and position
    // while the one fading in is built from the new ones.
    final more = !_exhausted;
    final kind = _kind;
    final periods = _periods;
    final controller = _vertical;
    final pager = ValueListenableBuilder<bool>(
      key: ValueKey(kind),
      valueListenable: _onCover,
      builder: (context, onCover, _) => PageView.builder(
        controller: controller,
        scrollDirection: Axis.vertical,
        physics: onCover
            ? const PageScrollPhysics()
            : const NeverScrollableScrollPhysics(),
        onPageChanged: _onPeriodChanged,
        itemCount: periods.length + (more ? 1 : 0),
        itemBuilder: (context, index) {
          if (index >= periods.length) {
            return _Ground(
              child: Center(
                child: _error != null
                    ? _Problem(onRetry: _load)
                    : CircularProgressIndicator(color: SummaryColors.accent),
              ),
            );
          }
          return _PeriodPager(
            key: ValueKey('${kind.name}-${periods[index].start}'),
            period: periods[index],
            chosen: _chosen,
            newsRepository: widget.newsRepository,
            onKind: _switchKind,
            onCoverChanged: (cover) {
              if (kind == _kind && index == _current) _onCover.value = cover;
            },
          );
        },
      ),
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
  final ValueChanged<bool> onCoverChanged;

  const _PeriodPager({
    super.key,
    required this.period,
    required this.chosen,
    required this.newsRepository,
    required this.onKind,
    required this.onCoverChanged,
  });

  @override
  State<_PeriodPager> createState() => _PeriodPagerState();
}

class _PeriodPagerState extends State<_PeriodPager> {
  final PageController _pages = PageController();
  int _page = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  /// Jumps rather than animates. From the cover, or from one event to a far
  /// one, sliding would scroll every story in between past the reader.
  void _go(int page) =>
      _pages.jumpToPage(page.clamp(0, widget.period.events.length));

  Future<void> _openEvent(int rank) async {
    final period = widget.period;
    final event = period.events[rank - 1];
    final moveTo = await Navigator.of(context).push<int>(
      // An ordinary page, so the bottom menu stays under it.
      MaterialPageRoute(
        builder: (_) => SummaryEventPage(period: period, event: event),
      ),
    );
    if (moveTo != null && mounted) _go(moveTo);
  }

  @override
  Widget build(BuildContext context) {
    final period = widget.period;
    // Back on an event — the Android back button or gesture — returns to the
    // cover the way the slide's own back arrow does, instead of leaving the
    // summary from the middle of it. On the cover, back leaves as usual.
    return PopScope(
      canPop: _page == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _page != 0) _go(0);
      },
      child: PageView.builder(
        controller: _pages,
        itemCount: period.events.length + 1,
        onPageChanged: (page) {
          setState(() => _page = page);
          widget.onCoverChanged(page == 0);
        },
        itemBuilder: (context, page) => page == 0
            ? _Cover(
                period: period,
                chosen: widget.chosen,
                onKind: widget.onKind,
                onOpenEvent: _go,
              )
            : _EventSlide(
                key: ValueKey(period.events[page - 1].eventId),
                period: period,
                rank: page,
                selected: _page,
                newsRepository: widget.newsRepository,
                onClose: () => _go(0),
                onOpen: () => _openEvent(page),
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
                                  k == SummaryKind.day ? tr('Daily') : tr('Weekly'),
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

/// The skyline from the app's artwork, as a band across the summary.
class _Skyline extends StatelessWidget {
  const _Skyline();

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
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
          stops: [0, 0.35, 0.8, 1],
        ).createShader(r),
        child: Image.asset(
          SummaryColors.dark ? kAppBackgroundAsset : kAppBackgroundLightAsset,
          fit: BoxFit.cover,
          alignment: Alignment.bottomCenter,
          // Faint, so the words set over it stay easy to read.
          opacity: const AlwaysStoppedAnimation(0.45),
        ),
      ),
    ),
  );
}

class _Cover extends StatefulWidget {
  /// The summary button rides on the bottom menu's top edge, half over the
  /// foot of the page; this keeps the page's last line clear of it.
  static const _footRoom = 40.0;

  /// Whether the carousel of top stories shows under the overview. One switch,
  /// so it can be hidden again if the overview needs the room.
  static const _showHighlights = true;

  final SummaryPeriod period;
  final ValueListenable<SummaryKind> chosen;
  final ValueChanged<SummaryKind> onKind;
  final ValueChanged<int> onOpenEvent;

  const _Cover({
    required this.period,
    required this.chosen,
    required this.onKind,
    required this.onOpenEvent,
  });

  @override
  State<_Cover> createState() => _CoverState();
}

class _CoverState extends State<_Cover> {
  /// Whether the category counts have given way to the overview. Taken when
  /// the overview cannot be read at a fair size in the room it has (a short
  /// screen, or Hindi, Telugu or Odia headlines, which take more lines), and
  /// not undone. The top stories stay: past this the overview's points are
  /// held to fewer lines instead.
  int _gaveWay = 0;
  static const _mostToGive = 1;

  void _giveWay() {
    if (_gaveWay >= _mostToGive) return;
    final before = _gaveWay;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _gaveWay == before) setState(() => _gaveWay = before + 1);
    });
  }

  @override
  Widget build(BuildContext context) {
    final period = widget.period;
    final chosen = widget.chosen;
    final onKind = widget.onKind;
    final onOpenEvent = widget.onOpenEvent;
    final size = MediaQuery.sizeOf(context);
    final week = period.kind == SummaryKind.week;
    final name = week ? _weekTitle(period) : dayTitle(period.start);
    // Modest, so the overview under it has the room.
    final titleSize = (size.width * 0.05).clamp(17.0, 21.0);
    final title = summarySerif(titleSize).copyWith(height: 1.12);
    final gold = title.copyWith(color: SummaryColors.gold);

    final top = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Semantics(
            header: true,
            // One line, a week's and a day's alike: "$name Highlights".
            // Drawn smaller where a long name or date range would not fit.
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: name, style: gold),
                    TextSpan(text: tr(' Highlights'), style: title),
                  ],
                ),
                maxLines: 1,
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        // The overview is what the page is for: larger and brighter than the
        // lines around it, on a card of its own so the artwork behind never
        // shows through the words.
        Expanded(
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 10),
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
            decoration: BoxDecoration(
              color: SummaryColors.ground(SummaryColors.dark ? 0.82 : 0.9),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: SummaryColors.cardBorder),
            ),
            // Sets the overview's text as large as the card allows, so every
            // headline shows without scrolling and the lines use the full width.
            child: _OverviewText(
              text: period.overview.trim().isNotEmpty
                  ? period.overview
                  : week
                  ? tr(
                      'A week of major developments across Parliament, states, policy and key political events.',
                    )
                  : tr(
                      'A quick look at the most important political developments from across India.',
                    ),
              storyFor: period.eventForOverviewLine,
              // The cover is page 0 of the stories that follow it.
              onOpenStory: (event) => onOpenEvent(event + 1),
              onCramped: _gaveWay < _mostToGive ? _giveWay : null,
            ),
          ),
        ),
        const SizedBox(height: 14),
      ],
    );

    final bottom = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_gaveWay < 1) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: _Stats(
              period: period,
              stats: period.stats,
              categories: period.categoryBreakdown,
            ),
          ),
          const SizedBox(height: 14),
        ],
        if (_Cover._showHighlights) ...[
          _Highlights(
            period: period,
            // The day, as the title names it: "today", "last Thursday", or
            // "on 25 September".
            title: week
                ? tr('Top highlights of the week')
                : topStoriesTitle(period.start),
            onOpenEvent: onOpenEvent,
          ),
          const SizedBox(height: 12),
        ],
        const SizedBox(height: _Cover._footRoom),
      ],
    );

    return _Ground(
      child: LayoutBuilder(
        builder: (context, box) => Stack(
          children: [
            Positioned(
              left: 0,
              right: 0,
              top: box.maxHeight * 0.3,
              height: box.maxHeight * 0.32,
              child: const _Skyline(),
            ),
            SafeArea(
              // Fits the screen with no scrolling: the overview takes whatever
              // height is left and shrinks its text to fit.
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
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const SizedBox(height: 8),
                            _KindToggle(chosen: chosen, onKind: onKind),
                            SizedBox(
                              height: 12,
                              child: waiting
                                  ? Center(
                                      child: SizedBox(
                                        width: 120,
                                        child: ClipRRect(
                                          borderRadius: BorderRadius.circular(
                                            2,
                                          ),
                                          child: LinearProgressIndicator(
                                            minHeight: 2.5,
                                            color: SummaryColors.accent,
                                            backgroundColor:
                                                SummaryColors.cardBorder,
                                          ),
                                        ),
                                      ),
                                    )
                                  : null,
                            ),
                            Expanded(child: settle(top)),
                          ],
                        ),
                      ),
                      settle(bottom),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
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

/// The overview, shown whole. Where it lists the period's stories with "|"
/// between them, each is a point of its own; otherwise it is a paragraph.
///
/// A point that names one of the period's stories is a link to it: the
/// overview is the page's list of what happened, and each line goes to the
/// story it names.
class _OverviewText extends StatelessWidget {
  final String text;

  /// The story a point names, by its index in the period's events.
  final int? Function(String point)? storyFor;
  final ValueChanged<int>? onOpenStory;

  /// Called when the card cannot hold the points at [_readableScale], so the
  /// page can free it more room.
  final VoidCallback? onCramped;
  const _OverviewText({
    required this.text,
    this.storyFor,
    this.onOpenStory,
    this.onCramped,
  });

  // The smallest a list is set at before the page is asked for more room: its
  // 14.5pt is then about 11.6pt.
  static const _readableScale = 0.8;

  // Room the bullet and its gap take before a list's text starts.
  static const _bulletIndent = 16.0;

  // The most the points are spread apart to fill the card, at a scale of 1.
  static const _maxExtraGap = 14.0;

  // Sizes at a scale of 1, before the card's room is taken into account.
  static TextStyle _paragraphStyle(double scale) => summarySans(
    15.5 * scale,
    weight: FontWeight.w500,
    color: SummaryColors.ink,
    height: 1.4,
  );

  // A list of headlines is set a little tighter than a paragraph, so more
  // of it is in view at once.
  static TextStyle _listStyle(double scale) => summarySans(
    14.5 * scale,
    weight: FontWeight.w500,
    color: SummaryColors.ink,
    height: 1.32,
  );

  // A headline from the API rarely carries its own trailing punctuation, so
  // each bullet reads like a dangling fragment without one; add a full stop
  // only when the point doesn't already end in one (it may, if the source
  // text already closed with ".", "!", "?", or "…").
  static const _terminalPunctuation = {'.', '!', '?', '…'};

  static String _withFullStop(String point) =>
      point.isEmpty || _terminalPunctuation.contains(point[point.length - 1])
      ? point
      : '$point.';

  @override
  Widget build(BuildContext context) {
    final points = text
        .split('|')
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty)
        .map(_withFullStop)
        .toList();
    final listed = points.length >= 2;
    final stories = [
      for (final point in points)
        listed && onOpenStory != null ? storyFor?.call(point) : null,
    ];
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    return LayoutBuilder(
      builder: (context, box) {
        // The largest size, stepping down from the full one, at which the
        // whole overview fits the card. Lines wrap at the card's full width
        // rather than being shrunk along with it.
        double heightAt(double scale, [int? lines]) {
          double measure(String s, TextStyle style, double width) {
            final painter = TextPainter(
              text: TextSpan(text: s, style: style),
              textDirection: direction,
              textScaler: scaler,
              maxLines: lines,
              ellipsis: lines == null ? null : '…',
            )..layout(maxWidth: width);
            final height = painter.height;
            painter.dispose();
            return height;
          }

          if (!listed) {
            return measure(text.trim(), _paragraphStyle(scale), box.maxWidth);
          }
          var total = 0.0;
          for (var i = 0; i < points.length; i++) {
            if (i > 0) total += 7 * scale;
            total += measure(
              points[i],
              _listStyle(scale),
              box.maxWidth - _bulletIndent * scale,
            );
          }
          return total;
        }

        // Searches both ways from 1x: a long overview (many headlines, or a
        // narrow card) shrinks down so every point still shows without
        // scrolling; a short one (fewer headlines than the card has room
        // for) grows instead, so the card's own space is what the text is
        // sized to fit - not left empty under a handful of normal-sized
        // lines. A fine 0.01 step (rather than a coarser one) matters here:
        // changing the font size can move a word across a wrap point and
        // jump the measured height by a whole line, so a coarse step can
        // land well short of the tightest size that still fits.
        const step = 0.01;
        var scale = 1.0;
        if (heightAt(scale) > box.maxHeight) {
          while (scale > 0.5 && heightAt(scale) > box.maxHeight) {
            scale -= step;
          }
        } else {
          while (scale < 1.6 && heightAt(scale + step) <= box.maxHeight) {
            scale += step;
          }
        }

        // Still too much at the smallest size, as a short screen's card is for
        // seven Odia headlines: each point is held to as many lines as fit,
        // ending in an ellipsis, rather than running past the card.
        int? lineCap;
        if (listed && box.hasBoundedHeight && heightAt(scale) > box.maxHeight) {
          for (final cap in const [3, 2, 1]) {
            lineCap = cap;
            if (heightAt(scale, cap) <= box.maxHeight) break;
          }
        }
        if (listed && (scale < _readableScale || lineCap != null)) {
          onCramped?.call();
        }

        if (!listed) {
          return Text(text.trim(), style: _paragraphStyle(scale));
        }
        Widget line(int i) {
          final row = Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: EdgeInsets.only(top: 7 * scale),
                child: Container(
                  width: 6 * scale,
                  height: 6 * scale,
                  decoration: BoxDecoration(
                    color: SummaryColors.accent,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
              SizedBox(width: 10 * scale),
              Expanded(
                child: Text(
                  points[i],
                  style: _listStyle(scale),
                  maxLines: lineCap,
                  overflow: lineCap == null ? null : TextOverflow.ellipsis,
                ),
              ),
            ],
          );
          final story = stories[i];
          if (story == null) return row;
          // Over the card's own colour, so the press shows.
          return Semantics(
            button: true,
            label: trf('Open story: {story}', {'story': points[i]}),
            excludeSemantics: true,
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                borderRadius: BorderRadius.circular(6),
                onTap: () => onOpenStory!(story),
                child: row,
              ),
            ),
          );
        }

        // What the card has left once the text is as large as it will go:
        // under a whole line, or, where several points wrap at the same size
        // (Odia's do), a few lines' worth. It goes between the points, a
        // little at a time, so the list fills its card instead of leaving a
        // gap under the last point.
        final spare = box.hasBoundedHeight
            ? box.maxHeight - heightAt(scale, lineCap)
            : 0.0;
        final extra = points.length > 1 && spare > 0
            ? math.min(spare / (points.length - 1), _maxExtraGap * scale)
            : 0.0;
        // Clipped, not overflowing: for the frame before the page gives the
        // card the room it asks for (see onCramped), what does not fit is
        // cut off rather than drawn past the card with an error across it.
        return ClipRect(
          child: OverflowBox(
            alignment: Alignment.topLeft,
            minHeight: 0,
            maxHeight: double.infinity,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < points.length; i++)
                  Padding(
                    padding: EdgeInsets.only(
                      top: i == 0 ? 0 : 7 * scale + extra,
                    ),
                    child: line(i),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// The period's events by category, side by side in one card: its three
/// largest categories, then the rest. Where the API sends no breakdown, the
/// period's four headline figures stand in.
class _Stats extends StatelessWidget {
  final SummaryPeriod period;
  final SummaryStats stats;
  final List<SummaryCategory> categories;
  const _Stats({
    required this.period,
    required this.stats,
    required this.categories,
  });

  @override
  Widget build(BuildContext context) {
    // Each tile opens the events of its category. The figures stand in for
    // the categories only when there is no breakdown, so they open nothing.
    final List<(IconData, Color, int, String, VoidCallback?)> cells =
        categories.isNotEmpty
        ? [
            for (final c in categories)
              (
                _categoryMark(c.category).$1,
                _categoryMark(c.category).$2,
                c.count,
                tr(c.category),
                // "Other" is the rest of the events, not a category to open.
                c.category == 'Other'
                    ? null
                    : () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => CategoryEventsPage(
                            period: period,
                            category: c.category,
                            categories: categories,
                          ),
                        ),
                      ),
              ),
          ]
        : [
            (
              Icons.event_note_rounded,
              SummaryColors.blue,
              stats.keyEvents,
              tr('Key events'),
              null,
            ),
            (
              Icons.groups_rounded,
              SummaryColors.coral,
              stats.leaders,
              tr('Leaders'),
              null,
            ),
            (
              Icons.trending_up_rounded,
              SummaryColors.green,
              stats.developing,
              tr('Developing'),
              null,
            ),
            (
              Icons.article_rounded,
              const Color(0xFF9B8CF2),
              stats.storiesAnalysed,
              tr('Stories'),
              null,
            ),
          ];
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: SummaryColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: SummaryColors.cardBorder),
      ),
      child: EqualHeightRow(
        children: [
                    for (final (i, (icon, color, value, label, open))
                        in cells.indexed) ...[
                      if (i > 0)
                        VerticalDivider(
                          width: 1,
                          indent: 8,
                          endIndent: 8,
                          color: SummaryColors.cardBorder,
                        ),
                      Expanded(
                        child: InkWell(
                          onTap: open,
                          child: Semantics(
                            label: '$value $label',
                            container: true,
                            excludeSemantics: true,
                            button: open != null,
                            child: Column(
                              children: [
                                Container(
                                  width: 30,
                                  height: 30,
                                  decoration: BoxDecoration(
                                    color: color.withValues(alpha: 0.22),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(icon, color: color, size: 16),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '$value',
                                  style: summarySans(
                                    16.5,
                                    weight: FontWeight.w700,
                                    height: 1.1,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 4),
                                  child: Text(
                                    label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: summarySans(
                                      11.5,
                                      color: SummaryColors.inkSoft,
                                      height: 1.2,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
      ),
    );
  }
}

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
  int _page = 0;

  @override
  void dispose() {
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
          controller: _pages,
          itemCount: period.events.length,
          onPageChanged: (page) => setState(() => _page = page),
          itemBuilder: (context, page) => _EventSlide(
            key: ValueKey(period.events[page].eventId),
            period: period,
            rank: page + 1,
            // _EventSlide/_Progress treat "selected" as the 1-based rank of
            // the page on screen (true in _PeriodPager, which has an extra
            // cover page at index 0 that shifts its own 0-based _page into
            // that alignment already). This pager has no cover page, so
            // its own 0-based _page needs the same +1 to match - without
            // it, no dot ever lit on the first event, and the wrong
            // (previous) dot stayed lit on every page after, worst at the
            // last one.
            selected: _page + 1,
            newsRepository: null,
            onClose: () => Navigator.of(context).maybePop(),
            onOpen: () => _openEvent(period, page),
          ),
        ),
      ),
    );
  }
}

/// The period's top events as cards, three to a page, under their heading.
class _Highlights extends StatefulWidget {
  final SummaryPeriod period;
  final String title;
  final ValueChanged<int> onOpenEvent;
  const _Highlights({
    required this.period,
    required this.title,
    required this.onOpenEvent,
  });

  @override
  State<_Highlights> createState() => _HighlightsState();
}

class _HighlightsState extends State<_Highlights> {
  static const _perPage = 3;
  static const _gap = 10.0;
  static const _side = 18.0;

  final _pages = PageController();
  int _page = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final events = widget.period.events;
    final pageCount = (events.length / _perPage).ceil();
    return LayoutBuilder(
      builder: (context, box) {
        final cardWidth =
            (box.maxWidth - _side * 2 - _gap * (_perPage - 1)) / _perPage;
        final imageHeight = cardWidth / 1.7;
        // Two lines of headline at the reader's text size.
        final textHeight =
            MediaQuery.textScalerOf(context).scale(12.5) * 1.3 * 2 + 18;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            // The heading, and beside it the way to read every story in
            // turn. A bare arrow here read as "more of this list" and opened
            // the first story; it now says what it does, and how many.
            Padding(
              padding: const EdgeInsets.fromLTRB(_side + 2, 4, _side, 8),
              child: Row(
                children: [
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        widget.title,
                        maxLines: 1,
                        style: summarySans(
                          17,
                          weight: FontWeight.w700,
                          color: SummaryColors.gold,
                          height: 1.2,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  _ViewAll(
                    count: events.length,
                    onTap: () => widget.onOpenEvent(1),
                  ),
                ],
              ),
            ),
            SizedBox(
              height: imageHeight + textHeight,
              child: PageView.builder(
                controller: _pages,
                itemCount: pageCount,
                onPageChanged: (page) => setState(() => _page = page),
                itemBuilder: (context, page) => Padding(
                  padding: const EdgeInsets.symmetric(horizontal: _side),
                  child: Row(
                    children: [
                      for (var i = 0; i < _perPage; i++) ...[
                        if (i > 0) const SizedBox(width: _gap),
                        Expanded(
                          child: page * _perPage + i < events.length
                              ? _HighlightCard(
                                  event: events[page * _perPage + i],
                                  imageHeight: imageHeight,
                                  onTap: () => widget.onOpenEvent(
                                    page * _perPage + i + 1,
                                  ),
                                )
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            // One dot per page of cards; none for a single page.
            ExcludeSemantics(
              child: SizedBox(
                height: 8,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (pageCount > 1)
                      for (var i = 0; i < pageCount; i++)
                        Container(
                          width: 8,
                          height: 8,
                          margin: const EdgeInsets.symmetric(horizontal: 6),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: i == _page
                                ? SummaryColors.accent
                                : SummaryColors.iconOff,
                          ),
                        ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// "View all 15 →": opens the period's stories at the first, to read in turn.
class _ViewAll extends StatelessWidget {
  final int count;
  final VoidCallback onTap;
  const _ViewAll({required this.count, required this.onTap});

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: trf('View all {n} stories', {'n': '$count'}),
    excludeSemantics: true,
    child: Material(
      color: SummaryColors.accent,
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 9, 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                trf('View all {n}', {'n': '$count'}),
                style: summarySans(
                  13,
                  weight: FontWeight.w700,
                  color: SummaryColors.onAccent,
                  height: 1.1,
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.arrow_forward_rounded,
                size: 16,
                color: SummaryColors.onAccent,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _HighlightCard extends StatelessWidget {
  final SummaryEvent event;
  final double imageHeight;
  final VoidCallback onTap;
  const _HighlightCard({
    required this.event,
    required this.imageHeight,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Material(
    color: SummaryColors.card,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: BorderSide(color: SummaryColors.cardBorder),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: imageHeight,
            child: SummaryPhoto(
              url: event.imageUrl,
              alignment: const Alignment(0, -0.3),
              cacheWidth: 420,
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 7, 8, 0),
              child: Text(
                event.headline,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: summarySans(12.5, height: 1.3),
              ),
            ),
          ),
        ],
      ),
    ),
  );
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

/// One of the period's top events, a screen to itself, set like a story in
/// the home feed: the photograph above, and under it a panel with what the
/// event is about and when, its headline and the story in brief.
class _EventSlide extends StatefulWidget {
  /// The share of the screen the photograph takes, as in the feed.
  static const _photoFraction = 0.40;

  /// How far the headline, summary and points step down together, to fit a
  /// short screen: to two thirds of their size.
  static const _minScale = 0.66;

  final SummaryPeriod period;
  final int rank;
  final int selected;
  final NewsRepository? newsRepository;
  final VoidCallback onClose;
  final VoidCallback onOpen;

  const _EventSlide({
    super.key,
    required this.period,
    required this.rank,
    required this.selected,
    required this.newsRepository,
    required this.onClose,
    required this.onOpen,
  });

  @override
  State<_EventSlide> createState() => _EventSlideState();
}

/// Every outlet that covered the event is a mark along the bottom, and a tap
/// on one opens that outlet's own page in the app's reader.
class _EventSlideState extends State<_EventSlide> {
  SummaryEvent get _event => widget.period.events[widget.rank - 1];
  List<NewsArticleSource> get _sources => _event.sources;

  void _openSource(NewsArticleSource source) => openArticleUrl(
    context,
    url: source.url,
    source: source.name.isEmpty ? (source.host ?? '') : source.name,
    colors: civicColors(context),
  );

  /// How tall the story's panel has to be to show everything in it without
  /// scrolling: the label row, headline, byline, summary, "Why it matters",
  /// the outlets, the dots and the room under them.
  double _panelHeight(
    BuildContext context, {
    required double width,
    required String headline,
    required String summary,
    required List<String> points,
    double scale = 1,
  }) {
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    // Measured as a Text widget would draw it: over the page's default
    // style, whose letter spacing it inherits and which changes where the
    // lines break.
    final base = DefaultTextStyle.of(context).style;
    double tall(String text, TextStyle style, double width, {int? maxLines}) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: base.merge(style)),
        maxLines: maxLines,
        textScaler: scaler,
        textDirection: direction,
      )..layout(maxWidth: width);
      final height = painter.height;
      painter.dispose();
      return height;
    }

    final inner = width - 40;
    final why = points.isEmpty
        ? 0.0
        // The rule, the heading and the gaps round them, then the points.
        : 14 +
              1 +
              12 +
              scaler.scale(15.5 * scale) * 1.2 +
              8 +
              points.fold<double>(
                0,
                (sum, point) =>
                    sum +
                    tall(
                      point,
                      summarySans(14.5 * scale, height: 1.4),
                      inner - 21,
                    ) +
                    6,
              );
    return 16 +
        // The label and date row, then the headline and the byline.
        scaler.scale(10) * 1.1 +
        12 +
        10 +
        tall(
          headline,
          GoogleFonts.lora(
            fontSize: 18 * scale,
            fontWeight: FontWeight.w600,
            height: 1.3,
          ),
          inner,
          maxLines: 3,
        ) +
        8 +
        scaler.scale(11.5) * 1.45 +
        10 +
        tall(
          summary,
          GoogleFonts.inter(fontSize: 15 * scale, height: 1.45),
          inner,
        ) +
        why +
        6 +
        // The outlets, the dots, and the room the summary button needs.
        (_sources.length > 1 ? SourceSwitcher.markSize + 20 : 10) +
        9 +
        _Cover._footRoom +
        MediaQuery.paddingOf(context).bottom +
        // A little air, so the last line never sits on the edge.
        8;
  }

  /// The app's likes and saves, where the page is inside the app.
  ReelBloc? _bloc(BuildContext context) => context.read<ReelBloc?>();

  @override
  Widget build(BuildContext context) {
    final event = _event;
    final period = widget.period;
    final rank = widget.rank;
    final onOpen = widget.onOpen;
    final onClose = widget.onClose;
    final selected = widget.selected;
    final safeTop = MediaQuery.paddingOf(context).top;
    final count = period.events.length;
    final dark = SummaryColors.dark;
    final headline = event.headline;
    final summary = event.summary;
    final imageUrl = event.imageUrl;
    final url = event.url;
    final outlet = event.source;
    // The headline and the story go to the publisher, in the app's reader,
    // as they do on a story's own page.
    void openSource() => openArticleUrl(
      context,
      url: url,
      source: outlet,
      colors: civicColors(context),
    );
    // What the event is about: its category, or its leading tag where the
    // category is unknown or "Other".
    final category = event.category;
    final tag = category.isNotEmpty && category != 'Other'
        ? category
        : event.tags.firstOrNull;
    final (tagIcon, tagTone) = category == tag
        ? _categoryMark(category)
        : (_tagIcon(tag ?? ''), tagColor(tag ?? ''));
    // The feed's own artwork, at the feed's strength, shows under the story.
    // The status bar sits on a dark strip above the photograph, so its icons
    // are light in either theme.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: AppBackdrop(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          child: LayoutBuilder(
            builder: (context, box) {
              // The words come first: the summary and "Why it matters"
              // are shown whole where they can be, and the photograph takes
              // what is left. It is never taller than in the feed, and
              // never shorter than `least`.
              final full = box.maxHeight * _EventSlide._photoFraction;
              // Under the bar at the very least.
              final least = math.min(full, safeTop + 54);
              // What the photograph is given before the words are made
              // smaller: a fifth of the screen.
              final wanted = math.min(full, math.max(least, box.maxHeight * 0.2));
              double photoAt(double scale) =>
                  box.maxHeight -
                  _panelHeight(
                    context,
                    width: box.maxWidth,
                    headline: headline,
                    summary: summary,
                    points: event.whyItMatters,
                    scale: scale,
                  ) +
                  22;
              // The headline, the summary and the points are set at their
              // full size where the story fits with the photograph at its
              // share; failing that they all step down together, so that
              // everything stays on screen without scrolling.
              var scale = 1.0;
              while (scale > _EventSlide._minScale && photoAt(scale) < wanted) {
                scale -= 0.02;
              }
              final photoHeight = photoAt(scale).clamp(least, full);
              // Shown as the feed shows it only at the feed's height; a
              // shorter band is filled edge to edge.
              final asInFeed = photoHeight >= full - 0.5;
              return Stack(
                children: [
                  // The photograph, as the feed shows one: it starts below
                  // the status bar, so none of it is hidden behind the hardware;
                  // it fills the band, or is shown whole over a blur of itself
                  // where it is too tall to; and a dark wash from the top keeps
                  // the bar over it readable.
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: photoHeight,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        const ColoredBox(color: Color(0xFF07151E)),
                        Positioned(
                          top: safeTop,
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: imageUrl == null
                              ? const SummaryPhoto(url: null)
                              : LayoutBuilder(
                                  builder: (context, frame) => ClipRect(
                                    child: CachedNetworkImage(
                                      imageUrl: imageUrl,
                                      fit: BoxFit.cover,
                                      memCacheWidth:
                                          (frame.maxWidth *
                                                  MediaQuery.devicePixelRatioOf(
                                                    context,
                                                  ))
                                              .round(),
                                      // A short band is always filled:
                                      // shown whole, a photograph would be
                                      // a thumbnail in the middle of it.
                                      imageBuilder: (_, image) => asInFeed
                                          ? FramedPhoto(
                                              image: image,
                                              frame: frame.biggest,
                                            )
                                          : Image(
                                              image: image,
                                              fit: BoxFit.cover,
                                              alignment: const Alignment(
                                                0,
                                                -0.4,
                                              ),
                                            ),
                                      placeholder: (_, _) =>
                                          const SizedBox.shrink(),
                                      errorWidget: (_, _, _) =>
                                          const SummaryPhoto(url: null),
                                    ),
                                  ),
                                ),
                        ),
                        const IgnorePointer(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [Color(0xB3000000), Color(0x00000000)],
                                stops: [0, 0.55],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Like, save and share, on the photograph, as in the feed.
                  Positioned(
                    // On the photograph's foot, but never up over the status
                    // bar.
                    top: math.max(safeTop + 2, photoHeight - 22 - 52),
                    right: 10,
                    child: _EventActions(
                      article: event.toArticle(),
                      bloc: _bloc(context),
                    ),
                  ),
                  // The story's panel, as in the feed: see-through, so the
                  // skyline shows under it, with a rounded top over the foot of
                  // the photograph.
                  Positioned(
                    top: photoHeight - 22,
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                      decoration: BoxDecoration(
                        color: dark
                            ? const Color(0xB3012A40)
                            : const Color(0xCCFFFFFF),
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(26),
                        ),
                        border: Border(
                          top: BorderSide(
                            color: dark
                                ? Colors.white.withValues(alpha: 0.15)
                                : SummaryColors.cardBorder,
                          ),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              if (tag != null)
                                Expanded(
                                  // The chip at the start of the row and the date at
                                  // its far end, whatever the tag's width: a Flexible
                                  // beside a Spacer shared the row with it, and the
                                  // room the chip did not use pulled the date in from
                                  // the edge by a different amount on every story.
                                  child: Align(
                                    alignment: AlignmentDirectional.centerStart,
                                    child: Container(
                                    padding: const EdgeInsets.fromLTRB(
                                      9,
                                      5,
                                      11,
                                      5,
                                    ),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(color: tagTone),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(tagIcon, size: 14, color: tagTone),
                                        const SizedBox(width: 6),
                                        Flexible(
                                          child: Text(
                                            tr(tag).toUpperCase(),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: summarySans(
                                              10,
                                              weight: FontWeight.w600,
                                              spacing: 0.9,
                                              height: 1.1,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  ),
                                )
                              else
                                const Spacer(),
                              const SizedBox(width: 8),
                              Text(
                                eventDate(event.date).toUpperCase(),
                                style: summarySans(
                                  11.5,
                                  weight: FontWeight.w600,
                                  spacing: 0.8,
                                  color: SummaryColors.meta,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          // The headline and the story are one tap target:
                          // both go to the publisher.
                          Expanded(
                            child: Semantics(
                              button: true,
                              label: trf('Read at {source}', {'source': outlet}),
                              child: InkWell(
                                onTap: openSource,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    // The feed's headline: Lora, 18.
                                    Text(
                                      headline,
                                      maxLines: 3,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.lora(
                                        color: dark
                                            ? Colors.white
                                            : SummaryColors.ink,
                                        fontSize: 18 * scale,
                                        fontWeight: FontWeight.w600,
                                        height: 1.3,
                                        letterSpacing: -0.09,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    // Whose report it is and how long ago,
                                    // as under a headline in the feed.
                                    Text(
                                      [
                                        outlet,
                                        newsTimeAgo(event.date),
                                      ].where((s) => s.isNotEmpty).join(' · '),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.inter(
                                        color: dark
                                            ? Colors.white70
                                            : SummaryColors.inkSoft,
                                        fontSize: 11.5,
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    // The story, and under it why it
                                    // matters, where the event says: sized
                                    // to the room, never scrolled.
                                    Expanded(
                                      child: _FitStory(
                                        summary: summary,
                                        points: event.whyItMatters,
                                        dark: dark,
                                        scale: scale,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          // Every outlet that covered it, where more than one
                          // did: a tap opens that outlet's own page.
                          if (_sources.length > 1)
                            SourceSwitcher(
                              sources: _sources,
                              onSelect: _openSource,
                            )
                          else
                            const SizedBox(height: 10),
                          _Progress(count: count, selected: selected),
                          SizedBox(
                            height:
                                _Cover._footRoom +
                                MediaQuery.paddingOf(context).bottom,
                          ),
                        ],
                      ),
                    ),
                  ),
                  SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(6, 2, 6, 0),
                      child: Row(
                        children: [
                          IconButton(
                            tooltip: tr('Back to the summary'),
                            onPressed: onClose,
                            icon: Icon(
                              Icons.arrow_back_rounded,
                              color: Colors.white,
                            ),
                          ),
                          Expanded(
                            child: Text(
                              '$rank / $count',
                              // Beside the back arrow, not centred, where the
                              // photograph is too short to keep it clear of
                              // the like and save buttons on its foot.
                              textAlign: photoHeight < safeTop + 130
                                  ? TextAlign.left
                                  : TextAlign.center,
                              style: summarySans(
                                15,
                                weight: FontWeight.w600,
                                spacing: 1,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          // Balances the back button, so the count sits centred.
                          const SizedBox(width: 48),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Why an event matters: a heading under a rule, then a point to a line.
class _WhyItMatters extends StatelessWidget {
  final List<String> points;
  final double pointSize;
  final double headingSize;
  const _WhyItMatters({
    required this.points,
    this.pointSize = 14.5,
    this.headingSize = 15.5,
  });

  /// The height this takes at [pointSize] in [width], as it is laid out.
  static double heightFor(
    List<String> points,
    double pointSize,
    double width,
    TextStyle base,
    TextScaler scaler,
    TextDirection direction, {
    double headingSize = 15.5,
  }) {
    var height =
        14 + 1 + 12 + scaler.scale(headingSize) * 1.2 + 8; // rule, heading, gaps
    for (final point in points) {
      final painter = TextPainter(
        text: TextSpan(
          text: point,
          style: base.merge(summarySans(pointSize, height: 1.4)),
        ),
        textDirection: direction,
        textScaler: scaler,
      )..layout(maxWidth: width - 6 - 5 - 10);
      height += painter.height + 6;
      painter.dispose();
    }
    return height;
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const SizedBox(height: 14),
      Container(height: 1, color: SummaryColors.cardBorder),
      const SizedBox(height: 12),
      Row(
        children: [
          Icon(Icons.bar_chart_rounded, size: 20, color: SummaryColors.gold),
          const SizedBox(width: 8),
          Text(
            tr('Why it matters'),
            style: summarySans(headingSize, weight: FontWeight.w700, height: 1.2),
          ),
        ],
      ),
      const SizedBox(height: 8),
      for (final point in points)
        Padding(
          padding: const EdgeInsets.only(left: 6, bottom: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Container(
                  width: 5,
                  height: 5,
                  decoration: BoxDecoration(
                    color: SummaryColors.inkSoft,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  point,
                  style: summarySans(
                    pointSize,
                    color: SummaryColors.body,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ),
    ],
  );
}

/// The event's summary and, under it, why it matters, fitted to the room they
/// are given instead of scrolling in it.
///
/// Both at the largest size that holds them, from 15pt down to 12.5pt; where
/// they cannot both be held, the summary has the room to itself; and only
/// where it is too long for that, at 12.5pt, does it end in an ellipsis. Lines
/// are counted at the height they are really set at, which for Hindi, Telugu
/// and Odia is taller than the size's nominal line.
class _FitStory extends StatelessWidget {
  final String summary;
  final List<String> points;
  final bool dark;

  /// How far down from full size the page has already stepped the story's
  /// text to fit; the sizes here start from that.
  final double scale;
  const _FitStory({
    required this.summary,
    required this.points,
    required this.dark,
    this.scale = 1,
  });

  static const double _fullSize = 15;
  static const double _min = 10.5;

  static TextStyle _style(double size, bool dark) => GoogleFonts.inter(
    color: dark ? const Color(0xFFE0EBF0) : SummaryColors.body,
    fontSize: size,
    height: 1.45,
  );

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    final base = DefaultTextStyle.of(context).style;
    return LayoutBuilder(
      builder: (context, box) {
        final width = box.maxWidth;
        final room = box.maxHeight;

        double summaryHeight(double size) {
          final painter = TextPainter(
            text: TextSpan(text: summary, style: base.merge(_style(size, dark))),
            textDirection: direction,
            textScaler: scaler,
          )..layout(maxWidth: width);
          final height = painter.height;
          painter.dispose();
          return height;
        }

        final top = _fullSize * scale;
        // Never a floor above where the page has already stepped the text to.
        final floor = math.min(_min, top);
        var size = top;
        var pointSize = 0.0;
        var showPoints = false;
        if (points.isNotEmpty) {
          for (var s = top; s >= floor; s -= 0.25) {
            final p = s - 0.5;
            if (summaryHeight(s) +
                    _WhyItMatters.heightFor(
                      points,
                      p,
                      width,
                      base,
                      scaler,
                      direction,
                      headingSize: 15.5 * scale,
                    ) +
                    6 <=
                room) {
              size = s;
              pointSize = p;
              showPoints = true;
              break;
            }
          }
        }
        int? lines;
        if (!showPoints) {
          while (size > floor && summaryHeight(size) > room) {
            size -= 0.25;
          }
          if (summaryHeight(size) > room) {
            final painter = TextPainter(
              text: TextSpan(text: summary, style: base.merge(_style(size, dark))),
              textDirection: direction,
              textScaler: scaler,
            )..layout(maxWidth: width);
            var used = 0.0;
            var fit = 0;
            for (final line in painter.computeLineMetrics()) {
              used += line.height;
              if (used > room) break;
              fit++;
            }
            painter.dispose();
            lines = math.max(1, fit);
          }
        }
        // Clipped, not overflowing, in the frame before the sizes settle.
        return ClipRect(
          child: OverflowBox(
            alignment: Alignment.topLeft,
            minHeight: 0,
            maxHeight: double.infinity,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  summary,
                  maxLines: lines,
                  overflow: lines == null
                      ? TextOverflow.clip
                      : TextOverflow.ellipsis,
                  style: _style(size, dark),
                ),
                if (showPoints)
                  _WhyItMatters(
                    points: points,
                    pointSize: pointSize,
                    headingSize: 15.5 * scale,
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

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

/// One dot per event; the one on screen lit.
class _Progress extends StatelessWidget {
  final int count;
  final int selected;
  const _Progress({required this.count, required this.selected});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 1; i <= count; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            margin: const EdgeInsets.symmetric(horizontal: 5),
            width: i == selected ? 9 : 7,
            height: i == selected ? 9 : 7,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: i == selected
                  ? SummaryColors.accent
                  : SummaryColors.iconOff,
            ),
          ),
      ],
    ),
  );
}

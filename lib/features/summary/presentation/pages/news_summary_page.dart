import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_backdrop.dart';
import '../../data/news_summary_repository.dart';
import '../../domain/news_summary.dart';
import '../widgets/summary_parts.dart';
import 'summary_event_page.dart';

/// Weekly (or daily) politics, one period to a screen.
///
/// Swipe up for the period before, down for the one after. Within a period,
/// the first screen is its summary and swiping sideways walks its top events;
/// tap an event, or swipe up on it, for the whole of it.
class NewsSummaryPage extends StatefulWidget {
  final SummaryKind initialKind;
  final NewsSummaryRepository? repository;

  const NewsSummaryPage({
    super.key,
    this.initialKind = SummaryKind.week,
    this.repository,
  });

  /// Opens the summary over the app, without the bottom menu.
  static Future<void> open(
    BuildContext context, {
    SummaryKind kind = SummaryKind.week,
  }) => Navigator.of(context).push(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => NewsSummaryPage(initialKind: kind),
    ),
  );

  @override
  State<NewsSummaryPage> createState() => _NewsSummaryPageState();
}

class _NewsSummaryPageState extends State<NewsSummaryPage> {
  late final NewsSummaryRepository _repository =
      widget.repository ?? NewsSummaryRepository();
  late SummaryKind _kind = widget.initialKind;
  final List<SummaryPeriod> _periods = [];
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

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _vertical.dispose();
    _onCover.dispose();
    super.dispose();
  }

  Future<void> _load({bool reset = false}) async {
    if (_loading || (_exhausted && !reset)) return;
    setState(() {
      _loading = true;
      _error = null;
      if (reset) {
        _periods.clear();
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

  void _switchKind(SummaryKind kind) {
    if (kind == _kind) return;
    _kind = kind;
    _load(reset: true);
  }

  void _onPeriodChanged(int index) {
    setState(() => _current = index);
    _precache(index + 1);
    if (index >= _periods.length - 2) _load();
  }

  void _step(int delta) {
    final target = _current + delta;
    if (target < 0 || target >= _periods.length) return;
    _vertical.animateToPage(
      target,
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeOutCubic,
    );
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
              _TopRow(kind: _kind, onKind: _switchKind, onClose: _close),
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
    final more = !_exhausted;
    return ValueListenableBuilder<bool>(
      valueListenable: _onCover,
      builder: (context, onCover, _) => PageView.builder(
        key: ValueKey(_kind),
        controller: _vertical,
        scrollDirection: Axis.vertical,
        physics: onCover
            ? const PageScrollPhysics()
            : const NeverScrollableScrollPhysics(),
        onPageChanged: _onPeriodChanged,
        itemCount: _periods.length + (more ? 1 : 0),
        itemBuilder: (context, index) {
          if (index >= _periods.length) {
            return _Ground(
              child: Center(
                child: _error != null
                    ? _Problem(onRetry: _load)
                    : CircularProgressIndicator(color: SummaryColors.accent),
              ),
            );
          }
          return _PeriodPager(
            key: ValueKey('${_kind.name}-${_periods[index].start}'),
            period: _periods[index],
            index: index,
            count: _periods.length,
            hasOlder: index < _periods.length - 1 || more,
            onKind: _switchKind,
            onClose: _close,
            onStep: _step,
            onCoverChanged: (cover) {
              if (index == _current) _onCover.value = cover;
            },
          );
        },
      ),
    );
  }

  void _close() => Navigator.of(context).maybePop();
}

/// The theme's ground and skyline artwork.
class _Ground extends StatelessWidget {
  final Widget child;
  const _Ground({required this.child});

  @override
  Widget build(BuildContext context) => AppBackdrop(child: child);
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
              ? 'No summary is ready yet.'
              : 'The summary couldn’t be loaded.',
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
            child: const Text('Try again'),
          ),
        ],
      ],
    ),
  );
}

/// Brand on the left; the week/day switch, or a close button, on the right.
class _TopRow extends StatelessWidget {
  final SummaryKind kind;
  final ValueChanged<SummaryKind>? onKind;
  final VoidCallback onClose;
  final VoidCallback? onBackToCover;

  const _TopRow({
    required this.kind,
    required this.onClose,
    this.onKind,
    this.onBackToCover,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 8, 12, 0),
    child: Row(
      children: [
        const SizedBox(width: 2),
        Semantics(header: true, child: SummaryBrand(kind: kind)),
        const Spacer(),
        if (onBackToCover != null)
          IconButton(
            tooltip: 'Back to the summary',
            onPressed: onBackToCover,
            icon: Icon(
              Icons.close_rounded,
              color: SummaryColors.icon,
              size: 28,
            ),
          )
        else ...[
          if (onKind != null) _KindSwitch(kind: kind, onKind: onKind!),
          IconButton(
            tooltip: 'Close',
            onPressed: onClose,
            icon: Icon(
              Icons.keyboard_arrow_down_rounded,
              color: SummaryColors.icon,
              size: 30,
            ),
          ),
        ],
      ],
    ),
  );
}

class _KindSwitch extends StatelessWidget {
  final SummaryKind kind;
  final ValueChanged<SummaryKind> onKind;
  const _KindSwitch({required this.kind, required this.onKind});

  @override
  Widget build(BuildContext context) => PopupMenuButton<SummaryKind>(
    tooltip: 'Week or day',
    initialValue: kind,
    onSelected: onKind,
    color: SummaryColors.menu,
    position: PopupMenuPosition.under,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    itemBuilder: (_) => [
      for (final k in SummaryKind.values)
        PopupMenuItem(
          value: k,
          child: Text(
            k == SummaryKind.week ? 'Weekly summary' : 'Daily summary',
            style: summarySans(
              15,
              weight: k == kind ? FontWeight.w700 : FontWeight.w500,
              color: k == kind ? SummaryColors.accent : SummaryColors.ink,
            ),
          ),
        ),
    ],
    child: Container(
      padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: SummaryColors.chipBorder),
        color: SummaryColors.chipFill,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // The mode, not the period on screen: that is the title's job.
          Text(
            kind == SummaryKind.week ? 'Week' : 'Day',
            style: summarySans(14, weight: FontWeight.w600, height: 1.1),
          ),
          Icon(
            Icons.keyboard_arrow_down_rounded,
            color: SummaryColors.icon,
            size: 20,
          ),
        ],
      ),
    ),
  );
}

/// One period: its summary, then its events, side by side.
class _PeriodPager extends StatefulWidget {
  final SummaryPeriod period;
  final int index;
  final int count;
  final bool hasOlder;
  final ValueChanged<SummaryKind> onKind;
  final VoidCallback onClose;
  final ValueChanged<int> onStep;
  final ValueChanged<bool> onCoverChanged;

  const _PeriodPager({
    super.key,
    required this.period,
    required this.index,
    required this.count,
    required this.hasOlder,
    required this.onKind,
    required this.onClose,
    required this.onStep,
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

  void _go(int page) => _pages.animateToPage(
    page.clamp(0, widget.period.events.length),
    duration: const Duration(milliseconds: 340),
    curve: Curves.easeOutCubic,
  );

  Future<void> _openEvent(int rank) async {
    final period = widget.period;
    final event = period.events[rank - 1];
    final moveTo = await Navigator.of(context).push<int>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => SummaryEventPage(period: period, event: event),
      ),
    );
    if (moveTo != null && mounted) _go(moveTo);
  }

  @override
  Widget build(BuildContext context) {
    final period = widget.period;
    return PageView.builder(
      controller: _pages,
      itemCount: period.events.length + 1,
      onPageChanged: (page) {
        setState(() => _page = page);
        widget.onCoverChanged(page == 0);
      },
      itemBuilder: (context, page) => page == 0
          ? _Cover(
              period: period,
              index: widget.index,
              count: widget.count,
              hasOlder: widget.hasOlder,
              onKind: widget.onKind,
              onClose: widget.onClose,
              onStep: widget.onStep,
              onOpenEvents: () => _go(1),
            )
          : _EventSlide(
              period: period,
              rank: page,
              selected: _page,
              onClose: () => _go(0),
              onPrevious: () => _go(page - 1),
              onNext: page < period.events.length ? () => _go(page + 1) : null,
              onOpen: () => _openEvent(page),
            ),
    );
  }
}

// ── The summary ────────────────────────────────────────────────────────────

class _Cover extends StatelessWidget {
  final SummaryPeriod period;
  final int index;
  final int count;
  final bool hasOlder;
  final ValueChanged<SummaryKind> onKind;
  final VoidCallback onClose;
  final ValueChanged<int> onStep;
  final VoidCallback onOpenEvents;

  const _Cover({
    required this.period,
    required this.index,
    required this.count,
    required this.hasOlder,
    required this.onKind,
    required this.onClose,
    required this.onStep,
    required this.onOpenEvents,
  });

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final compact = size.height < 760;
    final titleSize = (size.height * 0.058).clamp(36.0, 54.0);
    final week = period.kind == SummaryKind.week;
    return _Ground(
      child: Stack(
        fit: StackFit.expand,
        children: [
          // The period's lead photograph, fading into the ground below.
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: size.height * 0.62,
            child: ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (r) => const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.black, Colors.black, Colors.transparent],
                stops: [0, 0.55, 1],
              ).createShader(r),
              child: SummaryPhoto(
                url: period.heroImageUrl,
                alignment: const Alignment(0, -0.3),
                cacheWidth: (size.width * 3).round(),
              ),
            ),
          ),
          // A wash of the ground's colour, deepening downwards, so the title
          // reads over any photograph: news photos are often busy graphics
          // with text of their own.
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: size.height * 0.62,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    SummaryColors.ground(0.2),
                    SummaryColors.ground(SummaryColors.dark ? 0.6 : 0.7),
                    SummaryColors.ground(0.9),
                  ],
                  stops: const [0, 0.45, 0.8],
                ),
              ),
            ),
          ),
          // A scrim so the header reads on any photograph.
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 170,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: SummaryColors.dark
                      ? const [Color(0xCC001522), Color(0x00001522)]
                      : [SummaryColors.ground(0.8), SummaryColors.ground(0)],
                ),
              ),
            ),
          ),
          SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _TopRow(kind: period.kind, onKind: onKind, onClose: onClose),
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _Rail(
                        kind: period.kind,
                        index: index,
                        count: count,
                        hasOlder: hasOlder,
                        onStep: onStep,
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(right: 20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Text(
                                periodRange(period),
                                style: summarySans(
                                  13,
                                  weight: FontWeight.w600,
                                  spacing: 1.1,
                                  color: SummaryColors.meta,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text.rich(
                                TextSpan(
                                  children: [
                                    TextSpan(text: '${periodName(period)}\n'),
                                    const TextSpan(text: 'in Indian\n'),
                                    TextSpan(
                                      text: 'Politics',
                                      style: summarySerif(
                                        titleSize,
                                        color: SummaryColors.gold,
                                      ),
                                    ),
                                  ],
                                ),
                                style: summarySerif(titleSize).copyWith(
                                  shadows: SummaryColors.dark
                                      ? const [
                                          Shadow(
                                            color: Color(0x88000000),
                                            blurRadius: 12,
                                          ),
                                        ]
                                      : null,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                'Key developments, major leaders and what '
                                'it means.',
                                style: summarySans(
                                  compact ? 15 : 17,
                                  color: SummaryColors.inkSoft,
                                  height: 1.35,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: _Stats(stats: period.stats, compact: compact),
                ),
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: _Overview(
                    text: period.overview,
                    compact: compact,
                    onOpen: onOpenEvents,
                    count: period.events.length,
                  ),
                ),
                SizedBox(height: compact ? 8 : 12),
                _SwipeHint(
                  text: hasOlder
                      ? 'Swipe up for the ${week ? 'week' : 'day'} before'
                      : 'This is the earliest summary',
                  showArrow: hasOlder,
                ),
                const SizedBox(height: 10),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The vertical timeline down the left: one dot per period loaded, the one on
/// screen in gold. Tapping an arrow moves one period.
class _Rail extends StatelessWidget {
  final SummaryKind kind;
  final int index;
  final int count;
  final bool hasOlder;
  final ValueChanged<int> onStep;

  const _Rail({
    required this.kind,
    required this.index,
    required this.count,
    required this.hasOlder,
    required this.onStep,
  });

  @override
  Widget build(BuildContext context) {
    final unit = kind == SummaryKind.week ? 'Week' : 'Day';
    // A window of dots around the current one, so a long history stays tidy.
    const window = 7;
    final first = (index - window ~/ 2).clamp(
      0,
      (count - window).clamp(0, count),
    );
    final last = (first + window).clamp(0, count);
    return SizedBox(
      width: 74,
      child: Column(
        children: [
          const SizedBox(height: 18),
          _RailEnd(
            label: 'Newer\n$unit',
            icon: Icons.arrow_upward_rounded,
            onTap: index > 0 ? () => onStep(-1) : null,
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, c) => Stack(
                alignment: Alignment.topCenter,
                children: [
                  Positioned(
                    top: 8,
                    bottom: 8,
                    child: Container(width: 1.5, color: SummaryColors.rule),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        for (var i = first; i < last; i++)
                          _Dot(current: i == index),
                        if (hasOlder && last == count) const _Dot(faint: true),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          _RailEnd(
            label: 'Earlier\n$unit',
            icon: Icons.arrow_downward_rounded,
            onTap: hasOlder ? () => onStep(1) : null,
            below: true,
          ),
          const SizedBox(height: 4),
        ],
      ),
    );
  }
}

class _RailEnd extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback? onTap;
  final bool below;

  const _RailEnd({
    required this.label,
    required this.icon,
    required this.onTap,
    this.below = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = onTap == null ? SummaryColors.iconOff : SummaryColors.icon;
    final arrow = Icon(icon, color: color, size: 22);
    final text = Text(
      label,
      textAlign: TextAlign.center,
      style: summarySans(
        11.5,
        color: color,
        height: 1.2,
        weight: FontWeight.w500,
      ),
    );
    return Semantics(
      button: true,
      enabled: onTap != null,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 6),
          child: Column(
            children: below
                ? [text, const SizedBox(height: 2), arrow]
                : [arrow, const SizedBox(height: 2), text],
          ),
        ),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  final bool current;
  final bool faint;
  const _Dot({this.current = false, this.faint = false});

  @override
  Widget build(BuildContext context) => Container(
    width: current ? 14 : 10,
    height: current ? 14 : 10,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: current
          ? SummaryColors.gold
          : faint
          ? SummaryColors.dotFaint
          : SummaryColors.icon,
      boxShadow: current
          ? [
              BoxShadow(
                color: SummaryColors.gold.withValues(alpha: 0.53),
                blurRadius: 10,
              ),
            ]
          : null,
    ),
  );
}

class _Stats extends StatelessWidget {
  final SummaryStats stats;
  final bool compact;
  const _Stats({required this.stats, required this.compact});

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: _Stat(
          icon: Icons.description_rounded,
          color: SummaryColors.coral,
          value: stats.keyEvents,
          label: 'Key Events',
          compact: compact,
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: _Stat(
          icon: Icons.groups_rounded,
          color: SummaryColors.blue,
          value: stats.leaders,
          label: 'Major Leaders',
          compact: compact,
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: _Stat(
          icon: Icons.account_balance_rounded,
          color: SummaryColors.green,
          value: stats.developing,
          label: 'Developing',
          compact: compact,
        ),
      ),
    ],
  );
}

class _Stat extends StatelessWidget {
  final IconData icon;
  final Color color;
  final int value;
  final String label;
  final bool compact;

  const _Stat({
    required this.icon,
    required this.color,
    required this.value,
    required this.label,
    required this.compact,
  });

  @override
  Widget build(BuildContext context) => Semantics(
    label: '$value $label',
    excludeSemantics: true,
    child: Container(
      padding: EdgeInsets.symmetric(vertical: compact ? 10 : 14),
      decoration: BoxDecoration(
        color: SummaryColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: SummaryColors.cardBorder),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: compact ? 24 : 30),
          SizedBox(height: compact ? 4 : 8),
          Text(
            '$value',
            style: summarySans(
              compact ? 24 : 28,
              weight: FontWeight.w700,
              height: 1.0,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: summarySans(12.5, color: SummaryColors.inkSoft, height: 1.2),
          ),
        ],
      ),
    ),
  );
}

class _Overview extends StatelessWidget {
  final String text;
  final bool compact;
  final int count;
  final VoidCallback onOpen;

  const _Overview({
    required this.text,
    required this.compact,
    required this.count,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) => Material(
    color: SummaryColors.card,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: BorderSide(color: SummaryColors.cardBorder),
    ),
    child: InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onOpen,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              text,
              maxLines: compact ? 3 : 4,
              overflow: TextOverflow.ellipsis,
              style: summarySans(
                compact ? 14.5 : 16,
                color: SummaryColors.body,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Text(
                  'See the top $count',
                  style: summarySans(
                    14,
                    color: SummaryColors.accent,
                    weight: FontWeight.w600,
                    height: 1.1,
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  Icons.arrow_forward_rounded,
                  color: SummaryColors.accent,
                  size: 18,
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

class _SwipeHint extends StatelessWidget {
  final String text;
  final bool showArrow;
  const _SwipeHint({required this.text, required this.showArrow});

  @override
  Widget build(BuildContext context) => Column(
    children: [
      if (showArrow)
        Icon(
          Icons.keyboard_arrow_up_rounded,
          color: SummaryColors.icon,
          size: 24,
        ),
      Text(text, style: summarySans(13.5, color: SummaryColors.meta)),
    ],
  );
}

// ── An event ───────────────────────────────────────────────────────────────

class _EventSlide extends StatelessWidget {
  final SummaryPeriod period;
  final int rank;
  final int selected;
  final VoidCallback onClose;
  final VoidCallback onPrevious;
  final VoidCallback? onNext;
  final VoidCallback onOpen;

  const _EventSlide({
    required this.period,
    required this.rank,
    required this.selected,
    required this.onClose,
    required this.onPrevious,
    required this.onNext,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final event = period.events[rank - 1];
    final size = MediaQuery.sizeOf(context);
    final compact = size.height < 760;
    final count = period.events.length;
    return _Ground(
      child: SafeArea(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onOpen,
          // Up on an event opens it; the period only changes from its summary.
          onVerticalDragEnd: (details) {
            if ((details.primaryVelocity ?? 0) < -250) onOpen();
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _TopRow(
                kind: period.kind,
                onClose: onClose,
                onBackToCover: onClose,
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            periodRange(period),
                            style: summarySans(
                              13,
                              weight: FontWeight.w600,
                              spacing: 1.0,
                              color: SummaryColors.inkSoft,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            eventsTitle(period),
                            maxLines: 2,
                            style: summarySerif(compact ? 24 : 28),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    SummaryCounter(index: rank, count: count),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Expanded(
                flex: 11,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        SummaryPhoto(
                          url: event.imageUrl,
                          alignment: const Alignment(0, -0.35),
                          cacheWidth: (size.width * 3).round(),
                        ),
                        const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Color(0x00002336), Color(0xCC002336)],
                              stops: [0.55, 1],
                            ),
                          ),
                        ),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Padding(
                            padding: const EdgeInsets.only(left: 10),
                            child: SummaryRoundButton(
                              icon: Icons.chevron_left_rounded,
                              tooltip: rank == 1
                                  ? 'Back to the summary'
                                  : 'Previous event',
                              onTap: onPrevious,
                            ),
                          ),
                        ),
                        if (onNext != null)
                          Align(
                            alignment: Alignment.centerRight,
                            child: Padding(
                              padding: const EdgeInsets.only(right: 10),
                              child: SummaryRoundButton(
                                icon: Icons.chevron_right_rounded,
                                tooltip: 'Next event',
                                onTap: onNext,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              Expanded(
                flex: 12,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _RankBadge(rank: rank),
                      const SizedBox(height: 10),
                      Text(
                        event.headline,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: summarySerif(compact ? 24 : 28),
                      ),
                      const SizedBox(height: 10),
                      _Meta(event: event),
                      if (event.tags.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        SummaryTags(tags: event.tags),
                      ],
                      const SizedBox(height: 12),
                      Expanded(
                        child: Text(
                          event.summary,
                          overflow: TextOverflow.fade,
                          style: summarySans(
                            compact ? 14.5 : 16,
                            color: SummaryColors.body,
                            height: 1.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              _Progress(count: count, selected: selected),
              const SizedBox(height: 10),
              Text(
                rank < count
                    ? 'Swipe left for the next event · tap for details'
                    : 'Tap for details',
                textAlign: TextAlign.center,
                style: summarySans(13, color: SummaryColors.inkSoft),
              ),
              const SizedBox(height: 10),
            ],
          ),
        ),
      ),
    );
  }
}

class _RankBadge extends StatelessWidget {
  final int rank;
  const _RankBadge({required this.rank});

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 34,
        height: 34,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: SummaryColors.accent,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Text(
          '$rank',
          style: summarySans(
            18,
            weight: FontWeight.w800,
            color: SummaryColors.onAccent,
            height: 1.0,
          ),
        ),
      ),
      const SizedBox(width: 6),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: SummaryColors.accentWash,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          rank == 1 ? 'TOP EVENT' : 'EVENT $rank',
          style: summarySans(
            13,
            weight: FontWeight.w700,
            spacing: 0.8,
            height: 1.0,
          ),
        ),
      ),
    ],
  );
}

class _Meta extends StatelessWidget {
  final SummaryEvent event;
  const _Meta({required this.event});

  @override
  Widget build(BuildContext context) {
    final style = summarySans(14, color: SummaryColors.meta, height: 1.2);
    final where =
        event.location ??
        (event.sourceCount > 1
            ? '${event.source} · ${event.sourceCount} sources'
            : event.source);
    return Row(
      children: [
        Icon(Icons.calendar_today_rounded, color: SummaryColors.icon, size: 16),
        const SizedBox(width: 6),
        Text(eventDate(event.date), style: style),
        const SizedBox(width: 18),
        Icon(
          event.location != null
              ? Icons.location_on_outlined
              : Icons.newspaper_rounded,
          color: SummaryColors.icon,
          size: 17,
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            where,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: style,
          ),
        ),
      ],
    );
  }
}

/// One mark per event; the one on screen drawn long.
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
            margin: const EdgeInsets.symmetric(horizontal: 3.5),
            width: i == selected ? 30 : 8,
            height: 8,
            decoration: BoxDecoration(
              color: i == selected
                  ? SummaryColors.accent
                  : SummaryColors.iconOff,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
      ],
    ),
  );
}

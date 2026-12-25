import 'package:flutter/material.dart';
import 'package:in_election/core/theme/script_fonts.dart';
import '../../../../core/theme/app_backdrop.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/civic_widgets.dart';

import '../../data/repositories/news_repository.dart';
import '../../domain/entities/news_article.dart';
import '../pages/article_page.dart';
import '../pages/story_pager_page.dart';
import 'follow_story_button.dart';
import 'source_comparison_sheet.dart';
import 'story_mark.dart';
import '../../../../core/config/feature_flags.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/widgets/equal_height_row.dart';
import '../../../../core/widgets/header_buttons.dart';

Color _accent(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
    ? AppColors.accentDark
    : civicColors(context).accent;

Future<void> showStoryTimeline(
  BuildContext context,
  NewsArticle article, {
  NewsRepository? repository,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  // The sheet paints nothing of its own: the feed's skyline backdrop is drawn
  // inside it, so the timeline sits on the same ground as the feed.
  backgroundColor: Colors.transparent,
  elevation: 0,
  // The sheet takes 78% of the screen: tall enough for the chronology, while
  // the article stays visible above it. Without a fixed height the Expanded
  // timeline below fills the whole screen.
  builder: (context) => SizedBox(
    height: MediaQuery.sizeOf(context).height * 0.78,
    child: ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      child: Stack(
        children: [
          // The backdrop is laid out at the screen's height, from the bottom
          // up, and the sheet clips it: the skyline then has the size and
          // strength it has on the feed, not scaled down to the sheet's
          // shorter box.
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: MediaQuery.sizeOf(context).height,
            // Quiet: the timeline is dense with text, so the skyline sits
            // fainter here than on the feed.
            child: const AppBackdrop(quiet: true, child: SizedBox.expand()),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 32,
                height: 4,
                margin: const EdgeInsets.symmetric(vertical: 16),
                decoration: BoxDecoration(
                  color: civicColors(context).inkSoft.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Expanded(
                child: _StoryTimeline(article: article, repository: repository),
              ),
            ],
          ),
        ],
      ),
    ),
  ),
);

class _StoryTimeline extends StatefulWidget {
  final NewsArticle article;

  /// Supplied only by tests; the sheet otherwise talks to the live feed.
  final NewsRepository? repository;

  const _StoryTimeline({required this.article, this.repository});
  @override
  State<_StoryTimeline> createState() => _StoryTimelineState();
}

class _StoryTimelineState extends State<_StoryTimeline> {
  late final NewsRepository _repository = widget.repository ?? NewsRepository();
  final List<NewsArticle> _items = [];
  String? _cursor;
  bool _loading = true;
  bool _failed = false;
  bool _loaded = false;
  String _description = '';

  /// On the row the reader opened the timeline from, so the sheet can open
  /// scrolled to it.
  final GlobalKey _currentKey = GlobalKey();

  /// Whether the sheet has been brought to the reader's row, or given up on
  /// it: done once, so a later "Earlier developments" leaves the reader where
  /// they scrolled to.
  bool _placed = false;

  /// How many further pages the sheet fetches by itself looking for the
  /// reader's row, before opening at the latest development as it did.
  static const int _pagesToFindCurrent = 4;
  int _pagesFetchedToFind = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      // The API answers newest first, so pages append in reading order and the
      // latest development is the first row without any reordering here.
      final data = await _repository.getTimeline(
        widget.article.incidentId!,
        before: _cursor,
      );
      if (!mounted) return;
      setState(() {
        final seen = _items.map((a) => a.id).toSet();
        _items.addAll(data.items.where((a) => seen.add(a.id)));
        _cursor = data.nextCursor;
        _description = data.description;
        _loaded = true;
        _loading = false;
      });
      _placeCurrent();
    } catch (_) {
      if (mounted) {
        setState(() {
          _failed = true;
          _loading = false;
        });
      }
    }
  }

  /// Scrolls to the reader's row once it has loaded.
  ///
  /// Opened from a development in the middle of a long story, the sheet used
  /// to open at the latest one, and the reader had to hunt down the rail for
  /// "You're here". An older development may sit pages back, so the sheet
  /// fetches a few more to reach it.
  void _placeCurrent() {
    if (_placed) return;
    final id = widget.article.id;
    if (!_items.any((a) => a.id == id)) {
      if (_cursor != null && _pagesFetchedToFind < _pagesToFindCurrent) {
        _pagesFetchedToFind++;
        _load();
      } else {
        _placed = true;
      }
      return;
    }
    _placed = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final row = _currentKey.currentContext;
      if (!mounted || row == null) return;
      Scrollable.ensureVisible(
        row,
        // A little below the top, so the development before it shows too.
        alignment: 0.2,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    });
  }

  /// How long a chronology has to be before it is worth thinning.
  ///
  /// Folding the minor entries away, and setting the middling ones smaller,
  /// earns its keep on a long story, where reaction and procedural follow-up
  /// crowd out the developments that carry it. A short story has nothing to
  /// crowd: every entry fits, so every entry gets a full row and nothing is
  /// put behind a count the reader has to open.
  static const int _thinningThreshold = 10;

  /// The chronology's rows, with the minor entries folded away once the story
  /// is long enough to need it.
  ///
  /// Past [_thinningThreshold] developments: critical and high ones keep the
  /// row they have always had, medium ones are set smaller, and a run of low
  /// ones collapses behind a count the reader can open. Unrecognised bands are
  /// set small rather than folded: hiding an entry the pipeline simply has not
  /// graded yet would be worse than showing it quietly.
  ///
  /// At or below it, impact changes nothing about how a row is drawn.
  List<Widget> _rows() {
    final rows = <Widget>[];
    // Only the oldest entry of a fully loaded timeline ends the rail; while
    // there are earlier developments to fetch, it keeps running.
    final complete = _cursor == null;
    final thin = _items.length > _thinningThreshold;
    for (var index = 0; index < _items.length;) {
      if (thin && _items[index].impact == ArticleImpact.low) {
        final run = <NewsArticle>[];
        while (index < _items.length &&
            _items[index].impact == ArticleImpact.low) {
          run.add(_items[index++]);
        }
        rows.add(
          _MinorEvents(
            articles: run,
            currentId: widget.article.id,
            currentKey: _currentKey,
            last: complete && index == _items.length,
            onOpen: _open,
          ),
        );
      } else {
        final article = _items[index++];
        rows.add(
          _TimelineEntry(
            key: article.id == widget.article.id ? _currentKey : null,
            article: article,
            current: article.id == widget.article.id,
            compact: thin && !article.impact.isMajor,
            last: complete && index == _items.length,
            onOpen: _open,
          ),
        );
      }
    }
    return rows;
  }

  /// Opens a development, with the chronology around it.
  ///
  /// Only this sheet knows that chronology — the developments it has loaded and
  /// the cursor to the earlier ones — so the route it opens is built here
  /// rather than from the row.
  void _open(NewsArticle article) => openEventStory(
    context,
    article,
    chronology: _items,
    cursor: _cursor,
    incidentId: widget.article.incidentId,
    repository: widget.repository,
  );

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    // Only the heading stays put; the description and legend scroll with the
    // chronology.
    child: LayoutBuilder(
      builder: (context, sheet) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Never more than half the sheet: a long description at a large
          // text size scrolls within its own half.
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: sheet.maxHeight / 2),
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // The incident's own name is the heading. A "Story so far" title
                  // above it said in three words what the reader had just tapped, and
                  // cost a line of the chronology it was introducing.
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        // The name's first line level with the buttons' middles, and
                        // the whole of it the width left beside two buttons of a fixed
                        // size, whatever the language.
                        child: Padding(
                          padding: const EdgeInsets.only(top: 7, right: 4),
                          child: LayoutBuilder(
                            builder: (context, box) {
                              final name =
                                  widget.article.incidentName ??
                                  tr('The story behind this article');
                              TextStyle style(double size) => GoogleFonts.lora(
                                color: civicColors(context).ink,
                                fontSize: size,
                                height: 1.25,
                                fontWeight: FontWeight.w600,
                              );
                              // Stepped down from 19pt, no further than 16pt, until the
                              // name holds to four lines of the width beside the
                              // buttons: a long name in Telugu took seven at 19.
                              var size = 19.0;
                              final base = DefaultTextStyle.of(context).style;
                              final scaler = MediaQuery.textScalerOf(context);
                              while (size > 16) {
                                final painter = TextPainter(
                                  text: TextSpan(
                                    text: name,
                                    style: base.merge(style(size)),
                                  ),
                                  textDirection: Directionality.of(context),
                                  textScaler: scaler,
                                  maxLines: 4,
                                )..layout(maxWidth: box.maxWidth);
                                final fits = !painter.didExceedMaxLines;
                                painter.dispose();
                                if (fits) break;
                                size -= 0.5;
                              }
                              return Text(name, style: style(size));
                            },
                          ),
                        ),
                      ),
                      if (widget.article.incidentId != null) ...[
                        const SizedBox(width: 8),
                        FollowStoryButton(article: widget.article),
                      ],
                      const SizedBox(width: 8),
                      HeaderCloseButton(tooltip: tr('Close timeline')),
                    ],
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ),
          Expanded(
            // Every row built, not only those in view as a ListView would, so
            // the reader's row can be scrolled to however far down the rail.
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_description.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      _description,
                      style: TextStyle(
                        color: civicColors(context).inkSoft,
                        height: 1.45,
                        fontSize: 13,
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  if (_items.isNotEmpty) ...[
                    const _PriorityLegend(),
                    const SizedBox(height: 16),
                  ] else
                    const SizedBox(height: 6),
                  ..._rows(),
                  if (_loading)
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: Center(
                        child: CircularProgressIndicator(
                          color: _accent(context),
                        ),
                      ),
                    ),
                  if (_failed) ...[
                    Text(
                      tr('The timeline couldn’t load. Please try again.'),
                      style: TextStyle(color: civicColors(context).inkSoft),
                    ),
                    TextButton(onPressed: _load, child: Text(tr('Retry'))),
                  ] else if (!_loading && _cursor != null)
                    OutlinedButton(
                      onPressed: _load,
                      child: Text(tr('Earlier developments')),
                    ),
                  if (_loaded && _items.isEmpty)
                    Text(
                      tr('No linked reports are available yet.'),
                      style: TextStyle(color: civicColors(context).inkSoft),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// The rail down the left of the chronology, plus one row's content.
///
/// Every row draws it the same way so the line stays unbroken whatever the
/// row's weight: only the bullet changes size.
class _RailRow extends StatelessWidget {
  final Widget bullet;
  final bool last;
  final double bottomPadding;
  final Widget child;

  const _RailRow({
    required this.bullet,
    required this.last,
    required this.bottomPadding,
    required this.child,
  });

  @override
  Widget build(BuildContext context) => EqualHeightRow(
    children: [
      SizedBox(
        width: 24,
        child: Column(
          children: [
            bullet,
            if (!last)
              Expanded(
                child: VerticalDivider(
                  color: civicColors(context).border,
                  width: 1,
                ),
              ),
          ],
        ),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Padding(
          padding: EdgeInsets.only(bottom: bottomPadding),
          child: child,
        ),
      ),
    ],
  );
}

class _TimelineEntry extends StatelessWidget {
  final NewsArticle article;
  final bool current;

  /// Supplied by the sheet, which knows what surrounds this development.
  final void Function(NewsArticle) onOpen;

  /// A development the story can be told without: set smaller so the eye runs
  /// past it to the ones that matter.
  final bool compact;

  /// The oldest entry loaded, with nothing older to come — so the rail stops
  /// here rather than trailing off into empty space.
  final bool last;

  const _TimelineEntry({
    super.key,
    required this.article,
    required this.current,
    required this.last,
    required this.onOpen,
    this.compact = false,
  });

  /// Marks a good-news entry's time line, for tests to find.
  static const Key goodNewsKey = ValueKey('timelineGoodNews');

  static Color _goodNewsColor(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? StoryMark.lightGreen
      : StoryMark.green;

  @override
  Widget build(BuildContext context) => _RailRow(
    // The bubble carries the priority. A "High priority" suffix on every
    // row's time line said it in words the reader had to read one by one;
    // coloured, the important developments stand out down the whole rail
    // at a glance.
    bullet: Semantics(
      label: article.impact.label,
      // Where the reader is, the bubble is a map pin in the same colour.
      child: current
          ? SizedBox(
              height: 18,
              child: OverflowBox(
                maxHeight: 26,
                child: Icon(
                  Icons.location_on_rounded,
                  size: 26,
                  color: priorityColor(context, article.impact),
                ),
              ),
            )
          : _PriorityBubble(
              impact: article.impact,
              incident: article.storyKind == 'incident',
              size: compact ? 13 : 18,
            ),
    ),
    last: last,
    bottomPadding: compact ? 15 : 22,
    child: InkWell(
      onTap: () => onOpen(article),
      borderRadius: BorderRadius.circular(14),
      // The development being read sits on a faint wash of the app's teal,
      // so the eye finds it on a long rail without a loud colour.
      child: Container(
        width: double.infinity,
        padding: current ? const EdgeInsets.fromLTRB(10, 8, 10, 8) : null,
        decoration: current
            ? BoxDecoration(
                color: _accent(context).withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(14),
              )
            : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // The time takes the place the Incident/Event label held.
            // The label named a distinction the reader had not asked
            // about, above a headline that already says what happened;
            // when each entry landed is the useful thing to know while
            // reading down a chronology.
            //
            // Good news is said here, in green: the bubble already carries the
            // priority, and a second colour on it would read as a fifth band.
            Row(
              children: [
                Text.rich(
                  TextSpan(
                    text: newsTimeAgo(article.displayTime),
                    children: [
                      if (article.isGoodNews) ...[
                        const TextSpan(text: ' · '),
                        WidgetSpan(
                          alignment: PlaceholderAlignment.middle,
                          child: Icon(
                            Icons.wb_sunny_outlined,
                            size: compact ? 11 : 12,
                            color: _goodNewsColor(context),
                          ),
                        ),
                        TextSpan(
                          text: tr(' Good news'),
                          style: TextStyle(
                            color: _goodNewsColor(context),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ],
                  ),
                  key: article.isGoodNews ? goodNewsKey : null,
                  style: TextStyle(
                    color: compact
                        ? _accent(context).withValues(alpha: 0.7)
                        : _accent(context),
                    fontSize: compact ? 10 : 11,
                    height: 1.5,
                  ),
                ),
                if (current) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: _accent(context),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      tr('You’re here'),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            SizedBox(height: compact ? 4 : 7),
            Text(
              article.title,
              style: TextStyle(
                color: compact
                    ? civicColors(context).inkSoft
                    : civicColors(context).ink,
                fontSize: compact ? 12.5 : 14.5,
                height: 1.35,
              ),
            ),
            if (FeatureFlags.current.value.sourceComparison &&
                distinctSources(article.sources).length >= 2) ...[
              const SizedBox(height: 6),
              InkWell(
                onTap: () => showSourceComparisonSheet(context, article),
                borderRadius: BorderRadius.circular(999),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.compare_arrows_rounded,
                        size: 14,
                        color: _accent(context),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        trf('Compare {n} outlets', {
                          'n': '${distinctSources(article.sources).length}',
                        }),
                        style: TextStyle(
                          color: _accent(context),
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}

/// The colour a development's priority is drawn in on the rail.
///
/// Red and orange for the developments that carry the story, the app's teal
/// for the middling ones and grey for the minor ones — so the eye runs down
/// the rail to what matters. Shared with the legend so the two cannot drift.
Color priorityColor(BuildContext context, ArticleImpact impact) {
  final colors = civicColors(context);
  return switch (impact) {
    ArticleImpact.critical => colors.falseColor,
    ArticleImpact.high => const Color(0xFFF08A24),
    ArticleImpact.medium => _accent(context),
    ArticleImpact.low => colors.inkFaint,
    ArticleImpact.unknown => colors.inkFaint.withValues(alpha: 0.6),
  };
}

/// One development's bubble on the rail, filled with its priority's colour.
///
/// The incident that opened the story keeps its ring, so where the story
/// began is still marked whatever its priority.
class _PriorityBubble extends StatelessWidget {
  final ArticleImpact impact;
  final bool incident;
  final double size;

  const _PriorityBubble({
    required this.impact,
    required this.incident,
    required this.size,
  });

  /// Marks the bubble, so a test can read the colour it was given.
  static Key key_ = ValueKey('priorityBubble');

  @override
  Widget build(BuildContext context) {
    final color = priorityColor(context, impact);
    return Container(
      key: key_,
      width: size,
      height: size,
      margin: EdgeInsets.only(top: 1),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: incident ? Colors.transparent : color,
        border: Border.all(color: color, width: incident ? 2.5 : 0),
      ),
      alignment: Alignment.center,
      child: incident
          ? Container(
              width: size * 0.45,
              height: size * 0.45,
              decoration: BoxDecoration(shape: BoxShape.circle, color: color),
            )
          : null,
    );
  }
}

/// What the bubble colours mean, once, under the story's heading.
class _PriorityLegend extends StatelessWidget {
  const _PriorityLegend();

  @override
  Widget build(BuildContext context) {
    final bands = [
      (ArticleImpact.critical, tr('Top Story')),
      (ArticleImpact.high, tr('Major')),
      (ArticleImpact.medium, tr('Notable')),
      (ArticleImpact.low, tr('Minor')),
    ];
    return ExcludeSemantics(
      child: Wrap(
        spacing: 14,
        runSpacing: 6,
        children: [
          for (final (impact, label) in bands)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: priorityColor(context, impact),
                  ),
                ),
                const SizedBox(width: 5),
                Text(
                  label,
                  style: TextStyle(
                    color: civicColors(context).inkSoft,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// A run of low-impact developments, folded into the count of them.
///
/// These are the entries a reader scrolling a long story skims past — a
/// reaction quote, a routine confirmation. Kept, because a chronology with
/// gaps in it is not a chronology, but behind one line until asked for.
class _MinorEvents extends StatefulWidget {
  final List<NewsArticle> articles;

  /// The article the reader opened the timeline from. If it is inside this
  /// run the run starts open — folding away the reader's own place in the
  /// story would leave them unable to find it.
  final String currentId;

  /// Given to the reader's row when it is in this run.
  final GlobalKey currentKey;
  final bool last;
  final void Function(NewsArticle) onOpen;

  const _MinorEvents({
    required this.articles,
    required this.currentId,
    required this.currentKey,
    required this.last,
    required this.onOpen,
  });

  @override
  State<_MinorEvents> createState() => _MinorEventsState();
}

class _MinorEventsState extends State<_MinorEvents> {
  late bool _open = widget.articles.any((a) => a.id == widget.currentId);

  @override
  Widget build(BuildContext context) {
    if (_open) {
      return Column(
        children: [
          for (var index = 0; index < widget.articles.length; index++)
            _TimelineEntry(
              key: widget.articles[index].id == widget.currentId
                  ? widget.currentKey
                  : null,
              article: widget.articles[index],
              current: widget.articles[index].id == widget.currentId,
              compact: true,
              last: widget.last && index == widget.articles.length - 1,
              onOpen: widget.onOpen,
            ),
        ],
      );
    }
    final count = widget.articles.length;
    return _RailRow(
      bullet: Icon(
        Icons.more_horiz,
        size: 14,
        color: priorityColor(context, ArticleImpact.low),
      ),
      last: widget.last,
      bottomPadding: 18,
      child: InkWell(
        onTap: () => setState(() => _open = true),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Text(
            count == 1
                ? tr('1 more event')
                : trf('{n} more events', {'n': '$count'}),
            style: TextStyle(
              color: _accent(context).withValues(alpha: 0.85),
              fontSize: 12,
              height: 1.4,
            ),
          ),
        ),
      ),
    );
  }
}

/// Opens a development from the chronology.
///
/// The app's own account of the story, not the publisher's page — and straight
/// into it. A development several outlets reported used to open a panel asking
/// which of them to read first; now it opens on the first outlet's report.
///
/// Given [chronology] — the developments the sheet has loaded — the story opens
/// inside it, swipeable to the developments either side. Without a chronology
/// the article opens alone, which is all that can be done for it.
Future<void> openEventStory(
  BuildContext context,
  NewsArticle article, {
  List<NewsArticle>? chronology,
  String? cursor,
  String? incidentId,
  NewsRepository? repository,
}) => openStoredArticle(
  context,
  article,
  chronology: chronology,
  cursor: cursor,
  incidentId: incidentId,
  repository: repository,
);

/// Opens [article] where it belongs: inside its chronology when one is known,
/// and on its own when it is not.
///
/// [report] is the outlet's account the reader chose, when they chose one; the
/// development it belongs to is still [article], which is what fixes its place
/// in the sequence.
Future<void> openStoredArticle(
  BuildContext context,
  NewsArticle article, {
  NewsArticle? report,
  List<NewsArticle>? chronology,
  String? cursor,
  String? incidentId,
  NewsRepository? repository,
}) {
  final index = chronology?.indexWhere((a) => a.id == article.id) ?? -1;
  if (chronology == null || index < 0 || incidentId == null) {
    return Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ArticlePage(article: article, report: report),
      ),
    );
  }
  return Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => StoryPagerPage(
        events: chronology,
        initialIndex: index,
        report: report,
        cursor: cursor,
        incidentId: incidentId,
        repository: repository,
      ),
    ),
  );
}

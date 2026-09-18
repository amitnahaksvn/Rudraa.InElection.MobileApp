import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../data/repositories/news_repository.dart';
import '../../domain/entities/news_article.dart';
import '../pages/article_page.dart';
import '../pages/story_pager_page.dart';
import 'source_avatars.dart';

const _accent = Color(0xFF60E5D9);
const _sheetBackground = Color(0xFF101D1E);

Future<void> showStoryTimeline(
  BuildContext context,
  NewsArticle article, {
  NewsRepository? repository,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: _sheetBackground,
  showDragHandle: true,
  builder: (_) => _StoryTimeline(article: article, repository: repository),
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
    } catch (_) {
      if (mounted) {
        setState(() {
          _failed = true;
          _loading = false;
        });
      }
    }
  }

  /// The chronology's rows, with the minor entries folded away.
  ///
  /// A long story's low-impact entries are mostly reaction and procedural
  /// follow-up — worth keeping, not worth a full row each. Critical and high
  /// developments keep the row they have always had, medium ones are set
  /// smaller, and a run of low ones collapses behind a count the reader can
  /// open. Unrecognised bands are set small rather than folded: hiding an
  /// entry the pipeline simply has not graded yet would be worse than showing
  /// it quietly.
  List<Widget> _rows() {
    final rows = <Widget>[];
    // Only the oldest entry of a fully loaded timeline ends the rail; while
    // there are earlier developments to fetch, it keeps running.
    final complete = _cursor == null;
    for (var index = 0; index < _items.length;) {
      if (_items[index].impact == ArticleImpact.low) {
        final run = <NewsArticle>[];
        while (index < _items.length &&
            _items[index].impact == ArticleImpact.low) {
          run.add(_items[index++]);
        }
        rows.add(
          _MinorEvents(
            articles: run,
            currentId: widget.article.id,
            last: complete && index == _items.length,
            onOpen: _open,
          ),
        );
      } else {
        final article = _items[index++];
        rows.add(
          _TimelineEntry(
            article: article,
            current: article.id == widget.article.id,
            compact: !article.impact.isMajor,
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
  Widget build(BuildContext context) => SizedBox(
    height: MediaQuery.sizeOf(context).height * 0.78,
    child: SafeArea(
      top: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        children: [
          // The incident's own name is the heading. A "Story so far" title
          // above it said in three words what the reader had just tapped, and
          // cost a line of the chronology it was introducing.
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  widget.article.incidentName ?? 'The story behind this article',
                  style: GoogleFonts.lora(
                    color: Colors.white,
                    fontSize: 19,
                    height: 1.25,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Close timeline',
                visualDensity: VisualDensity.compact,
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close, color: Colors.white70, size: 20),
              ),
            ],
          ),
          if (_description.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              _description,
              style: const TextStyle(
                color: Colors.white70,
                height: 1.45,
                fontSize: 13,
              ),
            ),
          ],
          const SizedBox(height: 18),
          ..._rows(),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(20),
              child: Center(child: CircularProgressIndicator(color: _accent)),
            ),
          if (_failed) ...[
            const Text(
              'The timeline couldn’t load. Please try again.',
              style: TextStyle(color: Colors.white70),
            ),
            TextButton(onPressed: _load, child: const Text('Retry')),
          ] else if (!_loading && _cursor != null)
            OutlinedButton(
              onPressed: _load,
              child: const Text('Earlier developments'),
            ),
          if (_loaded && _items.isEmpty)
            const Text(
              'No linked reports are available yet.',
              style: TextStyle(color: Colors.white70),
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
  Widget build(BuildContext context) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: 24,
          child: Column(
            children: [
              bullet,
              if (!last)
                const Expanded(
                  child: VerticalDivider(color: Color(0xFF2D5350), width: 1),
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
    ),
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
    required this.article,
    required this.current,
    required this.last,
    required this.onOpen,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) => _RailRow(
    bullet: Icon(
      article.storyKind == 'incident'
          ? Icons.radio_button_checked
          : Icons.circle_outlined,
      size: compact ? 13 : 18,
      color: compact ? _accent.withValues(alpha: 0.55) : _accent,
    ),
    last: last,
    bottomPadding: compact ? 15 : 22,
    child: InkWell(
      onTap: () => onOpen(article),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // The time takes the place the Incident/Event label held.
          // The label named a distinction the reader had not asked
          // about, above a headline that already says what happened;
          // when each entry landed is the useful thing to know while
          // reading down a chronology.
          Text(
            '${newsTimeAgo(article.displayTime)}${current ? ' · You’re here' : ''}',
            style: TextStyle(
              color: compact ? _accent.withValues(alpha: 0.7) : _accent,
              fontSize: compact ? 10 : 11,
              height: 1.5,
            ),
          ),
          SizedBox(height: compact ? 4 : 7),
          Text(
            article.title,
            style: TextStyle(
              color: compact ? Colors.white70 : Colors.white,
              fontSize: compact ? 12.5 : 14.5,
              height: 1.35,
            ),
          ),
          SizedBox(height: compact ? 6 : 9),
          if (article.sources.isNotEmpty)
            SourceAvatars(sources: article.sources, size: compact ? 18 : 22)
          else
            Text(
              article.source,
              style: TextStyle(
                color: Colors.white60,
                fontSize: compact ? 10 : 11,
              ),
            ),
        ],
      ),
    ),
  );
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
  final bool last;
  final void Function(NewsArticle) onOpen;

  const _MinorEvents({
    required this.articles,
    required this.currentId,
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
        color: _accent.withValues(alpha: 0.55),
      ),
      last: widget.last,
      bottomPadding: 18,
      child: InkWell(
        onTap: () => setState(() => _open = true),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Text(
            count == 1 ? '1 more event' : '$count more events',
            style: TextStyle(
              color: _accent.withValues(alpha: 0.85),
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
/// The app's own account of the story, not the publisher's page. A tap here was
/// a tap inside the app's reading of an incident, and answering it with a web
/// view of an outlet's site dropped the reader out of that reading — no
/// summary, no chronology to go back up into, no saving or liking.
///
/// Where several outlets reported the event, which one to read is the reader's
/// choice and the panel asks it; each row then opens that outlet's report as
/// the app holds it. Where only one did there is nothing to choose, so the
/// panel is skipped and the story opens directly. The publisher's own page is
/// still one tap further on, from the story itself.
///
/// Given [chronology] — the developments the sheet has loaded — the story opens
/// inside it, swipeable to the developments either side. Without it the article
/// opens on its own, which is what a report chosen from the publishers panel
/// is: one outlet's account of a single event, not a place in the sequence.
Future<void> openEventStory(
  BuildContext context,
  NewsArticle article, {
  List<NewsArticle>? chronology,
  String? cursor,
  String? incidentId,
  NewsRepository? repository,
}) {
  if (article.sources.length > 1) return showEventSources(context, article);
  final index = chronology?.indexWhere((a) => a.id == article.id) ?? -1;
  if (chronology == null || index < 0 || incidentId == null) {
    return openStoredArticle(context, article);
  }
  return Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => StoryPagerPage(
        events: chronology,
        initialIndex: index,
        cursor: cursor,
        incidentId: incidentId,
        repository: repository,
      ),
    ),
  );
}

/// The app's article view for [article], which the chronology already holds in
/// full — nothing to fetch.
Future<void> openStoredArticle(BuildContext context, NewsArticle article) =>
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ArticlePage(article: article)),
    );

/// One outlet's mark, at whatever size the row gives it.
class _Mark extends StatelessWidget {
  final NewsArticleSource source;
  final double size;

  const _Mark({required this.source, required this.size});

  @override
  Widget build(BuildContext context) => SourceAvatars(
    sources: [source],
    size: size,
    maxShown: 1,
    // The name is right beside it; "1 source" would only repeat it.
    showCount: false,
  );
}

/// The publishers that reported one event, each a way into that outlet's
/// report as the app holds it.
Future<void> showEventSources(BuildContext context, NewsArticle article) {
  final sources = article.sources.isNotEmpty
      ? article.sources
      : [
          NewsArticleSource(
            id: article.id,
            name: article.source,
            url: article.url,
          ),
        ];
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: _sheetBackground,
    showDragHandle: true,
    builder: (sheetContext) => SafeArea(
      top: false,
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        children: [
          // The count alone, where the development's headline used to sit
          // above it. Every row now carries a headline of its own, and the
          // first of them is this event's — so the heading read as a stutter
          // rather than as context.
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 2, 4, 12),
            child: Text(
              sources.length == 1
                  ? 'Reported by 1 source'
                  : 'Reported by ${sources.length} sources',
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 13,
                letterSpacing: 0.1,
              ),
            ),
          ),
          for (final source in sources)
            _ReportRow(
              source: source,
              // The promoted report is the one the chronology already carries,
              // so that row opens without a round trip; the rest are fetched by
              // id, which is all the timeline knows about them.
              onTap: () => source.id == article.id
                  ? openStoredArticle(sheetContext, article)
                  : Navigator.of(sheetContext).push(
                      MaterialPageRoute(
                        builder: (_) =>
                            ArticlePage.fromLink(articleId: source.id),
                      ),
                    ),
            ),
        ],
      ),
    ),
  );
}

/// One outlet's report of the event, led by its own headline.
///
/// The headline is what the reader is choosing between; the outlet is who to
/// weigh it by, which is a smaller question and gets a smaller line. Led by the
/// publisher's name instead, the list asked the reader to pick a brand and told
/// them nothing about how the eight accounts of one event differ.
class _ReportRow extends StatelessWidget {
  final NewsArticleSource source;
  final VoidCallback onTap;

  const _ReportRow({required this.source, required this.onTap});

  /// Marks the headline, so a test can check it is set above the attribution.
  static const Key headlineKey = ValueKey('reportHeadline');

  static const TextStyle _lead = TextStyle(
    color: Colors.white,
    fontSize: 14.5,
    height: 1.32,
    fontWeight: FontWeight.w500,
  );

  @override
  Widget build(BuildContext context) {
    // An API deployment without stored headlines, or a record that has none:
    // the row reads as it always did rather than showing a blank line.
    final headline = source.title.trim();
    final publisher = source.name.isEmpty
        ? (source.host ?? 'Unknown')
        : source.name;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 11),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // With no headline to lead on there is nothing to demote the
            // publisher below, so it takes the row and keeps its mark beside
            // it — the list as it read before headlines were carried.
            if (headline.isEmpty) ...[
              _Mark(source: source, size: 28),
              const SizedBox(width: 11),
              Expanded(child: Text(publisher, key: headlineKey, style: _lead)),
            ] else
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      headline,
                      key: headlineKey,
                      // Two lines: enough to tell two accounts of one event
                      // apart, not so many that eight of them stop being a list.
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: _lead,
                    ),
                    const SizedBox(height: 7),
                    Row(
                      children: [
                        _Mark(source: source, size: 17),
                        const SizedBox(width: 7),
                        Flexible(
                          child: Text(
                            publisher,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white60,
                              fontSize: 11.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            const SizedBox(width: 10),
            // A chevron, not an open-in-new: the tap stays in the app.
            const Icon(Icons.chevron_right, color: _accent, size: 20),
          ],
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/repositories/news_repository.dart';
import '../../domain/entities/news_article.dart';
import '../pages/article_web_page.dart';
import 'source_avatars.dart';

const _accent = Color(0xFF60E5D9);
const _sheetBackground = Color(0xFF101D1E);

Future<void> showStoryTimeline(BuildContext context, NewsArticle article) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: _sheetBackground,
      showDragHandle: true,
      builder: (_) => _StoryTimeline(article: article),
    );

class _StoryTimeline extends StatefulWidget {
  final NewsArticle article;
  const _StoryTimeline({required this.article});
  @override
  State<_StoryTimeline> createState() => _StoryTimelineState();
}

class _StoryTimelineState extends State<_StoryTimeline> {
  final _repository = NewsRepository();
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
          for (final article in _items)
            _TimelineEntry(
              article: article,
              current: article.id == widget.article.id,
              last: article.id == _items.last.id && _cursor == null,
            ),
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

class _TimelineEntry extends StatelessWidget {
  final NewsArticle article;
  final bool current;

  /// The oldest entry loaded, with nothing older to come — so the rail stops
  /// here rather than trailing off into empty space.
  final bool last;

  const _TimelineEntry({
    required this.article,
    required this.current,
    required this.last,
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
              Icon(
                article.storyKind == 'incident'
                    ? Icons.radio_button_checked
                    : Icons.circle_outlined,
                size: 18,
                color: _accent,
              ),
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
            padding: const EdgeInsets.only(bottom: 22),
            child: InkWell(
              // Opening the event names its publishers rather than picking one
              // for the reader: on a widely covered development, which outlet
              // reported it is part of the story.
              onTap: () => showEventSources(context, article),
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
                    style: const TextStyle(
                      color: _accent,
                      fontSize: 11,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    article.title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14.5,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 9),
                  if (article.sources.isNotEmpty)
                    SourceAvatars(sources: article.sources)
                  else
                    Text(
                      article.source,
                      style: const TextStyle(
                        color: Colors.white60,
                        fontSize: 11,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

/// The publishers that reported one event, each a way into their own report.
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
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              article.title,
              style: GoogleFonts.lora(
                color: Colors.white,
                fontSize: 16.5,
                height: 1.3,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              sources.length == 1
                  ? 'Reported by 1 source'
                  : 'Reported by ${sources.length} sources',
              style: const TextStyle(color: Colors.white60, fontSize: 12),
            ),
          ),
          const SizedBox(height: 10),
          for (final source in sources)
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              leading: SourceAvatars(
                sources: [source],
                size: 30,
                maxShown: 1,
                // The name is right beside it; "1 source" would only repeat it.
                showCount: false,
              ),
              horizontalTitleGap: 12,
              title: Text(
                source.name.isEmpty ? (source.host ?? 'Unknown') : source.name,
                style: const TextStyle(color: Colors.white, fontSize: 14.5),
              ),
              subtitle: source.host == null
                  ? null
                  : Text(
                      source.host!,
                      style: const TextStyle(
                        color: Colors.white54,
                        fontSize: 11.5,
                      ),
                    ),
              trailing: const Icon(
                Icons.open_in_new,
                color: _accent,
                size: 18,
              ),
              onTap: () => openArticleUrl(
                sheetContext,
                url: source.url,
                source: source.name,
                colors: AppColorScheme.dark,
              ),
            ),
        ],
      ),
    ),
  );
}

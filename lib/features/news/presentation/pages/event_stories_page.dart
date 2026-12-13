import '../../../../core/widgets/app_back_button.dart';
import 'package:flutter/material.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/widgets/civic_widgets.dart';
import '../../../../core/widgets/swipe_hint.dart';
import '../../data/repositories/news_repository.dart';
import '../../domain/entities/news_article.dart';
import '../photo_prefetch.dart';
import '../widgets/sourced_article_view.dart';

/// An event's stories, read the way the feed is read: one to a screen, up for
/// the next, with the feed's first-visit swipe hint.
///
/// Opened on a story tapped in a short list ([articles], as the key stories),
/// which is then all there is; or, with none given, on the event's whole
/// chronology, newest first, whose earlier pages are fetched as the reader
/// nears the end of what has loaded.
class EventStoriesPage extends StatefulWidget {
  final String incidentId;

  /// The stories to read, in order. Empty reads the incident's chronology.
  final List<NewsArticle> articles;

  /// Which of [articles] the reader opened.
  final int initialIndex;

  /// Supplied only by tests; the page otherwise talks to the live feed.
  final NewsRepository? repository;

  const EventStoriesPage({
    super.key,
    required this.incidentId,
    this.articles = const [],
    this.initialIndex = 0,
    this.repository,
  });

  @override
  State<EventStoriesPage> createState() => _EventStoriesPageState();
}

class _EventStoriesPageState extends State<EventStoriesPage> {
  late final NewsRepository _repository = widget.repository ?? NewsRepository();
  late final PageController _pager = PageController(
    initialPage: widget.initialIndex,
  );
  late final List<NewsArticle> _items = [...widget.articles];

  /// A chronology has more to fetch; a given list has not.
  late final bool _chronology = widget.articles.isEmpty;
  String? _cursor;
  bool _loading = false, _failed = false, _more = true;

  /// How near the end of what has loaded the next page is asked for.
  static const _ahead = 3;

  @override
  void initState() {
    super.initState();
    if (_chronology) {
      _load();
    } else {
      _prefetchAround(widget.initialIndex);
    }
  }

  @override
  void dispose() {
    _pager.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (_loading || !_more) return;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final page = await _repository.getTimeline(
        widget.incidentId,
        before: _cursor,
      );
      if (!mounted) return;
      setState(() {
        _items.addAll(page.items);
        _cursor = page.nextCursor;
        _more = page.nextCursor != null;
        _loading = false;
      });
      _prefetchAround(_pager.hasClients ? _pager.page?.round() ?? 0 : 0);
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _failed = true;
        });
      }
    }
  }

  void _prefetchAround(int index) => prefetchPhotos([
    for (final i in [index + 1, index + 2, index + 3, index - 1])
      if (i >= 0 && i < _items.length) ...[
        _items[i].thumbnailUrl,
        _items[i].imageUrl,
      ],
  ]);

  void _onPage(int index) {
    _prefetchAround(index);
    if (_chronology && index >= _items.length - _ahead) _load();
  }

  @override
  Widget build(BuildContext context) {
    final colors = civicColors(context);
    return Scaffold(
      backgroundColor: colors.page,
      body: Stack(
        children: [
          if (_items.isEmpty)
            Center(
              child: _failed
                  ? TextButton(
                      onPressed: _load,
                      child: Text(tr('Could not load the stories. Try again')),
                    )
                  : _loading
                  ? const CircularProgressIndicator()
                  : Text(
                      tr('No stories yet'),
                      style: TextStyle(color: colors.inkSoft),
                    ),
            )
          else
            PageView.builder(
              controller: _pager,
              scrollDirection: Axis.vertical,
              itemCount: _items.length,
              onPageChanged: _onPage,
              itemBuilder: (context, index) => SourcedArticleView(
                key: ValueKey(_items[index].id),
                event: _items[index],
                colors: colors,
              ),
            ),
          // First visit only, as in the feed: the stories are a swipe apart.
          if (_items.length > 1)
            Positioned(
              right: 4,
              top: 0,
              bottom: 0,
              child: Center(
                child: SwipeHint(
                  id: 'swipe_event_stories',
                  color: colors.accent,
                  direction: SwipeHintDirection.up,
                  dismissOn: _pager,
                ),
              ),
            ),
          Positioned(
            top: MediaQuery.paddingOf(context).top + 4,
            left: 6,
            child: AppBackButton(onPhoto: true),
          ),
        ],
      ),
    );
  }
}

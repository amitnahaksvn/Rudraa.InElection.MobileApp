import 'package:flutter/material.dart';

import '../../../../core/widgets/civic_widgets.dart';
import '../../data/repositories/news_repository.dart';
import '../../domain/entities/news_article.dart';
import '../photo_prefetch.dart';
import '../widgets/sourced_article_view.dart';
import '../../../../core/localization/app_localizations.dart';

/// The reader's saved (or liked) stories, read in the app one after another.
///
/// Opened from a row of the list, on that story; swiping up and down moves
/// through the rest in the order the list shows them, the same gesture the
/// feed uses. A saved story used to open the publisher's web page instead,
/// which left the app's own telling of it — the summary, the other outlets,
/// the timeline — a list row away.
class SavedStoryPagerPage extends StatefulWidget {
  /// The list, in the order it is shown.
  final List<NewsArticle> articles;

  /// Which of them the reader opened.
  final int initialIndex;

  /// Supplied only by tests; the page otherwise talks to the live feed.
  final NewsRepository? repository;

  const SavedStoryPagerPage({
    super.key,
    required this.articles,
    required this.initialIndex,
    this.repository,
  });

  @override
  State<SavedStoryPagerPage> createState() => _SavedStoryPagerPageState();
}

class _SavedStoryPagerPageState extends State<SavedStoryPagerPage> {
  late final PageController _pager = PageController(
    initialPage: widget.initialIndex,
  );
  late final NewsRepository _repository =
      widget.repository ?? NewsRepository();

  /// The full stories fetched so far, by id.
  ///
  /// A saved row is a snapshot — headline, summary, photo — taken when it was
  /// saved. Where the feed still holds the story, the full one carries its
  /// tags, its other outlets and its timeline, so each page swaps up to it
  /// once it arrives. A story that has aged out of the feed keeps the snapshot.
  final Map<String, NewsArticle> _full = {};
  final Set<String> _requested = {};

  void _fetch(NewsArticle snapshot) {
    if (!_requested.add(snapshot.id)) return;
    _repository
        .getArticle(snapshot.id)
        .then((article) {
          if (mounted) setState(() => _full[snapshot.id] = article);
        })
        .catchError((Object _) {});
  }

  @override
  void initState() {
    super.initState();
    _prefetchAround(widget.initialIndex);
  }

  /// Starts the photos of the stories just after (and before) [index]
  /// downloading while the reader is still on this one.
  void _prefetchAround(int index) => prefetchPhotos([
    for (final i in [index + 1, index + 2, index + 3, index - 1])
      if (i >= 0 && i < widget.articles.length) ...[
        widget.articles[i].thumbnailUrl,
        widget.articles[i].imageUrl,
      ],
  ]);

  @override
  void dispose() {
    _pager.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = civicColors(context);
    return Scaffold(
      backgroundColor: colors.page,
      body: Stack(
        children: [
          PageView.builder(
            controller: _pager,
            scrollDirection: Axis.vertical,
            itemCount: widget.articles.length,
            onPageChanged: _prefetchAround,
            itemBuilder: (context, index) {
              final snapshot = widget.articles[index];
              _fetch(snapshot);
              final article = _full[snapshot.id];
              return SourcedArticleView(
                // A new key once the full story arrives, so the view starts
                // over on it — on its first outlet, with its sources.
                key: ValueKey('${snapshot.id}-${article != null}'),
                event: article ?? snapshot,
                colors: colors,
              );
            },
          ),
          Positioned(
            top: MediaQuery.paddingOf(context).top + 4,
            left: 6,
            child: IconButton(
              tooltip: tr('Back'),
              onPressed: () => Navigator.of(context).maybePop(),
              style: IconButton.styleFrom(
                backgroundColor: Colors.black45,
                foregroundColor: Colors.white,
              ),
              icon: const Icon(Icons.arrow_back_ios_new, size: 17),
            ),
          ),
        ],
      ),
    );
  }
}

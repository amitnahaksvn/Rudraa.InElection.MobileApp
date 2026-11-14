import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../../../../core/widgets/civic_widgets.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../domain/entities/news_article.dart';
import 'article_page.dart';
import '../../../../core/utils/keyboard.dart';

/// Search across the stories currently loaded in the feed, matching on headline
/// and summary.
///
/// Filtering happens on what the app already holds rather than by querying the
/// news service: the feed is cursor-paginated with no search endpoint, so there's
/// nothing to ask. That's an honest limit and the screen says so — it searches the
/// loaded feed, not the whole archive.
class NewsSearchPage extends StatefulWidget {
  final List<NewsArticle> articles;
  final AppColorScheme colors;

  const NewsSearchPage({
    super.key,
    required this.articles,
    required this.colors,
  });

  @override
  State<NewsSearchPage> createState() => _NewsSearchPageState();
}

class _NewsSearchPageState extends State<NewsSearchPage> {
  final TextEditingController _controller = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  List<NewsArticle> get _results {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return const [];
    return widget.articles
        .where((a) =>
            a.title.toLowerCase().contains(q) ||
            a.summary.toLowerCase().contains(q))
        .toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final colors = civicColors(context);
    final results = _results;
    final hasQuery = _query.trim().isNotEmpty;

    return Scaffold(
      backgroundColor: colors.page,
      appBar: AppBar(
        backgroundColor: colors.page,
        surfaceTintColor: colors.bg,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 18),
          color: colors.ink,
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        titleSpacing: 0,
        title: TextField(
          onTapOutside: dismissKeyboard,
          controller: _controller,
          autofocus: true,
          textInputAction: TextInputAction.search,
          style: AppTypography.body(colors.ink, size: 15.5),
          cursorColor: colors.accent,
          onChanged: (v) => setState(() => _query = v),
          decoration: InputDecoration(
            border: InputBorder.none,
            hintText: 'Search headlines and summaries',
            hintStyle: AppTypography.body(colors.inkFaint, size: 15.5),
          ),
        ),
        actions: [
          if (hasQuery)
            IconButton(
              icon: const Icon(Icons.close, size: 19),
              color: colors.inkFaint,
              onPressed: () {
                _controller.clear();
                setState(() => _query = '');
              },
            ),
        ],
      ),
      body: !hasQuery
          ? _Hint(
              colors: colors,
              text: 'Searching the ${widget.articles.length} stories loaded in '
                  'your feed. Scroll the feed further to widen the search.',
            )
          : results.isEmpty
              ? _Hint(
                  colors: colors,
                  text: 'No stories in your loaded feed match “${_query.trim()}”.',
                )
              : ListView.separated(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  itemCount: results.length,
                  separatorBuilder: (_, _) =>
                      Divider(height: 1, thickness: 1, color: colors.border),
                  itemBuilder: (context, i) =>
                      _ResultRow(article: results[i], colors: colors),
                ),
    );
  }
}

class _ResultRow extends StatelessWidget {
  final NewsArticle article;
  final AppColorScheme colors;

  const _ResultRow({required this.article, required this.colors});

  @override
  Widget build(BuildContext context) {
    final a = article;
    final hasImage = a.imageUrl != null && a.imageUrl!.trim().isNotEmpty;
    final time = newsTimeAgo(a.displayTime);
    final meta = [a.source, if (time.isNotEmpty) time].join(' · ');

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      // The story in the app, not the publisher's web page. A result row shows
      // this app's headline and summary, so that is what the tap has to open;
      // the publisher is one tap further on, from the story itself.
      onTap: () => Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (_) => ArticlePage(article: a))),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                width: 76,
                height: 58,
                child: hasImage
                    ? CachedNetworkImage(
                        imageUrl: a.cardImageUrl!,
                        fit: BoxFit.cover,
                        memCacheWidth: 240,
                        placeholder: (_, _) => Container(color: colors.surface2),
                        errorWidget: (_, _, _) =>
                            Container(color: colors.surface2),
                      )
                    : Container(
                        color: colors.surface2,
                        child: Icon(Icons.article_outlined,
                            size: 18, color: colors.inkFaint),
                      ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    a.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.bodyMed(colors.ink, size: 14)
                        .copyWith(height: 1.3),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    meta,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.mono(colors.inkFaint, size: 10),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Hint extends StatelessWidget {
  final AppColorScheme colors;
  final String text;

  const _Hint({required this.colors, required this.text});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: AppTypography.body(colors.inkFaint, size: 13.5)
              .copyWith(height: 1.5),
        ),
      ),
    );
  }
}

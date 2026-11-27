import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../../../../core/widgets/civic_widgets.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../data/repositories/news_repository.dart';
import '../../domain/entities/news_article.dart';
import 'article_page.dart';
import '../../../../core/utils/keyboard.dart';

/// Search across the whole news archive, matching headlines, tags, people,
/// organisations and summaries.
///
/// The server ranks matches (in Postgres, so a search never scans the feed
/// store). While a request is in flight - and if it fails - the stories already
/// loaded in the feed are filtered locally, so the screen answers as the reader
/// types. Server requests wait for a short pause in typing.
class NewsSearchPage extends StatefulWidget {
  final List<NewsArticle> articles;
  final AppColorScheme colors;
  final NewsRepository? repository;

  /// How long typing must pause before the server is asked.
  static const debounce = Duration(milliseconds: 400);

  const NewsSearchPage({
    super.key,
    required this.articles,
    required this.colors,
    this.repository,
  });

  @override
  State<NewsSearchPage> createState() => _NewsSearchPageState();
}

class _NewsSearchPageState extends State<NewsSearchPage> {
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scroll = ScrollController();
  late final NewsRepository _repository = widget.repository ?? NewsRepository();
  String _query = '';
  Timer? _debounce;

  /// Server results for [_serverQuery]; null until they arrive.
  List<NewsArticle>? _server;
  String? _serverQuery;
  String? _nextCursor;
  bool _loading = false;
  bool _loadingMore = false;
  bool _failed = false;

  /// Bumped per search, so a slow answer to an older query is dropped.
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_maybeLoadMore);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    _scroll.dispose();
    super.dispose();
  }

  List<NewsArticle> get _localResults {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return const [];
    return widget.articles
        .where(
          (a) =>
              a.title.toLowerCase().contains(q) ||
              a.summary.toLowerCase().contains(q),
        )
        .toList(growable: false);
  }

  void _onChanged(String value) {
    setState(() => _query = value);
    _debounce?.cancel();
    final q = value.trim();
    if (q.length < 2) {
      _generation++;
      setState(() {
        _server = null;
        _serverQuery = null;
        _nextCursor = null;
        _loading = false;
        _failed = false;
      });
      return;
    }
    _debounce = Timer(NewsSearchPage.debounce, () => _search(value));
  }

  Future<void> _search(String value) async {
    final generation = ++_generation;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final page = await _repository.search(value);
      if (!mounted || generation != _generation) return;
      setState(() {
        _server = page.items;
        _serverQuery = value;
        _nextCursor = page.nextCursor;
        _loading = false;
      });
      if (_scroll.hasClients) _scroll.jumpTo(0);
    } catch (_) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _server = null;
        _serverQuery = null;
        _loading = false;
        _failed = true;
      });
    }
  }

  void _maybeLoadMore() {
    if (!_scroll.hasClients || _loadingMore || _loading) return;
    if (_nextCursor == null || _serverQuery == null) return;
    if (_scroll.position.extentAfter > 600) return;
    _loadMore();
  }

  Future<void> _loadMore() async {
    final generation = _generation;
    final query = _serverQuery!;
    setState(() => _loadingMore = true);
    try {
      final page = await _repository.search(query, before: _nextCursor);
      if (!mounted || generation != _generation) return;
      final seen = {for (final a in _server!) a.id};
      setState(() {
        _server = [..._server!, ...page.items.where((a) => seen.add(a.id))];
        _nextCursor = page.nextCursor;
        _loadingMore = false;
      });
    } catch (_) {
      if (!mounted || generation != _generation) return;
      // Stop paging; what is shown stays.
      setState(() {
        _nextCursor = null;
        _loadingMore = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = civicColors(context);
    final hasQuery = _query.trim().isNotEmpty;
    // The server's answer once it has one for what is typed now; until then
    // (and if it failed) the loaded feed's matches.
    final showingServer = _server != null && _serverQuery == _query;
    final results = showingServer ? _server! : _localResults;
    final waiting = !showingServer && !_failed && _query.trim().length >= 2;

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
          onChanged: _onChanged,
          onSubmitted: (v) {
            _debounce?.cancel();
            if (v.trim().length >= 2) _search(v);
          },
          decoration: InputDecoration(
            border: InputBorder.none,
            hintText: tr('Search news, people, places'),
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
                _onChanged('');
              },
            ),
        ],
        bottom: _loading
            ? PreferredSize(
                preferredSize: const Size.fromHeight(2),
                child: LinearProgressIndicator(
                  minHeight: 2,
                  color: colors.accent,
                  backgroundColor: Colors.transparent,
                ),
              )
            : null,
      ),
      body: !hasQuery
          ? _Hint(
              colors: colors,
              text: tr(
                'Search every story by headline, person, party or place.',
              ),
            )
          : results.isEmpty
          ? (waiting || _loading
                ? const SizedBox.shrink()
                : _Hint(
                    colors: colors,
                    text: _failed
                        ? tr(
                            'Search is unavailable right now. Check your connection and try again.',
                          )
                        : '${tr('No stories match')} “${_query.trim()}”.',
                  ))
          : ListView.separated(
              controller: _scroll,
              padding: const EdgeInsets.symmetric(vertical: 6),
              itemCount:
                  results.length + (showingServer && _loadingMore ? 1 : 0),
              separatorBuilder: (_, _) =>
                  Divider(height: 1, thickness: 1, color: colors.border),
              itemBuilder: (context, i) => i >= results.length
                  ? const Padding(
                      padding: EdgeInsets.all(16),
                      child: Center(
                        child: SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      ),
                    )
                  : _ResultRow(article: results[i], colors: colors),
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
                        placeholder: (_, _) =>
                            Container(color: colors.surface2),
                        errorWidget: (_, _, _) =>
                            Container(color: colors.surface2),
                      )
                    : Container(
                        color: colors.surface2,
                        child: Icon(
                          Icons.article_outlined,
                          size: 18,
                          color: colors.inkFaint,
                        ),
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
                    style: AppTypography.bodyMed(
                      colors.ink,
                      size: 14,
                    ).copyWith(height: 1.3),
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
          style: AppTypography.body(
            colors.inkFaint,
            size: 13.5,
          ).copyWith(height: 1.5),
        ),
      ),
    );
  }
}

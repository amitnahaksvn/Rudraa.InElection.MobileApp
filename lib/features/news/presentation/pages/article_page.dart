import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_typography.dart';
import '../../../reels/presentation/bloc/reel_bloc.dart';
import '../../../reels/presentation/bloc/reel_state.dart';
import '../../data/repositories/news_repository.dart';
import '../../domain/entities/news_article.dart';
import '../article_actions.dart';
import '../widgets/immersive_article_view.dart';
import '../../../../core/widgets/civic_widgets.dart';

/// One story on its own route, presented exactly as it is in the feed.
///
/// Reached two ways, both of which name a specific article rather than a
/// position in the feed: a search result, and a shared link opened on a device
/// with the app installed. Presenting it the same way as the feed matters — a
/// reader who taps a search result is asking for the story, and handing them
/// the publisher's web page instead skips over the app's own account of it.
class ArticlePage extends StatefulWidget {
  /// The article, when the caller already has it — a search result does.
  final NewsArticle? article;

  /// The article to fetch, when only its id is known — a shared link is.
  final String? articleId;

  const ArticlePage({super.key, required NewsArticle this.article})
    : articleId = null;

  const ArticlePage.fromLink({super.key, required String this.articleId})
    : article = null;

  @override
  State<ArticlePage> createState() => _ArticlePageState();
}

class _ArticlePageState extends State<ArticlePage> {
  late Future<NewsArticle> _article;

  @override
  void initState() {
    super.initState();
    _article = _load();
  }

  Future<NewsArticle> _load() async => widget.article != null
      ? widget.article!
      : NewsRepository().getArticle(widget.articleId!);

  @override
  Widget build(BuildContext context) {
    final colors = civicColors(context);
    return Scaffold(
      backgroundColor: colors.bg,
      body: FutureBuilder<NewsArticle>(
        future: _article,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: ImmersiveArticleView.accent,
              ),
            );
          }
          if (!snapshot.hasData) {
            return _Unavailable(
              onRetry: () => setState(() {
                _article = _load();
              }),
            );
          }
          final article = snapshot.data!;
          return BlocBuilder<ReelBloc, ReelState>(
            builder: (context, state) => Stack(
              children: [
                Positioned.fill(
                  child: ImmersiveArticleView(
                    article: article,
                    colors: colors,
                    isLiked: state.isLiked(article.id),
                    isSaved: state.isSaved(article.id),
                    onLike: () =>
                        interactWithArticle(context, article, save: false),
                    onSave: () =>
                        interactWithArticle(context, article, save: true),
                    // One story, not a place in the feed: nothing to page to,
                    // and no feed progress to report.
                    inFeed: false,
                    onNext: null,
                    hasNext: false,
                  ),
                ),
                Positioned(
                  top: MediaQuery.paddingOf(context).top + 4,
                  left: 6,
                  child: const _BackButton(),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// On a scrim, because it sits over the article's photograph.
class _BackButton extends StatelessWidget {
  const _BackButton();

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'Back',
    onPressed: () => Navigator.of(context).maybePop(),
    style: IconButton.styleFrom(
      backgroundColor: Colors.black45,
      foregroundColor: Colors.white,
    ),
    icon: const Icon(Icons.arrow_back_ios_new, size: 17),
  );
}

/// A shared link can name a story that has since been withdrawn, or arrive
/// while the device is offline. Either way the reader gets a way out and a way
/// to try again rather than a blank screen.
class _Unavailable extends StatelessWidget {
  final VoidCallback onRetry;

  const _Unavailable({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final colors = civicColors(context);
    return SafeArea(
      child: Stack(
        children: [
          const Positioned(top: 4, left: 6, child: _BackButton()),
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 34),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.link_off,
                    size: 34,
                    color: colors.inkFaint.withValues(alpha: 0.8),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    "This story isn't available",
                    textAlign: TextAlign.center,
                    style: AppTypography.bodyMed(colors.inkSoft, size: 15),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'It may have been withdrawn, or your connection dropped.',
                    textAlign: TextAlign.center,
                    style: AppTypography.body(colors.inkFaint, size: 13),
                  ),
                  const SizedBox(height: 18),
                  FilledButton(
                    onPressed: onRetry,
                    child: const Text('Try again'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

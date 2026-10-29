import 'package:flutter/material.dart';

import '../../domain/entities/news_article.dart';
import '../widgets/sourced_article_view.dart';
import '../../../../core/widgets/civic_widgets.dart';
import '../../../../core/localization/app_localizations.dart';

/// One story on its own route, presented exactly as it is in the feed.
///
/// Reached from a search result and from a development in a story's
/// timeline, both of which hand over the article itself. Presenting it the
/// same way as the feed matters — a reader who taps a search result is asking
/// for the story, and handing them the publisher's web page instead skips over
/// the app's own account of it. A shared link or a tapped alert does not come
/// here: its story is put first in the feed (see DeepLinkListener).
class ArticlePage extends StatelessWidget {
  final NewsArticle article;

  /// The outlet's report to open on, when the reader picked one of several.
  final NewsArticle? report;

  const ArticlePage({super.key, required this.article, this.report});

  @override
  Widget build(BuildContext context) {
    final colors = civicColors(context);
    return Scaffold(
      backgroundColor: colors.page,
      body: Stack(
        children: [
          // Where several outlets covered it, their marks run along the
          // bottom and each opens that outlet's report in place.
          Positioned.fill(
            child: SourcedArticleView(
              event: article,
              report: report,
              colors: colors,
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
  }
}

/// On a scrim, because it sits over the article's photograph.
class _BackButton extends StatelessWidget {
  const _BackButton();

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tr('Back'),
    onPressed: () => Navigator.of(context).maybePop(),
    style: IconButton.styleFrom(
      backgroundColor: Colors.black45,
      foregroundColor: Colors.white,
    ),
    icon: const Icon(Icons.arrow_back_ios_new, size: 17),
  );
}

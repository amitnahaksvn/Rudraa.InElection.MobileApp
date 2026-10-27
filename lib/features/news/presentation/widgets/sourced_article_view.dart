import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../reels/presentation/bloc/reel_bloc.dart';
import '../../../reels/presentation/bloc/reel_state.dart';
import '../../domain/entities/news_article.dart';
import '../article_actions.dart';
import 'immersive_article_view.dart';

/// One development, told as the event it is.
///
/// The headline, the summary and "Why it matters" are the event's own, as on
/// the summary's story page: an outlet's report no longer has words of its
/// own to swap in, and the outlets themselves are not listed on the story.
class SourcedArticleView extends StatefulWidget {
  /// The development, which fixes the outlets and its place in a story.
  final NewsArticle event;

  /// The report the reader opened from, shown in place of [event] where it is
  /// given.
  final NewsArticle? report;

  final AppColorScheme colors;

  /// What sits below the story — the chronology's rail, on a story's route.
  final Widget? footer;

  const SourcedArticleView({
    super.key,
    required this.event,
    required this.colors,
    this.report,
    this.footer,
  });

  @override
  State<SourcedArticleView> createState() => _SourcedArticleViewState();
}

class _SourcedArticleViewState extends State<SourcedArticleView> {
  NewsArticle get _shown => widget.report ?? widget.event;

  @override
  Widget build(BuildContext context) {
    final article = _shown;
    return BlocBuilder<ReelBloc, ReelState>(
      builder: (context, state) => ImmersiveArticleView(
        article: article,
        colors: widget.colors,
        isLiked: state.isLiked(article.id),
        isSaved: state.isSaved(article.id),
        isDisliked: state.isDisliked(article.id),
        likeCount: state.likeCount(article.id),
        dislikeCount: state.dislikeCount(article.id),
        onLike: () => interactWithArticle(context, article, save: false),
        onDislike: () =>
            interactWithArticle(context, article, save: false, dislike: true),
        onSave: () => interactWithArticle(context, article, save: true),
        // One story, not a place in the feed: nothing to page up to and no
        // feed progress to report.
        inFeed: false,
        onNext: null,
        hasNext: false,
        footer: widget.footer,
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/civic_widgets.dart';
import '../../../reels/presentation/bloc/reel_bloc.dart';
import '../../../reels/presentation/bloc/reel_state.dart';
import '../../domain/entities/news_article.dart';
import '../article_actions.dart';
import '../pages/article_web_page.dart';
import 'immersive_article_view.dart';
import 'source_avatars.dart';
import '../../../../core/localization/app_localizations.dart';

/// One development, told as the event it is, with every outlet that covered it
/// along the bottom as a row of square marks.
///
/// The headline, the summary and "Why it matters" are the event's own, as on
/// the summary's story page: an outlet's report no longer has words of its
/// own to swap in. A tap on a mark opens that outlet's page in the app's
/// reader, as it does there, and the event stays where it was.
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

  List<NewsArticleSource> get _sources => widget.event.sources;

  /// Opens [source]'s own page in the app's reader, over the story.
  void _openSource(NewsArticleSource source) => openArticleUrl(
    context,
    url: source.url,
    source: source.name.isEmpty ? (source.host ?? '') : source.name,
    colors: widget.colors,
  );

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
        sourcesBar: _sources.length > 1
            ? SourceSwitcher(sources: _sources, onSelect: _openSource)
            : null,
        footer: widget.footer,
      ),
    );
  }
}

/// Every outlet that reported a development, as a row of small square marks.
///
/// The one being read is ringed; the one being fetched carries a spinner, so
/// the reader can see which of their taps is being answered.
class SourceSwitcher extends StatelessWidget {
  final List<NewsArticleSource> sources;
  final String? selectedId;
  final String? loadingId;
  final ValueChanged<NewsArticleSource> onSelect;

  const SourceSwitcher({
    super.key,
    required this.sources,
    required this.onSelect,
    this.selectedId,
    this.loadingId,
  });

  static const Key key_ = ValueKey('sourceSwitcher');
  static const double markSize = 34;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final accent = dark
        ? ImmersiveArticleView.accent
        : civicColors(context).accent;
    return Padding(
      key: key_,
      padding: const EdgeInsets.only(top: 6, bottom: 6),
      child: Row(
        children: [
          Text(
            tr('Sources'),
            style: TextStyle(
              color: civicColors(context).inkSoft,
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: SizedBox(
              height: markSize + 8,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                physics: const ClampingScrollPhysics(),
                itemCount: sources.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, i) {
                  final source = sources[i];
                  final selected = source.id == selectedId;
                  final loading = source.id == loadingId;
                  final name = source.name.isEmpty
                      ? (source.host ?? tr('Source'))
                      : source.name;
                  return Tooltip(
                    message: name,
                    child: Semantics(
                      button: true,
                      selected: selected,
                      label: trf('Read {source}', {'source': name}),
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => onSelect(source),
                        child: Container(
                          padding: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: selected ? accent : Colors.transparent,
                              width: 2,
                            ),
                          ),
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              Opacity(
                                opacity: selected || loading ? 1 : 0.7,
                                child: SourceMark(
                                  source: source,
                                  size: markSize,
                                ),
                              ),
                              if (loading)
                                SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 1.8,
                                    color: accent,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

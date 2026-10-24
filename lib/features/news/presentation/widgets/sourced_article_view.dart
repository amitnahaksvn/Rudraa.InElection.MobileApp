import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/civic_widgets.dart';
import '../../../reels/presentation/bloc/reel_bloc.dart';
import '../../../reels/presentation/bloc/reel_state.dart';
import '../../data/repositories/news_repository.dart';
import '../../domain/entities/news_article.dart';
import '../article_actions.dart';
import 'immersive_article_view.dart';
import 'source_avatars.dart';
import '../../../../core/localization/app_localizations.dart';

/// One development, read in whichever outlet's words the reader picks.
///
/// Opens straight onto the first outlet's report — there is no panel to pass
/// through first — and lays every outlet that covered the development along the
/// bottom as a row of square marks. A tap on a mark swaps the story in place
/// for that outlet's report, as the app holds it: the reader never leaves the
/// app for a publisher's site to compare two accounts of one event.
class SourcedArticleView extends StatefulWidget {
  /// The development, which fixes the outlets and its place in a story.
  final NewsArticle event;

  /// The outlet's report to open on, when the reader already chose one.
  final NewsArticle? report;

  final AppColorScheme colors;

  /// Supplied only by tests; the view otherwise talks to the live feed.
  final NewsRepository? repository;

  /// What sits below the story — the chronology's rail, on a story's route.
  final Widget? footer;

  const SourcedArticleView({
    super.key,
    required this.event,
    required this.colors,
    this.report,
    this.repository,
    this.footer,
  });

  @override
  State<SourcedArticleView> createState() => _SourcedArticleViewState();
}

class _SourcedArticleViewState extends State<SourcedArticleView> {
  late final NewsRepository _repository = widget.repository ?? NewsRepository();

  /// Reports already fetched, so flicking between two outlets is instant.
  final Map<String, NewsArticle> _reports = {};

  late NewsArticle _shown;
  String? _selectedId;

  /// Which source's mark shows a spinner. Never set for a quiet prefetch —
  /// only [_inFlightId] tracks that — so a quiet fetch can't surface a
  /// spinner it was never meant to show on some later, unrelated rebuild.
  String? _loadingId;

  /// Which source's report is currently being fetched, quiet or not: the
  /// race guard a later tap or a stale fetch's callback checks itself against.
  String? _inFlightId;

  List<NewsArticleSource> get _sources => widget.event.sources;

  @override
  void initState() {
    super.initState();
    final event = widget.event;
    _reports[event.id] = event;
    final report = widget.report;
    if (report != null) {
      _reports[report.id] = report;
      _shown = report;
      _selectedId = report.id;
    } else if (_sources.isNotEmpty) {
      // The first outlet's report. Until it arrives the promoted report —
      // the same development — holds the screen rather than a spinner.
      _shown = event;
      _selectedId = event.id;
      final first = _sources.first;
      if (first.id != event.id && first.id.isNotEmpty) {
        _select(first, quiet: true);
      }
    } else {
      _shown = event;
      _selectedId = event.id;
    }
  }

  Future<void> _select(NewsArticleSource source, {bool quiet = false}) async {
    if (source.id.isEmpty) return;
    final cached = _reports[source.id];
    if (cached != null) {
      setState(() {
        _loadingId = null;
        _selectedId = source.id;
        _shown = cached;
      });
      return;
    }
    if (_inFlightId == source.id) return;
    _inFlightId = source.id;
    if (!quiet) setState(() => _loadingId = source.id);
    try {
      final report = await _repository.getArticle(source.id);
      _reports[source.id] = report;
      // A later tap wins: a slow fetch for an outlet the reader has since
      // moved on from must not pull the story back to it.
      if (!mounted || _inFlightId != source.id) return;
      setState(() {
        _loadingId = null;
        _selectedId = source.id;
        _shown = report;
      });
    } catch (_) {
      if (!mounted || _inFlightId != source.id) return;
      setState(() => _loadingId = null);
      if (quiet) return;
      final name = source.name.isEmpty ? tr('This source') : source.name;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("$name's report couldn't be opened.")),
      );
    }
  }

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
            ? SourceSwitcher(
                sources: _sources,
                selectedId: _selectedId,
                loadingId: _loadingId,
                onSelect: _select,
              )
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

import 'event_insight_sheet.dart';
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show FontFeature, ImageFilter, Shader;

import 'package:flutter/material.dart';
import 'package:in_election/core/theme/script_fonts.dart';

import '../../../ads/presentation/story_ad_badge.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/full_screen_image_viewer.dart';
import '../../../../core/widgets/loading_photo.dart';
import '../../../comments/data/comment_live_counts.dart';
import '../../../comments/data/comment_repository.dart';
import '../../../comments/presentation/comment_gate.dart';
import '../../../comments/presentation/comments_sheet.dart';
import '../../domain/entities/news_article.dart';
import '../article_actions.dart';
import '../pages/article_web_page.dart';
import '../../../../core/widgets/heartbeat.dart';
import '../../../pulse/data/pulse_event.dart';
import '../../../pulse/data/pulse_index.dart';
import '../../../pulse/presentation/pulse_event_pages.dart';
import '../../data/around_you.dart';
import 'around_you_widgets.dart';
import 'story_mark.dart';
import 'story_so_far_card.dart';
import 'story_timeline_sheet.dart';
import '../../../../core/localization/app_localizations.dart';

/// One photo-led, vertically paged article — the whole of it.
///
/// The story arrives already sized for this screen: ingestion holds headlines
/// to about twelve words and summaries to seventy, so everything the
/// app has to say about an article fits under its photograph. There is no
/// expanded reading route, and the text is not a teaser for one — tapping it
/// goes where a reader who has finished the summary wants to go, which is the
/// publisher's own report.
class ImmersiveArticleView extends StatelessWidget {
  final NewsArticle article;
  final AppColorScheme colors;
  final bool isLiked;
  final bool isSaved;
  final VoidCallback onLike;
  final VoidCallback onSave;

  /// The dislike button is drawn only where there is somewhere to send it.
  final bool isDisliked;
  final VoidCallback? onDislike;

  /// Public totals beside the buttons; null or zero shows the bare icon.
  final int? likeCount;
  final int? dislikeCount;
  final VoidCallback? onNext;
  final bool loadingMore;
  final bool hasNext;

  /// Whether this view is a page of the feed, and so should report the feed's
  /// progress at the bottom. False for a single story opened from a search
  /// result or a shared link, where "you're up to date" would be nonsense.
  final bool inFeed;

  /// What sits below the story, in place of the way into the chronology.
  ///
  /// Supplied by the chronology's own reading route, which replaces that link
  /// with a rail through the incident: from inside a story, "Story so far"
  /// would point at the screen the reader has just come from.
  final Widget? footer;

  /// A small ad, drawn only on a story with neither "Why it matters" nor
  /// "Story so far" in that place.
  final Widget? adBadge;

  /// Pictures from the story's other developments. Given, even if empty, a
  /// story with a chronology and no Pulse event offers it as a card with these
  /// on it; without, as the one-line row.
  final List<String>? storyPhotos;

  /// Whether this is a page of the feed's Good News tab, where a story carries
  /// only the good-news badge, whatever else it is.
  final bool goodNewsTab;

  /// Whether this is a page of the feed's Around You tab, where the photograph
  /// names the state in the place of the story's badge. The panel's colour for
  /// a critical, trending or good-news story stays.
  final bool aroundYou;

  /// Whether the tag chips are drawn above the headline. Off: the row took
  /// about 40pt the story needs, and on a small phone it was the difference
  /// between a summary shown whole and one with its last line cut.
  final bool showTags;

  /// Share of the screen the photograph takes, leaving the rest to the story.
  static const double photoHeightFraction = 0.40;

  /// Headlines run to about twelve words, which fits two lines at this size on
  /// a phone. [_FittedText] steps down from here for the ones that don't.
  static const double headlineMaxSize = 18;

  /// Below this height (an iPhone SE, the 375×667 window an iPad gives this
  /// iPhone app, a 360pt-wide Android phone) the story is set closer: tighter
  /// spacing and [compactHeadlineMaxSize], so a 70-word summary and its
  /// points fit under a photograph that keeps its share.
  static const double compactBelow = 700;

  /// The headline's largest size on a screen shorter than [compactBelow].
  static const double compactHeadlineMaxSize = 16;

  /// Below this height the story is set closer still: the shortest phones,
  /// a 360pt Android with a row of buttons under it among them, where a
  /// 70-word summary otherwise kept only one of its points.
  static const double tightBelow = 640;

  /// The headline's largest size on a screen shorter than [tightBelow].
  static const double tightHeadlineMaxSize = 15;

  /// How many tags to name. Enough to place a story; past three they stop
  /// being a label and start being a wall of chips over the photograph.
  static const int maxTags = 3;

  const ImmersiveArticleView({
    super.key,
    required this.article,
    required this.colors,
    required this.isLiked,
    required this.isSaved,
    required this.onLike,
    required this.onSave,
    this.isDisliked = false,
    this.onDislike,
    this.likeCount,
    this.dislikeCount,
    this.onNext,
    this.loadingMore = false,
    this.hasNext = true,
    this.inFeed = true,
    this.footer,
    this.adBadge,
    this.storyPhotos,
    this.showTags = false,
    this.goodNewsTab = false,
    this.aroundYou = false,
  });

  static const accent = AppColors.accentDark;

  /// Marks the panel the story is told in, so a test can check the share of
  /// the screen it and the photograph above it are each given.
  static const Key storyPanelKey = ValueKey('articleStoryPanel');

  /// Marks the trending mark, shown on a story the pipeline lists as trending.
  static const Key trendingBadgeKey = ValueKey('articleTrendingBadge');

  /// The critical-news badge on the photograph, for tests to find.
  static const Key criticalBadgeKey = ValueKey('articleCriticalBadge');

  /// The red wash over a critical story's photograph, for tests to find.

  /// The star inside the critical badge, for tests to find.
  static const Key criticalIconKey = ValueKey('articleCriticalIcon');

  /// The good-news badge on the photograph, for tests to find.
  static const Key goodNewsBadgeKey = ValueKey('articleGoodNewsBadge');

  /// Marks the "Why it matters" box, shown after the summary.
  static const Key whyItMattersKey = ValueKey('articleWhyItMatters');

  /// Whether a story shows the comment button. Off for now; the tests of the
  /// button and its layout turn it on.
  static bool showCommentButton = false;

  /// The comment button's circle, for tests to find.
  static const Key commentButtonKey = ValueKey('articleCommentButton');

  @override
  Widget build(BuildContext context) {
    if (article.incidentId != null) PulseIndex.instance.ensureLoaded();
    // Rebuilds when the list of Pulse events arrives, to offer the link.
    return ListenableBuilder(
      listenable: PulseIndex.instance,
      builder: _buildCard,
    );
  }

  /// The height the headline, attribution, summary and points take at their
  /// reading sizes: what the story's area has beyond that is empty.
  double _storyHeight(
    BuildContext context, {
    required double width,
    required String summary,
    required double headlineSize,
    required double underHeadline,
    required double underSource,
    required double gap,
    required bool commentWithSummary,
  }) {
    final base = DefaultTextStyle.of(context).style;
    double lines(String text, TextStyle style, int max) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: base.merge(style)),
        maxLines: max,
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
      )..layout(maxWidth: width);
      final height = painter.height;
      painter.dispose();
      return height;
    }

    var height =
        lines(article.title, _headlineStyle(headlineSize), 2) +
        underHeadline +
        lines(article.source, GoogleFonts.inter(fontSize: 11.5), 1);
    if (summary.isNotEmpty ||
        article.whyItMatters.isNotEmpty ||
        commentWithSummary) {
      height +=
          underSource +
          _SummaryAndWhy.naturalHeight(
            context,
            summary: summary,
            points: article.whyItMatters,
            width: width,
            gap: gap,
            trailing: commentWithSummary,
            ownRowHeight: article.whyItMatters.isNotEmpty
                ? _CommentAction.boxHeight
                : _CommentAction.boxButton,
          );
    }
    return height;
  }

  Widget _buildCard(BuildContext context, Widget? _) {
    final a = article;
    final pulse = PulseIndex.instance.forIncident(a.incidentId);
    final dark = colors.bg == AppColorScheme.dark.bg;
    // In the Good News tab the story is good news and nothing else. Elsewhere
    // it carries its most urgent mark, and takes the good-news green when it
    // is good news as well: critical, trending, or both.
    final goodTab = goodNewsTab && a.isGoodNews;
    final mark = goodTab ? StoryMark.goodNews : storyMark(a);
    final green = a.isGoodNews && mark != null;
    // The panel's own colour, see-through so the skyline shows under the
    // story; light enough in either theme to keep the faintest text at AA.
    final panel = dark ? const Color(0xB3012A40) : const Color(0xCCFFFFFF);
    final markColor = green
        ? (dark ? StoryMark.lightGreen : StoryMark.green)
        : switch (mark) {
            StoryMark.critical => dark ? StoryMark.lightRed : StoryMark.red,
            StoryMark.goodNews => dark ? StoryMark.lightGreen : StoryMark.green,
            StoryMark.trending =>
              dark ? StoryMark.lightOrange : StoryMark.orange,
            null => null,
          };
    // The panel steps the type down until the whole summary fits.
    final summary = articleDisplaySummary(a);
    final safeTop = MediaQuery.paddingOf(context).top;
    final tags = a.tags
        .map((tag) => tag.trim())
        .where((tag) => tag.isNotEmpty)
        .take(maxTags)
        .toList();

    void openSource() =>
        openArticleUrl(context, url: a.url, source: a.source, colors: colors);

    return LayoutBuilder(
      builder: (context, constraints) {
        final photoHeight = constraints.maxHeight * photoHeightFraction;
        // A short screen sets the story closer, so the room the spacing
        // takes goes to the summary and its points instead.
        final compact = constraints.maxHeight < compactBelow;
        final tight = constraints.maxHeight < tightBelow;
        // Where the comment button goes: on the "Story so far" row when the
        // story has one, and otherwise under the summary — beside "Why it
        // matters" when there is one, on a row of its own at the right when
        // there is not.
        final hasId = showCommentButton && a.id.isNotEmpty;
        // With a Pulse link the row is two tiles with no room for the button, so
        // it sits under the summary instead.
        final commentInStatusRow =
            hasId && footer == null && a.hasTimeline && pulse == null;
        final commentWithSummary = hasId && !commentInStatusRow;
        // A space as set on a regular, a compact and a tight screen.
        double space(double regular, double closer, double closest) =>
            tight ? closest : (compact ? closer : regular);
        return Stack(
          fit: StackFit.expand,
          children: [
            // Nothing under the story: the page's artwork shows through, in
            // either theme.
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: photoHeight,
              // Nothing to fetch: an article that arrived without a usable
              // image URL gets the plain panel rather than an empty frame
              // around a request that cannot succeed. The feed
              // filters these out, so this is the standalone-story case.
              child: a.hasFetchableImage
                  ? _ArticlePhoto(
                      url: a.preferredImageUrl!,
                      previewUrl: a.thumbnailUrl,
                      topInset: safeTop,
                      // The photograph is its own control now: the expand
                      // button that used to sit over the top-right corner
                      // covered part of the picture to say what tapping the
                      // picture already does.
                      onTap: () => showFullScreenImage(
                        context,
                        a.imageUrl!,
                        previewUrl: a.thumbnailUrl,
                        caption: a.title,
                      ),
                    )
                  : _NoPhoto(light: !dark),
            ),
            // Like, save and share, on the photograph rather than in the
            // panel. They used to take a third of the panel's first row, which
            // is the row the tags need; over the picture they cost the story
            // nothing, and they land under the reader's thumb either way.
            //
            // The story's badges sit on the photograph's lower left, level with
            // them: critical, good news and trending are the first things that
            // say what kind of story this is, before the reader has read a word
            // of it. When the actions leave them no room beside them (big totals
            // on a narrow phone), they step up above them.
            Positioned(
              top: photoHeight - 52 - _PhotoControls.liftedRoom,
              left: 12,
              right: 10,
              height: 44 + _PhotoControls.liftedRoom,
              child: CustomMultiChildLayout(
                delegate: _PhotoControls(),
                children: [
                  LayoutId(
                    id: _PhotoControls.actions,
                    // Five buttons with big totals are wider than a small phone;
                    // the pill shrinks to fit rather than run off the edge.
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      // A photograph can be any colour, so the pill brings its own
                      // contrast rather than trusting the one underneath: dark
                      // enough that white icons read on a white shirt or a bright
                      // sky, frosted so the photograph still shows through, with a
                      // fine light edge and a soft shadow to lift it off the image.
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(999),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x66000000),
                              blurRadius: 12,
                              offset: Offset(0, 3),
                            ),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: BackdropFilter(
                            filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: const Color(0xB30A141C),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: const Color(0x33FFFFFF),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _Action(
                                    icon: isLiked
                                        ? Icons.thumb_up
                                        : Icons.thumb_up_outlined,
                                    label: isLiked ? tr('Unlike') : tr('Like'),
                                    active: isLiked,
                                    count: likeCount,
                                    onTap: onLike,
                                  ),
                                  if (onDislike != null)
                                    _Action(
                                      icon: isDisliked
                                          ? Icons.thumb_down
                                          : Icons.thumb_down_outlined,
                                      label: isDisliked
                                          ? tr('Remove dislike')
                                          : tr('Dislike'),
                                      active: isDisliked,
                                      count: dislikeCount,
                                      onTap: onDislike!,
                                    ),
                                  _Action(
                                    icon: isSaved
                                        ? Icons.bookmark
                                        : Icons.bookmark_border,
                                    label: isSaved ? tr('Unsave') : tr('Save'),
                                    active: isSaved,
                                    onTap: onSave,
                                  ),
                                  Builder(
                                    builder: (buttonContext) => _Action(
                                      icon: Icons.ios_share,
                                      label: tr('Share'),
                                      onTap: () =>
                                          shareArticle(buttonContext, a),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (aroundYou ||
                      a.impact.isCritical ||
                      a.isGoodNews ||
                      a.isTrending ||
                      (showWhoAndWhy && a.insight != null))
                    LayoutId(
                      id: _PhotoControls.badges,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: 6,
                        children: [
                          // One badge, the story's most urgent mark. In the Good
                          // News tab that is good news alone. Elsewhere a
                          // critical story is a top story whether or not it
                          // is trending too, a trending one is trending, and
                          // either takes the good-news green when it is good
                          // news as well.
                          // Around You names the place instead, level with the
                          // action pill.
                          if (aroundYou)
                            AroundYouChip(
                              state: a.state ?? AroundYou.state.value,
                              district: a.district,
                            )
                          else if (goodTab)
                            const _GoodNewsBadge(
                              key: ImmersiveArticleView.goodNewsBadgeKey,
                            )
                          else if (a.impact.isCritical)
                            _CriticalBadge(
                              key: ImmersiveArticleView.criticalBadgeKey,
                              green: a.isGoodNews,
                            )
                          else if (a.isTrending)
                            _TrendingBadge(
                              key: ImmersiveArticleView.trendingBadgeKey,
                              green: a.isGoodNews,
                            )
                          else if (a.isGoodNews)
                            const _GoodNewsBadge(
                              key: ImmersiveArticleView.goodNewsBadgeKey,
                            ),
                          if (a.insight case final insight? when showWhoAndWhy)
                            EventInsightBadge(insight: insight, title: a.title),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            Positioned(
              key: storyPanelKey,
              top: photoHeight,
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                padding: EdgeInsets.fromLTRB(
                  20,
                  space(16, 10, 6),
                  20,
                  space(10, 6, 4),
                ),
                decoration: BoxDecoration(
                  color: markColor == null ? panel : null,
                  // A marked story's colour glows down from the panel's top
                  // edge and fades out before the headline's second line.
                  gradient: markColor == null
                      ? null
                      : LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          stops: const [0, 0.42],
                          colors: [
                            Color.alphaBlend(
                              markColor.withValues(
                                alpha: mark == StoryMark.critical
                                    ? (dark ? 0.26 : 0.09)
                                    : (dark ? 0.2 : 0.08),
                              ),
                              panel,
                            ),
                            panel,
                          ],
                        ),
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(26),
                  ),
                  // A critical, good-news or trending story carries its colour along the
                  // panel's edge too, so the kind of story still shows where the
                  // photograph is busy enough to lose a badge in.
                  border: Border(
                    top: switch (mark) {
                      StoryMark.critical => BorderSide(
                        color: green
                            ? (dark ? StoryMark.lightGreen : StoryMark.green)
                            : (dark ? StoryMark.lightRed : StoryMark.red),
                        width: 3,
                      ),
                      StoryMark.goodNews => BorderSide(
                        color: dark ? StoryMark.lightGreen : StoryMark.green,
                        width: 2,
                      ),
                      StoryMark.trending => BorderSide(
                        color: green
                            ? (dark ? StoryMark.lightGreen : StoryMark.green)
                            : (dark ? StoryMark.lightOrange : StoryMark.orange),
                        width: 2,
                      ),
                      null => BorderSide(
                        color: dark
                            ? Colors.white.withValues(alpha: 0.15)
                            : colors.border,
                      ),
                    },
                  ),
                ),
                // Nothing here scrolls vertically. An inner scroll view
                // competed with the pager for the same drag, so a story long
                // enough to overflow was also a story you could not swipe
                // past; and whatever it pushed below the fold — the way into
                // the chronology, usually — was invisible until you found the
                // drag. The panel is a fixed height, the summary takes what is
                // left after everything else has its room, and the chronology
                // link is laid out before the summary gets a say.
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // What the story is about, from the tags the ingestion
                    // service assigns. They replace a category chip and an
                    // Incident/Event label that named distinctions internal to
                    // the pipeline rather than anything a reader asked about.
                    //
                    // The full width of the panel, because three tags is a
                    // normal tag set and sharing the row with the action
                    // buttons left barely enough for two.
                    if (showTags) ...[
                      _TagStrip(
                        tags: tags,
                        dense: tight,
                        colors: colors,
                        // So `bsp` can render as `BSP` where the story itself
                        // writes it that way.
                        prose: '${a.title} ${a.summary}',
                      ),
                      SizedBox(height: space(10, 6, 4)),
                    ],
                    // The headline, the attribution and the summary are one
                    // tap target: all three go to the publisher, so a gap
                    // between them that swallowed taps would be a bug.
                    // A story that leaves the room gets the small ad too, above
                    // "Why it matters" or else at the foot: measured first, so
                    // the ad never costs a word. It may sit inside the tap
                    // target, as the ad's own view takes its taps first.
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, area) {
                          final rowFollows = pulse != null || a.hasTimeline;
                          final adAboveWhy =
                              summary.isNotEmpty && a.whyItMatters.isNotEmpty;
                          final badgeRoom =
                              AdMobStoryBadge.room +
                              (rowFollows && !adAboveWhy ? 8 : 0);
                          final showBadge =
                              adBadge != null &&
                              footer == null &&
                              area.maxHeight -
                                      _storyHeight(
                                        context,
                                        width: area.maxWidth,
                                        summary: summary,
                                        headlineSize: tight
                                            ? tightHeadlineMaxSize
                                            : compact
                                            ? compactHeadlineMaxSize
                                            : headlineMaxSize,
                                        underHeadline: space(8, 4, 2),
                                        underSource: space(10, 6, 4),
                                        gap: space(14, 8, 4),
                                        commentWithSummary: commentWithSummary,
                                      ) >=
                                  badgeRoom;
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(
                                child: InkWell(
                                  onTap: openSource,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      _FittedText(
                                        a.title,
                                        maxSize: tight
                                            ? tightHeadlineMaxSize
                                            : compact
                                            ? compactHeadlineMaxSize
                                            : headlineMaxSize,
                                        minSize: 13,
                                        // Two lines, never three: a headline is the one
                                        // thing on the page that has to be taken in at a
                                        // glance.
                                        maxLines: 2,
                                        styleFor: (size) =>
                                            _headlineStyle(size).copyWith(
                                              color: dark
                                                  ? Colors.white
                                                  : colors.ink,
                                            ),
                                      ),
                                      SizedBox(height: space(8, 4, 2)),
                                      Text(
                                        [a.source, newsTimeAgo(a.displayTime)]
                                            .where((s) => s.isNotEmpty)
                                            .join(' · '),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: GoogleFonts.inter(
                                          color: dark
                                              ? Colors.white70
                                              : colors.inkSoft,
                                          fontSize: 11.5,
                                        ),
                                      ),
                                      if (summary.isNotEmpty ||
                                          a.whyItMatters.isNotEmpty ||
                                          commentWithSummary) ...[
                                        SizedBox(height: space(10, 6, 4)),
                                        Expanded(
                                          child: _SummaryAndWhy(
                                            summary: summary,
                                            points: a.whyItMatters,
                                            aboveWhy: showBadge && adAboveWhy
                                                ? adBadge
                                                : null,
                                            gap: space(14, 8, 4),
                                            dark: dark,
                                            colors: colors,
                                            trailing: commentWithSummary
                                                ? _CommentAction(
                                                    articleId: a.id,
                                                    style:
                                                        a
                                                            .whyItMatters
                                                            .isNotEmpty
                                                        ? _CommentStyle.box
                                                        : _CommentStyle.row,
                                                  )
                                                : null,
                                            ownRowHeight:
                                                a.whyItMatters.isNotEmpty
                                                ? _CommentAction.boxHeight
                                                : _CommentAction.boxButton,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                              if (showBadge && !adAboveWhy)
                                Padding(
                                  padding: EdgeInsets.only(
                                    bottom: rowFollows ? 8 : 0,
                                  ),
                                  child: adBadge,
                                ),
                            ],
                          );
                        },
                      ),
                    ),
                    // Room between the last line of "Why it matters" and the
                    // rule under it, which the points used to run up against.
                    if (footer != null || a.hasTimeline || pulse != null)
                      SizedBox(height: space(12, 8, 4)),
                    if (footer != null) ...[
                      Divider(
                        color: dark ? Colors.white24 : colors.border,
                        height: 1,
                      ),
                      footer!,
                    ] else if (pulse != null) ...[
                      Divider(
                        color: dark ? Colors.white24 : colors.border,
                        height: 1,
                      ),
                      _StoryPulseRow(
                        article: a,
                        event: pulse,
                        dark: dark,
                        // By day a marked story's rows take its colour,
                        // as its panel does.
                        accent: dark
                            ? ImmersiveArticleView.accent
                            : markColor ?? colors.accent,
                        compact: tight,
                      ),
                    ] else if (a.hasTimeline) ...[
                      Divider(
                        color: dark ? Colors.white24 : colors.border,
                        height: 1,
                      ),
                      if (storyPhotos case final photos?)
                        StorySoFarCard(
                          article: a,
                          photos: photos,
                          dark: dark,
                          accent: dark
                              ? ImmersiveArticleView.accent
                              : markColor ?? colors.accent,
                          compact: tight,
                          trailing: commentInStatusRow
                              ? _CommentAction(
                                  articleId: a.id,
                                  style: _CommentStyle.inline,
                                )
                              : null,
                        )
                      else
                        _StoryStatusRow(
                          article: a,
                          verticalPadding: space(9, 6, 4),
                          dark: dark,
                          accent: dark
                              ? ImmersiveArticleView.accent
                              : markColor ?? colors.accent,
                          // Set a little below the row's centre line, as far as
                          // the screen has room: on a short one it would hang
                          // under the bottom menu.
                          trailing: commentInStatusRow
                              ? Transform.translate(
                                  offset: Offset(0, space(10, 4, 2)),
                                  child: _CommentAction(
                                    articleId: a.id,
                                    style: _CommentStyle.inline,
                                  ),
                                )
                              : null,
                        ),
                    ],
                    // Once the next story is loaded the swipe needs no caption.
                    // Keep the row only when it reports progress, the end of
                    // the feed, or offers the tap that loads more.
                    if (inFeed && (loadingMore || onNext == null || !hasNext))
                      Center(
                        child: TextButton(
                          onPressed: onNext,
                          style: TextButton.styleFrom(
                            foregroundColor: colors.inkSoft,
                            disabledForegroundColor: colors.inkSoft,
                            padding: const EdgeInsets.symmetric(vertical: 4),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                onNext == null
                                    ? Icons.check
                                    : Icons.keyboard_arrow_up,
                                size: 20,
                              ),
                              Text(
                                loadingMore
                                    ? tr('Loading more stories…')
                                    : onNext == null
                                    ? tr('You’re up to date')
                                    : tr('Load more stories'),
                                style: const TextStyle(fontSize: 11),
                              ),
                            ],
                          ),
                        ),
                      ),
                    // Clears the home indicator, which swallows a tap that
                    // lands on it. The bottom menu is the app shell's, below
                    // this view, and has already taken that inset where it
                    // shows; inside a story's card the enclosing route has
                    // taken it off, and the card's own margin stands in for it.
                    SizedBox(
                      height:
                          MediaQuery.paddingOf(context).bottom +
                          space(10, 6, 4),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// The way into the story's chronology.
///
/// Only offered for a story with more than two linked events: with one or two,
/// the "chronology" is the article already on screen, told again.
///
/// One line, and a plain row rather than a [ListTile]. This has to stay on
/// screen whenever it is present, so it cannot afford a minimum height it does
/// not control or a second line for the incident's name — which is the heading
/// of the sheet this opens anyway, a tap away.
class _StoryStatusRow extends StatelessWidget {
  final NewsArticle article;
  final double verticalPadding;
  final bool dark;
  final Color accent;

  /// Sits at the end of the row, outside the tap that opens the chronology.
  final Widget? trailing;

  /// The height of the row's icon and text, before its padding.
  static const double _textRowHeight = 19;
  const _StoryStatusRow({
    required this.article,
    required this.dark,
    required this.accent,
    this.verticalPadding = 9,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) => Row(
    children: [
      // The whole stretch up to the trailing button opens the chronology, and
      // the arrow follows the words rather than sitting at the far edge.
      Expanded(
        child: InkWell(
          onTap: () => showStoryTimeline(context, article),
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: verticalPadding),
            child: Row(
              children: [
                Icon(Icons.timeline, color: accent, size: 19),
                const SizedBox(width: 10),
                Flexible(
                  // The words are never cut: when the button and large text leave less
                  // room than the line needs, the line is set a little smaller instead.
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      trf('Story so far · {n} developments', {
                        'n': '${article.eventCount}',
                      }),
                      maxLines: 1,
                      style: TextStyle(
                        color: accent,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 2),
                Icon(Icons.chevron_right, color: accent, size: 18),
              ],
            ),
          ),
        ),
      ),
      if (trailing != null) ...[
        const SizedBox(width: 8),
        // The button is taller than the row's text, and the row keeps the height
        // it always had: the button is centred on it and extends a little past
        // it, into the margin below, rather than making the row — and so the
        // story — taller.
        SizedBox(
          width: _CommentAction.boxWidth,
          height: _textRowHeight + 2 * verticalPadding,
          child: OverflowBox(
            maxHeight: double.infinity,
            alignment: Alignment.centerRight,
            child: trailing!,
          ),
        ),
      ],
    ],
  );
}

/// The row under a story that belongs to a Pulse event: "Story so far" and
/// "Part of Pulse" as two matching tiles, the second the way into the event.
///
/// "Story so far" is left out when the story has too few developments for a
/// chronology, which leaves the Pulse tile alone on the row.
class _StoryPulseRow extends StatelessWidget {
  final NewsArticle article;
  final PulseEvent event;
  final bool dark;
  final Color accent;
  final bool compact;
  const _StoryPulseRow({
    required this.article,
    required this.event,
    required this.dark,
    required this.accent,
    this.compact = false,
  });

  Widget _tile({
    required Widget icon,
    required String label,
    required String value,
    required VoidCallback onTap,
    bool oneLine = false,
  }) {
    final ink = dark ? Colors.white : const Color(0xFF0B2A3A);
    final valueText = Text(
      value,
      maxLines: oneLine ? 1 : 2,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        color: ink,
        fontSize: 12.5,
        height: 1.2,
        fontWeight: FontWeight.w700,
      ),
    );
    return Material(
      // Paler by day, on the light panel.
      color: accent.withValues(alpha: dark ? 0.16 : 0.08),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: accent.withValues(alpha: dark ? 0.6 : 0.35)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.fromLTRB(8, compact ? 6 : 9, 6, compact ? 6 : 9),
          child: Row(
            children: [
              Container(
                width: compact ? 28 : 30,
                height: compact ? 28 : 30,
                decoration: BoxDecoration(
                  color: accent,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Center(child: icon),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: accent,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.7,
                      ),
                    ),
                    // A short count shrinks to fit rather than breaking
                    // between the number and its word.
                    if (oneLine)
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerStart,
                        child: valueText,
                      )
                    else
                      valueText,
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (article.hasTimeline) ...[
            Expanded(
              child: _tile(
                oneLine: true,
                icon: Icon(
                  Icons.timeline,
                  size: compact ? 16 : 18,
                  color: dark ? const Color(0xFF04212C) : Colors.white,
                ),
                label: tr('STORY SO FAR'),
                value: trf('{n} developments', {'n': '${article.eventCount}'}),
                onTap: () => showStoryTimeline(context, article),
              ),
            ),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: _tile(
              icon: Heartbeat(
                still: true,
                strokeWidth: 2.2,
                color: dark ? const Color(0xFF04212C) : Colors.white,
                size: compact ? 18 : 20,
              ),
              label: tr('nav.pulse').toUpperCase(),
              value: event.name,
              onTap: () => openPulseEvent(context, event),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Lays out the photograph's controls: the action pill at the bottom right
/// and, for a trending story, the trending badge at the left — level with the
/// pill when there is room beside it, otherwise just above it.
///
/// The area is only as tall as both stacked; taps on its empty parts fall
/// through to the photograph, which opens full screen.
class _PhotoControls extends MultiChildLayoutDelegate {
  _PhotoControls();

  static const String actions = 'actions';
  static const String badges = 'badges';

  /// Room above the actions for the badge when it has to step up.
  static const double liftedRoom = 44;
  static const double _gap = 8;

  @override
  void performLayout(Size size) {
    final pill = layoutChild(actions, BoxConstraints.loose(size));
    final pillTop = size.height - pill.height;
    positionChild(actions, Offset(size.width - pill.width, pillTop));
    if (!hasChild(badges)) return;
    final badge = layoutChild(badges, BoxConstraints.loose(size));
    final besideRoom = size.width - pill.width - _gap;
    positionChild(
      badges,
      badge.width <= besideRoom
          ? Offset(0, pillTop + (pill.height - badge.height) / 2)
          : Offset(0, pillTop - _gap - badge.height),
    );
  }

  @override
  bool shouldRelayout(_PhotoControls oldDelegate) => false;
}

/// The critical mark on the photograph: the loudest thing on the page. A
/// red pill with a live dot that keeps pulsing while the story is on screen,
/// because critical is the band alerts go out for at once and it is rare.
/// With animations turned off the dot simply stays lit.
class _CriticalBadge extends StatefulWidget {
  /// In the good-news green, for a critical story that is also good news.
  final bool green;

  const _CriticalBadge({super.key, this.green = false});

  @override
  State<_CriticalBadge> createState() => _CriticalBadgeState();
}

class _CriticalBadgeState extends State<_CriticalBadge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _pulse
        ..stop()
        ..value = 1;
    } else if (!_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final glow = widget.green
        ? const Color(0xFF37B24D)
        : const Color(0xFFF03E3E);
    return Semantics(
      label: tr('Top Story'),
      excludeSemantics: true,
      // The halo swells and settles; the icon and text stay still.
      child: AnimatedBuilder(
        animation: _pulse,
        builder: (context, child) => DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: widget.green
                  ? const [StoryMark.goodFrom, StoryMark.goodTo]
                  : const [StoryMark.criticalFrom, StoryMark.criticalTo],
            ),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
            boxShadow: [
              BoxShadow(
                // Kept small: a wide red halo bled across the photograph.
                color: glow.withValues(alpha: 0.2 + 0.25 * _pulse.value),
                blurRadius: 6 + 6 * _pulse.value,
              ),
            ],
          ),
          child: child,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 6, 12, 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 7,
            children: [
              // A star, never the trend line: with the line, a trending top
              // story's red pill read as the orange Trending pill beside it.
              const Icon(
                Icons.star_rounded,
                key: ImmersiveArticleView.criticalIconKey,
                size: 16,
                color: Colors.white,
              ),
              Text(
                tr('Top Story'),
                style: GoogleFonts.inter(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The good-news mark on the photograph: a fresh green-to-teal pill with a
/// sun and a soft glow. Good news is common (about a quarter of the feed), so
/// it is bright and friendly without competing with critical. A faint sheen
/// crosses it every few seconds, a quieter motion than critical's pulse.
class _GoodNewsBadge extends StatefulWidget {
  const _GoodNewsBadge({super.key});

  @override
  State<_GoodNewsBadge> createState() => _GoodNewsBadgeState();
}

class _GoodNewsBadgeState extends State<_GoodNewsBadge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _sheen = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 4200),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _sheen
        ..stop()
        ..value = 0;
    } else if (!_sheen.isAnimating) {
      _sheen.repeat();
    }
  }

  @override
  void dispose() {
    _sheen.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        colors: [StoryMark.goodFrom, StoryMark.goodTo],
      ),
      borderRadius: BorderRadius.circular(999),
      border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
      boxShadow: const [BoxShadow(color: Color(0x6612B886), blurRadius: 10)],
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(9, 6, 12, 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 5,
              children: [
                const Icon(
                  Icons.wb_sunny_rounded,
                  size: 15,
                  color: Colors.white,
                ),
                Text(
                  tr('Good news'),
                  style: GoogleFonts.inter(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          // The sheen rests for the first half of each cycle, then a pale
          // band slides across left to right.
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _sheen,
                builder: (context, _) {
                  final t = const Interval(
                    0.55,
                    1,
                    curve: Curves.easeInOut,
                  ).transform(_sheen.value);
                  return Align(
                    alignment: Alignment(-2 + 4 * t, 0),
                    child: FractionallySizedBox(
                      widthFactor: 0.45,
                      heightFactor: 1,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              Colors.white.withValues(alpha: 0),
                              Colors.white.withValues(alpha: 0.4),
                              Colors.white.withValues(alpha: 0),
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
    ),
  );
}

/// The trending mark on the photograph, set as the good-news mark is: a
/// filled gradient pill (the trend line's own orange into red) with a soft
/// glow and a pale edge, the same size and type. The line and its word are
/// white on it; the line still traces itself, as it did.
class _TrendingBadge extends StatelessWidget {
  /// In the good-news green, for a trending story that is good news too.
  final bool green;

  const _TrendingBadge({super.key, this.green = false});

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        colors: green
            ? const [StoryMark.goodFrom, StoryMark.goodTo]
            : const [StoryMark.trendingFrom, StoryMark.trendingTo],
      ),
      borderRadius: BorderRadius.circular(999),
      border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
      boxShadow: [
        BoxShadow(
          color: green ? const Color(0x6637B24D) : const Color(0x66E8590C),
          blurRadius: 10,
        ),
      ],
    ),
    child: const Padding(
      padding: EdgeInsets.fromLTRB(9, 6, 12, 6),
      child: _TrendingMark(dark: true, onFill: true),
    ),
  );
}

/// The trending line and its word, in the orange-to-red the trending pill
/// used.
///
/// The line traces itself upward, holds drawn for a beat, and traces again for
/// as long as the story is on screen; only that story animates, since the feed
/// builds a page as it comes into view. With animations turned off it is
/// simply drawn.
///
/// The text takes the deep red on the light panel, where the orange falls
/// short of 4.5:1 against white, and a lighter orange on the dark panel, where
/// the red does.
class _TrendingMark extends StatefulWidget {
  final bool dark;

  /// Drawn on a filled pill: the line and the word in white, at the size of
  /// the good-news pill's leaf and type, since the orange and red they are
  /// otherwise drawn in would be lost on it.
  final bool onFill;
  const _TrendingMark({required this.dark, this.onFill = false});

  static const orange = Color(0xFFE8590C);
  static const red = Color(0xFFC92A2A);
  static const lightOrange = Color(0xFFFF922B);
  static const lightRed = Color(0xFFFF6B6B);

  /// One trace and the hold after it, repeated.
  static const trace = Duration(milliseconds: 2200);

  @override
  State<_TrendingMark> createState() => _TrendingMarkState();
}

class _TrendingMarkState extends State<_TrendingMark>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: _TrendingMark.trace,
  );
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Followed whenever the setting changes, not just on the first build.
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller
        ..stop()
        ..value = 1;
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = widget.dark;
    final onFill = widget.onFill;
    final colors = onFill
        ? const [Colors.white, Color(0xFFFFE8D9)]
        : dark
        ? const [_TrendingMark.lightOrange, _TrendingMark.lightRed]
        : const [_TrendingMark.orange, _TrendingMark.red];
    return Semantics(
      label: tr('Trending'),
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          RepaintBoundary(
            child: CustomPaint(
              size: Size.square(onFill ? 15 : 20),
              painter: _TrendLinePainter(
                progress: CurvedAnimation(
                  parent: _controller,
                  // Draw for most of the pass, then hold the finished line a
                  // beat before the next one starts.
                  curve: const Interval(0, 0.6, curve: Curves.easeInOut),
                ),
                colors: colors,
              ),
            ),
          ),
          SizedBox(width: onFill ? 5 : 6),
          Text(
            tr('Trending'),
            style: GoogleFonts.inter(
              color: onFill
                  ? Colors.white
                  : dark
                  ? _TrendingMark.lightOrange
                  : _TrendingMark.red,
              fontSize: onFill ? 12 : 12.5,
              fontWeight: FontWeight.w700,
              letterSpacing: onFill ? 0 : 0.2,
            ),
          ),
        ],
      ),
    );
  }
}

/// The trending-up line, drawn as far as [progress] has got, with a glowing
/// point leading it and the arrowhead arriving at the end.
///
/// Drawn rather than taken from [Icons.trending_up_rounded]: a glyph from the
/// icon font can only appear whole, not trace itself. A faint copy of the full
/// line sits underneath so the mark reads as itself at any point in the trace.
class _TrendLinePainter extends CustomPainter {
  final Animation<double> progress;
  final List<Color> colors;
  _TrendLinePainter({required this.progress, required this.colors})
    : super(repaint: progress);

  // The Material trending-up line, on its 24-unit grid.
  static const _points = [
    Offset(3, 17),
    Offset(9, 11),
    Offset(13, 15),
    Offset(21, 7),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24, size.height / 24);
    final line = Path()..moveTo(_points.first.dx, _points.first.dy);
    for (final p in _points.skip(1)) {
      line.lineTo(p.dx, p.dy);
    }
    final arrow = Path()
      ..moveTo(15, 7)
      ..lineTo(21, 7)
      ..lineTo(21, 13);
    final shader = LinearGradient(
      begin: Alignment.bottomLeft,
      end: Alignment.topRight,
      colors: colors,
    ).createShader(const Rect.fromLTWH(0, 0, 24, 24));
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..shader = shader;

    // The faint whole, so the mark is legible mid-trace.
    final ghost = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = colors.first.withValues(alpha: 0.22);
    canvas
      ..drawPath(line, ghost)
      ..drawPath(arrow, ghost);

    final t = progress.value.clamp(0.0, 1.0);
    final metric = line.computeMetrics().first;
    final head = metric.length * t;
    canvas.drawPath(metric.extractPath(0, head), stroke);

    if (t >= 1) {
      canvas.drawPath(arrow, stroke);
      return;
    }
    // The point travelling along the trend, and the arrowhead growing in as it
    // nears the top.
    final tip = metric.getTangentForOffset(head)?.position;
    if (tip != null && t > 0) {
      canvas
        ..drawCircle(
          tip,
          3.2,
          Paint()
            ..color = colors.first.withValues(alpha: 0.35)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
        )
        ..drawCircle(tip, 1.7, Paint()..color = colors.last);
    }
    final arrowIn = ((t - 0.8) / 0.2).clamp(0.0, 1.0);
    if (arrowIn > 0) {
      final a = arrow.computeMetrics().first;
      final half = a.length / 2;
      canvas.drawPath(
        a.extractPath(half - half * arrowIn, half + half * arrowIn),
        stroke,
      );
    }
  }

  @override
  bool shouldRepaint(_TrendLinePainter old) =>
      old.progress != progress || old.colors != colors;
}

/// Text at the largest size that still fits, instead of one fixed size that
/// clips.
///
/// Headlines run from a few words to a dozen, so a single size either shrinks
/// the short ones needlessly or ellipsises the long ones. Step down from
/// [maxSize] and keep the first size that fits [maxLines] at the width actually
/// available.
class _FittedText extends StatelessWidget {
  final String text;
  final double maxSize;
  final double minSize;
  final int maxLines;
  final TextStyle Function(double size) styleFor;

  const _FittedText(
    this.text, {
    required this.maxSize,
    required this.minSize,
    required this.maxLines,
    required this.styleFor,
  });

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final scaler = MediaQuery.textScalerOf(context);
      final direction = Directionality.of(context);
      var size = minSize;
      for (var candidate = maxSize; candidate >= minSize; candidate -= 0.5) {
        size = candidate;
        final painter = TextPainter(
          text: TextSpan(text: text, style: styleFor(candidate)),
          maxLines: maxLines,
          textScaler: scaler,
          textDirection: direction,
        )..layout(maxWidth: constraints.maxWidth);
        final fits = !painter.didExceedMaxLines;
        painter.dispose();
        if (fits) break;
      }
      return Text(
        text,
        maxLines: maxLines,
        overflow: TextOverflow.ellipsis,
        style: styleFor(size),
      );
    },
  );
}

/// Lora, sized to the headline's own length.
///
/// The leading and tracking here were set for a display-sized headline. At the
/// 13–18pt this actually renders at they crowded it: 1.18 left a two-line
/// headline's descenders nearly touching the ascenders below, and -2% tracking
/// on a serif closed up the letterfit. Tight tracking is a convention for very
/// large sans display type and works against a serif at subhead size, so it is
/// now only a hair of optical correction. Lora's own metrics do the rest.
TextStyle _headlineStyle(double size) => GoogleFonts.lora(
  color: Colors.white,
  fontSize: size,
  fontWeight: FontWeight.w600,
  height: 1.3,
  letterSpacing: -0.005 * size,
);

/// Public Sans, sized to the summary's own length.
TextStyle _summaryStyle(double size) => GoogleFonts.inter(
  color: const Color(0xFFE0EBF0),
  fontSize: size,
  height: 1.45,
);

/// The story's tags, always on one line.
///
/// Wrapping them read as a ragged stack rather than a label, and each extra run
/// took a line off the story below. A tag set wider than the space beside the
/// action buttons scrolls sideways instead — which is a gesture the pager does
/// not use, so it costs the swipe nothing.
class _TagStrip extends StatelessWidget {
  final List<String> tags;

  /// Prose from the same article, so a tag can take its acronym casing from
  /// the story rather than from a list of party names — see [articleTagLabel].
  final String prose;

  final AppColorScheme colors;

  /// Shorter chips, for the shortest screens.
  final bool dense;

  const _TagStrip({
    required this.tags,
    required this.colors,
    this.prose = '',
    this.dense = false,
  });

  @override
  Widget build(BuildContext context) {
    if (tags.isEmpty) return const SizedBox.shrink();
    // Full width whether or not the tags need it. Left to size itself to its
    // content, the strip ended where the last chip ended — and the fade below,
    // measured from the strip's own right edge, then took a bite out of that
    // chip while empty space sat beside it.
    return SizedBox(
      width: double.infinity,
      child: ShaderMask(
        // A tag cut off square at the edge reads as a rendering fault; faded,
        // it reads as a row that carries on. Measured from the right edge of
        // the full-width strip, so a row that fits has only empty space under
        // the gradient.
        shaderCallback: (bounds) => const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [Colors.white, Colors.white, Colors.transparent],
          stops: [0, 0.93, 1],
        ).createShader(bounds),
        blendMode: BlendMode.dstIn,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          // Bounces would read as the row being loose rather than clipped.
          physics: const ClampingScrollPhysics(),
          child: Row(
            children: [
              for (final tag in tags) ...[
                _Tag(tag, prose: prose, colors: colors, dense: dense),
                if (tag != tags.last) const SizedBox(width: 6),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// One of the story's tags.
class _Tag extends StatelessWidget {
  final String text;
  final String prose;
  final AppColorScheme colors;
  final bool dense;
  const _Tag(
    this.text, {
    required this.colors,
    this.prose = '',
    this.dense = false,
  });
  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.symmetric(horizontal: 8, vertical: dense ? 2 : 4),
    decoration: BoxDecoration(
      color: colors.accentSoft,
      borderRadius: BorderRadius.circular(6),
      border: Border.all(color: colors.accent.withValues(alpha: .3)),
    ),
    child: Text(
      articleTagLabel(text, context: prose),
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      style: GoogleFonts.inter(
        color: colors.bg == AppColorScheme.dark.bg
            ? const Color(0xFFB8EEF6)
            : colors.accent,
        fontSize: 10,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}

/// The summary, then "Why it matters", sharing the room left in the panel.
///
/// The panel never scrolls and the photograph keeps its share, so the text is
/// sized to the room this device leaves: the summary whole, and the box under
/// it. Giving the box first claim instead, down to a three-line floor for the
/// summary, cut the summary of nearly every story that had points.
///
/// Both start at the reading size and step down together, half a point at a
/// time, to the largest size at which the whole summary keeps at least one
/// point beneath it — so a story that fits at the reading size keeps it, and
/// a long one on a smaller phone is set smaller rather than cut. Past
/// [_keepBoxMinSize] the box gives way, and the summary steps on down alone to
/// [_FittedSummary.floorSize]: smaller type, never a "…".
class _SummaryAndWhy extends StatelessWidget {
  final String summary;
  final List<String> points;

  /// Between the summary and the box.
  final double gap;

  /// The small ad, set between the summary and the points.
  final Widget? aboveWhy;
  final bool dark;
  final AppColorScheme colors;

  /// The comment button, set beside the box and sharing its row: the points get
  /// the width it leaves, and the row is never shorter than the button.
  final Widget? trailing;

  /// The height of the row the button gets of its own, when there are no points to share
  /// a row with it.
  final double ownRowHeight;

  const _SummaryAndWhy({
    required this.summary,
    required this.points,
    required this.dark,
    required this.colors,
    this.aboveWhy,
    this.gap = 14,
    this.trailing,
    this.ownRowHeight = 52,
  });

  /// Between the points and the button.
  static const double _trailingGap = 8;

  static const int _maxPoints = 2;

  /// As far as the summary steps down to keep the box beside it.
  static const double _keepBoxMinSize = 11;

  /// The room the whole summary and its points take at the reading size.
  static double naturalHeight(
    BuildContext context, {
    required String summary,
    required List<String> points,
    required double width,
    required double gap,
    required bool trailing,
    required double ownRowHeight,
  }) {
    final scaler = MediaQuery.textScalerOf(context);
    final base = DefaultTextStyle.of(context).style;
    final shown = points.take(_maxPoints).toList();
    var height = summary.isEmpty
        ? 0.0
        : _FittedSummary.heightFor(
            summary,
            _FittedSummary.readingSize,
            width,
            base,
            scaler,
            Directionality.of(context),
          );
    if (shown.isNotEmpty) {
      var why = _WhyItMatters.heightFor(
        shown,
        _WhyItMatters.sizeBeside(_FittedSummary.readingSize),
        trailing ? width - _CommentAction.boxWidth - _trailingGap : width,
        base,
        scaler,
      );
      if (trailing) why = math.max(why, _CommentAction.boxHeight);
      height += (summary.isEmpty ? 0 : gap) + why;
    } else if (trailing) {
      height += ownRowHeight;
    }
    return height;
  }

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    // What the text inherits, measured with it: the theme's body style adds
    // letter spacing, and leaving it out wrapped the real text onto a line
    // more than the count it was given.
    final base = DefaultTextStyle.of(context).style;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final room =
            constraints.maxHeight -
            (aboveWhy == null ? 0 : AdMobStoryBadge.room);
        // The points have the row less the button.
        final whyWidth = trailing == null
            ? width
            : width - _CommentAction.boxWidth - _trailingGap;
        double whyHeight(List<String> box, double size) {
          final h = _WhyItMatters.heightFor(box, size, whyWidth, base, scaler);
          return trailing == null ? h : math.max(h, _CommentAction.boxHeight);
        }

        double summaryHeight(double size) => _FittedSummary.heightFor(
          summary,
          size,
          width,
          base,
          scaler,
          direction,
        );
        // Whether the whole summary and [box] fit, both set at [size].
        bool fits(double size, List<String> box) =>
            (summary.isEmpty ? 0.0 : summaryHeight(size) + gap) +
                whyHeight(box, _WhyItMatters.sizeBeside(size)) <=
            room;

        // Every point if any size down to [_keepBoxMinSize] holds them all
        // under the whole summary; failing that, one fewer.
        var size = _FittedSummary.readingSize;
        var shown = const <String>[];
        final wanted = points.take(_maxPoints).toList();
        for (var keep = wanted.length; keep > 0 && shown.isEmpty; keep--) {
          final box = wanted.sublist(0, keep);
          for (var step = size; step >= _keepBoxMinSize; step -= 0.5) {
            if (fits(step, box)) {
              size = step;
              shown = box;
              break;
            }
          }
        }
        // With no room for the points, the button still has its place: on a row
        // of its own under the summary, whose room it comes out of.
        final buttonRow = shown.isEmpty && trailing != null
            ? ownRowHeight
            : 0.0;
        if (shown.isEmpty) {
          while (size > _FittedSummary.floorSize &&
              summaryHeight(size) > room - buttonRow) {
            size -= 0.5;
          }
        }
        // The box's height as it is measured to fit above: at the width the
        // points have (less the comment button, where there is one).
        final boxHeight = shown.isEmpty
            ? 0.0
            : whyHeight(shown, _WhyItMatters.sizeBeside(size));
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (summary.isNotEmpty)
              Expanded(
                child: _FittedSummary(
                  text: summary,
                  fontSize: size,
                  color: dark ? const Color(0xFFE0EBF0) : colors.inkSoft,
                ),
              ),
            if (shown.isNotEmpty) ...[
              ?aboveWhy,
              if (summary.isNotEmpty) SizedBox(height: gap),
              if (trailing == null)
                _WhyItMatters(
                  points: shown,
                  height: boxHeight.isFinite ? boxHeight : null,
                  fontSize: _WhyItMatters.sizeBeside(size),
                  dark: dark,
                  colors: colors,
                )
              else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: _WhyItMatters(
                        points: shown,
                        height: boxHeight.isFinite ? boxHeight : null,
                        fontSize: _WhyItMatters.sizeBeside(size),
                        dark: dark,
                        colors: colors,
                      ),
                    ),
                    const SizedBox(width: _trailingGap),
                    trailing!,
                  ],
                ),
            ] else if (trailing != null) ...[
              if (summary.isEmpty) const Spacer(),
              Align(alignment: Alignment.centerRight, child: trailing),
            ],
          ],
        );
      },
    );
  }
}

/// The feed's comment button, for a page that shows it with a story of its
/// own: the round bubble with the comment count on its corner, which opens the
/// comments. [besideWhy] sets it for the row of "Why it matters"; otherwise it
/// stands on a row of its own.
class FeedCommentButton extends StatelessWidget {
  final String articleId;
  final bool besideWhy;

  /// A solid circle in the accent, with a white bubble in it.
  final bool filled;

  const FeedCommentButton({
    super.key,
    required this.articleId,
    this.besideWhy = true,
    this.filled = true,
  });

  /// The room the button takes beside "Why it matters".
  static const double width = _CommentAction.boxWidth;

  @override
  Widget build(BuildContext context) => _CommentAction(
    articleId: articleId,
    style: besideWhy ? _CommentStyle.box : _CommentStyle.row,
    filled: filled,
  );
}

/// "Why it matters" as the feed sets it, for a page that shows it with a story
/// of its own: the bulb and its rule beside the points.
class WhyItMattersCallout extends StatelessWidget {
  final List<String> points;
  final bool dark;
  final AppColorScheme colors;
  final double fontSize;

  /// Lays the rail to the points' own height, for a page that scrolls.
  final bool whole;

  const WhyItMattersCallout({
    super.key,
    required this.points,
    required this.dark,
    required this.colors,
    this.fontSize = 14,
    this.whole = false,
  });

  @override
  Widget build(BuildContext context) => _WhyItMatters(
    points: points,
    dark: dark,
    colors: colors,
    fontSize: fontSize,
    whole: whole,
  );
}

/// What the story changes or decides, set as a callout: an amber bulb atop a
/// thin amber rule, and the points beside it, each with an amber bullet, in
/// the summary's sans.
///
/// No heading: the bulb and the rule say what it is. The words "Why it
/// matters" are kept for screen readers, which see neither.
///
/// When the story comes on screen the points rise in, once; the bulb breathes
/// — glowing up and dimming again — for as long as the story is on screen.
/// With animations turned off the points are simply there and the bulb is
/// still.
class _WhyItMatters extends StatefulWidget {
  final List<String> points;
  final double fontSize;
  final bool dark;
  final AppColorScheme colors;

  /// The height the box was measured to ([heightFor]) and is given, rather
  /// than the one it works out for itself. A row's intrinsic height takes its
  /// wrapping text to have more width than it will get, so for points that
  /// wrap to more lines (Telugu and Odia ones do) it came out a line or two
  /// short and the points ran past the bottom of the box.
  final double? height;

  /// The rail laid to the points' own height rather than the box's.
  final bool whole;

  const _WhyItMatters({
    required this.points,
    required this.dark,
    required this.colors,
    this.fontSize = 14,
    this.height,
    this.whole = false,
  });

  /// The points' size beside a summary set at [summarySize]: a point below
  /// it, as at the reading size.
  static double sizeBeside(double summarySize) => summarySize - 1;

  /// Read out ahead of the points; never drawn.
  static String get title => tr('Why it matters');

  static const double _rail = 20;
  static const double _railGap = 12;
  static const double _bullet = 14;
  static const double _bulb = 18;
  static const double _padV = 2;
  static const double _pointGap = 6;

  /// The rail's shortest: the bulb and a stub of rule under it.
  static const double _minHeight = _bulb + 14;

  static TextStyle _pointStyle(double size) => GoogleFonts.inter(
    fontSize: size,
    fontWeight: FontWeight.w500,
    height: 1.4,
  );

  /// The callout's height with [points] set at [size] and [width], laid out
  /// as [build] does on top of the inherited [base] style.
  static double heightFor(
    List<String> points,
    double size,
    double width,
    TextStyle base,
    TextScaler scaler,
  ) {
    final textWidth = width - _rail - _railGap - _bullet;
    if (textWidth <= 0) return double.infinity;
    var h = 2 * _padV + _pointGap * (points.length - 1);
    for (final point in points) {
      final painter = TextPainter(
        text: TextSpan(text: point, style: base.merge(_pointStyle(size))),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      )..layout(maxWidth: textWidth);
      h += painter.height;
      painter.dispose();
    }
    return h < _minHeight ? _minHeight : h;
  }

  @override
  State<_WhyItMatters> createState() => _WhyItMattersState();
}

class _WhyItMattersState extends State<_WhyItMatters>
    with TickerProviderStateMixin {
  /// The points rising in, once.
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  );

  /// The bulb's breath: up to full glow and back down, over and over.
  late final AnimationController _breath = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );
  bool _started = false;

  late final Animation<double> _glow = CurvedAnimation(
    parent: _breath,
    curve: Curves.easeInOut,
  );
  late final Animation<double> _reveal = CurvedAnimation(
    parent: _intro,
    curve: Curves.easeOutCubic,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Followed whenever the setting changes, not just on the first build.
    if (MediaQuery.disableAnimationsOf(context)) {
      _intro.value = 1;
      _breath
        ..stop()
        ..value = 0;
      return;
    }
    if (!_started) {
      _started = true;
      _intro.forward();
    }
    if (!_breath.isAnimating) _breath.repeat(reverse: true);
  }

  @override
  void dispose() {
    _intro.dispose();
    _breath.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = widget.dark;
    final points = widget.points;
    final top = dark ? const Color(0xFFFFD43B) : const Color(0xFFE6A700);
    final bottom = dark ? const Color(0xFFFF922B) : const Color(0xFFE8590C);
    final ink = dark ? const Color(0xFFF1F3F5) : widget.colors.ink;
    final style = _WhyItMatters._pointStyle(
      widget.fontSize,
    ).copyWith(color: ink);
    final rail = SizedBox(
      width: _WhyItMatters._rail,
      child: Column(
        children: [
          AnimatedBuilder(
            animation: _glow,
            builder: (context, child) => Transform.scale(
              // Gentle, since it never stops: a slight swell and
              // a halo that never quite goes out.
              scale: 1 + 0.1 * _glow.value,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: top.withValues(alpha: 0.12 + 0.48 * _glow.value),
                      blurRadius: 14,
                      spreadRadius: 1,
                    ),
                  ],
                ),
                child: child,
              ),
            ),
            child: Icon(Icons.lightbulb, size: _WhyItMatters._bulb, color: top),
          ),
          const SizedBox(height: 4),
          Expanded(
            child: Container(
              width: 2.5,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(2),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [top, bottom.withValues(alpha: 0.35)],
                ),
              ),
            ),
          ),
        ],
      ),
    );
    final body = AnimatedBuilder(
      animation: _reveal,
      builder: (context, child) => Opacity(
        opacity: _reveal.value,
        child: Transform.translate(
          offset: Offset(0, 6 * (1 - _reveal.value)),
          child: child,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (final (i, p) in points.indexed) ...[
            if (i > 0) const SizedBox(height: _WhyItMatters._pointGap),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: _WhyItMatters._bullet,
                  child: Text(
                    '•',
                    style: style.copyWith(
                      color: top,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                Expanded(child: Text(p, style: style)),
              ],
            ),
          ],
        ],
      ),
    );
    return Semantics(
      key: ImmersiveArticleView.whyItMattersKey,
      container: true,
      label: '${_WhyItMatters.title}: ${points.join(' ')}',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: _WhyItMatters._padV),
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: _WhyItMatters._minHeight - 2 * _WhyItMatters._padV,
          ),
          child: widget.whole
              // Set whole, for a page that scales it to fit: the rail is laid
              // to the points' own height, which a row's intrinsic height
              // gets short for points that wrap.
              ? Stack(
                  children: [
                    Positioned(
                      left: 0,
                      top: 0,
                      bottom: 0,
                      width: _WhyItMatters._rail,
                      child: rail,
                    ),
                    Padding(
                      padding: const EdgeInsets.only(
                        left: _WhyItMatters._rail + _WhyItMatters._railGap,
                      ),
                      child: body,
                    ),
                  ],
                )
              : _HeightOrIntrinsic(
                  height: widget.height == null
                      ? null
                      : widget.height! - 2 * _WhyItMatters._padV,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      rail,
                      const SizedBox(width: _WhyItMatters._railGap),
                      Expanded(child: body),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}

/// [child] at [height] when there is one, else at its own intrinsic height.
class _HeightOrIntrinsic extends StatelessWidget {
  final double? height;
  final Widget child;

  const _HeightOrIntrinsic({required this.height, required this.child});

  @override
  Widget build(BuildContext context) => height == null
      ? IntrinsicHeight(child: child)
      : SizedBox(height: height, child: child);
}

/// The summary, held to the whole lines that fit the space left for it.
///
/// A fixed `maxLines` cannot work here: what is left after the photograph, the
/// tags, the headline and the chronology link depends on the device and on the
/// reader's text size. Computing the count from the real constraints means the
/// text ends on a line boundary with a proper ellipsis instead of being cut
/// through the middle of a glyph — and means nothing has to scroll.
class _FittedSummary extends StatelessWidget {
  final String text;
  final double fontSize;

  final Color color;
  const _FittedSummary({
    required this.text,
    required this.color,
    this.fontSize = readingSize,
  });

  // The summary is the only long-form prose on the screen and the thing a
  // reader actually stays with, so it is set a shade larger than the compact
  // Saved-list card rather than a shade smaller.
  static const double readingSize = 15;

  /// As small as the summary goes to fit whole. 11 is what a 75-word summary
  /// needs on a 667pt-tall screen (an iPhone SE) with no points beside it;
  /// below that is for a large text setting. The feed never ends a summary in
  /// an ellipsis, so it is set smaller instead.
  static const double floorSize = 8;

  static double _lineHeight(double size, TextScaler scaler) =>
      scaler.scale(size * (_summaryStyle(size).height ?? 1));

  /// A line's height as it is counted: the nominal height ([_lineHeight]),
  /// unless the line was really set taller than that by more than the pixel
  /// the engine rounds a line up by.
  ///
  /// Hindi, Telugu and Odia are drawn in fonts taller than Inter, and a line
  /// takes 24 to 25 where 21.75 was counted at the reading size. Counted at
  /// the nominal height a summary that did not fit measured as one that did,
  /// and its last line was cut or the panel ran over by a few pixels. English
  /// lines are the nominal height to within the rounding, so they are counted
  /// as they always were and keep their size.
  static double _counted(double real, double nominal) =>
      real - nominal < 1 ? nominal : real;

  /// The room [text] takes whole at [size] and [width], in the same whole
  /// lines [build] counts, so a summary measured to fit is not then cut.
  static double heightFor(
    String text,
    double size,
    double width,
    TextStyle base,
    TextScaler scaler,
    TextDirection direction,
  ) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: base.merge(_summaryStyle(size))),
      textDirection: direction,
      textScaler: scaler,
    )..layout(maxWidth: width);
    final nominal = _lineHeight(size, scaler);
    var height = 0.0;
    for (final line in painter.computeLineMetrics()) {
      height += _counted(line.height, nominal);
    }
    painter.dispose();
    return height;
  }

  /// How many of [text]'s lines at [size] and [width] fit in [room], each
  /// counted as [heightFor] counts it.
  static int linesIn(
    String text,
    double size,
    double width,
    double room,
    TextStyle base,
    TextScaler scaler,
    TextDirection direction,
  ) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: base.merge(_summaryStyle(size))),
      textDirection: direction,
      textScaler: scaler,
    )..layout(maxWidth: width);
    final nominal = _lineHeight(size, scaler);
    var lines = 0;
    var used = 0.0;
    for (final line in painter.computeLineMetrics()) {
      used += _counted(line.height, nominal);
      if (used > room) break;
      lines++;
    }
    painter.dispose();
    return lines;
  }

  @override
  Widget build(BuildContext context) {
    final style = _summaryStyle(fontSize).copyWith(color: color);
    return LayoutBuilder(
      builder: (context, constraints) {
        final fits = constraints.maxHeight.isFinite
            ? linesIn(
                text,
                fontSize,
                constraints.maxWidth,
                constraints.maxHeight,
                DefaultTextStyle.of(context).style,
                MediaQuery.textScalerOf(context),
                Directionality.of(context),
              )
            : 8;
        // No room for even one line: better to show none than a clipped one.
        if (fits < 1) return const SizedBox.shrink();
        return Text(
          text,
          maxLines: fits,
          overflow: TextOverflow.ellipsis,
          style: style,
        );
      },
    );
  }
}

class _Action extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final int? count;
  final VoidCallback onTap;
  const _Action({
    required this.icon,
    required this.label,
    required this.onTap,
    this.active = false,
    this.count,
  });
  @override
  Widget build(BuildContext context) {
    final n = count ?? 0;
    final color = active ? ImmersiveArticleView.accent : Colors.white;
    return IconButton(
      tooltip: n > 0 ? '$label ($n)' : label,
      onPressed: onTap,
      style: IconButton.styleFrom(
        foregroundColor: color,
        // The pill is as tall as its buttons: without shrinkWrap Flutter pads
        // each one out to a 48 px touch target, which showed as empty space
        // inside the pill.
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.standard,
        minimumSize: const Size(34, 36),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      ),
      icon: n > 0
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 19),
                const SizedBox(width: 4),
                // Coloured here: the button's foreground colour reaches only
                // the icon, and the theme's text colour is near-black in light
                // mode, unreadable on the dark pill over the photograph.
                Text(
                  compactCount(n),
                  style: TextStyle(
                    color: color,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            )
          : Icon(icon, size: 19),
    );
  }
}

/// Where the comment button is drawn, and so how.
enum _CommentStyle {
  /// A small round button at the end of the "Story so far" row.
  inline,

  /// A box beside "Why it matters", sharing that row with it: the bubble with
  /// the count under it.
  box,

  /// The same round button on a row of its own at the right, for a story with
  /// no "Why it matters": one row of the button's own height, the badge on its
  /// corner rather than above it, so the summary keeps as much room as it can.
  row,
}

/// The comment button: opens the story's comments, with how many there are.
///
/// Asks for its own count as it is built; the repository gathers every story's
/// request on the screen into one. After the sheet closes it asks again, so
/// the number shows what the reader just posted or deleted.
class _CommentAction extends StatefulWidget {
  final String articleId;
  final _CommentStyle style;

  /// A solid circle in the accent, with a white bubble in it. The outlined
  /// button it replaced is still drawn where this is false.
  final bool filled;
  const _CommentAction({
    required this.articleId,
    required this.style,
    this.filled = true,
  });

  /// How wide the area beside "Why it matters" is, and so how much of that row
  /// it takes from the points: the round button and the badge overhanging it.
  static const double boxWidth = 52;

  /// How tall that area is: the row beside it is never shorter.
  static const double boxHeight = 52;

  /// The round button's diameter beside "Why it matters".
  static const double boxButton = 44;

  /// The button as drawn, a little smaller than the room set aside for it.
  static const double boxDiameter = 38;

  /// The button on the "Story so far" row.
  static const double inlineDiameter = 28;

  @override
  State<_CommentAction> createState() => _CommentActionState();
}

class _CommentActionState extends State<_CommentAction> {
  int _count = 0;
  StreamSubscription<({String articleId, int count})>? _changes;
  void Function()? _stopWatching;
  Timer? _poll;

  /// How often the count is read again while the story is on screen, for the
  /// time the live connection is down or has missed a comment.
  static const _pollEvery = Duration(seconds: 20);

  @override
  void initState() {
    super.initState();
    _load();
    _follow();
    _poll = Timer.periodic(_pollEvery, (_) {
      if (mounted) _load(refresh: true);
    });
  }

  @override
  void didUpdateWidget(_CommentAction old) {
    super.didUpdateWidget(old);
    if (old.articleId != widget.articleId) {
      _stopWatching?.call();
      _load();
      _follow();
    }
  }

  /// The count follows what other readers do: it goes up as comments are posted on this story,
  /// on whichever screen the story is open.
  void _follow() {
    final id = widget.articleId;
    _changes?.cancel();
    _changes = CommentRepository.shared.countChanges.listen((change) {
      if (mounted && change.articleId == widget.articleId) {
        setState(() => _count = change.count);
      }
    });
    _stopWatching = CommentLiveCounts.shared.watch(id);
  }

  @override
  void dispose() {
    _poll?.cancel();
    _changes?.cancel();
    _stopWatching?.call();
    super.dispose();
  }

  Future<void> _load({bool refresh = false}) async {
    final id = widget.articleId;
    final count = await CommentRepository.shared.countFor(id, refresh: refresh);
    if (mounted && id == widget.articleId) setState(() => _count = count);
  }

  Future<void> _open() async {
    // Signed in, with a name to put on the comments, or no sheet: the reader is
    // asked to do whichever of the two is missing.
    if (!await ensureCanComment(context) || !context.mounted) return;
    await showCommentsSheet(context, widget.articleId);
    // The count has followed what the reader did while the sheet was open, so
    // it is read from there, not asked for again: the server's answer can lag
    // the comment just posted and would put the old number back.
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final count = _count;
    final label = count > 0 ? 'Comments ($count)' : 'Comments';
    // The accent in either theme, as the "Story so far" line beside it is set.
    final dark = Theme.of(context).brightness == Brightness.dark;
    final tint = dark ? ImmersiveArticleView.accent : AppColors.accentLight;
    switch (widget.style) {
      case _CommentStyle.inline:
        return Semantics(
          button: true,
          label: label,
          child: _CommentBubble(
            tint: tint,
            dark: dark,
            count: count,
            size: 34,
            filled: widget.filled,
            onTap: _open,
          ),
        );
      case _CommentStyle.box:
      case _CommentStyle.row:
        return Semantics(
          button: true,
          label: label,
          child: SizedBox(
            width: _CommentAction.boxWidth,
            height: widget.style == _CommentStyle.row
                ? _CommentAction.boxButton
                : _CommentAction.boxHeight,
            child: Align(
              alignment: Alignment.centerRight,
              child: _CommentBubble(
                tint: tint,
                dark: dark,
                count: count,
                size: widget.filled ? 42 : 34,
                filled: widget.filled,
                onTap: _open,
              ),
            ),
          ),
        );
    }
  }
}

/// The comment button: a round, outlined button with the chat bubble in it and
/// the count as a small filled dot on its lower right. Nothing but the bubble
/// while nobody has commented.
class _CommentBubble extends StatelessWidget {
  final Color tint;
  final bool dark;
  final int count;
  final double size;
  final VoidCallback onTap;

  /// A solid circle, with the bubble drawn in it, in place of the outlined one.
  final bool filled;

  const _CommentBubble({
    required this.tint,
    required this.dark,
    required this.count,
    required this.size,
    required this.onTap,
    this.filled = false,
  });

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: InkResponse(
            onTap: onTap,
            radius: size * 0.7,
            child: DecoratedBox(
              key: ImmersiveArticleView.commentButtonKey,
              decoration: filled
                  ? BoxDecoration(
                      shape: BoxShape.circle,
                      color: tint,
                      boxShadow: [
                        BoxShadow(
                          color: tint.withValues(alpha: 0.45),
                          blurRadius: 14,
                          offset: const Offset(0, 5),
                          spreadRadius: -3,
                        ),
                      ],
                    )
                  : BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: tint, width: 1.5),
                    ),
              child: ExcludeSemantics(
                child: Center(
                  child: Icon(
                    filled
                        ? Icons.chat_bubble_rounded
                        : Icons.chat_bubble_outline_rounded,
                    size: filled ? size * 0.45 : 16,
                    color: filled
                        ? (dark ? const Color(0xFF002331) : Colors.white)
                        : tint,
                  ),
                ),
              ),
            ),
          ),
        ),
        if (count > 0)
          Positioned(
            right: -6,
            bottom: -5,
            child: IgnorePointer(
              child: ExcludeSemantics(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: filled ? Colors.white : tint,
                    borderRadius: BorderRadius.circular(999),
                    border: filled ? Border.all(color: tint, width: 1.5) : null,
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: 16,
                      minHeight: 16,
                    ),
                    child: Center(
                      widthFactor: 1,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Text(
                          compactCount(count),
                          style: TextStyle(
                            color: filled
                                ? const Color(0xFF002331)
                                : (dark ? Colors.black87 : Colors.white),
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            height: 1.1,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// A round, softly tinted button with the comment bubble in it and the count as
/// a badge on its corner. The same button wherever it is set — beside "Why it
/// matters" or on the "Story so far" row — at the size each place has room for.
class _RoundCommentButton extends StatelessWidget {
  final Color tint;
  final bool dark;
  final int count;
  final double diameter;
  final double iconSize;

  /// The room the button and the badge overhanging it take.
  final double areaWidth;
  final double? areaHeight;
  final VoidCallback onTap;

  const _RoundCommentButton({
    required this.tint,
    required this.dark,
    required this.count,
    required this.diameter,
    required this.iconSize,
    required this.areaWidth,
    required this.onTap,
    this.areaHeight,
  });

  @override
  Widget build(BuildContext context) => SizedBox(
    width: areaWidth,
    height: areaHeight ?? diameter,
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: 0,
          bottom: 0,
          child: Material(
            color: tint.withValues(alpha: 0.14),
            shape: CircleBorder(
              side: BorderSide(color: tint.withValues(alpha: 0.45)),
            ),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onTap,
              child: SizedBox(
                width: diameter,
                height: diameter,
                child: Icon(
                  Icons.chat_bubble_outline_rounded,
                  size: iconSize,
                  color: tint,
                ),
              ),
            ),
          ),
        ),
        if (count > 0)
          Positioned(
            top: areaHeight == null ? -8 : 0,
            right: 0,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: tint,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 1.5,
                  ),
                  child: Text(
                    compactCount(count),
                    style: TextStyle(
                      color: dark ? Colors.black87 : Colors.white,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// A total short enough for a button: 999, 1.2K, 12K, 1.2M.
String compactCount(int n) {
  String scaled(double v, String unit) {
    final text = v < 10 ? v.toStringAsFixed(1) : v.floor().toString();
    return '${text.endsWith('.0') ? text.substring(0, text.length - 2) : text}$unit';
  }

  if (n < 1000) return '$n';
  // Rounded down, so a total never reads higher than it is.
  if (n < 1000000) return scaled((n ~/ 100) / 10, 'K');
  return scaled((n ~/ 100000) / 10, 'M');
}

/// Marks the photo layer, so a test can find where the picture is drawn.
const Key articlePhotoKey = ValueKey('articlePhoto');

/// Marks the stand-in shown when a story's photo could not be fetched.
const Key articlePhotoMissingKey = ValueKey('articlePhotoMissing');

/// The article's photo, in the band above the story, exactly as the source
/// sent it: scaled to fit, never cropped, never zoomed. See [FramedPhoto].
///
/// Decoded for the width it is actually drawn at rather than for a larger frame
/// it then has to be upscaled to — that upscaling is what made feed photos look
/// soft next to the same photo elsewhere in the app.
class _ArticlePhoto extends StatelessWidget {
  final String url;

  /// The small copy of [url], shown blurred until [url] has arrived.
  final String? previewUrl;

  /// Where the status bar and camera cut-out end. The picture starts below it
  /// so nothing of the photograph is hidden behind the hardware.
  final double topInset;

  final VoidCallback? onTap;

  const _ArticlePhoto({
    required this.url,
    required this.topInset,
    this.previewUrl,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final devicePixelRatio = MediaQuery.devicePixelRatioOf(context);
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Stack(
        fit: StackFit.expand,
        children: [
          const _NoPhoto(),
          Positioned(
            key: articlePhotoKey,
            top: topInset,
            left: 0,
            right: 0,
            bottom: 0,
            child: LayoutBuilder(
              builder: (context, constraints) => LoadingPhoto(
                url: url,
                previewUrl: previewUrl,
                memCacheWidth: (constraints.maxWidth * devicePixelRatio)
                    .round(),
                imageBuilder: (_, image) => FramedPhoto(image: image),
                errorBuilder: (_) => const _PhotoMissing(),
              ),
            ),
          ),
          // Keeps the header's white chrome readable over a bright photograph.
          const IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xB3000000), Color(0x00000000)],
                  stops: [0, 0.55],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Marks the photograph itself, drawn whole over its blurred fill.
const Key articlePhotoWholeKey = ValueKey('articlePhotoWhole');

/// How much of the photo's height (or width) fades into the blurred fill where
/// the photo meets it, as a fraction of that side.
const double framedPhotoEdgeFade = 0.05;

/// A photo that falls short of the band by no more than this fraction on its
/// short side is scaled up to fill the band instead of being letterboxed. The
/// crop is at most this fraction of the other side, which no one notices, and
/// it avoids a sliver of blur with a fade on a photo that all but fits.
const double framedPhotoFillTolerance = 0.08;

/// The photograph as the source sent it, scaled to fit the band and never
/// cropped. Where its shape is not the band's, the space left beside or above
/// and below it is a blurred fill of the same picture, so the band
/// stays full. Covering the band instead cut heads off: a press photo cropped
/// tight to a face lost the face, and a story about one person showed their
/// chest.
///
/// The photo's edges that meet that fill (top and bottom for a wide photo,
/// left and right for a tall one) fade out over [framedPhotoEdgeFade] of the
/// photo, so the sharp picture melts into the blur instead of ending on a hard
/// line. An edge that already reaches the band's edge is left alone.
class FramedPhoto extends StatefulWidget {
  final ImageProvider image;

  const FramedPhoto({super.key, required this.image});

  @override
  State<FramedPhoto> createState() => _FramedPhotoState();
}

class _FramedPhotoState extends State<FramedPhoto> {
  ImageStream? _stream;
  late final ImageStreamListener _listener = ImageStreamListener((info, _) {
    final size = Size(
      info.image.width.toDouble(),
      info.image.height.toDouble(),
    );
    if (mounted && size != _size) setState(() => _size = size);
  }, onError: (_, _) {});

  /// The photo's pixel size, once known. Until then it is drawn without the
  /// fade, exactly as before.
  Size? _size;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _listen();
  }

  @override
  void didUpdateWidget(FramedPhoto old) {
    super.didUpdateWidget(old);
    if (old.image != widget.image) {
      _size = null;
      _listen();
    }
  }

  void _listen() {
    final next = widget.image.resolve(createLocalImageConfiguration(context));
    if (next.key == _stream?.key) return;
    _stream?.removeListener(_listener);
    _stream = next..addListener(_listener);
  }

  @override
  void dispose() {
    _stream?.removeListener(_listener);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final image = widget.image;
    return Stack(
      fit: StackFit.expand,
      children: [
        ClipRect(
          child: ImageFiltered(
            imageFilter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
            // Stretched to the band, not zoomed to cover it: across the
            // width a wide photo's blur then sits exactly under the photo's
            // own columns, so where the photo fades out it takes on its own
            // colours. No darkening layer either, which read as a shadow.
            child: Image(image: image, fit: BoxFit.fill),
          ),
        ),
        LayoutBuilder(
          builder: (context, box) {
            final photo = Image(
              key: articlePhotoWholeKey,
              image: image,
              fit: BoxFit.contain,
            );
            final natural = _size;
            if (natural == null ||
                !box.hasBoundedWidth ||
                !box.hasBoundedHeight) {
              return photo;
            }
            final band = box.biggest;
            final fitted = applyBoxFit(
              BoxFit.contain,
              natural,
              band,
            ).destination;
            // Which sides of the photo meet the blurred fill.
            final fadeY = band.height - fitted.height > 0.5;
            final fadeX = band.width - fitted.width > 0.5;
            if (!fadeX && !fadeY) return photo;
            final gap = fadeY
                ? (band.height - fitted.height) / band.height
                : (band.width - fitted.width) / band.width;
            if (gap <= framedPhotoFillTolerance) {
              return Image(
                key: articlePhotoWholeKey,
                image: image,
                fit: BoxFit.cover,
              );
            }
            return Center(
              child: SizedBox.fromSize(
                size: fitted,
                child: ShaderMask(
                  blendMode: BlendMode.dstIn,
                  shaderCallback: (bounds) =>
                      _edgeFadeShader(bounds, vertical: fadeY),
                  child: photo,
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

/// An alpha mask that is opaque in the middle and fades to clear over
/// [framedPhotoEdgeFade] of the photo at both ends of one axis. A photo fitted
/// inside a band is only ever left over on one axis, so one gradient is enough.
Shader _edgeFadeShader(Rect bounds, {required bool vertical}) => LinearGradient(
  begin: vertical ? Alignment.topCenter : Alignment.centerLeft,
  end: vertical ? Alignment.bottomCenter : Alignment.centerRight,
  colors: const [
    Color(0x00FFFFFF),
    Color(0xFFFFFFFF),
    Color(0xFFFFFFFF),
    Color(0x00FFFFFF),
  ],
  stops: const [0, framedPhotoEdgeFade, 1 - framedPhotoEdgeFade, 1],
).createShader(bounds);

/// Stands in for a photograph that could not be fetched.
///
/// The feed only carries articles that came with an image URL, but a URL is
/// not a photograph: publishers expire their CDN links, hotlink-protect them,
/// and return error pages. The story is still worth reading, so it stays in
/// the feed with this mark over the backdrop where the photo would have been.
class _PhotoMissing extends StatelessWidget {
  const _PhotoMissing();

  @override
  Widget build(BuildContext context) => Semantics(
    key: articlePhotoMissingKey,
    label: tr('Photo unavailable'),
    child: const Center(
      child: Icon(
        Icons.image_not_supported_outlined,
        size: 40,
        color: Colors.white24,
      ),
    ),
  );
}

class _NoPhoto extends StatelessWidget {
  final bool light;
  const _NoPhoto({this.light = false});
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: light
            ? const [Color(0xFFDCF1F0), Color(0xFFEEF0F4), Color(0xFFF6F7F9)]
            : const [Color(0xFF0B4560), Color(0xFF06304A), Color(0xFF001C2C)],
      ),
    ),
  );
}

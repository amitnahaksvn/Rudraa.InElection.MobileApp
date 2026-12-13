import '../../../../core/widgets/app_back_button.dart';
import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_backdrop.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../candidates/presentation/pages/person_profile_page.dart';
import '../../../news/domain/entities/news_article.dart';
import '../../../news/presentation/article_actions.dart';
import '../../../news/presentation/pages/article_web_page.dart';
import '../../../reels/presentation/bloc/reel_bloc.dart';
import '../../../reels/presentation/bloc/reel_state.dart';
import '../../domain/news_summary.dart';
import '../widgets/summary_parts.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/localization/english_date.dart';

/// The whole of one summary event: what happened, its key points, the leaders
/// it names and the events around it.
///
/// Pops with a rank when the reader picks another of the period's top events
/// from Related Events, so the summary can move to it.
class SummaryEventPage extends StatelessWidget {
  final SummaryPeriod period;
  final SummaryEvent event;

  const SummaryEventPage({
    super.key,
    required this.period,
    required this.event,
  });

  void _openRelated(BuildContext context, SummaryRelated related) {
    if (related.rank != null) {
      Navigator.of(context).pop(related.rank);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SummaryEventPage(
          period: period,
          event: SummaryEvent.fromRelated(related),
        ),
      ),
    );
  }

  /// A body shorter than this (a 360 x 640 Android's is about 560, an iPhone
  /// SE's about 595) is too short for the whole event as a list: it is set on
  /// one page instead.
  static const double _fitBelow = 620;

  void _openReport(BuildContext context) => openArticleUrl(
    context,
    url: event.url,
    source: event.source,
    colors: SummaryColors.dark ? AppColorScheme.dark : AppColorScheme.light,
  );

  void _openLeader(BuildContext context, SummaryLeader leader) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PersonProfilePage(
          personId: leader.personId,
          previewName: leader.name,
          previewPhotoUrl: leader.photoUrl,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final inTop = event.rank > 0;
    final brightness = SummaryColors.apply(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value:
          (SummaryColors.dark
                  ? SystemUiOverlayStyle.light
                  : SystemUiOverlayStyle.dark)
              .copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        backgroundColor: SummaryColors.bg,
        body: AppBackdrop(
          quiet: true,
          // Keyed by the theme, so a change of theme while the page is open
          // repaints every piece of it in the new palette.
          key: ValueKey(brightness),
          child: SafeArea(
            bottom: false,
            child: Column(
              children: [
                _Bar(article: event.toArticle()),
                Expanded(
                  // A short screen gets the event on one page, nothing to
                  // scroll; a taller one the whole of it as a list.
                  child: LayoutBuilder(
                    builder: (context, box) => box.maxHeight < _fitBelow
                        ? _FitBody(
                            period: period,
                            event: event,
                            inTop: inTop,
                            onOpenReport: event.url.isEmpty
                                ? null
                                : () => _openReport(context),
                          )
                        : ListView(
                            padding: EdgeInsets.fromLTRB(
                              16,
                              4,
                              16,
                              MediaQuery.paddingOf(context).bottom + 24,
                            ),
                            children: [
                              AspectRatio(
                                aspectRatio: 16 / 10,
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(18),
                                  child: Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      SummaryPhoto(
                                        url: event.imageUrl,
                                        alignment: const Alignment(0, -0.35),
                                        previewUrl: event.thumbnailUrl,
                                      ),
                                      if (inTop)
                                        Positioned(
                                          top: 12,
                                          right: 12,
                                          child: SummaryCounter(
                                            index: event.rank,
                                            count: period.events.length,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 16),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _DateBlock(date: event.date),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          event.headline,
                                          style: summarySerif(21),
                                        ),
                                        if (event.tags.isNotEmpty) ...[
                                          const SizedBox(height: 10),
                                          SummaryTags(
                                            tags: event.tags,
                                            size: 12.5,
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),
                              _Source(event: event),
                              const SizedBox(height: 12),
                              Text(
                                event.summary,
                                style: summarySans(
                                  16,
                                  color: SummaryColors.body,
                                  height: 1.55,
                                ),
                              ),
                              if (event.keyPoints.isNotEmpty) ...[
                                const SizedBox(height: 18),
                                _KeyPoints(
                                  points: event.keyPoints,
                                  days: period.kind == SummaryKind.week
                                      ? event.daysInNews
                                      : 0,
                                ),
                              ],
                              if (event.leaders.isNotEmpty) ...[
                                const SizedBox(height: 22),
                                _SectionTitle(
                                  icon: Icons.groups_rounded,
                                  title: tr('Related Leaders'),
                                ),
                                const SizedBox(height: 12),
                                SizedBox(
                                  height: 96,
                                  child: ListView.separated(
                                    scrollDirection: Axis.horizontal,
                                    itemCount: event.leaders.length,
                                    separatorBuilder: (_, _) =>
                                        const SizedBox(width: 14),
                                    itemBuilder: (context, i) => _Leader(
                                      leader: event.leaders[i],
                                      onTap: () => _openLeader(
                                        context,
                                        event.leaders[i],
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                              if (event.related.isNotEmpty) ...[
                                const SizedBox(height: 18),
                                _SectionTitle(
                                  icon: Icons.account_balance_rounded,
                                  title: tr('Related Events'),
                                ),
                                const SizedBox(height: 12),
                                SizedBox(
                                  height: 150,
                                  child: ListView.separated(
                                    scrollDirection: Axis.horizontal,
                                    itemCount: event.related.length,
                                    separatorBuilder: (_, _) =>
                                        const SizedBox(width: 12),
                                    itemBuilder: (context, i) => _RelatedTile(
                                      related: event.related[i],
                                      onTap: () => _openRelated(
                                        context,
                                        event.related[i],
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                              if (event.url.isNotEmpty) ...[
                                const SizedBox(height: 24),
                                FilledButton.icon(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: SummaryColors.accent,
                                    foregroundColor: SummaryColors.onAccent,
                                    minimumSize: const Size.fromHeight(50),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ),
                                  onPressed: () => openArticleUrl(
                                    context,
                                    url: event.url,
                                    source: event.source,
                                    colors: SummaryColors.dark
                                        ? AppColorScheme.dark
                                        : AppColorScheme.light,
                                  ),
                                  icon: const Icon(Icons.article_outlined),
                                  label: Text(
                                    event.source.isEmpty
                                        ? tr('Read the full report')
                                        : trf(
                                            'Read the full report · {source}',
                                            {'source': event.source},
                                          ),
                                    style: summarySans(
                                      15,
                                      weight: FontWeight.w700,
                                      color: SummaryColors.onAccent,
                                      height: 1.1,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Back and the page's name, then like, save and share for the event: the
/// feed's own actions, so a like or a save here is one there too.
class _Bar extends StatelessWidget {
  final NewsArticle article;
  const _Bar({required this.article});

  Widget _action(
    IconData icon,
    String label,
    VoidCallback onTap, {
    bool active = false,
  }) => IconButton(
    tooltip: label,
    onPressed: onTap,
    visualDensity: VisualDensity.compact,
    icon: Icon(
      icon,
      size: 22,
      color: active ? SummaryColors.accent : SummaryColors.icon,
    ),
  );

  /// Like, dislike and save, where the event's report is known and the page
  /// is inside the app, which keeps them.
  List<Widget> _keep(BuildContext context) {
    final bloc = context.read<ReelBloc?>();
    if (bloc == null || article.id.isEmpty) return const [];
    return [
      BlocBuilder<ReelBloc, ReelState>(
        bloc: bloc,
        builder: (context, state) {
          final liked = state.isLiked(article.id);
          final disliked = state.isDisliked(article.id);
          final saved = state.isSaved(article.id);
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _action(
                liked ? Icons.thumb_up : Icons.thumb_up_outlined,
                liked ? tr('Unlike') : tr('Like'),
                () => interactWithArticle(context, article, save: false),
                active: liked,
              ),
              _action(
                disliked ? Icons.thumb_down : Icons.thumb_down_outlined,
                disliked ? tr('Remove dislike') : tr('Dislike'),
                () => interactWithArticle(
                  context,
                  article,
                  save: false,
                  dislike: true,
                ),
                active: disliked,
              ),
              _action(
                saved ? Icons.bookmark : Icons.bookmark_border,
                saved ? tr('Unsave') : tr('Save'),
                () => interactWithArticle(context, article, save: true),
                active: saved,
              ),
            ],
          );
        },
      ),
    ];
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 52,
    child: Row(
      children: [
        AppBackButton(),
        Expanded(
          child: Text(
            tr('Event Details'),
            style: summarySans(17, weight: FontWeight.w600, height: 1.1),
          ),
        ),
        ..._keep(context),
        Builder(
          builder: (buttonContext) => _action(
            Icons.ios_share_rounded,
            tr('Share'),
            () => shareArticle(buttonContext, article),
          ),
        ),
        const SizedBox(width: 4),
      ],
    ),
  );
}

class _DateBlock extends StatelessWidget {
  final DateTime date;
  const _DateBlock({required this.date});

  @override
  Widget build(BuildContext context) => Container(
    width: 62,
    padding: const EdgeInsets.symmetric(vertical: 8),
    decoration: BoxDecoration(
      color: SummaryColors.card,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: SummaryColors.cardBorder),
    ),
    child: Column(
      children: [
        Text(
          '${date.day}',
          style: summarySans(26, weight: FontWeight.w700, height: 1.0),
        ),
        const SizedBox(height: 4),
        Text(
          englishDate('MMM').format(date).toUpperCase(),
          style: summarySans(12.5, weight: FontWeight.w600, height: 1.0),
        ),
        const SizedBox(height: 4),
        Text(
          '${date.year}',
          style: summarySans(12, color: SummaryColors.inkSoft, height: 1.0),
        ),
      ],
    ),
  );
}

class _Source extends StatelessWidget {
  final SummaryEvent event;
  const _Source({required this.event});

  @override
  Widget build(BuildContext context) {
    final parts = [
      if (event.location != null) event.location!,
      if (event.source.isNotEmpty)
        event.sourceCount > 1
            ? trf('{source} and {n} more', {
                'source': event.source,
                'n': '${event.sourceCount - 1}',
              })
            : event.source,
    ];
    if (parts.isEmpty) return const SizedBox.shrink();
    return Row(
      children: [
        Icon(
          event.location != null
              ? Icons.location_on_outlined
              : Icons.newspaper_rounded,
          color: SummaryColors.inkSoft,
          size: 17,
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            parts.join(' · '),
            style: summarySans(14, color: SummaryColors.inkSoft, height: 1.3),
          ),
        ),
      ],
    );
  }
}

class _KeyPoints extends StatelessWidget {
  final List<String> points;
  final int days;
  final double size;
  const _KeyPoints({required this.points, required this.days, this.size = 15});

  static const _pad = EdgeInsets.fromLTRB(16, 14, 16, 14);

  /// The box's height at [size] in [width], as it is laid out.
  static double heightFor(
    List<String> points,
    double size,
    double width,
    TextStyle base,
    TextScaler scaler,
    TextDirection direction,
  ) {
    var height = _pad.vertical + 24 + 10;
    final textWidth = width - _pad.horizontal - 16;
    for (final point in points) {
      final painter = TextPainter(
        text: TextSpan(
          text: point,
          style: base.merge(
            summarySans(size, color: SummaryColors.body, height: 1.45),
          ),
        ),
        textDirection: direction,
        textScaler: scaler,
      )..layout(maxWidth: textWidth);
      height += painter.height + 8;
      painter.dispose();
    }
    return height + 4;
  }

  @override
  Widget build(BuildContext context) => Container(
    padding: _pad,
    decoration: BoxDecoration(
      color: SummaryColors.card,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: SummaryColors.cardBorder),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionTitle(
          icon: Icons.description_outlined,
          title: tr('Key Points'),
          trailing: days > 1
              ? trf('In the news {n} days', {'n': '$days'})
              : null,
        ),
        const SizedBox(height: 10),
        for (final point in points)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 8, right: 10),
                  child: Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: SummaryColors.accent,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    point,
                    style: summarySans(
                      size,
                      color: SummaryColors.body,
                      height: 1.45,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}

class _SectionTitle extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? trailing;
  const _SectionTitle({required this.icon, required this.title, this.trailing});

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Row(
      children: [
        Icon(icon, color: SummaryColors.blue, size: 20),
        const SizedBox(width: 8),
        Text(
          title,
          style: summarySans(17, weight: FontWeight.w700, height: 1.1),
        ),
        const Spacer(),
        if (trailing != null)
          Text(
            trailing!,
            style: summarySans(12.5, color: SummaryColors.gold, height: 1.1),
          ),
      ],
    ),
  );
}

class _Leader extends StatelessWidget {
  final SummaryLeader leader;
  final VoidCallback onTap;
  const _Leader({required this.leader, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final initials = leader.name
        .split(' ')
        .where((w) => w.isNotEmpty)
        .take(2)
        .map((w) => w[0])
        .join();
    return Semantics(
      button: true,
      label: leader.name,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          width: 72,
          child: Column(
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: SummaryColors.accent, width: 2),
                ),
                child: ClipOval(
                  child: leader.photoUrl == null
                      ? ColoredBox(
                          color: SummaryColors.avatar,
                          child: Center(
                            child: Text(
                              initials,
                              style: summarySans(18, weight: FontWeight.w700),
                            ),
                          ),
                        )
                      // Not a story photo: a small round portrait.
                      : CachedNetworkImage(
                          imageUrl: leader.photoUrl!,
                          fit: BoxFit.cover,
                          alignment: Alignment.topCenter,
                          memCacheWidth: 180,
                          errorWidget: (_, _, _) => ColoredBox(
                            color: SummaryColors.avatar,
                            child: Center(
                              child: Text(
                                initials,
                                style: summarySans(18, weight: FontWeight.w700),
                              ),
                            ),
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                leader.name,
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: summarySans(
                  11.5,
                  color: SummaryColors.inkSoft,
                  height: 1.2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RelatedTile extends StatelessWidget {
  final SummaryRelated related;
  final VoidCallback onTap;
  const _RelatedTile({required this.related, required this.onTap});

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: related.headline,
    excludeSemantics: true,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: 150,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                height: 86,
                width: 150,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    SummaryPhoto(url: related.imageUrl, cacheWidth: 450),
                    if (related.rank != null)
                      Positioned(
                        left: 6,
                        top: 6,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: SummaryColors.accent,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '#${related.rank}',
                            style: summarySans(
                              11.5,
                              weight: FontWeight.w800,
                              color: SummaryColors.onAccent,
                              height: 1.1,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              related.headline,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: summarySans(12.5, height: 1.3, weight: FontWeight.w500),
            ),
            const SizedBox(height: 2),
            Text(
              eventDate(related.date),
              style: summarySans(
                11,
                color: SummaryColors.inkFaint,
                height: 1.2,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// The event on one page, for a short screen: the photograph, the headline,
/// where it was reported, the summary and the way to the full report, none of
/// it scrolling.
///
/// The summary is as large as the room lets it be, from 16pt down to 12.5pt,
/// with the key points beneath it when both fit at a fair size; failing that
/// the summary has the room to itself, and only past 12.5pt does it end in an
/// ellipsis. Lines are counted at the height they are really set at, which for
/// Hindi, Telugu and Odia is taller than the size's nominal line.
class _FitBody extends StatelessWidget {
  final SummaryPeriod period;
  final SummaryEvent event;
  final bool inTop;
  final VoidCallback? onOpenReport;

  const _FitBody({
    required this.period,
    required this.event,
    required this.inTop,
    required this.onOpenReport,
  });

  static const double _side = 16;
  static const double _summaryMax = 16;
  static const double _summaryMin = 12.5;

  static TextStyle _summaryStyle(double size) =>
      summarySans(size, color: SummaryColors.body, height: 1.5);

  static double _summaryHeight(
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
    final height = painter.height;
    painter.dispose();
    return height;
  }

  /// How many lines of [text] at [size] fit [room], by their real heights.
  static int _linesIn(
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
    var lines = 0;
    var used = 0.0;
    for (final line in painter.computeLineMetrics()) {
      used += line.height;
      if (used > room) break;
      lines++;
    }
    painter.dispose();
    return lines;
  }

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    final base = DefaultTextStyle.of(context).style;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return LayoutBuilder(
      builder: (context, box) {
        final width = box.maxWidth - 2 * _side;
        final photoHeight = (box.maxHeight * 0.27).clamp(96.0, 150.0);

        // The headline in as many as three lines, at the largest size that
        // holds them.
        final headlineWidth = width - 62 - 14;
        var headlineSize = 21.0;
        while (headlineSize > 16) {
          final painter = TextPainter(
            text: TextSpan(
              text: event.headline,
              style: base.merge(summarySerif(headlineSize)),
            ),
            textDirection: direction,
            textScaler: scaler,
            maxLines: 3,
          )..layout(maxWidth: headlineWidth);
          final fits = !painter.didExceedMaxLines;
          painter.dispose();
          if (fits) break;
          headlineSize -= 0.5;
        }
        final headlinePainter = TextPainter(
          text: TextSpan(
            text: event.headline,
            style: base.merge(summarySerif(headlineSize)),
          ),
          textDirection: direction,
          textScaler: scaler,
          maxLines: 3,
        )..layout(maxWidth: headlineWidth);
        final headlineHeight = math.max(headlinePainter.height, 80.0);
        headlinePainter.dispose();

        const sourceHeight = 22.0;
        final button = onOpenReport != null;
        final buttonRoom = button ? 50.0 + 10 : 0.0;
        final room =
            box.maxHeight -
            photoHeight -
            12 -
            headlineHeight -
            10 -
            (event.source.isEmpty && event.location == null
                ? 0
                : sourceHeight + 10) -
            buttonRoom -
            math.max(bottom, 12.0) -
            4;
        final summary = event.summary.trim();

        // Both the summary and the key points, if they fit at a fair size.
        var summarySize = _summaryMax;
        var pointsSize = 0.0;
        var showPoints = false;
        if (event.keyPoints.isNotEmpty && summary.isNotEmpty) {
          for (final (s, p) in const [
            (15.0, 14.0),
            (14.0, 13.5),
            (13.0, 13.0),
          ]) {
            final need =
                _summaryHeight(summary, s, width, base, scaler, direction) +
                12 +
                _KeyPoints.heightFor(
                  event.keyPoints,
                  p,
                  width,
                  base,
                  scaler,
                  direction,
                );
            if (need <= room) {
              summarySize = s;
              pointsSize = p;
              showPoints = true;
              break;
            }
          }
        }
        var lines = 0;
        var whole = true;
        if (!showPoints && summary.isNotEmpty) {
          while (summarySize > _summaryMin &&
              _summaryHeight(
                    summary,
                    summarySize,
                    width,
                    base,
                    scaler,
                    direction,
                  ) >
                  room) {
            summarySize -= 0.5;
          }
          final needed = _summaryHeight(
            summary,
            summarySize,
            width,
            base,
            scaler,
            direction,
          );
          whole = needed <= room;
          if (!whole) {
            lines = _linesIn(
              summary,
              summarySize,
              width,
              room,
              base,
              scaler,
              direction,
            );
          }
        }

        return Padding(
          padding: EdgeInsets.fromLTRB(_side, 0, _side, math.max(bottom, 12.0)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: photoHeight,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      SummaryPhoto(
                        url: event.imageUrl,
                        alignment: const Alignment(0, -0.35),
                        previewUrl: event.thumbnailUrl,
                      ),
                      if (inTop)
                        Positioned(
                          top: 10,
                          right: 10,
                          child: SummaryCounter(
                            index: event.rank,
                            count: period.events.length,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: headlineHeight,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _DateBlock(date: event.date),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        event.headline,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: summarySerif(headlineSize),
                      ),
                    ),
                  ],
                ),
              ),
              if (event.source.isNotEmpty || event.location != null) ...[
                const SizedBox(height: 10),
                SizedBox(
                  height: sourceHeight,
                  child: _Source(event: event),
                ),
              ],
              const SizedBox(height: 10),
              Expanded(
                child: ClipRect(
                  child: OverflowBox(
                    alignment: Alignment.topLeft,
                    minHeight: 0,
                    maxHeight: double.infinity,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (summary.isNotEmpty)
                          Text(
                            summary,
                            maxLines: whole ? null : math.max(1, lines),
                            overflow: whole
                                ? TextOverflow.clip
                                : TextOverflow.ellipsis,
                            style: _summaryStyle(summarySize),
                          ),
                        if (showPoints) ...[
                          const SizedBox(height: 12),
                          _KeyPoints(
                            points: event.keyPoints,
                            days: period.kind == SummaryKind.week
                                ? event.daysInNews
                                : 0,
                            size: pointsSize,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              if (button) ...[
                const SizedBox(height: 10),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: SummaryColors.accent,
                    foregroundColor: SummaryColors.onAccent,
                    minimumSize: const Size.fromHeight(50),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: onOpenReport,
                  icon: const Icon(Icons.article_outlined),
                  label: Text(
                    event.source.isEmpty
                        ? tr('Read the full report')
                        : trf('Read the full report · {source}', {
                            'source': event.source,
                          }),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: summarySans(
                      15,
                      weight: FontWeight.w700,
                      color: SummaryColors.onAccent,
                      height: 1.1,
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

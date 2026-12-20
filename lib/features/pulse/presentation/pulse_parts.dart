import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import 'pulse_embed.dart';
import 'pulse_insight.dart';
import 'pulse_photo.dart';
import 'pulse_story_reader.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_back_button.dart';
import '../../../core/widgets/loading_photo.dart';
import '../../../core/widgets/share_origin.dart';
import '../../../core/localization/app_localizations.dart';
import '../../news/data/story_follows.dart';
import '../../news/domain/entities/news_article.dart';
import '../../news/presentation/widgets/follow_story_button.dart';
import '../data/pulse_event.dart';
import '../data/pulse_link.dart';

// What the event pages share, drawn for a canvas 850 wide: the hero, section
// headings, news cards, country chips and timelines.

/// The pages' colours: the night ones they were drawn in, and their day
/// counterparts. Each page calls [pulseTone] as it builds.
bool _day = false;

void pulseTone(BuildContext context) =>
    _day = Theme.of(context).brightness == Brightness.light;

const _nightGround = Color(0xFF03141F);
const _nightCyan = Color(0xFF22DCEE);

Color get pulseGround => _day ? AppColorScheme.light.bg : _nightGround;
Color get pulseCard => _day ? Colors.white : const Color(0xFF062533);
Color get pulseEdge =>
    _day ? AppColorScheme.light.border : const Color(0xFF12485C);
Color get pulseCyan => _day ? AppColorScheme.light.accent : _nightCyan;
Color get pulseSoft =>
    _day ? AppColorScheme.light.inkSoft : const Color(0xFFA9C0CC);
Color get pulseInk => _day ? AppColorScheme.light.ink : Colors.white;

TextStyle pulseSans(
  double size, {
  Color? color,
  FontWeight weight = FontWeight.w500,
  double height = 1.35,
}) => GoogleFonts.inter(
  color: color ?? pulseInk,
  fontSize: size,
  fontWeight: weight,
  height: height,
);

TextStyle pulseSerif(double size, {double height = 1.2}) => GoogleFonts.lora(
  color: pulseInk,
  fontSize: size,
  fontWeight: FontWeight.w700,
  height: height,
);

/// The whole event, as an article: what its timeline opens and what a
/// subscription follows.
NewsArticle pulseArticle(PulseEvent event) => NewsArticle(
  id: '',
  incidentId: event.incidentId,
  incidentName: event.name,
  title: event.name,
  summary: event.tagline ?? '',
  source: '',
  url: '',
  category: 'News',
  imageUrl: event.imageUrl,
);

/// Shares [parts] as one line, then the link that opens the topic [incidentId]
/// in the app (or shows it to someone without it), from the button [context]
/// belongs to.
void sharePulse(
  BuildContext context,
  List<String?> parts, {
  required String incidentId,
}) {
  SharePlus.instance.share(
    ShareParams(
      text: [
        parts.nonNulls.where((p) => p.isNotEmpty).join(' · '),
        PulseLink.share(incidentId).toString(),
      ].join('\n'),
      // An iPad opens the sheet beside the button.
      sharePositionOrigin: shareOrigin(context),
    ),
  );
}

/// The event's name over its picture, with its line, dates and venue, and the
/// buttons to subscribe to it and share it.
class PulseHero extends StatelessWidget {
  final PulseEvent event;
  final String dates;

  /// The status bar's height, and the canvas's scale.
  final double inset, scale;

  const PulseHero({
    super.key,
    required this.event,
    required this.dates,
    required this.inset,
    required this.scale,
  });

  String? _text(String key) {
    final v = event.details[key];
    return v is String && v.trim().isNotEmpty ? v.trim() : null;
  }

  @override
  Widget build(BuildContext context) {
    final image = _text('heroImage') ?? event.imageUrl ?? event.picture;
    final name = event.name.trim();
    final year = RegExp(r'\s(\d{4})$').firstMatch(name);
    final head = year == null ? name : name.substring(0, year.start);
    // A name of two words, like "G20 Summit", takes a line for each.
    final title = head.split(' ').length == 2
        ? head.replaceFirst(' ', '\n')
        : head;
    final venue = _text('venue');
    // A dash between two names is not a place to break the line.
    final tagline = event.tagline?.replaceAll('–', '–⁠');
    // Over a photograph in both themes: dark, with white words. By day it
    // ends in a rounded edge instead of melting into the page.
    pulseTone(context);
    final header = Stack(
      children: [
        Positioned.fill(
          left: 250,
          child: ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (r) => const LinearGradient(
              colors: [Colors.transparent, Colors.black],
              stops: [0, 0.4],
            ).createShader(r),
            child: PulsePhoto(
              imageUrl: image,
              fit: BoxFit.cover,
              alignment: Alignment.topCenter,
              errorWidget: (_, _, _) => const SizedBox.shrink(),
            ),
          ),
        ),
        const Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.transparent, Colors.transparent, _nightGround],
                stops: [0, 0.65, 1],
              ),
            ),
          ),
        ),
        // Shade under the status bar and buttons, over any bright sky or the
        // blurred bands some pictures carry.
        const Positioned(
          left: 0,
          right: 0,
          top: 0,
          height: 190,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [_nightGround, Color(0xB303141F), Colors.transparent],
                  stops: [0, 0.4, 1],
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(
            46,
            (inset - 6).clamp(0, double.infinity),
            30,
            40,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!PulseEmbed.of(context))
                    Transform.translate(
                      offset: const Offset(-28, -6),
                      child: AppBackButton(onPhoto: true, scale: scale),
                    ),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        text: title,
                        children: [
                          if (year != null)
                            TextSpan(
                              text: ' ${year.group(1)}',
                              style: const TextStyle(color: _nightCyan),
                            ),
                        ],
                      ),
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                      style: pulseSerif(64, height: 1.02).copyWith(
                        color: Colors.white,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ),
                  ValueListenableBuilder(
                    valueListenable: StoryFollows.follows,
                    builder: (context, _, _) {
                      final on = StoryFollows.isFollowing(event.incidentId);
                      return _tap(
                        on
                            ? Icons.notifications_active_rounded
                            : Icons.notifications_none_rounded,
                        on
                            ? tr('Unfollow this story')
                            : tr('Follow this story'),
                        () => toggleFollow(context, pulseArticle(event)),
                        key: FollowStoryButton.buttonKey,
                        color: on ? _nightCyan : Colors.white,
                      );
                    },
                  ),
                  const SizedBox(width: 12),
                  // Its own context, so the sheet knows where the button is.
                  Builder(
                    builder: (context) => _tap(
                      Icons.ios_share_rounded,
                      tr('Share'),
                      () => sharePulse(context, [
                        event.name,
                        dates,
                        venue,
                      ], incidentId: event.incidentId),
                    ),
                  ),
                ],
              ),
              const Padding(
                padding: EdgeInsets.only(left: 60, bottom: 24),
                child: CustomPaint(size: Size(380, 20), painter: _Swoosh()),
              ),
              if (tagline != null && tagline.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: SizedBox(
                    width: 510,
                    child: Text(
                      tagline,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: pulseSans(22, color: Colors.white),
                    ),
                  ),
                ),
              if (dates.isNotEmpty) ...[
                const SizedBox(height: 10),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.calendar_month_rounded,
                      color: Colors.white,
                      size: 28,
                    ),
                    const SizedBox(width: 12),
                    Text(dates, style: pulseSans(21, color: Colors.white)),
                    if (venue != null) ...[
                      Container(
                        width: 1.5,
                        height: 26,
                        margin: const EdgeInsets.symmetric(horizontal: 20),
                        color: Colors.white38,
                      ),
                      const Icon(
                        Icons.location_on_rounded,
                        color: Colors.white,
                        size: 28,
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          venue,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: pulseSans(21, color: Colors.white),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ],
          ),
        ),
        // A topic with a story offers it, beside the line under its title.
        if (event.hasStory)
          Positioned(
            right: 30,
            bottom: 96,
            child: Builder(
              builder: (context) => Semantics(
                button: true,
                label: tr('Read the story'),
                child: ExcludeSemantics(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => openPulseStory(context, event),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 26,
                        vertical: 16,
                      ),
                      decoration: BoxDecoration(
                        color: _nightCyan,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: 10,
                        children: [
                          const Icon(
                            Icons.auto_stories_rounded,
                            color: Color(0xFF002331),
                            size: 30,
                          ),
                          Text(
                            tr('Read the story'),
                            style: pulseSans(
                              22,
                              color: const Color(0xFF002331),
                              weight: FontWeight.w700,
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
      ],
    );
    // The header is dark under the status bar, so its icons are white.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Padding(
        padding: EdgeInsets.only(bottom: _day ? 18 : 0),
        child: ClipRRect(
          borderRadius: _day
              ? const BorderRadius.vertical(bottom: Radius.circular(48))
              : BorderRadius.zero,
          child: ColoredBox(color: _nightGround, child: header),
        ),
      ),
    );
  }

  Widget _tap(
    IconData icon,
    String label,
    VoidCallback onTap, {
    Key? key,
    Color color = Colors.white,
  }) => Semantics(
    button: true,
    label: label,
    child: InkResponse(
      key: key,
      onTap: onTap,
      radius: 40,
      child: SizedBox(
        width: 60,
        height: 66,
        child: Icon(icon, color: color, size: 46),
      ),
    ),
  );
}

/// The red stroke under the title.
class _Swoosh extends CustomPainter {
  const _Swoosh();

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(36, size.height * 0.75)
      ..quadraticBezierTo(size.width * 0.55, -4, size.width, size.height * 0.6)
      ..quadraticBezierTo(size.width * 0.55, 6, 36, size.height * 0.75);
    canvas.drawPath(path, Paint()..color = const Color(0xFFD61F2C));
  }

  @override
  bool shouldRepaint(_Swoosh oldDelegate) => false;
}

/// A section's name after a cyan mark, with a way to all of it where given.
Widget pulseTitle(String title, {VoidCallback? onSeeAll}) => Padding(
  padding: const EdgeInsets.only(bottom: 10),
  child: Row(
    children: [
      Container(
        width: 5,
        height: 26,
        margin: const EdgeInsets.only(right: 12),
        decoration: BoxDecoration(
          color: pulseCyan,
          borderRadius: BorderRadius.circular(3),
        ),
      ),
      Expanded(
        child: Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: pulseSerif(26),
        ),
      ),
      if (onSeeAll != null)
        InkWell(
          onTap: onSeeAll,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
            child: Row(
              children: [
                Text(
                  tr('See All'),
                  style: pulseSans(
                    20,
                    color: pulseCyan,
                    weight: FontWeight.w700,
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: pulseCyan, size: 26),
              ],
            ),
          ),
        ),
    ],
  ),
);

/// The card a section's content sits in.
Widget pulseBox({
  required Widget child,
  EdgeInsets padding = EdgeInsets.zero,
}) => Container(
  clipBehavior: Clip.antiAlias,
  padding: padding,
  decoration: BoxDecoration(
    color: _day ? Colors.white : null,
    gradient: _day
        ? null
        : LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              const Color(0xFF07303F),
              pulseCard,
              const Color(0xFF041C28),
            ],
          ),
    borderRadius: BorderRadius.circular(24),
    border: Border.all(color: pulseEdge, width: 1.5),
  ),
  child: child,
);

/// A country's or a team's name, after its flag where it has one.
Widget pulseChip(Map<dynamic, dynamic> c, {bool guest = false}) {
  final flag = '${c['flag'] ?? ''}';
  return Container(
    height: 56,
    padding: const EdgeInsets.symmetric(horizontal: 18),
    decoration: BoxDecoration(
      color: pulseCard,
      borderRadius: BorderRadius.circular(999),
      border: Border.all(color: pulseEdge, width: 1.5),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (flag.isNotEmpty) ...[
          Text(flag, style: const TextStyle(fontSize: 28)),
          const SizedBox(width: 10),
        ],
        Text('${c['name']}', style: pulseSans(19)),
        if (guest) ...[
          const SizedBox(width: 8),
          Text(tr('Guest'), style: pulseSans(15, color: pulseCyan)),
        ],
      ],
    ),
  );
}

/// The stories as the election page shows them: a marked heading with a way to
/// all of them, and photo cards side by side.
class PulseStories extends StatefulWidget {
  final AsyncSnapshot<List<NewsArticle>> snap;
  final void Function(List<NewsArticle> news, int index) onOpen;
  final VoidCallback onSeeAll;

  /// The cards' height, and how many lines of a headline they show.
  final double height;
  final int titleLines;

  /// The stories with the Top Story badge (the critical ones) come first, then
  /// the rest, each newest first.
  final bool topFirst;

  /// Where given, this many cards show at first and as many more come each
  /// time the row nears its end, until every story is in it. Else the first
  /// ten and no more.
  final int? batch;

  const PulseStories({
    super.key,
    required this.snap,
    required this.onOpen,
    required this.onSeeAll,
    this.height = 399,
    this.titleLines = 3,
    this.topFirst = false,
    this.batch,
    this.onRetry,
  });

  /// Asks for the stories again after they failed to load.
  final VoidCallback? onRetry;

  @override
  State<PulseStories> createState() => _PulseStoriesState();
}

class _PulseStoriesState extends State<PulseStories> {
  late int _shown = widget.batch ?? 10;

  /// Adds a batch when less than a card is left to the right.
  bool _more(ScrollNotification n, int total) {
    final batch = widget.batch;
    if (batch != null && _shown < total && n.metrics.extentAfter < 340) {
      setState(() => _shown += batch);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    pulseTone(context);
    final PulseStories(:snap, :onSeeAll, :height, :titleLines, :topFirst) =
        widget;
    final all = snap.data ?? const <NewsArticle>[];
    final ordered = topFirst
        ? [
            ...all.where(PulseEvent.isKey),
            ...all.where((a) => !PulseEvent.isKey(a)),
          ]
        : all;
    final list = ordered.take(_shown).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        pulseTitle(
          tr('Latest Developments'),
          onSeeAll: list.isEmpty ? null : onSeeAll,
        ),
        SizedBox(
          height: height,
          child: snap.connectionState != ConnectionState.done
              ? _skeletons()
              // Not the same as having none: say so, and offer to ask again.
              : snap.hasError && widget.onRetry != null
              ? Center(
                  child: TextButton(
                    onPressed: widget.onRetry,
                    child: Text(
                      tr('Could not load the stories. Try again'),
                      style: pulseSans(22, color: pulseSoft),
                    ),
                  ),
                )
              : list.isEmpty
              ? Center(
                  child: Text(
                    tr('No updates yet.'),
                    style: pulseSans(22, color: pulseSoft),
                  ),
                )
              : NotificationListener<ScrollUpdateNotification>(
                  onNotification: (n) => _more(n, ordered.length),
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    // The row runs on to the screen's edge.
                    clipBehavior: Clip.none,
                    itemCount: list.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 14),
                    itemBuilder: (context, i) => _story(list, i),
                  ),
                ),
        ),
      ],
    );
  }

  /// Cards in the shape of the stories, with the app's passing light, while
  /// they load.
  Widget _skeletons() => Semantics(
    label: tr('Loading stories'),
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      physics: const NeverScrollableScrollPhysics(),
      clipBehavior: Clip.none,
      itemCount: 3,
      separatorBuilder: (_, _) => const SizedBox(width: 14),
      itemBuilder: (_, _) => Container(
        width: 340,
        clipBehavior: Clip.antiAlias,
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: pulseEdge, width: 1.5),
        ),
        decoration: BoxDecoration(
          color: pulseCard,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: PhotoLoading(ground: pulseEdge)),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 16, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Where the headline and the source will be.
                  SizedBox(
                    height: widget.titleLines * 31 + 7,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (var i = 0; i < widget.titleLines; i++)
                          _bar(i == widget.titleLines - 1 ? 200 : 300, 20),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(height: 27, child: _bar(150, 16)),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _bar(double width, double height) => Container(
    width: width,
    height: height,
    margin: const EdgeInsets.only(top: 5, bottom: 6),
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(borderRadius: BorderRadius.circular(6)),
    child: PhotoLoading(ground: pulseEdge),
  );

  Widget _story(List<NewsArticle> list, int i) {
    final a = list[i];
    final image = a.imageUrl ?? a.thumbnailUrl;
    final when = a.displayTime;
    final blank = ColoredBox(
      color: pulseEdge,
      child: Center(
        child: Icon(Icons.newspaper_rounded, color: pulseSoft, size: 48),
      ),
    );
    return SizedBox(
      width: 340,
      child: Material(
        color: pulseCard,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: pulseEdge, width: 1.5),
        ),
        child: InkWell(
          onTap: () => widget.onOpen(list, i),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: image == null
                    ? blank
                    : CachedNetworkImage(
                        imageUrl: image,
                        fit: BoxFit.cover,
                        memCacheWidth: 800,
                        errorWidget: (_, _, _) => blank,
                      ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      // A line of the headline is 31 high.
                      height: widget.titleLines * 31 + 7,
                      child: Text(
                        a.title,
                        maxLines: widget.titleLines,
                        overflow: TextOverflow.ellipsis,
                        style: pulseSans(
                          24,
                          weight: FontWeight.w700,
                          height: 1.3,
                        ),
                      ),
                    ),
                    if (a.summary.trim().isNotEmpty &&
                        a.summary.trim() != a.title.trim()) ...[
                      const SizedBox(height: 8),
                      Text(
                        a.summary.trim(),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: pulseSans(19, color: pulseSoft, height: 1.45),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            [
                              if (a.source.isNotEmpty) a.source,
                              if (when != null)
                                DateFormat('d MMM').format(when.toLocal()),
                            ].join(' · '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: pulseSans(
                              18,
                              color: pulseSoft,
                              weight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Icon(
                          Icons.arrow_forward_rounded,
                          size: 22,
                          color: pulseCyan,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

typedef PulseMoment = ({String date, String text});

/// The event's dates and what has happened, newest first, as one list.
///
/// What has happened is the record's `moments`, else the critical stories, else
/// the stories older than the ones on screen. The record's `agenda` (its dates
/// or fixtures) joins them, except on a day the moments already tell of.
({String title, List<PulseMoment> list}) pulseMoments(
  PulseEvent event,
  List<NewsArticle> stories, {
  int? limit = 10,
}) {
  List<PulseMoment> rows(String key) => [
    if (event.details[key] case final List<dynamic> raw)
      for (final m in raw)
        if (m is Map && m['text'] != null)
          (date: '${m['date'] ?? ''}', text: '${m['text']}'),
  ];
  var happened = rows('moments');
  var title = tr('Key Moments');
  if (happened.isEmpty) {
    final key = stories.where(PulseEvent.isKey).toList();
    // One or two critical stories do not make a timeline.
    final enough = key.length >= 3;
    final from = enough ? key : stories.skip(2);
    if (!enough) title = tr('Earlier Updates');
    happened = [
      for (final a in limit == null ? from : from.take(limit))
        (
          date: a.displayTime == null
              ? ''
              : DateFormat('d MMM y').format(a.displayTime!.toLocal()),
          text: a.title,
        ),
    ];
  }
  final agenda = rows('agenda');
  if (agenda.isEmpty) return (title: title, list: happened);

  // A date with no year, such as "Dec 11", is in the event's own.
  final year =
      event.start?.year ??
      int.tryParse(
        RegExp(r'\d{4}').stringMatch(happened.firstOrNull?.date ?? '') ?? '',
      ) ??
      DateTime.now().year;
  final told = {
    for (final m in happened)
      if (_when(m.date, year) case (final day, true)) day,
  };
  final merged = [...happened];
  for (final row in agenda) {
    final when = _when(row.date, year);
    if (when == null) {
      merged.add(row);
      continue;
    }
    final (at, exact) = when;
    if (exact && told.contains(at)) continue;
    // Written as the moments write a day, so the list reads as one.
    final date = exact && !row.date.contains('–')
        ? DateFormat('d MMM y').format(at)
        : row.date;
    // Before the first that is older, leaving the recorded order alone.
    final i = merged.indexWhere(
      (m) => _when(m.date, year)?.$1.isBefore(at) ?? false,
    );
    merged.insert(i < 0 ? merged.length : i, (date: date, text: row.text));
  }
  return (title: tr('Key Moments'), list: merged);
}

/// The day a written date stands for, and whether it names the day itself:
/// "1 Mar 2027", "Mar 1, 2027", "Dec 11", "Sep 11–12, 2027", "Feb 2022" or
/// "2027". Null where it is none of these.
(DateTime, bool)? _when(String date, int year) {
  const months = 'janfebmaraprmayjunjulaugsepoctnovdec';
  int? month(String? name) {
    if (name == null) return null;
    final at = months.indexOf(name.substring(0, 3).toLowerCase());
    return at < 0 || at % 3 != 0 ? null : at ~/ 3 + 1;
  }

  final words = date.trim();
  final dayFirst = RegExp(r'^(\d{1,2}) ([A-Za-z]{3,})(?: (\d{4}))?$')
      .firstMatch(words);
  final monthFirst = RegExp(
    r'^([A-Za-z]{3,}) (\d{1,2})(?:–\d{1,2})?(?:, (\d{4}))?$',
  ).firstMatch(words);
  final found = dayFirst ?? monthFirst;
  if (found != null) {
    final m = month(found[dayFirst != null ? 2 : 1]);
    if (m == null) return null;
    final d = int.parse(found[dayFirst != null ? 1 : 2]!);
    return (DateTime(int.tryParse(found[3] ?? '') ?? year, m, d), true);
  }
  final monthOnly = RegExp(r'^([A-Za-z]{3,}) (\d{4})$').firstMatch(words);
  if (monthOnly != null) {
    final m = month(monthOnly[1]);
    return m == null ? null : (DateTime(int.parse(monthOnly[2]!), m), false);
  }
  return RegExp(r'^\d{4}$').hasMatch(words)
      ? (DateTime(int.parse(words)), false)
      : null;
}

/// One line of a timeline: the date in a badge of one size, a ring with the
/// line on to the next, and what happened. It needs a bounded height.
Widget pulseTimelineRow(
  PulseMoment m, {
  required String newest,
  required bool last,
  double badge = 108,
  double badgeHeight = 30,
  double dateSize = 15,
  double textSize = 19,
  int? lines = 1,
  double gap = 0,
}) {
  // "13 DEC" for a day in the newest moment's year, else the date as recorded.
  final year = RegExp(r'\d{4}$').stringMatch(newest);
  final day = RegExp(r'^(\d{1,2} [A-Za-z]{3,}) (\d{4})$').firstMatch(m.date);
  final date = day != null && day[2] == year ? day[1]! : m.date;
  return Row(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Align(
        alignment: Alignment.topCenter,
        child: Container(
          width: badge,
          height: badgeHeight,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: pulseCyan.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(8),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              date.isEmpty ? '—' : date.toUpperCase(),
              style: pulseSans(
                dateSize,
                color: pulseCyan,
                weight: FontWeight.w800,
              ),
            ),
          ),
        ),
      ),
      const SizedBox(width: 14),
      Column(
        children: [
          Container(
            width: 14,
            height: 14,
            margin: EdgeInsets.only(top: badgeHeight / 2 - 7),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: pulseCyan, width: 3),
            ),
          ),
          if (!last) Expanded(child: Container(width: 2, color: pulseEdge)),
        ],
      ),
      const SizedBox(width: 16),
      Expanded(
        child: Padding(
          padding: EdgeInsets.only(top: 3, bottom: gap),
          child: Text(
            m.text,
            maxLines: lines,
            overflow: lines == null ? null : TextOverflow.ellipsis,
            style: pulseSans(textSize),
          ),
        ),
      ),
    ],
  );
}

/// Every moment, in a sheet, with a way on to all the stories. Paged,
/// one screen at a time, like the detail pages it opens from.
void showPulseMoments(
  BuildContext context,
  String title,
  List<PulseMoment> moments, {
  required VoidCallback onSeeAll,
}) {
  pulseTone(context);
  final compact = MediaQuery.sizeOf(context).height < 730;
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: pulseCard,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (sheet) => SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.78,
        child: PulseDetailPager(
          pages: [
            for (final chunk in pulseChunks(moments, compact ? 4 : 5))
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 62),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: pulseSerif(24, height: 1.2),
                    ),
                    const SizedBox(height: 14),
                    for (final m in chunk)
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              m.date,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: pulseSans(
                                12.5,
                                color: pulseCyan,
                                weight: FontWeight.w800,
                              ),
                            ),
                            Flexible(
                              child: Text(
                                m.text,
                                maxLines: compact ? 2 : 3,
                                overflow: TextOverflow.ellipsis,
                                style: pulseSans(15.5, height: 1.55),
                              ),
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 4),
                    OutlinedButton(
                      onPressed: () {
                        Navigator.of(sheet).pop();
                        onSeeAll();
                      },
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: pulseCyan),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      child: Text(
                        tr('All stories of this event'),
                        style: pulseSans(
                          14,
                          color: pulseCyan,
                          weight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

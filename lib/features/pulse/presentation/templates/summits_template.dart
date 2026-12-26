import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart' as fonts;
import 'package:intl/intl.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/widgets/loading_photo.dart';
import '../../../news/data/story_follows.dart';
import '../../../news/domain/entities/news_article.dart';
import '../../../news/presentation/widgets/follow_story_button.dart';
import '../../data/pulse_event.dart';
import '../pulse_embed.dart';
import '../pulse_parts.dart'
    show pulseArticle, pulseSans, pulseSerif, sharePulse;
import '../pulse_photo.dart';
import 'summit_icons.dart';
import 'summit_stories.dart';

// The one template for every topic under Summits: five pages side by side,
// drawn to its design on a canvas 850 wide and scaled to the phone. It is dark
// in both themes, as the design is.
//
// Every summit has the same pages; only the words and pictures differ, and
// they come from [summitStory]. A part with nothing to show is left out.
//   labels    {seeAll, newsFailed, noNews}
//   cover     {image, stats: [{icon, value, label}],
//              about: {title, text, image, more}}
//   india     {title, image, quote: {text, name, sub},
//              priorities: {title, items: [{icon, label}]},
//              why: {title, image,
//                    items: [{text}], points: [{icon, text}]}}
//   inside    {title, image, focusTitle, countriesTitle, guest,
//              focus: [{label, image, points: [{text}]}],
//              agenda: {title, text, items: [{date, text}]}}
//   changed   {title, text, items: [{icon, title, text, points: [{text}]}],
//              means: {title, items: [{icon, title, text}]}}
//   timeline  {coverage, title, items: [{date, text, points: [{text}]}], skip}
//             coverage names the news on top; skip has the ids of stories
//             that do not belong there
// An icon is a name summit_icons.dart draws, or a picture's address. Lists
// have no limit: more than the design shows go on in rows below, and the page
// is drawn smaller, as no page scrolls. Only the moments do, in their own room.
// The title, dates, place (`venue`), line under them (`about`) and countries
// (`participants` and `guests`, each {name, flag, image}) are always the
// record's own. A picture is an address, or a file shipped with the app
// (`assets/...`).

const _design = 850.0;
const _side = 34.0;

/// The most of the screen a details sheet takes when it opens.
const _half = 0.55;

/// From the buttons' line to the dots' in the design. What a phone has over
/// it, or lacks, is shared out: each part of a page says how much it takes.
const _drawn = 1340.0;

/// The most a page is pressed together; for a phone shorter still it is drawn
/// smaller.
const _least = -110.0;

/// The two colours of each icon, its light and its deep one.
const _colors = <String, (Color, Color)>{
  'people': (Color(0xFFC4B5FD), Color(0xFF8B5CF6)),
  'south': (Color(0xFFFDA4AF), Color(0xFFF43F5E)),
  'growth': (Color(0xFF93C5FD), Color(0xFF3B82F6)),
  'leaf': (Color(0xFF86EFAC), Color(0xFF22C55E)),
  'chip': (Color(0xFFF0ABFC), Color(0xFFD946EF)),
  'coins': (Color(0xFFFDE68A), Color(0xFFF59E0B)),
  'institution': (Color(0xFFFDBA74), Color(0xFFF97316)),
  'globe': (Color(0xFF67E8F9), Color(0xFF0EA5E9)),
  'handshake': (Color(0xFF5EEAD4), Color(0xFF14B8A6)),
  'bolt': (Color(0xFFFEF08A), Color(0xFFEAB308)),
  'food': (Color(0xFFBEF264), Color(0xFF84CC16)),
  'flag': (Color(0xFFFCA5A5), Color(0xFFEF4444)),
};

typedef _Json = Map<dynamic, dynamic>;

_Json _map(Object? v) => v is Map ? v : const {};
List<_Json> _list(Object? v) => [
  if (v is List)
    for (final e in v)
      if (e is Map) e,
];
String? _text(_Json of, String key) {
  final v = of[key];
  return v is String && v.trim().isNotEmpty ? v.trim() : null;
}

String? _image(_Json of) => _text(of, 'image');

const _ground = [Color(0xFF030E21), Color(0xFF010B17)];
const _ink = Colors.white;
const _soft = Color(0xFFA9C0CC);
const _cyan = Color(0xFF00EEF6);
const _edge = Color(0xFF263E53);
const _fill = [Color(0xFF07192A), Color(0xFF041522)];
const _litFill = [Color(0xFF01394C), Color(0xFF012A3A), Color(0xFF011C28)];

/// The Pulse's type at a width of the design's, whose letters are a little
/// taller than ours and closer together.
TextStyle _sans(
  double size, {
  Color? color,
  FontWeight weight = FontWeight.w500,
  double height = 1.35,
}) => pulseSans(
  size * 1.05,
  color: color ?? _ink,
  weight: weight,
  height: height / 1.05,
).copyWith(letterSpacing: size * -0.02);
TextStyle _serif(double size) => pulseSerif(
  size * 1.09,
  height: 1.1,
).copyWith(color: _ink, letterSpacing: size * -0.028);

/// A gap or a height of the design's, with its share of the phone's own.
Widget _gap(double height) => SizedBox(height: math.max(0, height));

class SummitsTemplate extends StatelessWidget {
  final PulseEvent event;
  final String dates;
  final Future<List<NewsArticle>> news;
  final VoidCallback? onRetry;
  final void Function(List<NewsArticle> news, int index) onOpen;
  final VoidCallback onSeeAll;

  const SummitsTemplate({
    super.key,
    required this.event,
    required this.dates,
    required this.news,
    this.onRetry,
    required this.onOpen,
    required this.onSeeAll,
  });

  _Json _part(String name) => _map(summitStory(event)[name]);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _ground.last,
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: _ground,
          ),
        ),
        child: LayoutBuilder(
          builder: (context, room) {
            final s = room.maxWidth / _design;
            final pad = MediaQuery.viewPaddingOf(context);
            final top = pad.top / s;
            final height = room.maxHeight / s;
            // Where the buttons' line runs, as near the clock as in the design.
            final bar = math.max(top + 8, top / 2 + 70);
            // Clear of the round button that rises from the app's menu. In the
            // feed the padding has already seen to that.
            final foot = pad.bottom / s + (PulseEmbed.of(context) ? 0 : 61);
            final spare = (height - foot - 30 - bar - _drawn).clamp(
              _least,
              240.0,
            );
            return AnnotatedRegion<SystemUiOverlayStyle>(
              value: SystemUiOverlayStyle.light,
              child: FittedBox(
                alignment: Alignment.topCenter,
                child: SizedBox(
                  width: _design,
                  height: height,
                  // The canvas is already sized to the screen.
                  child: MediaQuery.withNoTextScaling(
                    child: FutureBuilder<List<NewsArticle>>(
                      future: news,
                      builder: (context, snap) => Stack(
                        children: [
                          Positioned.fill(
                            bottom: foot,
                            child: _Pages([
                              ?_cover(context, bar, spare),
                              ?_india(context, bar, spare),
                              ?_inside(context, bar, spare),
                              ?_changed(context, bar, spare),
                              ?_timeline(context, bar, spare, snap),
                            ]),
                          ),
                          Positioned(
                            left: 30,
                            right: 20,
                            top: bar - 33,
                            child: _bar(context),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  // --------------------------------------------------------------- the parts

  /// Back, follow and share, over every page.
  Widget _bar(BuildContext context) => Row(
    children: [
      if (!PulseEmbed.of(context))
        _tap(
          Icons.arrow_back_rounded,
          tr('Back'),
          () => Navigator.of(context).maybePop(),
          color: _ink,
          size: 49,
        ),
      const Spacer(),
      ValueListenableBuilder(
        valueListenable: StoryFollows.follows,
        builder: (context, _, _) {
          final on = StoryFollows.isFollowing(event.incidentId);
          return _tap(
            on
                ? Icons.notifications_active_rounded
                : Icons.notifications_none_rounded,
            on ? tr('Unfollow this story') : tr('Follow this story'),
            () => toggleFollow(context, pulseArticle(event)),
            key: FollowStoryButton.buttonKey,
            color: on ? _cyan : _ink,
            size: 51,
          );
        },
      ),
      const SizedBox(width: 9),
      // Its own context, so the sheet knows where the button is.
      Builder(
        builder: (context) => _tap(
          Icons.ios_share_rounded,
          tr('Share'),
          () => sharePulse(context, [
            event.name,
            dates,
            _text(event.details, 'venue'),
          ], incidentId: event.incidentId),
          color: _ink,
          size: 49,
        ),
      ),
    ],
  );

  /// A page under the buttons.
  Widget _page(double bar, List<Widget> children) => Padding(
    padding: EdgeInsets.only(top: bar + 33),
    child: _FitPage(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    ),
  );

  static Widget _inset(Widget child) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: _side),
    child: child,
  );

  /// A page's name after its cyan mark.
  static Widget _title(String text) => Padding(
    padding: const EdgeInsets.fromLTRB(42, 9, _side, 0),
    child: _marked(text, 51, const Size(15, 54), 29),
  );

  /// The name of a part of a page, with a way to all of it where given.
  static Widget _heading(
    String text, {
    double size = 40,
    VoidCallback? onSeeAll,
    String? seeAll,
  }) => Padding(
    padding: const EdgeInsets.fromLTRB(39, 0, 30, 0),
    child: Row(
      children: [
        Expanded(child: _marked(text, size, const Size(14, 46), 25)),
        if (onSeeAll != null)
          InkWell(
            onTap: onSeeAll,
            borderRadius: BorderRadius.circular(20),
            child: Row(
              children: [
                Text(
                  tr(seeAll ?? 'See All'),
                  style: _sans(29, color: _cyan, weight: FontWeight.w600),
                ),
                Icon(Icons.chevron_right_rounded, color: _cyan, size: 50),
              ],
            ),
          ),
      ],
    ),
  );

  static Widget _marked(String text, double size, Size mark, double gap) => Row(
    children: [
      Container(
        width: mark.width,
        height: mark.height,
        margin: EdgeInsets.only(right: gap),
        decoration: BoxDecoration(
          color: _cyan,
          borderRadius: BorderRadius.circular(6),
        ),
      ),
      Expanded(
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: _serif(size),
        ),
      ),
    ],
  );

  /// The line under a page's name.
  static Widget _under(String text) => Padding(
    padding: const EdgeInsets.fromLTRB(48, 18, 62, 0),
    child: Text(
      text,
      maxLines: 3,
      overflow: TextOverflow.ellipsis,
      style: _sans(30.4, weight: FontWeight.w400, height: 1.25),
    ),
  );

  /// A picture that melts into the page along each of [fades].
  static Widget _melting(
    String? url,
    List<LinearGradient> fades, {
    Alignment alignment = Alignment.center,
  }) {
    if (url == null) return const SizedBox.shrink();
    // Within the edges of the fades: where both end together, a hairline of
    // the picture is left standing.
    Widget photo = Padding(
      padding: const EdgeInsets.fromLTRB(0, 2, 2, 2),
      child: _Photo(
        imageUrl: url,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        alignment: alignment,
        errorWidget: (_, _, _) => const SizedBox.shrink(),
      ),
    );
    for (final fade in fades) {
      photo = ShaderMask(
        blendMode: BlendMode.dstIn,
        shaderCallback: fade.createShader,
        child: photo,
      );
    }
    return photo;
  }

  /// Gone at [from], whole at [to]: how far each is across the picture, or
  /// down it.
  static LinearGradient _fade(double from, double to, {bool down = false}) {
    Alignment at(double v) =>
        down ? Alignment(0, v * 2 - 1) : Alignment(v * 2 - 1, 0);
    return LinearGradient(
      begin: at(from),
      end: at(to),
      colors: const [Colors.transparent, Colors.black],
    );
  }

  /// Each in its own two colours, light at the top; the signs of a date, a
  /// place and a quote stay cyan.
  ///
  /// An address in place of a name is a picture, shown as it is.
  static Widget _icon(Object? name, double size) {
    if ('$name'.startsWith('http')) {
      return CachedNetworkImage(
        imageUrl: '$name',
        width: size,
        height: size,
        fit: BoxFit.contain,
        errorWidget: (_, _, _) =>
            SummitIcon('', size: size * 0.8, color: _cyan),
      );
    }
    final colors = _colors['$name'];
    if (colors == null) return SummitIcon('$name', size: size, color: _cyan);
    return _tinted(
      colors,
      SummitIcon('$name', size: size, color: Colors.white),
    );
  }

  static Widget _tinted((Color, Color) colors, Widget icon) => ShaderMask(
    blendMode: BlendMode.srcIn,
    shaderCallback: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [colors.$1, colors.$2],
    ).createShader,
    child: icon,
  );

  /// An icon on a soft square of its own colour. Without a name it is a tick,
  /// in the colour whose turn it is.
  static Widget _badge(Object? name, double size, {int turn = 0}) {
    final colors = name == null
        ? _colors.values.elementAt(turn * 5 % _colors.length)
        : _colors['$name'] ?? (_cyan, _cyan);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.28),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            colors.$2.withValues(alpha: 0.34),
            colors.$2.withValues(alpha: 0.12),
          ],
        ),
      ),
      child: name == null
          ? _tinted(
              colors,
              Icon(Icons.check_rounded, size: size * 0.68, color: Colors.white),
            )
          : _icon(name, size * 0.64),
    );
  }

  /// An icon in a room of its own height, so the words under each are level.
  static Widget _iconOver(Object? name, double size, double room) => SizedBox(
    height: room,
    child: Center(child: _icon(name, size)),
  );

  /// A card; [lit] has the bright edge of the two that stand out.
  static Widget _card({
    required Widget child,
    bool lit = false,
    double round = 25,
    VoidCallback? onTap,
  }) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(round),
      boxShadow: lit
          ? [BoxShadow(color: _cyan.withValues(alpha: 0.3), blurRadius: 9)]
          : null,
    ),
    child: Material(
      color: _fill.last,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(round),
        side: BorderSide(color: lit ? _cyan : _edge, width: lit ? 3 : 2.2),
      ),
      child: Ink(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: lit ? Alignment.topLeft : Alignment.topCenter,
            end: lit ? Alignment.bottomRight : Alignment.bottomCenter,
            colors: lit ? _litFill : _fill,
          ),
        ),
        child: InkWell(onTap: onTap, child: child),
      ),
    ),
  );

  /// Cards side by side, one height: at least [height].
  static Widget _row(
    List<Widget> cards, {
    required double height,
    double gap = 15,
  }) => _inset(
    ConstrainedBox(
      constraints: BoxConstraints(minHeight: height),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: gap,
          children: [for (final card in cards) Expanded(child: card)],
        ),
      ),
    ),
  );

  /// As many rows of four as the cards need; the last ones share its width.
  static List<Widget> _rows(List<Widget> cards, {required double height}) => [
    for (var i = 0; i < cards.length; i += 4) ...[
      if (i > 0) const SizedBox(height: 15),
      _row(cards.skip(i).take(4).toList(), height: height),
    ],
  ];

  static Widget _centred(String text, TextStyle style, {int lines = 4}) => Text(
    text,
    maxLines: lines,
    overflow: TextOverflow.ellipsis,
    textAlign: TextAlign.center,
    style: style,
  );

  /// An arrow in a box of about its own width, [right] of a card's edge.
  static Widget _chevron(double right) => Container(
    width: 34,
    height: 66,
    margin: EdgeInsets.only(right: right),
    child: OverflowBox(
      maxWidth: 66,
      child: Icon(Icons.chevron_right_rounded, color: _cyan, size: 66),
    ),
  );

  // --------------------------------------------------------------- the pages

  Widget? _cover(BuildContext context, double bar, double spare) {
    final cover = _part('cover');
    if (cover.isEmpty) return null;
    final name = event.name.trim();
    final year = RegExp(r'\s(\d{4})$').firstMatch(name);
    final head = year == null ? name : name.substring(0, year.start);
    final size = head.length > 14 ? 72.0 : 102.0;
    final text = _text(event.details, 'about') ?? event.tagline;
    final venue = _text(event.details, 'venue');
    final about = _map(cover['about']);
    final more = _text(about, 'more');
    final stats = _list(cover['stats']);
    // Keeps a word readable where it runs on over the photograph.
    final halo = [
      for (final blur in const [8.0, 24.0])
        Shadow(color: _ground.first, blurRadius: blur),
    ];
    final fact = _sans(29.8, weight: FontWeight.w600).copyWith(shadows: halo);
    return _FitPage(
      child: Stack(
        children: [
          // Its foot goes under the dates and the line below them, wherever
          // those come to be.
          Positioned(
            left: 0,
            right: -2,
            top: -2,
            height: bar + 732 + spare * 0.34,
            child: _melting(
              _image(cover) ?? event.imageUrl ?? event.picture,
              [
                // Artwork made for this page is dark where the words go; a
                // photograph is not, so it gives way to them sooner.
                if (_text(cover, 'image') != null) ...[
                  _fade(1, 0.77, down: true),
                  _fade(-0.15, 0.45),
                ] else ...[
                  _fade(0.88, 0.6, down: true),
                  _fade(0, 0.75),
                ],
                // The buttons are bare, so the sky behind them is dark.
                _fade(-0.04, 0.12, down: true),
              ],
              alignment: Alignment.bottomRight,
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _gap(bar + 132 + spare * 0.12),
              _gap(46 + spare * 0.08),
              Padding(
                padding: const EdgeInsets.only(left: 53, right: 300),
                child: Text.rich(
                  TextSpan(
                    text: head.split(' ').length == 2
                        ? head.replaceFirst(' ', '\n')
                        : head,
                    children: [
                      if (year != null)
                        TextSpan(
                          text: '\n${year.group(1)}',
                          style: TextStyle(
                            color: _cyan,
                            fontSize: 115,
                            height: 1.01,
                          ),
                        ),
                    ],
                  ),
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                  style: fonts.GoogleFonts.lora(
                    textStyle: pulseSerif(
                      size,
                      height: 0.92,
                    ).copyWith(color: _ink),
                    fontWeight: FontWeight.w700,
                    fontStyle: FontStyle.italic,
                  ).copyWith(shadows: halo),
                ),
              ),
              _gap(36 + spare * 0.14),
              Container(
                height: 42,
                padding: const EdgeInsets.symmetric(horizontal: 53),
                child: Row(
                  children: [
                    if (dates.isNotEmpty) ...[
                      _icon('calendar', 39),
                      const SizedBox(width: 20),
                      // "Dec 13 – 15, 2026", with room round the dash.
                      Text(
                        dates.replaceAll(RegExp(r'\s*–\s*'), ' – '),
                        style: fact,
                      ),
                    ],
                    if (dates.isNotEmpty && venue != null)
                      Container(
                        width: 2,
                        height: 38,
                        margin: const EdgeInsets.symmetric(horizontal: 38),
                        color: _ink.withValues(alpha: 0.55),
                      ),
                    if (venue != null) ...[
                      _icon('pin', 31),
                      const SizedBox(width: 20),
                      Flexible(
                        child: Text(
                          venue,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: fact,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (text != null) ...[
                _gap(44 + spare * 0.12),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 54),
                  child: Text(
                    text,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: _sans(32.8, weight: FontWeight.w400, height: 1.27),
                  ),
                ),
              ],
              if (stats.isNotEmpty) ...[
                _gap(35 + spare * 0.14),
                ..._rows(height: 224 + spare * 0.1, [
                  for (final stat in stats)
                    _card(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Column(
                          children: [
                            _gap(23 + spare * 0.04),
                            _iconOver(stat['icon'], 59, 59),
                            _gap(14 + spare * 0.01),
                            SizedBox(
                              height: 55,
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  '${stat['value'] ?? ''}',
                                  style: _sans(
                                    43,
                                    weight: FontWeight.w700,
                                    height: 1.21,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 7),
                            _centred(
                              '${stat['label'] ?? ''}',
                              _sans(24.6, height: 1.24),
                              lines: 2,
                            ),
                            const SizedBox(height: 6),
                          ],
                        ),
                      ),
                    ),
                ]),
              ],
              if (_text(about, 'title') case final title?) ...[
                _gap(39 + spare * 0.14),
                _inset(
                  _card(
                    lit: true,
                    round: 30,
                    onTap: more == null
                        ? null
                        : () => _sheet(context, title, [
                            Text(more, style: _sans(15, height: 1.5)),
                          ]),
                    child: SizedBox(
                      height: 240 + spare * 0.06,
                      child: Row(
                        children: [
                          const SizedBox(width: 34),
                          if (_image(about) case final image?)
                            Padding(
                              padding: const EdgeInsets.only(top: 8, right: 36),
                              child: ClipOval(
                                child: _Photo(
                                  imageUrl: image,
                                  fit: BoxFit.cover,
                                  width: 225,
                                  height: 225,
                                  errorWidget: (_, _, _) => _icon('globe', 180),
                                ),
                              ),
                            ),
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: _serif(44),
                                      ),
                                    ),
                                    if (more != null) _chevron(15),
                                  ],
                                ),
                                const SizedBox(height: 11),
                                Padding(
                                  padding: const EdgeInsets.only(right: 24),
                                  child: Text(
                                    _text(about, 'text') ?? '',
                                    maxLines: 3,
                                    overflow: TextOverflow.ellipsis,
                                    style: _sans(
                                      29.5,
                                      weight: FontWeight.w400,
                                      height: 1.32,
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
                ),
              ],
              const SizedBox(height: 16),
            ],
          ),
        ],
      ),
    );
  }

  Widget? _india(BuildContext context, double bar, double spare) {
    final india = _part('india');
    if (india.isEmpty) return null;
    final quote = _map(india['quote']);
    final priorities = _map(india['priorities']);
    final why = _map(india['why']);
    final points = _list(why['items']);
    final more = _list(why['points']);
    final mark = SummitIcon('quote', size: 37, color: const Color(0xFF9AA5B5));
    final items = _list(priorities['items']);
    return _page(bar, [
      SizedBox(
        height: 528 + spare * 0.42,
        child: Stack(
          children: [
            Positioned(
              left: 0,
              top: 40,
              bottom: 18,
              width: 570,
              child: _melting(_image(india), [
                _fade(1, 0.87, down: true),
                _fade(0, 0.15, down: true),
                _fade(0.95, 0.86),
                // Along the head and the shoulder of a portrait: the words are
                // at the top right.
                const LinearGradient(
                  begin: Alignment(0.556, -0.331),
                  end: Alignment(0.47, -0.298),
                  colors: [Colors.transparent, Colors.black],
                ),
              ]),
            ),
            _title(_text(india, 'title') ?? ''),
            if (_text(quote, 'text') case final words?)
              Positioned(
                left: 476,
                right: 22,
                top: 111 + spare * 0.2,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    mark,
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 8),
                          Text(
                            words,
                            maxLines: 6,
                            overflow: TextOverflow.ellipsis,
                            style: _sans(
                              35,
                              weight: FontWeight.w400,
                              height: 1.42,
                            ),
                          ),
                          Container(
                            alignment: Alignment.centerRight,
                            padding: const EdgeInsets.only(right: 20),
                            child: RotatedBox(quarterTurns: 2, child: mark),
                          ),
                          const SizedBox(height: 14),
                          if (_text(quote, 'name') case final name?)
                            Text(
                              '— $name',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: _sans(24.6, weight: FontWeight.w600),
                            ),
                          if (_text(quote, 'sub') case final sub?)
                            Text(
                              sub,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: _sans(24.4),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
      if (_text(priorities, 'title') case final title?) ...[
        _heading(title),
        _gap(21 + spare * 0.06),
        ..._rows(height: 223 + spare * 0.12, [
          for (final item in items)
            _card(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Column(
                  children: [
                    _gap(20 + spare * 0.05),
                    _iconOver(item['icon'], 68, 70),
                    _gap(17 + spare * 0.01),
                    _centred(
                      '${item['label'] ?? ''}',
                      // A long word gets smaller letters, not a break in it.
                      _sans(
                        '${item['label'] ?? ''}'
                                .split(RegExp(r'\s'))
                                .any((word) => word.length > 12)
                            ? 22
                            : 25.5,
                        height: 1.31,
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                ),
              ),
            ),
        ]),
      ],
      if (points.isNotEmpty) ...[
        _gap(41 + spare * 0.14),
        _inset(
          _card(
            lit: true,
            round: 30,
            onTap: more.isEmpty
                ? null
                : () => _showPoints(context, _text(why, 'title') ?? '', more),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: 364 + spare * 0.14),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      width: 236,
                      child: _Behind(_melting(_image(why), [_fade(1, 0.93)])),
                    ),
                    const SizedBox(width: 28),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _gap(22 + spare * 0.02),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  _text(why, 'title') ?? '',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: _serif(35),
                                ),
                              ),
                              if (more.isNotEmpty) _chevron(21),
                            ],
                          ),
                          _gap(11 + spare * 0.02),
                          for (final point in points)
                            Container(
                              constraints: BoxConstraints(
                                minHeight:
                                    (points.length > 4 ? 52 : 57) +
                                    spare * 0.02,
                              ),
                              padding: const EdgeInsets.only(right: 14),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.check_circle_rounded,
                                    color: _cyan,
                                    size: 45,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      '${point['text'] ?? ''}',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: _sans(22.8, height: 1.22),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          const SizedBox(height: 12),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
      const SizedBox(height: 16),
    ]);
  }

  Widget? _inside(BuildContext context, double bar, double spare) {
    final inside = _part('inside');
    if (inside.isEmpty) return null;
    final focus = _list(inside['focus']);
    final agenda = _map(inside['agenda']);
    final days = _list(agenda['items']);
    final countries = [
      for (final c in _list(event.details['participants'])) (c, false),
      for (final c in _list(event.details['guests'])) (c, true),
    ];
    final countriesTitle =
        '${tr(_text(inside, 'countriesTitle') ?? 'Participating Countries')}'
        ' (${countries.length})';
    return _page(bar, [
      SizedBox(
        height: 422 + spare * 0.36,
        child: Stack(
          children: [
            Positioned.fill(
              top: 70,
              right: -2,
              child: _melting(_image(inside), [
                _fade(1, 0.84, down: true),
                _fade(-0.02, 0.1, down: true),
              ]),
            ),
            _title(_text(inside, 'title') ?? ''),
          ],
        ),
      ),
      if (focus.isNotEmpty) ...[
        _gap(2 + spare * 0.05),
        _heading(tr(_text(inside, 'focusTitle') ?? 'Key Focus Areas')),
        _gap(20 + spare * 0.05),
        for (var i = 0; i < focus.length; i += 3) ...[
          if (i > 0) _gap(18 + spare * 0.02),
          _inset(
            Row(
              spacing: 18,
              children: [
                for (var j = i; j < i + 3; j++)
                  Expanded(
                    child: j < focus.length
                        ? _focus(context, focus[j], 194 + spare * 0.09)
                        : const SizedBox.shrink(),
                  ),
              ],
            ),
          ),
        ],
      ],
      if (countries.isNotEmpty) ...[
        _gap(31 + spare * 0.09),
        _heading(
          countriesTitle,
          size: 36,
          seeAll: _text(_part('labels'), 'seeAll'),
          onSeeAll: () => _showCountries(
            context,
            countriesTitle,
            tr(_text(inside, 'guest') ?? 'Guest'),
            countries,
          ),
        ),
        _gap(21 + spare * 0.04),
        // Every country, swiped along; the last one in view is cut off, to
        // show that there are more.
        SizedBox(
          height: 102,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: _side),
            itemCount: countries.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (_, i) => _country(countries[i].$1),
          ),
        ),
      ],
      if (_text(agenda, 'title') case final title?) ...[
        _gap(34 + spare * 0.1),
        _inset(
          _card(
            round: 30,
            onTap: days.isEmpty
                ? null
                : () => _sheet(context, title, [
                    for (final day in days) _sheetLine(day),
                  ]),
            child: Container(
              constraints: BoxConstraints(minHeight: 116 + spare * 0.04),
              padding: const EdgeInsets.only(left: 30),
              child: Row(
                children: [
                  Container(
                    width: 77,
                    height: 77,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: const Color(0xFF2F5168),
                        width: 2,
                      ),
                    ),
                    child: _icon('calendar', 46),
                  ),
                  const SizedBox(width: 35),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: _sans(31, weight: FontWeight.w700),
                        ),
                        Text(
                          _text(agenda, 'text') ?? '',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: _sans(23.5),
                        ),
                      ],
                    ),
                  ),
                  if (days.isNotEmpty) _chevron(16),
                ],
              ),
            ),
          ),
        ),
      ],
      const SizedBox(height: 16),
    ]);
  }

  /// A topic's picture with its name on a dark band, white by day too.
  static Widget _focus(BuildContext context, _Json item, double height) {
    final points = _list(item['points']);
    final tile = _tile(item, height);
    if (points.isEmpty) return tile;
    return Semantics(
      button: true,
      child: GestureDetector(
        onTap: () => _showPoints(
          context,
          '${item['label'] ?? ''}'.replaceAll('\n', ' '),
          points,
        ),
        child: tile,
      ),
    );
  }

  static Widget _tile(_Json item, double height) => Container(
    height: height,
    clipBehavior: Clip.antiAlias,
    foregroundDecoration: BoxDecoration(
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: const Color(0xFF3D586C), width: 2.2),
    ),
    decoration: BoxDecoration(
      color: const Color(0xFF0B2233),
      borderRadius: BorderRadius.circular(22),
      boxShadow: null,
    ),
    child: Stack(
      fit: StackFit.expand,
      children: [
        if (_image(item) case final image?)
          _Photo(
            imageUrl: image,
            fit: BoxFit.cover,
            errorWidget: (_, _, _) => const SizedBox.shrink(),
          ),
        Align(
          alignment: Alignment.bottomCenter,
          child: Container(
            height: height * 0.445,
            alignment: Alignment.center,
            padding: const EdgeInsets.fromLTRB(8, 12, 8, 0),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xD903070B), Color(0xF703080C)],
              ),
            ),
            child: _centred(
              '${item['label'] ?? ''}',
              _sans(
                25.4,
                color: Colors.white,
                weight: FontWeight.w600,
                height: 1.3,
              ),
              lines: 2,
            ),
          ),
        ),
      ],
    ),
  );

  /// A country's flag over its name.
  static Widget _country(_Json country) => SizedBox(
    width: 118,
    child: Column(
      children: [
        Container(
          width: 96,
          height: 64,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(13)),
          child: switch (_image(country)) {
            final image? => _Photo(
              imageUrl: image,
              fit: BoxFit.cover,
              errorWidget: (_, _, _) => _emoji('${country['flag'] ?? ''}'),
            ),
            _ => _emoji('${country['flag'] ?? ''}'),
          },
        ),
        const SizedBox(height: 8),
        // A long name gets smaller letters rather than being cut.
        SizedBox(
          height: 28,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text('${country['name'] ?? ''}', style: _sans(19.5)),
          ),
        ),
      ],
    ),
  );

  /// A flag emoji drawn larger than its box, as the glyph has room round it.
  static Widget _emoji(String flag) => OverflowBox(
    maxWidth: 200,
    maxHeight: 200,
    child: Text(flag, style: const TextStyle(fontSize: 92, height: 1.1)),
  );

  Widget? _changed(BuildContext context, double bar, double spare) {
    final changed = _part('changed');
    if (changed.isEmpty) return null;
    final means = _map(changed['means']);
    final boxes = _list(means['items']);
    final outcomes = _list(changed['items']);
    return _page(bar, [
      _title(_text(changed, 'title') ?? ''),
      if (_text(changed, 'text') case final text?) _under(text),
      _gap(22 + spare * 0.07),
      for (final (i, item) in outcomes.indexed) ...[
        if (i > 0) _gap(12 + spare * 0.012),
        _inset(_outcome(context, item, 99 + spare * 0.05)),
      ],
      if (_text(means, 'title') case final title?) ...[
        _gap(34 + spare * 0.1),
        _heading(title),
        for (var i = 0; i < boxes.length; i += 3) ...[
          _gap(i == 0 ? 17 + spare * 0.05 : 16 + spare * 0.02),
          _row(height: 172 + spare * 0.07, gap: 16, [
            for (final item in boxes.skip(i).take(3)) _meaning(item, spare),
          ]),
        ],
      ],
      const SizedBox(height: 16),
    ]);
  }

  /// One thing the summit settled; a tap opens what is behind it.
  static Widget _outcome(BuildContext context, _Json item, double height) {
    final title = '${item['title'] ?? ''}';
    final points = _list(item['points']);
    return _card(
      onTap: points.isEmpty ? null : () => _showPoints(context, title, points),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: height),
        child: Row(
          children: [
            SizedBox(
              width: 118,
              child: Center(child: _badge(item['icon'], 76)),
            ),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _sans(29, weight: FontWeight.w700, height: 1.3),
                  ),
                  Text(
                    '${item['text'] ?? ''}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: _sans(23.5, height: 1.3),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            if (points.isNotEmpty) _chevron(16),
          ],
        ),
      ),
    );
  }

  static Widget _meaning(_Json item, double spare) => _card(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(
        children: [
          _gap(9 + spare * 0.03),
          _badge(item['icon'], 56),
          const SizedBox(height: 3),
          _centred(
            '${item['title'] ?? ''}',
            _sans(25.5, weight: FontWeight.w600, height: 1.3),
            lines: 1,
          ),
          const SizedBox(height: 2),
          _centred(
            '${item['text'] ?? ''}',
            _sans(21.5, height: 1.28),
            lines: 2,
          ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );

  Widget? _timeline(
    BuildContext context,
    double bar,
    double spare,
    AsyncSnapshot<List<NewsArticle>> snap,
  ) {
    final timeline = _part('timeline');
    if (timeline.isEmpty) return null;
    final items = _list(timeline['items']);
    final skip = timeline['skip'];
    final cards = _headlines([
      for (final story in snap.data ?? const <NewsArticle>[])
        if (skip is! List || !skip.contains(story.id)) story,
    ]);
    return Padding(
      padding: EdgeInsets.only(top: bar + 33),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _heading(
            _text(timeline, 'coverage') ?? tr('Latest Developments'),
            size: 50,
            seeAll: _text(_part('labels'), 'seeAll'),
            onSeeAll: onSeeAll,
          ),
          _gap(22 + spare * 0.03),
          _Coverage(
            snap: snap,
            stories: cards,
            card: _story,
            onOpen: onOpen,
            onRetry: onRetry,
            failed: _text(_part('labels'), 'newsFailed'),
            none: _text(_part('labels'), 'noNews'),
          ),
          if (items.isNotEmpty) ...[
            _gap(34 + spare * 0.05),
            _heading(_text(timeline, 'title') ?? ''),
            _gap(12 + spare * 0.02),
            // Only the moments scroll, under what stays in place above them.
            Expanded(
              child: ShaderMask(
                blendMode: BlendMode.dstIn,
                shaderCallback: _fade(1, 0.93, down: true).createShader,
                child: ListView.builder(
                  key: const PageStorageKey('summit-moments'),
                  padding: const EdgeInsets.only(bottom: 50),
                  itemCount: items.length,
                  itemBuilder: (context, i) => _moment(
                    context,
                    items[i],
                    height: 107 + spare * 0.03,
                    first: i == 0,
                    last: i == items.length - 1,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Every critical story, newest first; the newest of the major ones follow
  /// where there are fewer than ten.
  static List<NewsArticle> _headlines(List<NewsArticle> all) {
    final critical = all.where(PulseEvent.isKey).toList();
    final chosen = [
      ...critical,
      ...all
          .where((a) => a.impact.isMajor && !PulseEvent.isKey(a))
          .take(math.max(0, 10 - critical.length)),
    ];
    return chosen.isEmpty ? all.take(10).toList() : chosen;
  }

  /// A day on the line; a tap opens what happened, point by point.
  Widget _moment(
    BuildContext context,
    _Json item, {
    required double height,
    required bool first,
    required bool last,
  }) {
    final text = '${item['text'] ?? ''}';
    final points = _list(item['points']);
    return InkWell(
      onTap: points.isEmpty
          ? null
          : () => _showPoints(context, text.replaceAll('\n', ' '), points),
      child: CustomPaint(
        painter: _MomentPainter(
          first: first,
          last: last,
          line: _cyan,
          edge: const Color(0xFF1B354B),
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: height),
          child: Row(
            children: [
              Container(
                width: 152,
                height: 60,
                margin: const EdgeInsets.only(left: 110, right: 30),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xFF11263A),
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(color: _edge, width: 2.2),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '${item['date'] ?? ''}',
                    style: _sans(28, weight: FontWeight.w700),
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  text,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: _sans(26.5, weight: FontWeight.w600, height: 1.35),
                ),
              ),
              const SizedBox(width: 34),
            ],
          ),
        ),
      ),
    );
  }

  /// A news story as a card: its picture over its headline.
  static Widget _story(NewsArticle story, VoidCallback open) {
    final image = story.imageUrl ?? story.thumbnailUrl;
    final when = story.displayTime;
    final blank = ColoredBox(
      color: _edge,
      child: Icon(Icons.newspaper_rounded, color: _soft, size: 44),
    );
    return _card(
      onTap: open,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 146,
            width: double.infinity,
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(23),
              ),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (image == null)
                    blank
                  else
                    CachedNetworkImage(
                      imageUrl: image,
                      fit: BoxFit.cover,
                      alignment: Alignment.topCenter,
                      memCacheWidth: 500,
                      errorWidget: (_, _, _) => blank,
                    ),
                  if (story.impact.isCritical)
                    Positioned(
                      left: 9,
                      top: 9,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFDC2626),
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          story.impact.label,
                          style: _sans(
                            16,
                            color: Colors.white,
                            weight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 11, 11, 11),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      story.title,
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                      style: _sans(22, weight: FontWeight.w600, height: 1.26),
                    ),
                  ),
                  Text(
                    [
                      if (when != null)
                        DateFormat('d MMM').format(when.toLocal()),
                      if (story.source.isNotEmpty) story.source,
                    ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _sans(
                      18,
                      weight: FontWeight.w400,
                      height: 1.2,
                      color: const Color(0xFFC3CBD3),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------- the sheets

  /// Opens as tall as what it says, and half way up at most. Pulled up it shows
  /// the rest; pulled down, or with a tap outside it, it closes.
  static void _sheet(BuildContext context, String title, List<Widget> body) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: _fill.first,
      isScrollControlled: true,
      useSafeArea: true,
      clipBehavior: Clip.antiAlias,
      builder: (_) => _Details(title, body),
    );
  }

  /// Short lines that are quick to read, each with its icon or a tick.
  static void _showPoints(
    BuildContext context,
    String title,
    List<_Json> points,
  ) => _sheet(context, title, [
    for (final (i, point) in points.indexed)
      Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Row(
          children: [
            _badge(point['icon'], 36, turn: i),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                '${point['text'] ?? ''}',
                style: pulseSans(15.5, color: _ink, height: 1.3),
              ),
            ),
          ],
        ),
      ),
  ]);

  static Widget _sheetLine(_Json day) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${day['date'] ?? ''}',
          style: pulseSans(12, color: _cyan, weight: FontWeight.w700),
        ),
        Text('${day['text'] ?? ''}', style: pulseSans(15, color: _ink)),
      ],
    ),
  );

  static void _showCountries(
    BuildContext context,
    String title,
    String guestLabel,
    List<(_Json, bool)> all,
  ) => _sheet(context, title, [
    Wrap(
      spacing: 8,
      runSpacing: 10,
      children: [
        for (final (country, guest) in all)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(99),
              border: Border.all(color: _edge),
            ),
            child: Text.rich(
              TextSpan(
                text: '${country['flag'] ?? ''} ${country['name'] ?? ''}',
                children: [
                  if (guest)
                    TextSpan(
                      text: '  $guestLabel',
                      style: TextStyle(color: _cyan, fontSize: 11),
                    ),
                ],
              ),
              style: pulseSans(14, color: _ink),
            ),
          ),
      ],
    ),
  ]);
}

/// What a details sheet holds. It is measured before it slides in, so that a
/// short one leaves no empty room.
class _Details extends StatefulWidget {
  final String title;
  final List<Widget> body;
  const _Details(this.title, this.body);

  @override
  State<_Details> createState() => _DetailsState();
}

class _DetailsState extends State<_Details> {
  final _header = GlobalKey();
  final _content = GlobalKey();
  double? _height;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final header = _header.currentContext?.size?.height;
      final content = _content.currentContext?.size?.height;
      if (!mounted || header == null || content == null) return;
      setState(() => _height = header + content);
    });
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, room) {
      final height = _height;
      final full = height == null
          ? 1.0
          : ((height + MediaQuery.paddingOf(context).bottom) / room.maxHeight)
                .clamp(0.1, 1.0);
      final open = full < _half ? full : _half;
      return DraggableScrollableSheet(
        key: ValueKey(full),
        expand: false,
        initialChildSize: open,
        minChildSize: open / 2,
        maxChildSize: full,
        snap: true,
        snapSizes: [if (open < full) open],
        builder: (_, scroll) => SafeArea(
          top: false,
          // The handle and the title stay while the rest goes under them. They
          // are part of the list, so pulling them moves the sheet too.
          child: CustomScrollView(
            controller: scroll,
            slivers: [
              PinnedHeaderSliver(
                child: Container(
                  key: _header,
                  color: _fill.first,
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 36,
                          height: 4,
                          margin: const EdgeInsets.symmetric(vertical: 18),
                          decoration: BoxDecoration(
                            color: _soft,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      Text(
                        widget.title,
                        style: pulseSerif(22).copyWith(color: _ink),
                      ),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  key: _content,
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: widget.body,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// Fills the height its neighbours settle on, asking for none of its own: a
/// picture cannot say how tall it would be.
class _Behind extends StatelessWidget {
  final Widget child;
  const _Behind(this.child);

  @override
  Widget build(BuildContext context) =>
      Stack(children: [Positioned.fill(child: child)]);
}

/// A day's ring with the line on to the next, and the faint edge of its row:
/// round at the right, gone towards the left.
class _MomentPainter extends CustomPainter {
  final bool first, last;
  final Color line, edge;
  const _MomentPainter({
    required this.first,
    required this.last,
    required this.line,
    required this.edge,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final foot = size.height, middle = foot / 2;
    const left = 44.0, right = 828.0, round = 24.0;
    final row = Path()
      ..moveTo(left, 0)
      ..lineTo(right - round, 0)
      ..quadraticBezierTo(right, 0, right, round)
      ..lineTo(right, foot - round)
      ..quadraticBezierTo(right, foot, right - round, foot)
      ..lineTo(left, foot);
    canvas.drawPath(
      row,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..shader = LinearGradient(
          colors: [
            edge.withValues(alpha: 0.35),
            edge,
            edge,
            edge.withValues(alpha: 0.45),
          ],
          stops: const [0, 0.35, 0.9, 1],
        ).createShader(const Rect.fromLTRB(left, 0, right, 1)),
    );
    const x = 62.5;
    final thread = Paint()
      ..color = line
      ..strokeWidth = 4.4;
    if (!first) {
      canvas.drawLine(const Offset(x, 0), Offset(x, middle - 16), thread);
    }
    if (!last) canvas.drawLine(Offset(x, middle + 16), Offset(x, foot), thread);
    canvas.drawCircle(
      Offset(x, middle),
      13.2,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 9
        ..color = line,
    );
  }

  @override
  bool shouldRepaint(_MomentPainter old) =>
      old.first != first ||
      old.last != last ||
      old.line != line ||
      old.edge != edge;
}

/// A button over a page's picture.
Widget _tap(
  IconData icon,
  String label,
  VoidCallback onTap, {
  Key? key,
  required Color color,
  required double size,
}) => Semantics(
  button: true,
  label: label,
  child: InkResponse(
    key: key,
    onTap: onTap,
    radius: 40,
    child: SizedBox(
      width: 66,
      height: 66,
      child: Icon(icon, color: color, size: size),
    ),
  ),
);

/// A picture shipped with the app, or one at an address.
class _Photo extends StatelessWidget {
  final String imageUrl;
  final BoxFit fit;
  final Alignment alignment;
  final double? width, height;
  final LoadingErrorWidgetBuilder? errorWidget;

  const _Photo({
    required this.imageUrl,
    required this.fit,
    this.alignment = Alignment.center,
    this.width,
    this.height,
    this.errorWidget,
  });

  @override
  Widget build(BuildContext context) => imageUrl.startsWith('assets/')
      ? Image.asset(
          imageUrl,
          fit: fit,
          alignment: alignment,
          width: width,
          height: height,
          errorBuilder: (context, error, _) =>
              errorWidget?.call(context, imageUrl, error) ??
              const SizedBox.shrink(),
        )
      : PulsePhoto(
          imageUrl: imageUrl,
          fit: fit,
          alignment: alignment,
          width: width,
          height: height,
          errorWidget: errorWidget,
        );
}

/// The pages side by side, with their dots under them.
class _Pages extends StatefulWidget {
  final List<Widget> pages;
  const _Pages(this.pages);

  @override
  State<_Pages> createState() => _PagesState();
}

class _PagesState extends State<_Pages> {
  final _controller = PageController();
  int _at = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.pages.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: PageView(
            controller: _controller,
            onPageChanged: (page) => setState(() => _at = page),
            children: widget.pages,
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < count; i++)
              Semantics(
                button: true,
                selected: i == _at,
                label: '${i + 1}/$count',
                child: GestureDetector(
                  key: ValueKey('pulse-dot-$i'),
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _controller.animateToPage(
                    i,
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeOut,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(10, 20, 10, 20),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: i == _at ? 28 : 20,
                      height: 20,
                      decoration: BoxDecoration(
                        color: i == _at
                            ? _cyan
                            : const Color(0xFFE2F0FF).withValues(alpha: 0.4),
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// The news in cards, swiped from left to right; says so while it loads, and
/// where there is none.
class _Coverage extends StatelessWidget {
  final AsyncSnapshot<List<NewsArticle>> snap;
  final List<NewsArticle> stories;
  final Widget Function(NewsArticle story, VoidCallback open) card;
  final void Function(List<NewsArticle> news, int index) onOpen;
  final VoidCallback? onRetry;
  final String? failed, none;

  const _Coverage({
    required this.snap,
    required this.stories,
    required this.card,
    required this.onOpen,
    this.onRetry,
    this.failed,
    this.none,
  });

  @override
  Widget build(BuildContext context) {
    Widget said(String text) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: _sans(27, color: _soft),
      ),
    );
    final loading = snap.connectionState != ConnectionState.done;
    // Not the same as having none: say so, and offer to ask again.
    if (!loading && snap.hasError && onRetry != null) {
      return TextButton(
        onPressed: onRetry,
        child: said(tr(failed ?? 'Could not load the stories. Try again')),
      );
    }
    if (!loading && stories.isEmpty) return said(tr(none ?? 'No updates yet.'));
    final strip = SizedBox(
      height: 306,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: _side),
        itemCount: loading ? 4 : stories.length,
        separatorBuilder: (_, _) => const SizedBox(width: 14),
        itemBuilder: (_, i) => SizedBox(
          width: 236,
          child: loading
              ? const PhotoLoading(ground: _edge)
              : card(stories[i], () => onOpen(stories, i)),
        ),
      ),
    );
    return loading
        ? Semantics(label: tr('Loading stories'), child: strip)
        : strip;
  }
}

/// A page drawn whole. What is taller than its room is laid out wider and made
/// smaller by as much, so it still goes from edge to edge.
class _FitPage extends SingleChildRenderObjectWidget {
  const _FitPage({required Widget super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderFitPage();
}

class _RenderFitPage extends RenderBox
    with RenderObjectWithChildMixin<RenderBox> {
  double _scale = 1;
  double _left = 0;

  @override
  void performLayout() {
    size = constraints.biggest;
    final child = this.child!;
    void lay(double width) => child.layout(
      BoxConstraints.tightFor(width: width),
      parentUsesSize: true,
    );
    lay(size.width);
    _scale = 1;
    // Wider, its words take fewer lines, so it is asked again.
    for (var i = 0; i < 3 && child.size.height * _scale > size.height; i++) {
      _scale = size.height / child.size.height;
      lay(size.width / _scale);
    }
    _scale = math.min(_scale, size.height / child.size.height);
    _left = (size.width - child.size.width * _scale) / 2;
  }

  Matrix4 get _transform => Matrix4.identity()
    ..translateByDouble(_left, 0, 0, 1)
    ..scaleByDouble(_scale, _scale, 1, 1);

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_scale == 1) {
      layer = null;
      context.paintChild(child!, offset);
      return;
    }
    layer = context.pushTransform(
      needsCompositing,
      offset,
      _transform,
      (context, offset) => context.paintChild(child!, offset),
      oldLayer: layer as TransformLayer?,
    );
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) =>
      transform.multiply(_transform);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      result.addWithPaintTransform(
        transform: _transform,
        position: position,
        hitTest: (result, position) =>
            child!.hitTest(result, position: position),
      );
}

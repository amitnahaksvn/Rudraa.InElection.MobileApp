import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/widgets/civic_widgets.dart';
import '../data/pulse_event.dart';
import '../data/pulse_story.dart';
import 'pulse_insight.dart';
import 'pulse_parts.dart';

// The editorial pages of a Pulse, drawn as one-screen insight designs.
//
// Each template is a complete phone screen at the reader's default text
// size: no scrolling, one focal point, colour-blocked surfaces (deep navy,
// warm cream, saffron, Civix teal) that the page carries in both app
// themes, like a printed magazine page. Layout is sized from the room
// available — hero, type and density step down on shorter phones and long
// server copy is capped with ellipsis rather than shrunk into illegibility.
// Only a very large accessibility text size (or a very short window) falls
// back to scrolling, where clipping would be the alternative.
const pulseNight = Color(0xFF03121B);

Color storyBackground(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
    ? pulseNight
    : civicColors(context).bg;

Color storyAccent(BuildContext context) => PulseInsight.accent(context);

/// The page for [card], with [pad] the room to leave for the device's edges,
/// the reader header and the page capsule.
class StoryTemplatePage extends StatefulWidget {
  final StoryCard card;
  final PulseEvent event;
  final EdgeInsets pad;
  final VoidCallback onExplore;
  final Widget Function(BuildContext, String, double)? photoBuilder;

  const StoryTemplatePage({
    super.key,
    required this.card,
    required this.event,
    required this.pad,
    required this.onExplore,
    this.photoBuilder,
  });

  @override
  State<StoryTemplatePage> createState() => _StoryTemplatePageState();
}

class _StoryTemplatePageState extends State<StoryTemplatePage> {
  Set<String> _failed = const {};

  @override
  void didUpdateWidget(StoryTemplatePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.card != widget.card) _failed = const {};
  }

  void _photoFailed(String url) {
    // An unavailable photograph must not leave a large grey placeholder.
    // The hero collapses and the words take the room instead.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_failed.contains(url)) {
        setState(() => _failed = {..._failed, url});
      }
    });
  }

  @override
  Widget build(BuildContext context) => _StoryPhotoScope(
    builder: widget.photoBuilder,
    failed: _failed,
    onFailure: _photoFailed,
    child: switch (widget.card.template) {
      StoryTemplate.editorial => _Editorial(card: widget.card, pad: widget.pad),
      StoryTemplate.numbers => _Numbers(card: widget.card, pad: widget.pad),
      StoryTemplate.impact => _Impact(card: widget.card, pad: widget.pad),
      StoryTemplate.timeline => _Timeline(
        card: widget.card,
        event: widget.event,
        pad: widget.pad,
        onExplore: widget.onExplore,
      ),
      StoryTemplate.summit => _Summit(
        card: widget.card,
        event: widget.event,
        pad: widget.pad,
      ),
    },
  );
}

class _StoryPhotoScope extends InheritedWidget {
  final Widget Function(BuildContext, String, double)? builder;
  final Set<String> failed;
  final ValueChanged<String> onFailure;

  const _StoryPhotoScope({
    required this.builder,
    required this.failed,
    required this.onFailure,
    required super.child,
  });

  @override
  bool updateShouldNotify(_StoryPhotoScope oldWidget) =>
      oldWidget.builder != builder || oldWidget.failed != failed;
}

bool _hasPhoto(BuildContext context, String? url) =>
    url != null &&
    url.trim().isNotEmpty &&
    !(context
            .dependOnInheritedWidgetOfExactType<_StoryPhotoScope>()
            ?.failed
            .contains(url) ??
        false);

bool _photoFailed(BuildContext context, String? url) =>
    url != null &&
    (context
            .dependOnInheritedWidgetOfExactType<_StoryPhotoScope>()
            ?.failed
            .contains(url) ??
        false);

/// The icon a line names. Anything unknown is a small dot.
IconData storyIcon(String name) => switch (name) {
  'flag' => Icons.flag_rounded,
  'people' => Icons.groups_rounded,
  'globe' => Icons.public_rounded,
  'growth' => Icons.trending_up_rounded,
  'handshake' => Icons.handshake_rounded,
  'bolt' => Icons.bolt_rounded,
  'chip' => Icons.memory_rounded,
  'coins' => Icons.paid_rounded,
  'calendar' => Icons.calendar_month_rounded,
  'doc' => Icons.description_rounded,
  'target' => Icons.track_changes_rounded,
  'infra' => Icons.apartment_rounded,
  'train' => Icons.train_rounded,
  'home' => Icons.home_rounded,
  'flight' => Icons.flight_rounded,
  'health' => Icons.health_and_safety_rounded,
  'money' => Icons.payments_rounded,
  'clock' => Icons.schedule_rounded,
  'weather' => Icons.cloud_rounded,
  'fix' => Icons.handyman_rounded,
  'parliament' => Icons.account_balance_rounded,
  _ => Icons.circle,
};

String _headline(StoryCard card) =>
    card.title ?? (card.heading == null ? '' : tr(card.heading!));

/// How a page fits the screen it is on.
class _Fit {
  /// The window the page must fill, and the room inside the reader chrome.
  final double height, width, top, bottom;

  /// Type and spacing step with the window, within readable bounds.
  final double scale;

  /// A shorter phone: tighter hero, denser rows, fewer lines shown.
  final bool compact;

  /// Large accessibility text or a tiny window: scroll rather than clip.
  final bool scroll;

  /// The height the content is laid out at — the window itself, or taller
  /// when scrolling so grown text has somewhere to go.
  final double contentHeight;

  const _Fit({
    required this.height,
    required this.width,
    required this.top,
    required this.bottom,
    required this.scale,
    required this.compact,
    required this.scroll,
    required this.contentHeight,
  });

  factory _Fit.of(BuildContext context, BoxConstraints room, EdgeInsets pad) {
    final height = room.maxHeight.isFinite ? room.maxHeight : 844.0;
    final width = room.maxWidth.isFinite ? room.maxWidth : 390.0;
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    final scroll = textScale > 1.15 || height < 600;
    var scale = (height / 844).clamp(0.84, 1.0).toDouble();
    if (width < 350) scale *= 0.96;
    return _Fit(
      height: height,
      width: width,
      // The reader header floats over the page; the capsule floats under it.
      top: pad.top + 52,
      bottom: pad.bottom + 10,
      scale: scale,
      compact: height < 730,
      scroll: scroll,
      contentHeight: scroll
          ? math.max(height, 840 * textScale.clamp(1.0, 1.8).toDouble())
          : height,
    );
  }

  /// Lines a text may take on one screen; uncapped when scrolling.
  int? lines(int oneScreen) => scroll ? null : oneScreen;

  /// How many of [count] rows one screen shows; all of them when scrolling.
  int shown(int count, int cap) => scroll ? count : math.min(count, cap);

  double get gutter => width < 350 ? 20 : 25;

  /// Content never stretches past a comfortable measure on a tablet.
  double get measure => math.min(width, 620);
}

/// One template screen: a colour-blocked ground filling the window, with
/// the scrolling fallback only where [_Fit] asks for it.
class _Shell extends StatelessWidget {
  final EdgeInsets pad;
  final BoxDecoration ground;
  final Widget Function(BuildContext, _Fit) builder;

  const _Shell({
    required this.pad,
    required this.ground,
    required this.builder,
  });

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, room) {
      final fit = _Fit.of(context, room, pad);
      final page = SizedBox(
        height: fit.contentHeight,
        child: builder(context, fit),
      );
      return DecoratedBox(
        decoration: ground,
        child: fit.scroll
            ? SingleChildScrollView(child: page)
            : ClipRect(child: page),
      );
    },
  );
}

/// Centres content at a readable measure, inside the page gutter.
class _Measure extends StatelessWidget {
  final _Fit fit;
  final Widget child;

  const _Measure({required this.fit, required this.child});

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: fit.measure),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: fit.gutter),
        child: child,
      ),
    ),
  );
}

TextStyle _serif(
  BuildContext context,
  double size,
  Color color, {
  double height = 1.14,
  FontStyle? style,
}) => PulseInsight.headline(
  context,
  size: size,
  color: color,
).copyWith(height: height, fontStyle: style);

TextStyle _sans(
  BuildContext context,
  double size,
  Color color, {
  FontWeight weight = FontWeight.w400,
  double height = 1.45,
  double letterSpacing = 0,
}) => PulseInsight.body(
  context,
  size: size,
  color: color,
  weight: weight,
).copyWith(height: height, letterSpacing: letterSpacing);

/// A headline that steps down for long server copy, never below readable.
class _Headline extends StatelessWidget {
  final String text;
  final _Fit fit;
  final Color color;
  final double base;

  const _Headline(
    this.text, {
    required this.fit,
    required this.color,
    this.base = 28,
  });

  @override
  Widget build(BuildContext context) {
    final step = text.length > 72
        ? 0.78
        : text.length > 46
        ? 0.88
        : 1.0;
    return Semantics(
      header: true,
      child: Text(
        text,
        maxLines: fit.lines(3),
        overflow: fit.scroll ? null : TextOverflow.ellipsis,
        style: _serif(context, base * fit.scale * step, color),
      ),
    );
  }
}

/// The small label above a headline: "TRANSPORT · INDIA · EXPLAINER".
class _Kicker extends StatelessWidget {
  final String? text;
  final Color color;
  final bool pill;

  const _Kicker(this.text, {required this.color, this.pill = false});

  @override
  Widget build(BuildContext context) {
    if (text == null || text!.trim().isEmpty) return const SizedBox.shrink();
    final words = Text(
      text!.trim().toUpperCase(),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: _sans(
        context,
        11,
        pill ? PulseInsight.navy : color,
        weight: FontWeight.w800,
        height: 1.25,
        letterSpacing: 1.1,
      ),
    );
    if (pill) {
      return Align(
        alignment: Alignment.centerLeft,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: PulseInsight.amber,
            borderRadius: BorderRadius.circular(999),
          ),
          child: words,
        ),
      );
    }
    return Row(
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Flexible(child: words),
      ],
    );
  }
}

/// Source chips and, where it fits, how long the page takes to read.
class _Sources extends StatelessWidget {
  final List<String> sources;
  final _Fit fit;
  final Color chip, ink, soft;
  final String? trailing;

  const _Sources(
    this.sources, {
    required this.fit,
    required this.chip,
    required this.ink,
    required this.soft,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final named = [
      for (final source in sources)
        if (source.trim().isNotEmpty) source.trim(),
    ];
    if (named.isEmpty && trailing == null) return const SizedBox.shrink();
    return Row(
      children: [
        Expanded(
          child: Wrap(
            spacing: 7,
            runSpacing: 6,
            children: [
              for (final source in named.take(fit.scroll ? named.length : 2))
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: chip,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    source,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _sans(
                      context,
                      11.5,
                      ink,
                      weight: FontWeight.w600,
                      height: 1.25,
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (trailing != null) ...[
          const SizedBox(width: 10),
          Text(
            trailing!,
            style: _sans(context, 11.5, soft, weight: FontWeight.w600),
          ),
        ],
      ],
    );
  }
}

/// Roughly how long the page's words take, in the preview's own terms.
String _readTime(StoryCard card) {
  var words = 0;
  for (final text in [
    ...card.paragraphs,
    for (final item in card.items) '${item.title ?? ''} ${item.text}',
  ]) {
    words += text.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
  }
  final seconds = (words / 3.4).round();
  if (seconds < 75) return '60-sec read';
  return '${(seconds / 60).ceil()}-min read';
}

class _Photo extends StatelessWidget {
  final String url;
  final double focusX;

  const _Photo(this.url, {this.focusX = 0});

  @override
  Widget build(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<_StoryPhotoScope>();
    if (scope?.builder != null) return scope!.builder!(context, url, focusX);
    if (url.startsWith('assets/')) {
      return Image.asset(
        url,
        fit: BoxFit.cover,
        alignment: Alignment(focusX, 0),
        errorBuilder: (_, _, _) {
          scope?.onFailure(url);
          return const ColoredBox(color: PulseInsight.navy);
        },
      );
    }
    return LayoutBuilder(
      builder: (context, room) => CachedNetworkImage(
        imageUrl: url,
        fit: BoxFit.cover,
        alignment: Alignment(focusX, 0),
        memCacheWidth:
            (room.maxWidth.isFinite
                    ? (room.maxWidth * MediaQuery.devicePixelRatioOf(context))
                          .round()
                          .clamp(160, 1170)
                    : 1170)
                .toInt(),
        fadeInDuration: const Duration(milliseconds: 200),
        placeholder: (_, _) => const _DesignedPanel(icon: Icons.image_rounded),
        errorWidget: (_, _, _) {
          scope?.onFailure(url);
          return const ColoredBox(color: PulseInsight.navy);
        },
      ),
    );
  }
}

/// The hero a page with no photograph gets: a dawn gradient, a saffron disc
/// and one large motif, so it reads as designed rather than missing.
class _DesignedPanel extends StatelessWidget {
  final IconData icon;

  const _DesignedPanel({required this.icon});

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [PulseInsight.navyDeep, PulseInsight.tealDeep],
      ),
    ),
    child: Stack(
      fit: StackFit.expand,
      children: [
        Positioned(
          right: -46,
          top: -30,
          child: Container(
            width: 150,
            height: 150,
            decoration: const BoxDecoration(
              color: PulseInsight.amber,
              shape: BoxShape.circle,
            ),
          ),
        ),
        Positioned(
          right: 18,
          top: 34,
          child: Container(
            width: 200,
            height: 200,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: PulseInsight.cyan.withValues(alpha: 0.35),
                width: 26,
              ),
            ),
          ),
        ),
        Center(
          child: Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: PulseInsight.cream.withValues(alpha: 0.14),
              shape: BoxShape.circle,
              border: Border.all(
                color: PulseInsight.cream.withValues(alpha: 0.4),
              ),
            ),
            child: Icon(icon, size: 34, color: PulseInsight.cream),
          ),
        ),
      ],
    ),
  );
}

// ── 1. Editorial ─────────────────────────────────────────────────────────

/// The insight itself, at the calmer G20 scale: kicker and headline on
/// cream, a rounded photograph card of about a fifth of the screen, a
/// short standfirst and three numbered reasons in white cards — one
/// screen, hierarchy by weight and spacing rather than sheer size.
class _Editorial extends StatelessWidget {
  final StoryCard card;
  final EdgeInsets pad;

  const _Editorial({required this.card, required this.pad});

  @override
  Widget build(BuildContext context) {
    final photo = [
      card.imageUrl,
      ...card.images.map((i) => i.url),
    ].where((url) => _hasPhoto(context, url)).firstOrNull;
    final caption = card.images
        .where((image) => image.url == photo)
        .map((image) => image.caption)
        .firstOrNull;
    // A photograph that failed leaves no hole; a page that never had one
    // gets the designed panel in the same rounded card instead.
    final failed =
        photo == null &&
        [
          card.imageUrl,
          ...card.images.map((i) => i.url),
        ].any((url) => _photoFailed(context, url));
    return _Shell(
      pad: pad,
      ground: const BoxDecoration(color: PulseInsight.cream),
      builder: (context, fit) {
        final items = card.items.take(fit.shown(card.items.length, 3)).toList();
        final standfirst = card.paragraphs.firstOrNull;
        final takeaway = card.paragraphs.length > 1
            ? card.paragraphs.last
            : null;
        final extraWords = items.isEmpty
            ? card.paragraphs.skip(1).take(2).toList()
            : const <String>[];
        return _Measure(
          fit: fit,
          child: Padding(
            padding: EdgeInsets.only(top: fit.top, bottom: fit.bottom),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Kicker(card.kicker, color: PulseInsight.teal),
                if (card.kicker != null) SizedBox(height: 8 * fit.scale),
                _Headline(
                  _headline(card),
                  fit: fit,
                  color: PulseInsight.inkOnCream,
                ),
                if (!failed) ...[
                  SizedBox(height: 14 * fit.scale),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: SizedBox(
                      height: fit.height * (fit.compact ? 0.19 : 0.21),
                      width: double.infinity,
                      child: photo != null
                          ? _Photo(photo, focusX: card.focusX)
                          : _DesignedPanel(
                              icon: card.items.isEmpty
                                  ? Icons.auto_awesome_rounded
                                  : storyIcon(card.items.first.icon),
                            ),
                    ),
                  ),
                  if (caption != null && caption.trim().isNotEmpty) ...[
                    SizedBox(height: 7 * fit.scale),
                    Text(
                      caption.trim(),
                      maxLines: fit.lines(1),
                      overflow: fit.scroll ? null : TextOverflow.ellipsis,
                      style: _sans(
                        context,
                        11,
                        PulseInsight.softOnCream,
                        weight: FontWeight.w500,
                        height: 1.3,
                      ),
                    ),
                  ],
                ],
                if (standfirst != null) ...[
                  SizedBox(height: 12 * fit.scale),
                  Text(
                    standfirst,
                    maxLines: fit.lines(fit.compact ? 2 : 3),
                    overflow: fit.scroll ? null : TextOverflow.ellipsis,
                    style: _sans(
                      context,
                      15 * fit.scale,
                      PulseInsight.softOnCream,
                      weight: FontWeight.w500,
                      height: 1.5,
                    ),
                  ),
                ],
                for (final words in extraWords) ...[
                  SizedBox(height: 10 * fit.scale),
                  Text(
                    words,
                    maxLines: fit.lines(3),
                    overflow: fit.scroll ? null : TextOverflow.ellipsis,
                    style: _sans(
                      context,
                      15 * fit.scale,
                      PulseInsight.inkOnCream,
                      height: 1.5,
                    ),
                  ),
                ],
                SizedBox(height: 14 * fit.scale),
                Expanded(
                  child: Column(
                    children: [
                      for (var i = 0; i < items.length; i++)
                        Expanded(
                          child: _NumberedReason(
                            index: i,
                            item: items[i],
                            fit: fit,
                            last: i == items.length - 1,
                          ),
                        ),
                      if (items.isEmpty) const Spacer(),
                    ],
                  ),
                ),
                SizedBox(height: 10 * fit.scale),
                _Sources(
                  card.sources,
                  fit: fit,
                  chip: PulseInsight.teal.withValues(alpha: 0.12),
                  ink: PulseInsight.tealDeep,
                  soft: PulseInsight.softOnCream,
                  trailing: _readTime(card),
                ),
                if (takeaway != null && items.isNotEmpty) ...[
                  SizedBox(height: 10 * fit.scale),
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10 * fit.scale,
                    ),
                    decoration: BoxDecoration(
                      color: PulseInsight.navy,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      '“$takeaway”',
                      maxLines: fit.lines(2),
                      overflow: fit.scroll ? null : TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: _serif(
                        context,
                        14.5 * fit.scale,
                        PulseInsight.cream,
                        height: 1.35,
                        style: FontStyle.italic,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _NumberedReason extends StatelessWidget {
  final int index;
  final StoryItem item;
  final _Fit fit;
  final bool last;

  const _NumberedReason({
    required this.index,
    required this.item,
    required this.fit,
    required this.last,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, room) => _row(context, room.maxHeight),
    );
  }

  Widget _row(BuildContext context, double height) {
    final numberColor = switch (index % 3) {
      0 => PulseInsight.amberDeep,
      1 => PulseInsight.teal,
      _ => PulseInsight.amberDeep,
    };
    return Container(
      margin: EdgeInsets.only(bottom: last ? 0 : 8 * fit.scale),
      padding: EdgeInsets.symmetric(
        horizontal: 14,
        vertical: (fit.compact ? 8 : 10) * fit.scale,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: PulseInsight.creamSoft),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 36,
            child: Text(
              '${index + 1}'.padLeft(2, '0'),
              style: _serif(context, 18 * fit.scale, numberColor, height: 1.2),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (item.title != null)
                  Text(
                    item.title!,
                    maxLines: fit.lines(1),
                    overflow: fit.scroll ? null : TextOverflow.ellipsis,
                    style: _sans(
                      context,
                      14.5 * fit.scale,
                      PulseInsight.inkOnCream,
                      weight: FontWeight.w700,
                      height: 1.3,
                    ),
                  ),
                if (item.text.isNotEmpty)
                  Text(
                    item.text,
                    maxLines: fit.lines(fit.compact || height < 78 ? 1 : 2),
                    overflow: fit.scroll ? null : TextOverflow.ellipsis,
                    style: _sans(
                      context,
                      13 * fit.scale,
                      PulseInsight.softOnCream,
                      height: 1.45,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── 2. Numbers ───────────────────────────────────────────────────────────

/// A figure read from words like "₹1.24 lakh", "₹87,000" or "21st".
/// Null where the words carry no number we can trust.
double? _parseFigure(String text) {
  final match = RegExp(r'(\d[\d,]*(?:\.\d+)?)').firstMatch(text);
  if (match == null) return null;
  final value = double.tryParse(match.group(1)!.replaceAll(',', ''));
  if (value == null) return null;
  final rest = text.substring(match.end).toLowerCase();
  final multiplier = rest.contains('crore')
      ? 10000000.0
      : rest.contains('lakh')
      ? 100000.0
      : rest.contains('billion')
      ? 1000000000.0
      : rest.contains('million')
      ? 1000000.0
      : rest.contains('thousand') || RegExp(r'^\s*k\b').hasMatch(rest)
      ? 1000.0
      : 1.0;
  return value * multiplier;
}

/// One figure of a numbers page. An item's text may carry its note after a
/// "|" — "Monthly salary|Personal pay — taxable".
class _Figure {
  final StoryItem item;
  final double? value;

  const _Figure(this.item, this.value);

  String get label => item.text.split('|').first.trim();
  String? get note {
    final parts = item.text.split('|');
    return parts.length > 1 && parts[1].trim().isNotEmpty
        ? parts[1].trim()
        : null;
  }
}

/// The infographic: a giant figure on navy, a proportional split, then a
/// comparative bar per figure. Figures that are not part of the split —
/// a daily allowance beside a monthly total — sit in their own callout.
class _Numbers extends StatelessWidget {
  final StoryCard card;
  final EdgeInsets pad;

  const _Numbers({required this.card, required this.pad});

  @override
  Widget build(BuildContext context) {
    // Photographs stay paired with the fact they describe, as before.
    final byUrl = <String, StoryImage>{
      for (final item in card.items)
        if (_hasPhoto(context, item.imageUrl))
          item.imageUrl!: StoryImage(url: item.imageUrl!, caption: item.title),
      for (final image in card.images)
        if (_hasPhoto(context, image.url) &&
            !card.items.any((i) => i.imageUrl == image.url))
          image.url: image,
      if (_hasPhoto(context, card.imageUrl) && card.images.isEmpty)
        card.imageUrl!: StoryImage(url: card.imageUrl!),
    };
    final photos = byUrl.values.take(2).toList();
    final paired = <String, StoryItem>{
      for (final item in card.items)
        if (item.imageUrl != null && photos.any((p) => p.url == item.imageUrl))
          item.imageUrl!: item,
    };
    final rest = card.items
        .where((item) => !paired.values.contains(item))
        .toList();
    final labels = [
      for (final item in rest)
        if (item.icon == 'label') item.text,
    ];
    final chips = [
      for (final item in rest)
        if (item.icon != 'label' && item.title == null) item.text,
    ];
    final figures = [
      for (final item in rest)
        if (item.icon != 'label' && item.title != null)
          _Figure(item, _parseFigure(item.title!)),
    ];
    final stat = card.stat;
    final statValue = stat == null ? null : _parseFigure(stat.value);
    // The split is the first three figures that parse; anything beyond
    // them, or anything that does not parse, is shown without a share —
    // never with an invented percentage.
    final split = <_Figure>[];
    final extra = <_Figure>[];
    for (final figure in figures) {
      if (figure.value != null && split.length < 3 && photos.isEmpty) {
        split.add(figure);
      } else {
        extra.add(figure);
      }
    }
    final splitTotal = split.fold<double>(0, (sum, f) => sum + f.value!);
    final denominator =
        statValue != null &&
            splitTotal > 0 &&
            (statValue - splitTotal).abs() / statValue < 0.02
        ? statValue
        : splitTotal;
    final barColors = [
      PulseInsight.amber,
      PulseInsight.cyan,
      const Color(0xFF8FC3D4),
    ];
    final takeaway = card.paragraphs.length == 1 && split.length >= 2
        ? card.paragraphs.first
        : null;
    final standfirst = takeaway == null ? card.paragraphs.firstOrNull : null;

    return _Shell(
      pad: pad,
      ground: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [PulseInsight.navy, PulseInsight.navyDeep],
        ),
      ),
      builder: (context, fit) => Stack(
        children: [
          Positioned(
            right: -90,
            top: -70,
            child: Container(
              width: 220,
              height: 220,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: PulseInsight.cyan.withValues(alpha: 0.07),
              ),
            ),
          ),
          _Measure(
            fit: fit,
            child: Padding(
              padding: EdgeInsets.only(top: fit.top, bottom: fit.bottom),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Kicker(
                    card.kicker ?? tr('In numbers'),
                    color: PulseInsight.amber,
                    pill: true,
                  ),
                  SizedBox(height: 14 * fit.scale),
                  _Headline(
                    _headline(card),
                    fit: fit,
                    color: PulseInsight.cream,
                    base: fit.compact ? 26 : 28,
                  ),
                  if (stat != null && stat.value.trim().isNotEmpty) ...[
                    SizedBox(height: 10 * fit.scale),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        stat.value,
                        style: _serif(
                          context,
                          (stat.value.length <= 3
                                  ? 50
                                  : stat.value.length <= 9
                                  ? 46
                                  : 38) *
                              fit.scale,
                          PulseInsight.amber,
                          height: 1.02,
                        ),
                      ),
                    ),
                    if (stat.label.isNotEmpty)
                      Text(
                        stat.label,
                        maxLines: fit.lines(1),
                        overflow: fit.scroll ? null : TextOverflow.ellipsis,
                        style: _sans(
                          context,
                          15 * fit.scale,
                          PulseInsight.creamSoftText,
                          weight: FontWeight.w500,
                        ),
                      ),
                  ],
                  if (standfirst != null) ...[
                    SizedBox(height: 10 * fit.scale),
                    Text(
                      standfirst,
                      maxLines: fit.lines(3),
                      overflow: fit.scroll ? null : TextOverflow.ellipsis,
                      style: _sans(
                        context,
                        15 * fit.scale,
                        PulseInsight.creamSoftText,
                        height: 1.5,
                      ),
                    ),
                  ],
                  if (photos.isNotEmpty) ...[
                    SizedBox(height: 16 * fit.scale),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 12,
                      children: [
                        for (final photo in photos)
                          Expanded(
                            child: _NumbersPhoto(
                              image: StoryImage(
                                url: photo.url,
                                caption:
                                    paired[photo.url]?.title ?? photo.caption,
                              ),
                              detail: paired[photo.url]?.text,
                              fit: fit,
                            ),
                          ),
                      ],
                    ),
                  ],
                  if (split.length >= 2 && denominator > 0) ...[
                    SizedBox(height: 14 * fit.scale),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Row(
                        children: [
                          for (var i = 0; i < split.length; i++) ...[
                            if (i > 0) const SizedBox(width: 3),
                            Expanded(
                              flex: (split[i].value! / denominator * 1000)
                                  .round()
                                  .clamp(40, 1000)
                                  .toInt(),
                              child: Container(
                                height: 24 * fit.scale,
                                color: barColors[i % barColors.length],
                                alignment: Alignment.center,
                                child: Text(
                                  '${(split[i].value! / denominator * 100).round()}%',
                                  style: _sans(
                                    context,
                                    12.5,
                                    PulseInsight.navy,
                                    weight: FontWeight.w800,
                                    height: 1.2,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    SizedBox(height: 7 * fit.scale),
                    Text(
                      tr('How the total splits'),
                      style: _sans(
                        context,
                        12,
                        PulseInsight.creamSoftText,
                        weight: FontWeight.w600,
                      ),
                    ),
                  ],
                  for (final label in labels.take(1)) ...[
                    SizedBox(height: 14 * fit.scale),
                    Text(
                      label.toUpperCase(),
                      style: _sans(
                        context,
                        11.5,
                        PulseInsight.amber,
                        weight: FontWeight.w800,
                        letterSpacing: 1.1,
                      ),
                    ),
                  ],
                  const Spacer(),
                  for (var i = 0; i < split.length; i++)
                    _FigureBar(
                      figure: split[i],
                      fraction: split
                          .map((f) => f.value!)
                          .reduce(math.max)
                          .let(
                            (peak) => peak == 0 ? 0 : split[i].value! / peak,
                          ),
                      color: barColors[i % barColors.length],
                      fit: fit,
                    ),
                  for (final figure in extra.take(
                    fit.scroll ? extra.length : 2,
                  ))
                    _FigureCallout(figure: figure, fit: fit),
                  if (chips.isNotEmpty) ...[
                    SizedBox(height: 12 * fit.scale),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final chip in chips)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: PulseInsight.navyPanel,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: PulseInsight.cyan.withValues(alpha: 0.4),
                              ),
                            ),
                            child: Text(
                              chip,
                              style: _sans(
                                context,
                                13.5,
                                PulseInsight.cream,
                                weight: FontWeight.w600,
                                height: 1.25,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                  const Spacer(),
                  // On a compact phone with the agenda and the room both
                  // to show, the takeaway gives way; the dashboard carries it.
                  if (takeaway != null && !(rich && fit.compact)) ...[
                    Text(
                      takeaway,
                      maxLines: fit.lines(fit.compact ? 1 : 2),
                      overflow: fit.scroll ? null : TextOverflow.ellipsis,
                      style: _serif(
                        context,
                        15 * fit.scale,
                        PulseInsight.cream,
                        height: 1.4,
                        style: FontStyle.italic,
                      ),
                    ),
                    SizedBox(height: 12 * fit.scale),
                  ],
                  _Sources(
                    card.sources,
                    fit: fit,
                    chip: PulseInsight.navyPanel,
                    ink: PulseInsight.creamSoftText,
                    soft: PulseInsight.creamSoftText,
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

extension<T> on T {
  R let<R>(R Function(T) run) => run(this);
}

class _FigureBar extends StatelessWidget {
  final _Figure figure;
  final double fraction;
  final Color color;
  final _Fit fit;

  const _FigureBar({
    required this.figure,
    required this.fraction,
    required this.color,
    required this.fit,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: (fit.compact ? 10 : 13) * fit.scale),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Expanded(
              child: Text(
                figure.label,
                maxLines: fit.lines(1),
                overflow: fit.scroll ? null : TextOverflow.ellipsis,
                style: _sans(
                  context,
                  15 * fit.scale,
                  PulseInsight.cream,
                  weight: FontWeight.w600,
                  height: 1.3,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Text(
              figure.item.title!,
              style: _serif(context, 20 * fit.scale, color, height: 1.2),
            ),
          ],
        ),
        SizedBox(height: 6 * fit.scale),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: fraction.clamp(0.04, 1.0).toDouble(),
            minHeight: 7 * fit.scale,
            backgroundColor: PulseInsight.cream.withValues(alpha: 0.14),
            valueColor: AlwaysStoppedAnimation(color),
          ),
        ),
        if (figure.note != null) ...[
          SizedBox(height: 5 * fit.scale),
          Text(
            figure.note!,
            maxLines: fit.lines(1),
            overflow: fit.scroll ? null : TextOverflow.ellipsis,
            style: _sans(
              context,
              12.5 * fit.scale,
              PulseInsight.creamSoftText,
              height: 1.35,
            ),
          ),
        ],
      ],
    ),
  );
}

/// A figure beside the split rather than in it: "+ ₹2,500, for each day".
class _FigureCallout extends StatelessWidget {
  final _Figure figure;
  final _Fit fit;

  const _FigureCallout({required this.figure, required this.fit});

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    margin: EdgeInsets.only(bottom: 12 * fit.scale),
    padding: EdgeInsets.symmetric(horizontal: 16, vertical: 13 * fit.scale),
    decoration: BoxDecoration(
      color: PulseInsight.amber.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: PulseInsight.amber.withValues(alpha: 0.45)),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          figure.value == null ? figure.item.title! : '+ ${figure.item.title!}',
          style: _serif(
            context,
            22 * fit.scale,
            PulseInsight.amber,
            height: 1.15,
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                figure.label,
                maxLines: fit.lines(2),
                overflow: fit.scroll ? null : TextOverflow.ellipsis,
                style: _sans(
                  context,
                  14.5 * fit.scale,
                  PulseInsight.cream,
                  weight: FontWeight.w700,
                  height: 1.3,
                ),
              ),
              if (figure.note != null)
                Text(
                  figure.note!,
                  maxLines: fit.lines(1),
                  overflow: fit.scroll ? null : TextOverflow.ellipsis,
                  style: _sans(
                    context,
                    12.5 * fit.scale,
                    PulseInsight.creamSoftText,
                    height: 1.35,
                  ),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _NumbersPhoto extends StatelessWidget {
  final StoryImage image;
  final String? detail;
  final _Fit fit;

  const _NumbersPhoto({required this.image, this.detail, required this.fit});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: AspectRatio(aspectRatio: 4 / 3, child: _Photo(image.url)),
      ),
      if (image.caption != null) ...[
        SizedBox(height: 9 * fit.scale),
        Text(
          image.caption!,
          maxLines: fit.lines(1),
          overflow: fit.scroll ? null : TextOverflow.ellipsis,
          style: _sans(
            context,
            14.5 * fit.scale,
            PulseInsight.cream,
            weight: FontWeight.w700,
            height: 1.3,
          ),
        ),
      ],
      if (detail != null && detail!.isNotEmpty && detail != image.caption) ...[
        const SizedBox(height: 3),
        Text(
          detail!,
          maxLines: fit.lines(2),
          overflow: fit.scroll ? null : TextOverflow.ellipsis,
          style: _sans(
            context,
            13 * fit.scale,
            PulseInsight.creamSoftText,
            height: 1.4,
          ),
        ),
      ],
    ],
  );
}

// ── 3. Impact ────────────────────────────────────────────────────────────

/// Why it matters, as cause and effect: two panels with an arrow between
/// them, three consequence cards, and the takeaway on a dark bar.
class _Impact extends StatelessWidget {
  final StoryCard card;
  final EdgeInsets pad;

  const _Impact({required this.card, required this.pad});

  @override
  Widget build(BuildContext context) {
    final photos = <String>{
      for (final i in card.images)
        if (_hasPhoto(context, i.url)) i.url,
      if (_hasPhoto(context, card.imageUrl)) card.imageUrl!,
      for (final item in card.items)
        if (_hasPhoto(context, item.imageUrl)) item.imageUrl!,
    }.take(2).toList();
    final captions = [
      for (final photo in photos)
        card.images
            .where((image) => image.url == photo)
            .map((image) => image.caption)
            .firstOrNull,
    ];
    final standfirst = card.paragraphs.firstOrNull;
    final takeaway = card.paragraphs.length > 1 ? card.paragraphs.last : null;
    return _Shell(
      pad: pad,
      ground: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [PulseInsight.cream, Color(0xFFEAF1F3)],
        ),
      ),
      builder: (context, fit) {
        final rows = fit.scroll ? card.items : card.items.take(3).toList();
        return _Measure(
          fit: fit,
          child: Padding(
            padding: EdgeInsets.only(top: fit.top, bottom: fit.bottom),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Kicker(card.kicker, color: PulseInsight.teal),
                if (card.kicker != null) SizedBox(height: 10 * fit.scale),
                _Headline(
                  _headline(card),
                  fit: fit,
                  color: PulseInsight.inkOnCream,
                ),
                if (standfirst != null) ...[
                  SizedBox(height: 9 * fit.scale),
                  Text(
                    standfirst,
                    maxLines: fit.lines(2),
                    overflow: fit.scroll ? null : TextOverflow.ellipsis,
                    style: _sans(
                      context,
                      15 * fit.scale,
                      PulseInsight.softOnCream,
                      weight: FontWeight.w500,
                      height: 1.5,
                    ),
                  ),
                ],
                SizedBox(height: 16 * fit.scale),
                _CauseEffect(
                  card: card,
                  photos: photos,
                  captions: captions,
                  fit: fit,
                ),
                SizedBox(height: 12 * fit.scale),
                Expanded(
                  child: Column(
                    children: [
                      for (final item in rows)
                        Expanded(
                          child: _ConsequenceCard(item: item, fit: fit),
                        ),
                      if (rows.isEmpty) const Spacer(),
                    ],
                  ),
                ),
                SizedBox(height: 4 * fit.scale),
                if (takeaway != null)
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.fromLTRB(
                      18,
                      13 * fit.scale,
                      18,
                      13 * fit.scale,
                    ),
                    decoration: BoxDecoration(
                      color: PulseInsight.navy,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 4,
                          height: 38 * fit.scale,
                          decoration: BoxDecoration(
                            color: PulseInsight.amber,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Text(
                            takeaway,
                            maxLines: fit.lines(2),
                            overflow: fit.scroll ? null : TextOverflow.ellipsis,
                            style: _serif(
                              context,
                              16 * fit.scale,
                              PulseInsight.cream,
                              height: 1.4,
                              style: FontStyle.italic,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  _Sources(
                    card.sources,
                    fit: fit,
                    chip: PulseInsight.teal.withValues(alpha: 0.12),
                    ink: PulseInsight.tealDeep,
                    soft: PulseInsight.softOnCream,
                  ),
                if (takeaway != null && card.sources.isNotEmpty) ...[
                  SizedBox(height: 10 * fit.scale),
                  _Sources(
                    card.sources,
                    fit: fit,
                    chip: PulseInsight.teal.withValues(alpha: 0.12),
                    ink: PulseInsight.tealDeep,
                    soft: PulseInsight.softOnCream,
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _CauseEffect extends StatelessWidget {
  final StoryCard card;
  final List<String> photos;
  final List<String?> captions;
  final _Fit fit;

  const _CauseEffect({
    required this.card,
    required this.photos,
    required this.captions,
    required this.fit,
  });

  @override
  Widget build(BuildContext context) {
    final height = (fit.compact ? 108 : 118) * fit.scale;
    Widget panel({
      required Color ground,
      required String label,
      required String value,
      required IconData icon,
      String? photo,
    }) => ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: SizedBox(
        height: height,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (photo != null)
              _Photo(photo, focusX: card.focusX)
            else
              ColoredBox(color: ground),
            if (photo != null)
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x00031B2A), Color(0xB3031B2A)],
                    stops: [0.45, 1],
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                mainAxisAlignment: photo != null
                    ? MainAxisAlignment.end
                    : MainAxisAlignment.center,
                children: [
                  if (photo == null) ...[
                    Icon(icon, size: 32 * fit.scale, color: PulseInsight.cream),
                    SizedBox(height: 8 * fit.scale),
                  ],
                  if (label.isNotEmpty)
                    Text(
                      label.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: _sans(
                        context,
                        10.5,
                        PulseInsight.cyan,
                        weight: FontWeight.w800,
                        height: 1.25,
                        letterSpacing: 1.1,
                      ),
                    ),
                  if (value.isNotEmpty)
                    Text(
                      value,
                      maxLines: fit.lines(2),
                      overflow: fit.scroll ? null : TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: _serif(
                        context,
                        18 * fit.scale,
                        PulseInsight.cream,
                        height: 1.2,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    final cause = card.cause;
    final effect = card.effect;
    return Stack(
      alignment: Alignment.center,
      children: [
        Row(
          spacing: 12,
          children: [
            Expanded(
              child: panel(
                ground: PulseInsight.navy,
                label: cause?.label ?? captions.firstOrNull ?? '',
                value: cause?.value ?? '',
                icon: storyIcon(cause?.icon ?? 'clock'),
                photo: photos.firstOrNull,
              ),
            ),
            Expanded(
              child: panel(
                ground: PulseInsight.tealDeep,
                label:
                    effect?.label ??
                    (captions.length > 1 ? captions[1] ?? '' : ''),
                value: effect?.value ?? '',
                icon: storyIcon(effect?.icon ?? 'people'),
                photo: photos.length > 1 ? photos[1] : null,
              ),
            ),
          ],
        ),
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: PulseInsight.amber,
            shape: BoxShape.circle,
            border: Border.all(color: PulseInsight.cream, width: 3),
          ),
          child: const Icon(
            Icons.arrow_forward_rounded,
            size: 18,
            color: PulseInsight.navy,
          ),
        ),
      ],
    );
  }
}

class _ConsequenceCard extends StatelessWidget {
  final StoryItem item;
  final _Fit fit;

  const _ConsequenceCard({required this.item, required this.fit});

  @override
  Widget build(BuildContext context) =>
      LayoutBuilder(builder: (context, room) => _card(context, room.maxHeight));

  Widget _card(BuildContext context, double height) => Container(
    width: double.infinity,
    margin: EdgeInsets.only(bottom: 10 * fit.scale),
    padding: EdgeInsets.symmetric(
      horizontal: 16,
      vertical: (fit.compact ? 11 : 14) * fit.scale,
    ),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      boxShadow: const [
        BoxShadow(
          color: Color(0x120B2233),
          blurRadius: 18,
          offset: Offset(0, 6),
        ),
      ],
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 36 * fit.scale,
          height: 36 * fit.scale,
          decoration: BoxDecoration(
            color: PulseInsight.teal.withValues(alpha: 0.12),
            shape: BoxShape.circle,
          ),
          child: Icon(
            item.icon.isEmpty ? Icons.circle : storyIcon(item.icon),
            size: (item.icon.isEmpty ? 8 : 18) * fit.scale,
            color: PulseInsight.teal,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (item.title != null)
                Text(
                  item.title!,
                  maxLines: fit.lines(1),
                  overflow: fit.scroll ? null : TextOverflow.ellipsis,
                  style: _sans(
                    context,
                    14.5 * fit.scale,
                    PulseInsight.inkOnCream,
                    weight: FontWeight.w700,
                    height: 1.3,
                  ),
                ),
              if (item.text.isNotEmpty)
                Text(
                  item.text,
                  maxLines: fit.lines(fit.compact || height < 92 ? 1 : 2),
                  overflow: fit.scroll ? null : TextOverflow.ellipsis,
                  style: _sans(
                    context,
                    13 * fit.scale,
                    PulseInsight.softOnCream,
                    height: 1.45,
                  ),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}

// ── 4. Timeline ──────────────────────────────────────────────────────────

/// A journey on a gradient rail: four cream cards, each with its step
/// number, and the way on — Explore, Share — on the same screen.
class _Timeline extends StatelessWidget {
  final StoryCard card;
  final PulseEvent event;
  final EdgeInsets pad;
  final VoidCallback onExplore;

  const _Timeline({
    required this.card,
    required this.event,
    required this.pad,
    required this.onExplore,
  });

  @override
  Widget build(BuildContext context) => _Shell(
    pad: pad,
    ground: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [PulseInsight.navy, PulseInsight.navyDeep],
      ),
    ),
    builder: (context, fit) {
      final entries = card.items.take(fit.shown(card.items.length, 4)).toList();
      final standfirst = card.paragraphs.firstOrNull;
      return Stack(
        children: [
          Positioned(
            right: -110,
            top: 40,
            child: Container(
              width: 240,
              height: 240,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: PulseInsight.teal.withValues(alpha: 0.16),
              ),
            ),
          ),
          _Measure(
            fit: fit,
            child: Padding(
              padding: EdgeInsets.only(top: fit.top, bottom: fit.bottom),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Kicker(card.kicker, color: PulseInsight.amber),
                  if (card.kicker != null) SizedBox(height: 10 * fit.scale),
                  _Headline(
                    _headline(card),
                    fit: fit,
                    color: PulseInsight.cream,
                  ),
                  if (standfirst != null) ...[
                    SizedBox(height: 9 * fit.scale),
                    Text(
                      standfirst,
                      maxLines: fit.lines(2),
                      overflow: fit.scroll ? null : TextOverflow.ellipsis,
                      style: _sans(
                        context,
                        15 * fit.scale,
                        PulseInsight.creamSoftText,
                        weight: FontWeight.w500,
                        height: 1.5,
                      ),
                    ),
                  ],
                  SizedBox(height: 18 * fit.scale),
                  Expanded(
                    child: _Journey(entries: entries, fit: fit),
                  ),
                  if (card.action == 'explore' || card.action == 'end') ...[
                    SizedBox(height: 14 * fit.scale),
                    Row(
                      spacing: 12,
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: onExplore,
                            style: OutlinedButton.styleFrom(
                              foregroundColor: PulseInsight.cream,
                              side: BorderSide(
                                color: PulseInsight.cream.withValues(
                                  alpha: 0.55,
                                ),
                              ),
                              minimumSize: Size.fromHeight(46 * fit.scale),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(999),
                              ),
                              textStyle: _sans(
                                context,
                                14.5,
                                PulseInsight.cream,
                                weight: FontWeight.w700,
                              ),
                            ),
                            child: Text(
                              tr('Explore details'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                        if (card.action == 'end')
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: () => sharePulse(context, [
                                event.name,
                              ], incidentId: event.incidentId),
                              style: FilledButton.styleFrom(
                                backgroundColor: PulseInsight.amber,
                                foregroundColor: PulseInsight.navy,
                                minimumSize: Size.fromHeight(46 * fit.scale),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                textStyle: _sans(
                                  context,
                                  14.5,
                                  PulseInsight.navy,
                                  weight: FontWeight.w800,
                                ),
                              ),
                              icon: const Icon(
                                Icons.ios_share_rounded,
                                size: 18,
                              ),
                              label: Text(
                                tr('Share this story'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                  if (card.sources.isNotEmpty) ...[
                    SizedBox(height: 10 * fit.scale),
                    Center(
                      child: Text(
                        '${tr('Sources')}: ${card.sources.join(' · ')}',
                        maxLines: fit.lines(1),
                        overflow: fit.scroll ? null : TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: _sans(
                          context,
                          11.5,
                          PulseInsight.creamSoftText,
                          weight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      );
    },
  );
}

class _Journey extends StatelessWidget {
  final List<StoryItem> entries;
  final _Fit fit;

  const _Journey({required this.entries, required this.fit});

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) return const SizedBox.shrink();
    return Stack(
      children: [
        // The rail itself, cyan at the start warming to amber at the end.
        Positioned(
          left: 8,
          top: 14,
          bottom: 14,
          child: Container(
            width: 3,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [PulseInsight.cyan, PulseInsight.amber],
              ),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
        Column(
          children: [
            for (var i = 0; i < entries.length; i++) ...[
              if (i > 0) SizedBox(height: 10 * fit.scale),
              Expanded(
                child: _JourneyCard(
                  item: entries[i],
                  index: i,
                  last: i == entries.length - 1,
                  fit: fit,
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class _JourneyCard extends StatelessWidget {
  final StoryItem item;
  final int index;
  final bool last;
  final _Fit fit;

  const _JourneyCard({
    required this.item,
    required this.index,
    required this.last,
    required this.fit,
  });

  @override
  Widget build(BuildContext context) =>
      LayoutBuilder(builder: (context, room) => _card(context, room.maxHeight));

  Widget _card(BuildContext context, double height) {
    // An entry's words may carry their own headline before a "|" —
    // "A few minutes late|A train waits for a crossing train to clear."
    final parts = item.text.split('|');
    final headline = parts.first.trim();
    final body = parts.length > 1 ? parts[1].trim() : null;
    final upcoming = item.icon == 'upcoming';
    final nodeColor = upcoming
        ? PulseInsight.amber
        : Color.lerp(PulseInsight.cyan, PulseInsight.amber, index / 3)!;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: 20,
          child: Align(
            alignment: const Alignment(0, -0.55),
            child: Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: upcoming ? PulseInsight.navy : nodeColor,
                border: Border.all(color: nodeColor, width: 3),
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 12 * fit.scale,
            ),
            decoration: BoxDecoration(
              color: last ? const Color(0xFFFFEBC4) : PulseInsight.cream,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_hasPhoto(context, item.imageUrl)) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: SizedBox(
                      width: 60 * fit.scale,
                      height: 60 * fit.scale,
                      child: _Photo(item.imageUrl!),
                    ),
                  ),
                  const SizedBox(width: 13),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (item.title != null)
                        Text(
                          item.title!.toUpperCase(),
                          maxLines: fit.lines(1),
                          overflow: fit.scroll ? null : TextOverflow.ellipsis,
                          style: _sans(
                            context,
                            10.5,
                            upcoming
                                ? PulseInsight.amberDeep
                                : PulseInsight.teal,
                            weight: FontWeight.w800,
                            height: 1.25,
                            letterSpacing: 1.0,
                          ),
                        ),
                      if (headline.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          headline,
                          maxLines: fit.lines(
                            body == null && height >= 104 ? 2 : 1,
                          ),
                          overflow: fit.scroll ? null : TextOverflow.ellipsis,
                          style: _serif(
                            context,
                            15 * fit.scale,
                            PulseInsight.inkOnCream,
                            height: 1.25,
                          ),
                        ),
                      ],
                      if (body != null && body.isNotEmpty) ...[
                        SizedBox(height: 5 * fit.scale),
                        Text(
                          body,
                          maxLines: fit.lines(
                            fit.compact || height < 104 ? 1 : 2,
                          ),
                          overflow: fit.scroll ? null : TextOverflow.ellipsis,
                          style: _sans(
                            context,
                            13 * fit.scale,
                            PulseInsight.softOnCream,
                            height: 1.45,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  '${index + 1}'.padLeft(2, '0'),
                  style: _serif(
                    context,
                    19 * fit.scale,
                    upcoming ? PulseInsight.amberDeep : PulseInsight.teal,
                    height: 1.1,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// ── 5. Summit ────────────────────────────────────────────────────────────

/// The summit template: the page every Summit-type Pulse (G20, BRICS and
/// every future summit) is drawn with, whether the server names a card
/// `"summit"` or the reader opens the summit's dashboard.
///
/// At the calmer G20 scale: kicker and headline on cream, a rounded
/// photograph card of about a fifth of the screen, status/date/venue
/// chips, a short standfirst, the highlight figures in a row of cards,
/// then the focus areas and the countries in the room as flag chips —
/// capped with a "+n more" chip rather than overflowing. A part the
/// record has nothing for is left out, so a new summit needs only data.
class _Summit extends StatelessWidget {
  final StoryCard card;
  final PulseEvent event;
  final EdgeInsets pad;

  const _Summit({required this.card, required this.event, required this.pad});

  String? _detail(String key) {
    final value = event.details[key];
    return value is String && value.trim().isNotEmpty ? value.trim() : null;
  }

  @override
  Widget build(BuildContext context) {
    final photo = [
      card.imageUrl,
      ...card.images.map((i) => i.url),
    ].where((url) => _hasPhoto(context, url)).firstOrNull;
    final caption = card.images
        .where((image) => image.url == photo)
        .map((image) => image.caption)
        .firstOrNull;
    final failed =
        photo == null &&
        [
          card.imageUrl,
          ...card.images.map((i) => i.url),
        ].any((url) => _photoFailed(context, url));
    // A card may carry its own room; else the event record's is used, so
    // a summit page drawn from dashboard data still names who was there.
    List<({String name, String? flag, bool guest})> room(
      List<({String name, String? flag})> named,
      String key,
      bool guest,
    ) {
      final fromCard = [
        for (final c in named) (name: c.name, flag: c.flag, guest: guest),
      ];
      if (fromCard.isNotEmpty) return fromCard;
      return [
        if (event.details[key] case final List<dynamic> raw)
          for (final c in raw)
            if (c is Map && '${c['name'] ?? ''}'.trim().isNotEmpty)
              (
                name: '${c['name']}'.trim(),
                flag: '${c['flag'] ?? ''}'.trim().isEmpty
                    ? null
                    : '${c['flag']}'.trim(),
                guest: guest,
              ),
      ];
    }

    final countries = [
      ...room(card.participants, 'participants', false),
      ...room(card.guests, 'guests', true),
    ];
    final focus = card.focus.isNotEmpty
        ? card.focus
        : [
            if (event.details['focus'] case final List<dynamic> raw)
              for (final f in raw)
                if (f is Map && '${f['label'] ?? ''}'.trim().isNotEmpty)
                  StoryItem(
                    icon: '${f['icon'] ?? ''}',
                    title: '${f['label']}'.trim(),
                    text: '${f['detail'] ?? ''}'.trim(),
                  ),
          ];
    return _Shell(
      pad: pad,
      ground: const BoxDecoration(color: PulseInsight.cream),
      builder: (context, fit) {
        // With both the agenda and the room to show, each takes less:
        // a shorter photograph, fewer focus rows, one line of chips.
        final rich = focus.isNotEmpty && countries.isNotEmpty;
        final highlights = card.items.take(3).toList();
        final standfirst = card.paragraphs.firstOrNull;
        final takeaway = card.paragraphs.length > 1
            ? card.paragraphs.last
            : _detail('didYouKnow');
        final meta = <String>[
          if (event.status.trim().isNotEmpty) event.status.trim(),
          if (event.when.isNotEmpty) event.when,
          if (event.developments > 0)
            '${event.developments} ${tr('developments')}',
        ];
        final focusShown = focus
            .take(fit.shown(focus.length, rich ? (fit.compact ? 2 : 3) : 5))
            .toList();
        return _Measure(
          fit: fit,
          child: Padding(
            padding: EdgeInsets.only(top: fit.top, bottom: fit.bottom),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Kicker(
                  card.kicker ?? _detail('category') ?? tr('Summit'),
                  color: PulseInsight.teal,
                ),
                SizedBox(height: 8 * fit.scale),
                _Headline(
                  _headline(card).isEmpty ? event.name : _headline(card),
                  fit: fit,
                  color: PulseInsight.inkOnCream,
                ),
                if (meta.isNotEmpty) ...[
                  SizedBox(height: 10 * fit.scale),
                  Wrap(
                    spacing: 7,
                    runSpacing: 6,
                    children: [
                      for (final (i, text) in meta.indexed)
                        _SummitChip(text: text, filled: i == 0),
                    ],
                  ),
                ],
                if (!failed) ...[
                  SizedBox(height: 12 * fit.scale),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: SizedBox(
                      height:
                          fit.height *
                          (rich
                              ? (fit.compact ? 0.10 : 0.13)
                              : (fit.compact ? 0.19 : 0.21)),
                      width: double.infinity,
                      child: photo != null
                          ? _Photo(photo, focusX: card.focusX)
                          : const _DesignedPanel(icon: Icons.public_rounded),
                    ),
                  ),
                  if (!rich &&
                      caption != null &&
                      caption.trim().isNotEmpty) ...[
                    SizedBox(height: 7 * fit.scale),
                    Text(
                      caption.trim(),
                      maxLines: fit.lines(1),
                      overflow: fit.scroll ? null : TextOverflow.ellipsis,
                      style: _sans(
                        context,
                        11,
                        PulseInsight.softOnCream,
                        weight: FontWeight.w500,
                        height: 1.3,
                      ),
                    ),
                  ],
                ],
                if (standfirst != null) ...[
                  SizedBox(height: 11 * fit.scale),
                  Text(
                    standfirst,
                    maxLines: fit.lines(rich || fit.compact ? 2 : 3),
                    overflow: fit.scroll ? null : TextOverflow.ellipsis,
                    style: _sans(
                      context,
                      15 * fit.scale,
                      PulseInsight.softOnCream,
                      weight: FontWeight.w500,
                      height: 1.5,
                    ),
                  ),
                ],
                if (highlights.isNotEmpty || card.stat != null) ...[
                  SizedBox(height: 12 * fit.scale),
                  _SummitHighlights(
                    items: highlights,
                    stat: card.stat,
                    fit: fit,
                  ),
                ],
                SizedBox(height: 12 * fit.scale),
                Expanded(
                  child: _SummitBody(
                    focus: focusShown,
                    focusTotal: focus.length,
                    countries: countries,
                    rich: rich,
                    fit: fit,
                    extra: focus.isEmpty && countries.isEmpty
                        ? card.paragraphs.skip(1).take(2).toList()
                        : const [],
                  ),
                ),
                SizedBox(height: 10 * fit.scale),
                _Sources(
                  card.sources,
                  fit: fit,
                  chip: PulseInsight.teal.withValues(alpha: 0.12),
                  ink: PulseInsight.tealDeep,
                  soft: PulseInsight.softOnCream,
                ),
                // On a compact phone with the agenda and the room both
                // to show, the takeaway gives way; the dashboard carries it.
                if (takeaway != null && !(rich && fit.compact)) ...[
                  SizedBox(height: 10 * fit.scale),
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10 * fit.scale,
                    ),
                    decoration: BoxDecoration(
                      color: PulseInsight.navy,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      takeaway,
                      maxLines: fit.lines(2),
                      overflow: fit.scroll ? null : TextOverflow.ellipsis,
                      style: _serif(
                        context,
                        14.5 * fit.scale,
                        PulseInsight.cream,
                        height: 1.35,
                        style: FontStyle.italic,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

/// A small pill on the summit page: the status filled navy, the rest
/// quiet teal tints, as on the G20 dashboard.
class _SummitChip extends StatelessWidget {
  final String text;
  final bool filled;

  const _SummitChip({required this.text, this.filled = false});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: filled
          ? PulseInsight.navy
          : PulseInsight.teal.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: _sans(
        context,
        11.5,
        filled ? PulseInsight.cream : PulseInsight.tealDeep,
        weight: FontWeight.w700,
        height: 1.25,
      ),
    ),
  );
}

/// The highlight figures in a row of white cards: "21st · G20 summit",
/// "3 · Sessions", "16 · Guest countries".
class _SummitHighlights extends StatelessWidget {
  final List<StoryItem> items;
  final ({String value, String label})? stat;
  final _Fit fit;

  const _SummitHighlights({
    required this.items,
    required this.stat,
    required this.fit,
  });

  @override
  Widget build(BuildContext context) {
    final cards = items.isNotEmpty
        ? [
            for (final item in items)
              (
                value: item.title ?? item.text,
                label: item.title == null ? '' : item.text,
              ),
          ]
        : [(value: stat!.value, label: stat!.label)];
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          for (final card in cards)
            Expanded(
              child: Container(
                padding: EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10 * fit.scale,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: PulseInsight.creamSoft),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      card.value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _serif(
                        context,
                        20 * fit.scale,
                        PulseInsight.teal,
                        height: 1.15,
                      ),
                    ),
                    if (card.label.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        card.label,
                        maxLines: fit.lines(2),
                        overflow: fit.scroll ? null : TextOverflow.ellipsis,
                        style: _sans(
                          context,
                          11.5 * fit.scale,
                          PulseInsight.softOnCream,
                          weight: FontWeight.w600,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The summit page's middle: the focus areas as agenda rows and the
/// countries in the room as flag chips, sized from the room actually
/// left so a long guest list is capped, never overflowing.
class _SummitBody extends StatelessWidget {
  final List<StoryItem> focus;
  final int focusTotal;
  final List<({String name, String? flag, bool guest})> countries;
  final bool rich;
  final _Fit fit;
  final List<String> extra;

  const _SummitBody({
    required this.focus,
    required this.focusTotal,
    required this.countries,
    required this.rich,
    required this.fit,
    required this.extra,
  });

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, room) {
      final height = room.maxHeight.isFinite ? room.maxHeight : 240.0;
      // Chips wrap at roughly three to a row on a phone; the rows that
      // fit under the focus list decide how many are named.
      final perRow = ((room.maxWidth - 2 * fit.gutter) / 104)
          .floor()
          .clamp(2, 6)
          .toInt();
      final rowHeight = fit.compact ? 44.0 : 50.0;
      final focusHeight = focus.length * rowHeight;
      final chipRows = countries.isEmpty
          ? 0
          : fit.scroll
          ? 99
          : ((height - focusHeight - 34) / 38).floor().clamp(0, 4).toInt();
      final chipCap = fit.scroll ? countries.length : perRow * chipRows;
      final shown = countries.take(chipCap).toList();
      final more = countries.length - shown.length;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < focus.length; i++)
            SizedBox(
              height: rowHeight,
              child: _SummitFocusRow(item: focus[i], fit: fit),
            ),
          if (focusTotal > focus.length)
            Padding(
              padding: const EdgeInsets.only(top: 2, bottom: 6),
              child: Text(
                '+${focusTotal - focus.length} ${tr('more focus areas')}',
                style: _sans(
                  context,
                  11.5,
                  PulseInsight.softOnCream,
                  weight: FontWeight.w600,
                ),
              ),
            ),
          if (countries.isNotEmpty) ...[
            if (focus.isNotEmpty) SizedBox(height: 8 * fit.scale),
            Wrap(
              spacing: 7,
              runSpacing: 7,
              children: [
                for (final country in shown) _CountryChip(country: country),
                if (more > 0) _SummitChip(text: '+$more ${tr('more')}'),
              ],
            ),
          ],
          for (final words in extra) ...[
            Text(
              words,
              maxLines: fit.lines(3),
              overflow: fit.scroll ? null : TextOverflow.ellipsis,
              style: _sans(
                context,
                15 * fit.scale,
                PulseInsight.inkOnCream,
                height: 1.5,
              ),
            ),
            SizedBox(height: 10 * fit.scale),
          ],
          if (focus.isEmpty && countries.isEmpty && extra.isEmpty)
            const Spacer(),
        ],
      );
    },
  );
}

/// One focus area: its icon in a teal disc, its name, and its detail.
class _SummitFocusRow extends StatelessWidget {
  final StoryItem item;
  final _Fit fit;

  const _SummitFocusRow({required this.item, required this.fit});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, room) => Container(
      margin: EdgeInsets.only(bottom: 7 * fit.scale),
      padding: EdgeInsets.symmetric(horizontal: 14, vertical: 6 * fit.scale),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: PulseInsight.creamSoft),
      ),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: PulseInsight.teal.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(
              storyIcon(item.icon),
              size: 17,
              color: PulseInsight.tealDeep,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (item.title != null)
                  Text(
                    item.title!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _sans(
                      context,
                      14.5 * fit.scale,
                      PulseInsight.inkOnCream,
                      weight: FontWeight.w700,
                      height: 1.3,
                    ),
                  ),
                if (item.text.isNotEmpty && room.maxHeight >= 58)
                  Text(
                    item.text,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _sans(
                      context,
                      12.5 * fit.scale,
                      PulseInsight.softOnCream,
                      height: 1.4,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// A country in the room: its flag, its name, and "Guest" where it was
/// invited rather than a member.
class _CountryChip extends StatelessWidget {
  final ({String name, String? flag, bool guest}) country;

  const _CountryChip({required this.country});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(999),
      border: Border.all(color: PulseInsight.creamSoft),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (country.flag != null) ...[
          Text(country.flag!, style: const TextStyle(fontSize: 13)),
          const SizedBox(width: 6),
        ],
        Text(
          country.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: _sans(
            context,
            12,
            PulseInsight.inkOnCream,
            weight: FontWeight.w600,
            height: 1.25,
          ),
        ),
        if (country.guest) ...[
          const SizedBox(width: 6),
          Text(
            tr('Guest'),
            style: _sans(
              context,
              11,
              PulseInsight.teal,
              weight: FontWeight.w700,
              height: 1.25,
            ),
          ),
        ],
      ],
    ),
  );
}

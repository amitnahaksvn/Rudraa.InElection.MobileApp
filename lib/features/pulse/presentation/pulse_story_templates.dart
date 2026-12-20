import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/widgets/civic_widgets.dart';
import '../data/pulse_event.dart';
import '../data/pulse_story.dart';
import 'pulse_insight.dart';
import 'pulse_parts.dart';

// The editorial pages of a Pulse, drawn as insight cards: one story to a
// card, a photograph in a consistent shape at its head, a headline a reader
// can take in at a glance, then short paragraphs and scannable key points.
// Nothing is set over a photograph, so no headline ever fights its picture
// for contrast, in either theme.
const pulseNight = Color(0xFF03121B);

Color storyBackground(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
    ? pulseNight
    : civicColors(context).bg;

Color storyAccent(BuildContext context) => PulseInsight.accent(context);

Color _ink(BuildContext context) => PulseInsight.ink(context);
Color _muted(BuildContext context) => PulseInsight.soft(context);
Color _edge(BuildContext context) => PulseInsight.edge(context);

/// The page for [card], with [pad] the room to leave for the device's edges
/// and the page indicator.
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
    // An unavailable photograph must not leave a large grey placeholder in
    // the card. The words simply take the room instead.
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
    child: ColoredBox(
      color: storyBackground(context),
      child: switch (widget.card.template) {
        StoryTemplate.editorial => _Editorial(
          card: widget.card,
          pad: widget.pad,
        ),
        StoryTemplate.numbers => _Numbers(card: widget.card, pad: widget.pad),
        StoryTemplate.impact => _Impact(card: widget.card, pad: widget.pad),
        StoryTemplate.timeline => _Timeline(
          card: widget.card,
          event: widget.event,
          pad: widget.pad,
          onExplore: widget.onExplore,
        ),
      },
    ),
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
  _ => Icons.circle,
};

String _headline(StoryCard card) =>
    card.title ?? (card.heading == null ? '' : tr(card.heading!));

/// The scrollable page around one insight card. The card is at least as tall
/// as the room allows, so a short page still feels like one complete card,
/// and a long one simply scrolls — text is never shrunk to fit.
class _InsightPage extends StatelessWidget {
  final EdgeInsets pad;
  final Widget child;

  const _InsightPage({required this.pad, required this.child});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, room) {
      final top = pad.top + 56;
      final bottom = pad.bottom + 16;
      return SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          PulseInsight.gutter,
          top,
          PulseInsight.gutter,
          bottom,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: (room.maxHeight - top - bottom).clamp(
              0.0,
              double.infinity,
            ),
          ),
          child: PulseInsightCard(padding: EdgeInsets.zero, child: child),
        ),
      );
    },
  );
}

/// The words of a card, inside its photograph.
class _CardBody extends StatelessWidget {
  final List<Widget> children;

  const _CardBody(this.children);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      PulseInsight.cardPadding,
      18,
      PulseInsight.cardPadding,
      PulseInsight.cardPadding,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    ),
  );
}

class _Headline extends StatelessWidget {
  final String text;
  final double size;

  const _Headline(this.text, {this.size = 30});

  /// Long headlines (a newspaper's own) are set a little smaller, so the
  /// card keeps its balance without the words becoming hard to read.
  double get _size => text.length > 80
      ? size * 0.8
      : text.length > 48
      ? size * 0.9
      : size;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(text, style: PulseInsight.headline(context, size: _size)),
  );
}

/// Where this page sits in the story: a small, clear label above the
/// headline, never competing with it.
class _Kicker extends StatelessWidget {
  final String? text;

  const _Kicker(this.text);

  @override
  Widget build(BuildContext context) {
    if (text == null || text!.trim().isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              color: storyAccent(context),
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              text!.trim().toUpperCase(),
              style: PulseInsight.label(context),
            ),
          ),
        ],
      ),
    );
  }
}

/// The paragraphs of a page. The first is the insight itself and is set as a
/// standfirst; the rest follow at a comfortable reading size and spacing.
class _Words extends StatelessWidget {
  final List<String> paragraphs;

  /// The last paragraph, set a little heavier, when there are two or more.
  final bool emphasise;

  const _Words(this.paragraphs, {this.emphasise = false});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (var i = 0; i < paragraphs.length; i++) ...[
        if (i > 0) const SizedBox(height: 14),
        Text(
          paragraphs[i],
          style: i == 0
              ? PulseInsight.standfirst(context, color: _ink(context))
              : PulseInsight.body(
                  context,
                  weight:
                      emphasise &&
                          paragraphs.length > 1 &&
                          i == paragraphs.length - 1
                      ? FontWeight.w600
                      : FontWeight.w400,
                ),
        ),
      ],
    ],
  );
}

/// Where the page's facts came from, as attribution a reader can actually
/// read — one chip per source, under a quiet rule.
class _Sources extends StatelessWidget {
  final List<String> sources;

  const _Sources(this.sources);

  @override
  Widget build(BuildContext context) {
    final named = [
      for (final source in sources)
        if (source.trim().isNotEmpty) source.trim(),
    ];
    if (named.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Divider(color: _edge(context), height: 1),
          const SizedBox(height: 14),
          Text(
            tr('Sources').toUpperCase(),
            style: PulseInsight.label(context, color: _muted(context)),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final source in named)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: civicColors(context).accentSoft.withValues(
                      alpha: PulseInsight.isDark(context) ? 0.35 : 0.55,
                    ),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    source,
                    style: PulseInsight.meta(
                      context,
                      color: _ink(context),
                    ).copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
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
          return ColoredBox(color: storyBackground(context));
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
        errorWidget: (_, _, _) {
          scope?.onFailure(url);
          return ColoredBox(color: storyBackground(context));
        },
      ),
    );
  }
}

/// The card's photograph, edge to edge at its head, with its caption kept
/// with it. A missing photograph leaves no hole: the headline leads instead.
class _CardPhoto extends StatelessWidget {
  final String url;
  final double focusX;
  final String? caption;

  const _CardPhoto({required this.url, this.focusX = 0, this.caption});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      AspectRatio(
        aspectRatio: PulseInsight.photoAspect,
        child: _Photo(url, focusX: focusX),
      ),
      if (caption != null && caption!.trim().isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(
            PulseInsight.cardPadding,
            10,
            PulseInsight.cardPadding,
            0,
          ),
          child: Text(caption!.trim(), style: PulseInsight.meta(context)),
        ),
    ],
  );
}

/// One key point: an icon to scan by, a clear heading, then the words.
class _Section extends StatelessWidget {
  final StoryItem item;

  const _Section(this.item);

  @override
  Widget build(BuildContext context) {
    final accent = storyAccent(context);
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: accent.withValues(
                alpha: PulseInsight.isDark(context) ? 0.16 : 0.1,
              ),
              shape: BoxShape.circle,
            ),
            child: Icon(
              item.icon.isEmpty ? Icons.circle : storyIcon(item.icon),
              size: item.icon.isEmpty ? 8 : 19,
              color: accent,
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
                    style: PulseInsight.body(
                      context,
                      size: 16.5,
                      weight: FontWeight.w700,
                    ).copyWith(height: 1.35),
                  ),
                if (item.text.isNotEmpty) ...[
                  if (item.title != null) const SizedBox(height: 3),
                  Text(
                    item.text,
                    style: PulseInsight.body(
                      context,
                      size: 15.5,
                      color: _muted(context),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── 1. Editorial ─────────────────────────────────────────────────────────

/// The insight itself: photograph, headline, a short summary, key points.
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
    return _InsightPage(
      pad: pad,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (photo != null)
            _CardPhoto(url: photo, focusX: card.focusX, caption: caption),
          _CardBody([
            _Kicker(card.kicker),
            _Headline(_headline(card), size: 32),
            if (card.paragraphs.isNotEmpty) ...[
              const SizedBox(height: 14),
              _Words(card.paragraphs, emphasise: true),
            ],
            for (final item in card.items) _Section(item),
            _Sources(card.sources),
          ]),
        ],
      ),
    );
  }
}

// ── 2. Numbers ───────────────────────────────────────────────────────────

/// A prominent figure, supporting photographs where supplied, and clear
/// tiles for the remaining values and labels.
class _Numbers extends StatelessWidget {
  final StoryCard card;
  final EdgeInsets pad;

  const _Numbers({required this.card, required this.pad});

  @override
  Widget build(BuildContext context) {
    final stat = card.stat;
    // Keep a photograph alongside the fact it describes, rather than
    // showing the photo in one row and repeating its fact in another.
    final byUrl = <String, StoryImage>{
      // Lead with the supporting facts; the hero statistic is already above.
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
    final remaining = card.items
        .where((item) => !paired.values.contains(item))
        .toList();
    StoryImage panelImage(StoryImage photo) => StoryImage(
      url: photo.url,
      caption: paired[photo.url]?.title ?? photo.caption,
    );
    return _InsightPage(
      pad: pad,
      child: LayoutBuilder(
        builder: (context, room) {
          final fullWidth = room.maxWidth - 2 * PulseInsight.cardPadding;
          final compact =
              fullWidth < 300 ||
              MediaQuery.textScalerOf(context).scale(1) > 1.3;
          final width = compact ? fullWidth : (fullWidth - 12) / 2;
          final groups = <Widget>[];
          var i = 0;
          while (i < remaining.length) {
            final item = remaining[i];
            if (item.icon == 'label') {
              groups.add(
                Padding(
                  padding: const EdgeInsets.only(top: 22, bottom: 4),
                  child: Text(
                    item.text.toUpperCase(),
                    style: PulseInsight.label(context),
                  ),
                ),
              );
              i++;
            } else if (item.title != null) {
              final run = <StoryItem>[];
              while (i < remaining.length &&
                  remaining[i].title != null &&
                  remaining[i].icon != 'label') {
                run.add(remaining[i++]);
              }
              groups.add(
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    for (final item in run)
                      SizedBox(width: width, child: _FigureTile(item)),
                  ],
                ),
              );
            } else {
              final run = <StoryItem>[];
              while (i < remaining.length &&
                  remaining[i].title == null &&
                  remaining[i].icon != 'label') {
                run.add(remaining[i++]);
              }
              groups.add(
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final item in run) PulseInsightChip(text: item.text),
                  ],
                ),
              );
            }
          }
          return _CardBody([
            _Kicker(card.kicker),
            _Headline(_headline(card), size: 30),
            if (stat != null && stat.value.trim().isNotEmpty) ...[
              const SizedBox(height: 18),
              _HeroStatistic(
                value: stat.value,
                label: stat.label,
                compact: compact,
              ),
            ],
            if (photos.isNotEmpty) ...[
              const SizedBox(height: 18),
              if (photos.length == 1 || compact)
                for (final photo in photos)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: _ImagePanel(
                      panelImage(photo),
                      detail: paired[photo.url]?.text,
                    ),
                  )
              else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 12,
                  children: [
                    for (final photo in photos)
                      Expanded(
                        child: _ImagePanel(
                          panelImage(photo),
                          detail: paired[photo.url]?.text,
                        ),
                      ),
                  ],
                ),
            ],
            if (card.paragraphs.isNotEmpty) ...[
              const SizedBox(height: 6),
              _Words(card.paragraphs),
            ],
            for (final group in groups) ...[const SizedBox(height: 16), group],
            _Sources(card.sources),
          ]);
        },
      ),
    );
  }
}

/// The one big figure, on its own quiet panel so it can be read at a glance.
class _HeroStatistic extends StatelessWidget {
  final String value, label;
  final bool compact;

  const _HeroStatistic({
    required this.value,
    required this.label,
    required this.compact,
  });

  @override
  Widget build(BuildContext context) {
    final accent = storyAccent(context);
    final number = Text(
      value,
      style: PulseInsight.headline(
        context,
        size: value.length <= 2
            ? 72
            : value.length <= 5
            ? 56
            : 40,
        color: accent,
      ).copyWith(height: 1.02),
    );
    final words = Text(
      label,
      style: PulseInsight.headline(context, size: 22).copyWith(height: 1.25),
    );
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      decoration: BoxDecoration(
        color: accent.withValues(
          alpha: PulseInsight.isDark(context) ? 0.12 : 0.08,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: accent.withValues(alpha: 0.3)),
      ),
      child: compact || label.isEmpty || value.length > 5
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                number,
                if (label.isNotEmpty) ...[const SizedBox(height: 6), words],
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Flexible(
                  flex: 4,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: number,
                  ),
                ),
                const SizedBox(width: 18),
                Container(width: 1, height: 72, color: _edge(context)),
                const SizedBox(width: 18),
                Expanded(flex: 5, child: words),
              ],
            ),
    );
  }
}

class _ImagePanel extends StatelessWidget {
  final StoryImage image;
  final String? detail;

  const _ImagePanel(this.image, {this.detail});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: AspectRatio(aspectRatio: 4 / 3, child: _Photo(image.url)),
      ),
      if (image.caption != null) ...[
        const SizedBox(height: 10),
        Text(
          image.caption!,
          style: PulseInsight.body(
            context,
            size: 15.5,
            weight: FontWeight.w700,
          ).copyWith(height: 1.35),
        ),
      ],
      if (detail != null && detail!.isNotEmpty && detail != image.caption) ...[
        const SizedBox(height: 4),
        Text(
          detail!,
          style: PulseInsight.body(context, size: 15, color: _muted(context)),
        ),
      ],
    ],
  );
}

class _FigureTile extends StatelessWidget {
  final StoryItem item;

  const _FigureTile(this.item);

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: civicColors(context).surface2
          .withValues(alpha: PulseInsight.isDark(context) ? 0.45 : 0.7),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: _edge(context)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_hasPhoto(context, item.imageUrl)) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: AspectRatio(
              aspectRatio: 16 / 10,
              child: _Photo(item.imageUrl!),
            ),
          ),
          const SizedBox(height: 12),
        ],
        Text(
          item.title!,
          style: PulseInsight.headline(
            context,
            size: 26,
            color: storyAccent(context),
          ),
        ),
        if (item.text.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            item.text,
            style: PulseInsight.body(context, size: 15, color: _muted(context)),
          ),
        ],
      ],
    ),
  );
}

// ── 3. Impact ────────────────────────────────────────────────────────────

/// Why it matters: the photograph, the headline, then headed key points.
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
    final caption = card.images
        .where((image) => image.url == photos.firstOrNull)
        .map((image) => image.caption)
        .firstOrNull;
    return _InsightPage(
      pad: pad,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (photos.length == 1)
            _CardPhoto(url: photos.first, focusX: card.focusX, caption: caption)
          else if (photos.length > 1)
            // Two photographs, side by side and whole — never sliced into
            // one another, so each can be seen for what it shows.
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
              child: Row(
                spacing: 8,
                children: [
                  for (final photo in photos)
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: AspectRatio(
                          aspectRatio: 4 / 3,
                          child: _Photo(photo, focusX: card.focusX),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          _CardBody([
            _Kicker(card.kicker),
            _Headline(_headline(card), size: 30),
            if (card.paragraphs.isNotEmpty) ...[
              const SizedBox(height: 14),
              _Words(card.paragraphs),
            ],
            for (final item in card.items) _Section(item),
            _Sources(card.sources),
          ]),
        ],
      ),
    );
  }
}

// ── 4. Timeline ──────────────────────────────────────────────────────────

/// Dated entries on a quiet line: filled where it has happened, hollow
/// where it is still to come, and the way on to the detail.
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
  Widget build(BuildContext context) {
    final items = card.items;
    final accent = storyAccent(context);
    return _InsightPage(
      pad: pad,
      child: _CardBody([
        _Kicker(card.kicker),
        _Headline(_headline(card), size: 30),
        if (card.paragraphs.isNotEmpty) ...[
          const SizedBox(height: 14),
          _Words(card.paragraphs),
        ],
        const SizedBox(height: 22),
        for (var i = 0; i < items.length; i++)
          _Entry(
            item: items[i],
            first: i == 0,
            last: i == items.length - 1,
            photoFirst: items.every(
              (item) => _hasPhoto(context, item.imageUrl),
            ),
          ),
        if (card.action == 'explore' || card.action == 'end') ...[
          const SizedBox(height: 10),
          Divider(color: _edge(context), height: 1),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: onExplore,
            style: OutlinedButton.styleFrom(
              foregroundColor: accent,
              side: BorderSide(color: accent.withValues(alpha: 0.65)),
              minimumSize: const Size.fromHeight(52),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              textStyle: PulseInsight.body(
                context,
                size: 15.5,
                weight: FontWeight.w700,
              ),
            ),
            icon: const Icon(Icons.timeline_rounded, size: 20),
            label: Text(tr('Explore detailed information')),
          ),
        ],
        if (card.action == 'end') ...[
          const SizedBox(height: 12),
          Builder(
            builder: (context) => FilledButton.icon(
              onPressed: () => sharePulse(context, [
                event.name,
              ], incidentId: event.incidentId),
              style: FilledButton.styleFrom(
                backgroundColor: accent,
                foregroundColor: PulseInsight.isDark(context)
                    ? const Color(0xFF002331)
                    : Colors.white,
                minimumSize: const Size.fromHeight(52),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                textStyle: PulseInsight.body(
                  context,
                  size: 15.5,
                  weight: FontWeight.w700,
                ),
              ),
              icon: const Icon(Icons.ios_share_rounded, size: 20),
              label: Text(tr('Share this story')),
            ),
          ),
        ],
        _Sources(card.sources),
      ]),
    );
  }
}

class _Entry extends StatelessWidget {
  final StoryItem item;
  final bool first, last, photoFirst;

  const _Entry({
    required this.item,
    required this.first,
    required this.last,
    required this.photoFirst,
  });

  @override
  Widget build(BuildContext context) {
    final largeText = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final width = MediaQuery.sizeOf(context).width;
    final leadingPhoto = photoFirst && !largeText && width >= 340;
    final thumb = (width * 0.3).clamp(92.0, 124.0).toDouble();
    final photo = !_hasPhoto(context, item.imageUrl)
        ? null
        : ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: SizedBox(
              width: leadingPhoto ? thumb : 104,
              height: (leadingPhoto ? thumb : 104) * 0.78,
              child: _Photo(item.imageUrl!),
            ),
          );
    final accent = storyAccent(context);
    Widget rule() => Container(width: 2, color: accent.withValues(alpha: 0.4));
    final rail = SizedBox(
      width: 24,
      child: Column(
        children: [
          SizedBox(height: 6, child: first ? null : rule()),
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: item.icon == 'upcoming'
                  ? PulseInsight.cardColor(context)
                  : accent,
              border: Border.all(color: accent, width: 2.5),
            ),
          ),
          if (!last) Expanded(child: rule()),
        ],
      ),
    );
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (item.title != null)
          Text(
            item.title!,
            style: PulseInsight.body(
              context,
              size: 13.5,
              color: accent,
              weight: FontWeight.w800,
            ).copyWith(height: 1.3, letterSpacing: 0.4),
          ),
        if (item.text.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            item.text,
            style: item.text.length < 90
                ? PulseInsight.headline(
                    context,
                    size: 18,
                  ).copyWith(height: 1.38, letterSpacing: 0)
                : PulseInsight.body(context, size: 15.5),
          ),
        ],
      ],
    );
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (leadingPhoto && photo != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 26),
              child: Align(alignment: Alignment.topCenter, child: photo),
            ),
          rail,
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: last ? 4 : 26),
              child: !leadingPhoto && photo != null
                  ? (largeText || width < 340
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              photo,
                              const SizedBox(height: 10),
                              words,
                            ],
                          )
                        : Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              photo,
                              const SizedBox(width: 14),
                              Expanded(child: words),
                            ],
                          ))
                  : words,
            ),
          ),
        ],
      ),
    );
  }
}

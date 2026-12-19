import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../core/localization/app_localizations.dart';
import '../data/pulse_event.dart';
import '../data/pulse_story.dart';
import 'pulse_parts.dart';
import '../../../core/widgets/civic_widgets.dart';

// Four editorial layouts. Use the application's theme for text and accents;
// the dark editorial ground stays deliberately quieter than the dashboard.
const pulseNight = Color(0xFF071521);
Color storyBackground(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
    ? pulseNight
    : civicColors(context).bg;
Color storyAccent(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
    ? const Color(0xFF33D6E4)
    : civicColors(context).accent;
Color _ink(BuildContext context) => civicColors(context).ink;
Color _muted(BuildContext context) => civicColors(context).inkSoft;
Color _surface(BuildContext context) => civicColors(context).surface;
Color _edge(BuildContext context) => civicColors(context).border;

/// The page for [card], with [pad] the room to leave for the device's edges and
/// the page indicator.
class StoryTemplatePage extends StatelessWidget {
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
  Widget build(BuildContext context) => _StoryPhotoScope(
    builder: photoBuilder,
    child: ColoredBox(
      color: storyBackground(context),
      child: switch (card.template) {
        StoryTemplate.editorial => _Editorial(card: card, pad: pad),
        StoryTemplate.numbers => _Numbers(card: card, pad: pad),
        StoryTemplate.impact => _Impact(card: card, pad: pad),
        StoryTemplate.timeline => _Timeline(
          card: card,
          event: event,
          pad: pad,
          onExplore: onExplore,
        ),
      },
    ),
  );
}

class _StoryPhotoScope extends InheritedWidget {
  final Widget Function(BuildContext, String, double)? builder;
  const _StoryPhotoScope({required this.builder, required super.child});
  @override
  bool updateShouldNotify(_StoryPhotoScope oldWidget) =>
      oldWidget.builder != builder;
}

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

TextStyle _serif(BuildContext context, double size) =>
    pulseSerif(size, height: 1.08).copyWith(
      color: _ink(context),
      fontWeight: FontWeight.w700,
      letterSpacing: -0.3,
    );

class _Headline extends StatelessWidget {
  final String text;
  final double size;
  const _Headline(this.text, {this.size = 28});

  /// Long headlines (a newspaper's own) are set smaller, so the page keeps room.
  double get _size => text.length > 80
      ? size * 0.78
      : text.length > 48
      ? size * 0.88
      : size;

  @override
  Widget build(BuildContext context) =>
      Semantics(header: true, child: Text(text, style: _serif(context, _size)));
}

class _Kicker extends StatelessWidget {
  final String? text;
  const _Kicker(this.text);

  @override
  Widget build(BuildContext context) => text == null
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text(
            text!.toUpperCase(),
            style: pulseSans(
              12,
              color: storyAccent(context),
              weight: FontWeight.w700,
            ).copyWith(letterSpacing: 1.4),
          ),
        );
}

class _Words extends StatelessWidget {
  final List<String> paragraphs;

  /// The last paragraph, set heavier, when there are two or more.
  final bool emphasise;
  const _Words(this.paragraphs, {this.emphasise = false});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (var i = 0; i < paragraphs.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text(
            paragraphs[i],
            style: pulseSans(
              16,
              color: _ink(context),
              height: 1.5,
              weight:
                  emphasise &&
                      paragraphs.length > 1 &&
                      i == paragraphs.length - 1
                  ? FontWeight.w700
                  : FontWeight.w400,
            ),
          ),
        ),
    ],
  );
}

class _Sources extends StatelessWidget {
  final List<String> sources;
  const _Sources(this.sources);

  @override
  Widget build(BuildContext context) => sources.isEmpty
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(top: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Divider(color: _edge(context), height: 1),
              const SizedBox(height: 8),
              Text(
                '${tr('Sources')}: ${sources.join(' · ')}',
                style: pulseSans(12, color: _muted(context), height: 1.4),
              ),
            ],
          ),
        );
}

class _Photo extends StatelessWidget {
  final String url;
  final double focusX;
  const _Photo(this.url, {this.focusX = 0});

  @override
  Widget build(BuildContext context) {
    final custom = context
        .dependOnInheritedWidgetOfExactType<_StoryPhotoScope>()
        ?.builder;
    if (custom != null) return custom(context, url, focusX);
    return LayoutBuilder(
      builder: (context, room) => CachedNetworkImage(
        imageUrl: url,
        fit: BoxFit.cover,
        alignment: Alignment(focusX, 0),
        memCacheWidth: (room.maxWidth.isFinite
            ? (room.maxWidth * MediaQuery.devicePixelRatioOf(context))
                  .round()
                  .clamp(160, 1170)
                  .toInt()
            : 1170),
        fadeInDuration: const Duration(milliseconds: 200),
        errorWidget: (_, _, _) => ColoredBox(
          color: _surface(context),
          child: Center(
            child: Icon(
              Icons.image_not_supported_outlined,
              color: _muted(context),
            ),
          ),
        ),
      ),
    );
  }
}

// ── 1. Editorial ─────────────────────────────────────────────────────────

/// A large photograph fading into a big headline and a few lines.
class _Editorial extends StatelessWidget {
  final StoryCard card;
  final EdgeInsets pad;
  const _Editorial({required this.card, required this.pad});

  @override
  Widget build(BuildContext context) {
    final photo = card.imageUrl ?? card.images.firstOrNull?.url;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return LayoutBuilder(
      builder: (context, room) {
        // The photograph and title form one editorial composition. Keep the
        // whole composition in the scroll flow, not a fixed background with
        // moving text sliding across it.
        final heroHeight = (room.maxHeight * 0.49)
            .clamp(180.0, 480.0)
            .toDouble();
        return SingleChildScrollView(
          padding: EdgeInsets.only(bottom: pad.bottom + 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Stack(
                children: [
                  if (photo != null)
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      height: heroHeight,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          _Photo(photo, focusX: card.focusX),
                          DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  const Color(0x72000000),
                                  Colors.transparent,
                                  storyBackground(
                                    context,
                                  ).withValues(alpha: 0.88),
                                  storyBackground(context),
                                ],
                                stops: const [0, 0.22, 0.86, 1],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      24,
                      photo == null
                          ? pad.top + 78
                          : heroHeight - (dark ? 55 : 14),
                      24,
                      0,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 36,
                          height: 3,
                          color: storyAccent(context),
                        ),
                        const SizedBox(height: 12),
                        _Kicker(card.kicker),
                        _Headline(_headline(card), size: 40),
                      ],
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 14, 24, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Words(card.paragraphs, emphasise: true),
                    for (final item in card.items) _Section(item),
                    _Sources(card.sources),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ── 2. Numbers ───────────────────────────────────────────────────────────

/// A prominent figure, supporting photographs where supplied, and open
/// editorial rows for the remaining values and labels.
class _Numbers extends StatelessWidget {
  final StoryCard card;
  final EdgeInsets pad;
  const _Numbers({required this.card, required this.pad});

  @override
  Widget build(BuildContext context) {
    final stat = card.stat;
    final photos = [
      ...card.images,
      if (card.images.isEmpty && card.imageUrl != null)
        StoryImage(url: card.imageUrl!),
    ];
    return LayoutBuilder(
      builder: (context, room) {
        final fullWidth = room.maxWidth - 48;
        final compact =
            fullWidth < 265 || MediaQuery.textScalerOf(context).scale(1) > 1.3;
        final width = compact ? fullWidth : (fullWidth - 12) / 2;
        final groups = <Widget>[];
        var i = 0;
        while (i < card.items.length) {
          final item = card.items[i];
          if (item.icon == 'label') {
            groups.add(
              Padding(
                padding: const EdgeInsets.only(top: 18, bottom: 8),
                child: Text(
                  item.text,
                  style: pulseSans(
                    13,
                    color: storyAccent(context),
                    weight: FontWeight.w700,
                  ),
                ),
              ),
            );
            i++;
          } else if (item.title != null) {
            final run = <StoryItem>[];
            while (i < card.items.length &&
                card.items[i].title != null &&
                card.items[i].icon != 'label') {
              run.add(card.items[i++]);
            }
            groups.add(
              Wrap(
                spacing: 12,
                runSpacing: 14,
                children: [
                  for (final item in run)
                    SizedBox(width: width, child: _FigureTile(item)),
                ],
              ),
            );
          } else {
            final run = <StoryItem>[];
            while (i < card.items.length &&
                card.items[i].title == null &&
                card.items[i].icon != 'label') {
              run.add(card.items[i++]);
            }
            groups.add(
              Wrap(
                spacing: 12,
                runSpacing: 10,
                children: [
                  for (final item in run)
                    Text(
                      item.text,
                      style: pulseSans(
                        14,
                        color: _ink(context),
                        weight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
            );
          }
        }
        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(24, pad.top + 72, 24, pad.bottom + 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Kicker(card.kicker),
              _Headline(_headline(card), size: 38),
              if (stat != null &&
                  stat.value.trim().isNotEmpty &&
                  !(stat.label.isEmpty &&
                      _headline(card).contains(stat.value))) ...[
                const SizedBox(height: 20),
                _HeroStatistic(
                  value: stat.value,
                  label: stat.label,
                  compact: compact,
                ),
                const SizedBox(height: 18),
              ],
              if (photos.isNotEmpty) ...[
                const SizedBox(height: 18),
                if (photos.length == 1 || compact) ...[
                  for (final photo in photos.take(2))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _ImagePanel(photo, height: 180),
                    ),
                ] else
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 12,
                    children: [
                      for (final photo in photos.take(2))
                        Expanded(child: _ImagePanel(photo, height: 162)),
                    ],
                  ),
              ],
              if (card.paragraphs.isNotEmpty) ...[
                const SizedBox(height: 16),
                _Words(card.paragraphs),
              ],
              for (final group in groups) ...[
                const SizedBox(height: 14),
                group,
              ],
              _Sources(card.sources),
            ],
          ),
        );
      },
    );
  }
}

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
    final number = Text(
      value,
      style: _serif(
        context,
        value.length <= 5 ? 82 : 54,
      ).copyWith(color: storyAccent(context), height: 1.02),
    );
    final words = Text(label, style: _serif(context, 22).copyWith(height: 1.2));
    if (compact || label.isEmpty || value.length > 5) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          number,
          if (label.isNotEmpty) ...[const SizedBox(height: 5), words],
        ],
      );
    }
    return Row(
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
        const SizedBox(width: 16),
        Container(width: 1, height: 62, color: _edge(context)),
        const SizedBox(width: 16),
        Expanded(flex: 5, child: words),
      ],
    );
  }
}

class _ImagePanel extends StatelessWidget {
  final StoryImage image;
  final double height;
  const _ImagePanel(this.image, {required this.height});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(
          width: double.infinity,
          height: height,
          child: _Photo(image.url),
        ),
      ),
      if (image.caption != null) ...[
        const SizedBox(height: 6),
        Text(
          image.caption!,
          style: pulseSans(
            15,
            color: _ink(context),
            weight: FontWeight.w600,
            height: 1.35,
          ),
        ),
      ],
    ],
  );
}

class _FigureTile extends StatelessWidget {
  final StoryItem item;
  const _FigureTile(this.item);

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Divider(color: _edge(context), height: 1),
      const SizedBox(height: 12),
      if (item.imageUrl != null) ...[
        _ImagePanel(StoryImage(url: item.imageUrl!), height: 100),
        const SizedBox(height: 8),
      ],
      Text(
        item.title!,
        style: _serif(context, 26).copyWith(color: storyAccent(context)),
      ),
      if (item.text.isNotEmpty)
        Text(
          item.text,
          style: pulseSans(14, color: _ink(context), height: 1.35),
        ),
    ],
  );
}

// ── 3. Impact ────────────────────────────────────────────────────────────

/// A photograph (or two, split on a diagonal), a headline and headed sections.
class _Impact extends StatelessWidget {
  final StoryCard card;
  final EdgeInsets pad;
  const _Impact({required this.card, required this.pad});

  @override
  Widget build(BuildContext context) {
    final photos = [
      for (final i in card.images) i.url,
      if (card.images.isEmpty && card.imageUrl != null) card.imageUrl!,
    ].take(2).toList();
    final height = (MediaQuery.sizeOf(context).height * 0.40)
        .clamp(160.0, 390.0)
        .toDouble();
    final headline = _headline(card);
    return LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        padding: EdgeInsets.only(
          top: photos.isEmpty ? pad.top + 60 : 0,
          bottom: pad.bottom + 84,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: photos.isEmpty
                ? (box.maxHeight - pad.top - 60 - pad.bottom - 84).clamp(
                    0.0,
                    double.infinity,
                  )
                : 0,
          ),
          // A page with no photograph and few words sits in the middle of the
          // screen instead of leaving the lower half bare.
          child: Column(
            mainAxisAlignment: photos.isEmpty
                ? MainAxisAlignment.center
                : MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (photos.isNotEmpty)
                SizedBox(
                  height: height,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _Photo(photos.first, focusX: card.focusX),
                      if (photos.length > 1)
                        ClipPath(
                          clipper: const _Diagonal(),
                          child: _Photo(photos[1]),
                        ),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              const Color(0x72000000),
                              Colors.transparent,
                              Colors.transparent,
                              storyBackground(context),
                            ],
                            stops: const [0, 0.20, 0.76, 1],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  24,
                  photos.isEmpty ? 18 : 0,
                  24,
                  0,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 34,
                      height: 3,
                      color: storyAccent(context),
                    ),
                    const SizedBox(height: 12),
                    _Kicker(card.kicker),
                    _Headline(headline, size: 32),
                    const SizedBox(height: 16),
                    _Words(card.paragraphs),
                    for (final item in card.items) _Section(item),
                    _Sources(card.sources),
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

/// The lower-right half of the box, for the second of two photographs.
class _Diagonal extends CustomClipper<Path> {
  const _Diagonal();

  @override
  Path getClip(Size size) => Path()
    ..moveTo(size.width, 0)
    ..lineTo(size.width, size.height)
    ..lineTo(size.width * 0.15, size.height)
    ..lineTo(size.width * 0.62, 0)
    ..close();

  @override
  bool shouldReclip(_Diagonal oldClipper) => false;
}

/// A section of an impact page: a cyan heading (or an icon and a label), words
/// under it, and a thin line to its left.
class _Section extends StatelessWidget {
  final StoryItem item;
  const _Section(this.item);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: 2.5,
              color: storyAccent(context).withValues(alpha: 0.7),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (item.title != null)
                    Row(
                      spacing: 8,
                      children: [
                        if (item.icon.isNotEmpty)
                          Icon(
                            storyIcon(item.icon),
                            size: 20,
                            color: storyAccent(context),
                          ),
                        Expanded(
                          child: Text(
                            item.title!,
                            style: pulseSans(
                              16.5,
                              color: storyAccent(context),
                              weight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                  if (item.text.isNotEmpty)
                    Padding(
                      padding: EdgeInsets.only(top: item.title != null ? 3 : 0),
                      child: Text(
                        item.text,
                        style: pulseSans(
                          15.5,
                          color: _ink(context),
                          height: 1.4,
                        ),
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
}

// ── 4. Timeline ──────────────────────────────────────────────────────────

/// Dated entries on a cyan line: filled where it has happened, hollow where it
/// is still to come, and the way on to the detail.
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
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(22, pad.top + 76, 22, pad.bottom + 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Kicker(card.kicker),
          _Headline(_headline(card), size: 38),
          const SizedBox(height: 18),
          _Words(card.paragraphs),
          for (var i = 0; i < items.length; i++)
            _Entry(item: items[i], last: i == items.length - 1),
          if (card.action == 'explore' || card.action == 'end') ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: onExplore,
                style: TextButton.styleFrom(
                  foregroundColor: storyAccent(context),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  alignment: Alignment.centerLeft,
                  textStyle: pulseSans(15, weight: FontWeight.w700),
                ),
                icon: null,
                label: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 8,
                  children: [
                    Flexible(child: Text(tr('Explore detailed information'))),
                    const Icon(Icons.arrow_forward_rounded, size: 20),
                  ],
                ),
              ),
            ),
          ],
          if (card.action == 'end') ...[
            const SizedBox(height: 6),
            Builder(
              builder: (context) => FilledButton(
                onPressed: () => sharePulse(context, [
                  event.name,
                ], incidentId: event.incidentId),
                style: FilledButton.styleFrom(
                  backgroundColor: storyAccent(context),
                  foregroundColor:
                      Theme.of(context).brightness == Brightness.dark
                      ? const Color(0xFF002331)
                      : Colors.white,
                  minimumSize: const Size.fromHeight(50),
                  textStyle: pulseSans(15, weight: FontWeight.w700),
                ),
                child: Text(tr('Share this story')),
              ),
            ),
          ],
          _Sources(card.sources),
        ],
      ),
    );
  }
}

class _Entry extends StatelessWidget {
  final StoryItem item;
  final bool last;
  const _Entry({required this.item, required this.last});

  @override
  Widget build(BuildContext context) {
    final done = item.icon == 'done';
    final largeText = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final thumb = MediaQuery.sizeOf(context).width < 360 ? 74.0 : 100.0;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 30,
            child: Column(
              children: [
                const SizedBox(height: 4),
                Container(
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: done
                        ? storyAccent(context)
                        : storyBackground(context),
                    border: Border.all(color: storyAccent(context), width: 2.5),
                  ),
                ),
                if (!last)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      color: storyAccent(context).withValues(alpha: 0.45),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: last ? 4 : 20),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 12,
                children: [
                  if (item.imageUrl != null && !largeText)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: SizedBox(
                        width: thumb,
                        height: thumb,
                        child: _Photo(item.imageUrl!),
                      ),
                    ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (item.imageUrl != null && largeText) ...[
                          _ImagePanel(
                            StoryImage(url: item.imageUrl!),
                            height: 120,
                          ),
                          const SizedBox(height: 8),
                        ],
                        if (item.title != null)
                          Text(
                            item.title!,
                            style: _serif(context, 18).copyWith(
                              color: storyAccent(context),
                              height: 1.2,
                            ),
                          ),
                        if (item.text.isNotEmpty)
                          Text(
                            item.text,
                            style: pulseSans(
                              15,
                              color: _ink(context),
                              height: 1.42,
                            ),
                          ),
                      ],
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
}

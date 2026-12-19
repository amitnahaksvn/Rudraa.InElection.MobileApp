import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../core/localization/app_localizations.dart';
import '../data/pulse_event.dart';
import '../data/pulse_story.dart';
import 'pulse_parts.dart';

// The four ways an editorial page of a Pulse story is drawn. They are layouts,
// not fixed pages: any topic uses any of them, in any order, as the server
// composes its pages. Always drawn at night, as the photographs are: deep navy,
// a cyan accent, white serif headlines and plain sans text, with whitespace
// rather than boxes between things.

const pulseNight = Color(0xFF031622);
const _cyan = Color(0xFF22DCEE);
const _muted = Color(0xFFA9C0CC);

/// The page for [card], with [pad] the room to leave for the device's edges and
/// the page indicator.
class StoryTemplatePage extends StatelessWidget {
  final StoryCard card;
  final PulseEvent event;
  final EdgeInsets pad;
  final VoidCallback onExplore;
  const StoryTemplatePage({
    super.key,
    required this.card,
    required this.event,
    required this.pad,
    required this.onExplore,
  });

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: pulseNight,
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
  );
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

TextStyle _serif(double size) => pulseSerif(size, height: 1.06).copyWith(
  color: Colors.white,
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
      Semantics(header: true, child: Text(text, style: _serif(_size)));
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
              color: _cyan,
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
              15,
              color: Colors.white.withValues(alpha: 0.92),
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
          padding: const EdgeInsets.only(top: 8),
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                tr('Sources').toUpperCase(),
                style: pulseSans(
                  11,
                  color: _muted,
                  weight: FontWeight.w700,
                ).copyWith(letterSpacing: 0.8),
              ),
              for (final s in sources)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white12,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    s,
                    style: pulseSans(
                      11.5,
                      color: const Color(0xFFC9DCE5),
                      weight: FontWeight.w600,
                    ),
                  ),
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
  Widget build(BuildContext context) => CachedNetworkImage(
    imageUrl: url,
    fit: BoxFit.cover,
    alignment: Alignment(focusX, 0),
    memCacheWidth: 1170,
    fadeInDuration: const Duration(milliseconds: 200),
    errorWidget: (_, _, _) => const ColoredBox(color: Color(0xFF0A2635)),
  );
}

// ── 1. Editorial ─────────────────────────────────────────────────────────

/// A large photograph fading into a big headline and a few lines.
class _Editorial extends StatelessWidget {
  final StoryCard card;
  final EdgeInsets pad;
  const _Editorial({required this.card, required this.pad});

  @override
  Widget build(BuildContext context) {
    final photo = card.imageUrl;
    return LayoutBuilder(
      builder: (context, room) {
        final long = _headline(card).length > 48;
        final photoHeight = room.maxHeight * (long ? 0.44 : 0.5);
        return Stack(
          fit: StackFit.expand,
          children: [
            if (photo != null)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: photoHeight,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    _Photo(photo, focusX: card.focusX),
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Color(0x66031622),
                            Color(0x00031622),
                            Color(0xE6031622),
                            pulseNight,
                          ],
                          stops: [0, 0.35, 0.82, 1],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                26,
                photo != null ? photoHeight - 80 : pad.top + 72,
                26,
                pad.bottom + 24,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Kicker(card.kicker),
                  _Headline(_headline(card), size: 32),
                  const SizedBox(height: 16),
                  _Words(card.paragraphs, emphasise: true),
                  _Sources(card.sources),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

// ── 2. Numbers ───────────────────────────────────────────────────────────

/// A headline, one big figure, and what supports it: figure tiles and names,
/// each run under its own small label. No photographs: a figure is not a picture.
class _Numbers extends StatelessWidget {
  final StoryCard card;
  final EdgeInsets pad;
  const _Numbers({required this.card, required this.pad});

  @override
  Widget build(BuildContext context) {
    final stat = card.stat;
    final width = MediaQuery.sizeOf(context).width;
    final tile = (width - 52 - 12) / 2;
    final hasLabel = stat != null && stat.label.isNotEmpty;

    // The items in order, each run of one kind (tiles, a label, names) as a group.
    final groups = <Widget>[];
    var i = 0;
    final items = card.items;
    while (i < items.length) {
      final item = items[i];
      if (item.icon == 'label') {
        groups.add(
          Padding(
            padding: const EdgeInsets.only(top: 26, bottom: 12),
            child: Text(
              item.text.toUpperCase(),
              style: pulseSans(
                11.5,
                color: _cyan,
                weight: FontWeight.w700,
              ).copyWith(letterSpacing: 1.2),
            ),
          ),
        );
        i++;
      } else if (item.title != null) {
        final run = <StoryItem>[];
        while (i < items.length &&
            items[i].title != null &&
            items[i].icon != 'label') {
          run.add(items[i++]);
        }
        groups.add(
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [for (final f in run) _FigureTile(f, tile)],
            ),
          ),
        );
      } else {
        final run = <StoryItem>[];
        while (i < items.length &&
            items[i].title == null &&
            items[i].icon != 'label') {
          run.add(items[i++]);
        }
        groups.add(
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [for (final n in run) _NameChip(n.text)],
          ),
        );
      }
    }

    return LayoutBuilder(
      builder: (context, room) => SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(26, pad.top + 68, 26, pad.bottom + 24),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: room.maxHeight - (pad.top + 68) - (pad.bottom + 24),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Kicker(card.kicker),
              if (stat != null && !hasLabel)
                // A bare count sits beside the headline rather than on a page of its own.
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(child: _Headline(_headline(card))),
                    const SizedBox(width: 12),
                    Text(
                      stat.value,
                      style: _serif(44).copyWith(color: _cyan, height: 1),
                    ),
                  ],
                )
              else
                _Headline(_headline(card)),
              if (hasLabel) ...[
                const SizedBox(height: 20),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        _cyan.withValues(alpha: 0.22),
                        _cyan.withValues(alpha: 0.05),
                      ],
                    ),
                    border: Border.all(color: _cyan.withValues(alpha: 0.35)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          stat.value,
                          style: _serif(
                            58,
                          ).copyWith(color: _cyan, height: 1.05),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        stat.label,
                        style: pulseSans(
                          15,
                          color: Colors.white,
                          weight: FontWeight.w600,
                          height: 1.3,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (card.paragraphs.isNotEmpty) ...[
                const SizedBox(height: 16),
                _Words(card.paragraphs),
              ],
              if (stat != null && !hasLabel && groups.isNotEmpty)
                const SizedBox(height: 22),
              ...groups,
              _Sources(card.sources),
            ],
          ),
        ),
      ),
    );
  }
}

class _FigureTile extends StatelessWidget {
  final StoryItem item;
  final double width;
  const _FigureTile(this.item, this.width);

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.06),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: Colors.white12),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(item.title!, style: _serif(28).copyWith(color: _cyan)),
        ),
        if (item.text.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(item.text, style: pulseSans(13, color: _muted, height: 1.3)),
        ],
      ],
    ),
  );
}

class _NameChip extends StatelessWidget {
  final String text;
  const _NameChip(this.text);

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(999),
      border: Border.all(color: Colors.white12),
    ),
    child: Text(
      text,
      style: pulseSans(14, color: Colors.white, weight: FontWeight.w600),
    ),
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
    final height = MediaQuery.sizeOf(context).height * 0.3;
    final headline = _headline(card);
    return SingleChildScrollView(
      padding: EdgeInsets.only(bottom: pad.bottom + 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (photos.isNotEmpty)
            SizedBox(
              height: height + pad.top * 0.4,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _Photo(photos.first, focusX: card.focusX),
                  if (photos.length > 1)
                    ClipPath(
                      clipper: const _Diagonal(),
                      child: _Photo(photos[1]),
                    ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0x66031622),
                          Color(0x00031622),
                          pulseNight,
                        ],
                        stops: [0, 0.4, 1],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              26,
              photos.isEmpty ? pad.top + 68 : 4,
              26,
              0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(width: 34, height: 3, color: _cyan),
                const SizedBox(height: 12),
                _Kicker(card.kicker),
                _Headline(headline, size: 26),
                const SizedBox(height: 16),
                _Words(card.paragraphs),
                for (final item in card.items) _Section(item),
                _Sources(card.sources),
              ],
            ),
          ),
        ],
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
    final onlyTitle = item.text.isEmpty && item.title != null;
    if (onlyTitle) {
      // A point with no words under it: a tile, an icon and the line.
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _cyan.withValues(alpha: 0.25)),
          ),
          child: Row(
            spacing: 14,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: _cyan.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  storyIcon(item.icon.isEmpty ? 'target' : item.icon),
                  size: 22,
                  color: _cyan,
                ),
              ),
              Expanded(
                child: Text(
                  item.title!,
                  style: pulseSans(
                    15.5,
                    color: Colors.white,
                    weight: FontWeight.w700,
                    height: 1.3,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 2.5, color: _cyan.withValues(alpha: 0.7)),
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
                          Icon(storyIcon(item.icon), size: 20, color: _cyan),
                        Expanded(
                          child: Text(
                            item.title!,
                            style: pulseSans(
                              18,
                              color: _cyan,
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
                          color: Colors.white,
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
      padding: EdgeInsets.fromLTRB(26, pad.top + 68, 26, pad.bottom + 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Kicker(card.kicker),
          _Headline(_headline(card), size: 26),
          const SizedBox(height: 22),
          for (var i = 0; i < items.length; i++)
            _Entry(item: items[i], last: i == items.length - 1),
          if (card.action != null) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: onExplore,
                style: TextButton.styleFrom(
                  foregroundColor: _cyan,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  alignment: Alignment.centerLeft,
                  textStyle: pulseSans(15, weight: FontWeight.w700),
                ),
                icon: null,
                label: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 8,
                  children: [
                    Text(tr('Explore detailed information')),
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
                  backgroundColor: _cyan,
                  foregroundColor: const Color(0xFF002331),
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
    final done = item.icon != 'upcoming';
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
                    color: done ? _cyan : pulseNight,
                    border: Border.all(color: _cyan, width: 2.5),
                  ),
                ),
                if (!last)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      color: _cyan.withValues(alpha: 0.45),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: last ? 4 : 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (item.title != null)
                    Text(
                      item.title!,
                      style: pulseSans(
                        12.5,
                        color: _cyan,
                        weight: FontWeight.w800,
                      ),
                    ),
                  Text(
                    item.text,
                    style: pulseSans(
                      15.5,
                      color: done ? Colors.white : const Color(0xFFD7E4EB),
                      weight: FontWeight.w600,
                      height: 1.35,
                    ),
                  ),
                  if (item.imageUrl != null) ...[
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: SizedBox(
                        height: 110,
                        width: double.infinity,
                        child: _Photo(item.imageUrl!),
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

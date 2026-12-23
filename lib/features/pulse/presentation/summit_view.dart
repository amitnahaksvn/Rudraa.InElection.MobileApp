import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../../core/widgets/loading_photo.dart';
import '../../news/domain/entities/news_article.dart';
import '../data/pulse_event.dart';
import 'pulse_embed.dart';
import 'pulse_parts.dart';
import '../../../core/localization/app_localizations.dart';

// The summit template, drawn to its design: a canvas 850 wide, scaled to fit
// the phone's screen. All of its words and pictures come from the event's
// record and its news; a part with nothing to show is left out.
//   venue      beside the date
//   heroImage  the picture behind the title (else the event's own)
//   participants  [{name, flag}]   the members, flag an emoji
//   guests        [{name, flag}]   invited guests
//   moments       [{date, text}]   what has happened, newest first
//   outcomes   [text]           what the summit decided, above the moments
//   focus      [{icon, label}]   icon: growth, handshake, leaf, chip, people,
//              globe, institution, coins, infra, target, flag, star
//   highlights [{icon, value, label, sub}]   shown on a split screen only
//   pages      [{sections: [name]}]   splits the screen into pages side by side
//              under the header, each with the sections it names, in order:
//              highlights, focus, stories, countries, moments
//
// Any other topic whose record has `pages` is drawn here too.
//
// With no `pages` it is one page that stays still: the key moments scroll in
// their own block, which takes the height that is left.

const _design = 850.0;

/// The least height the sections need, above the menu. A shorter screen gets
/// the canvas scaled down.
const _least = 1500.0;

/// The same for a screen split into pages, each of which scrolls.
const _leastPage = 1100.0;
const _icons = <String, IconData>{
  'growth': Icons.bar_chart_rounded,
  'handshake': Icons.handshake_rounded,
  'leaf': Icons.eco_rounded,
  'chip': Icons.memory_rounded,
  'bolt': Icons.bolt_rounded,
  'people': Icons.groups_rounded,
  'globe': Icons.public_rounded,
  'institution': Icons.account_balance_rounded,
  'coins': Icons.savings_rounded,
  'infra': Icons.engineering_rounded,
  'target': Icons.track_changes_rounded,
  'flag': Icons.flag_rounded,
  'star': Icons.star_rounded,
};

class SummitView extends StatelessWidget {
  final PulseEvent event;
  final String dates;
  final Future<List<NewsArticle>> news;
  final VoidCallback? onRetry;
  final void Function(List<NewsArticle> news, int index) onOpen;
  final VoidCallback onSeeAll;

  const SummitView({
    super.key,
    required this.event,
    required this.dates,
    required this.news,
    this.onRetry,
    required this.onOpen,
    required this.onSeeAll,
  });

  @override
  Widget build(BuildContext context) {
    pulseTone(context);
    return Scaffold(
      backgroundColor: pulseGround,
      body: LayoutBuilder(
        builder: (context, room) {
          final s = room.maxWidth / _design;
          final pad = MediaQuery.viewPaddingOf(context);
          final bottom = pad.bottom / s + 10;
          // Inside the feed a long list would hold the reader on this screen.
          final stories = PulseEmbed.of(context) ? 3 : 10;
          return AnnotatedRegion<SystemUiOverlayStyle>(
            value: SystemUiOverlayStyle.light,
            child: FutureBuilder<List<NewsArticle>>(
              future: news,
              builder: (context, snap) {
                final pages = _pages(snap, stories);
                final least = pages.isEmpty ? _least : _leastPage;
                return FittedBox(
                  alignment: Alignment.topCenter,
                  child: SizedBox(
                    width: _design,
                    height: math.max(room.maxHeight / s, least + bottom),
                    // The canvas is already sized to the screen.
                    child: MediaQuery.withNoTextScaling(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          PulseHero(
                            event: event,
                            dates: dates,
                            inset: pad.top / s,
                            scale: s,
                            // A single page has less room to give the picture.
                            extra: pages.isEmpty ? 100 : 190,
                          ),
                          Expanded(
                            child: Padding(
                              padding: EdgeInsets.only(bottom: bottom),
                              child: pages.isEmpty
                                  ? _onePage(snap)
                                  : PulsePages(pages),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }

  Widget _onePage(AsyncSnapshot<List<NewsArticle>> snap) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        ?_focus(),
        // Short, to leave room for the moments.
        PulseStories(
          snap: snap,
          onOpen: onOpen,
          onSeeAll: onSeeAll,
          height: 294,
          titleLines: 2,
          topFirst: true,
          batch: 5,
          onRetry: onRetry,
        ),
        if (_countries('participants').isNotEmpty) _attending(),
        Expanded(
          child:
              _keyMoments(snap.data ?? const [], fill: true) ??
              const SizedBox.shrink(),
        ),
      ],
    ),
  );

  /// The record's pages, each with the sections it names; a page with nothing
  /// to show is left out. Empty where the record does not split the screen.
  List<Widget> _pages(AsyncSnapshot<List<NewsArticle>> snap, int stories) => [
    for (final names in event.pages) ?_page(names, snap, stories),
  ];

  Widget? _page(
    List<String> names,
    AsyncSnapshot<List<NewsArticle>> snap,
    int stories,
  ) {
    // Moments on their own take the whole page and scroll inside their box.
    final fill = names.length == 1 && names.first == 'moments';
    final sections = [
      for (final name in names)
        ?switch (name) {
          'highlights' => _highlights(),
          'focus' => _focus(),
          'stories' => _storyList(snap, stories),
          'countries' => _everyone(),
          'moments' => _keyMoments(snap.data ?? const [], fill: fill),
          _ => null,
        },
    ];
    if (sections.isEmpty) return null;
    const padding = EdgeInsets.symmetric(horizontal: 20);
    return fill
        ? Padding(padding: padding, child: sections.single)
        : SingleChildScrollView(
            // Comes back where it was left after a swipe to another page.
            key: PageStorageKey(names.join(',')),
            padding: padding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: sections,
            ),
          );
  }

  /// The latest stories down the page, the top ones first. A row that scrolls
  /// sideways, as on the single page, would take the swipe meant for the next
  /// page.
  Widget _storyList(AsyncSnapshot<List<NewsArticle>> snap, int count) {
    final all = snap.data ?? const <NewsArticle>[];
    final list = [
      ...all.where(PulseEvent.isKey),
      ...all.where((a) => !PulseEvent.isKey(a)),
    ].take(count).toList();
    Widget said(String text) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: pulseSans(22, color: pulseSoft),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        pulseTitle(
          tr('Latest Developments'),
          onSeeAll: list.isEmpty ? null : onSeeAll,
        ),
        if (snap.connectionState != ConnectionState.done)
          Semantics(
            label: tr('Loading stories'),
            child: Column(
              spacing: 14,
              children: [
                for (var i = 0; i < 3; i++)
                  SizedBox(
                    height: _row,
                    width: double.infinity,
                    child: PhotoLoading(ground: pulseEdge),
                  ),
              ],
            ),
          )
        // Not the same as having none: say so, and offer to ask again.
        else if (snap.hasError && onRetry != null)
          TextButton(
            onPressed: onRetry,
            child: said(tr('Could not load the stories. Try again')),
          )
        else if (list.isEmpty)
          said(tr('No updates yet.'))
        else
          for (var i = 0; i < list.length; i++) _storyRow(list, i),
      ],
    );
  }

  static const double _row = 170;

  Widget _storyRow(List<NewsArticle> list, int i) {
    final a = list[i];
    final image = a.imageUrl ?? a.thumbnailUrl;
    final when = a.displayTime;
    final blank = ColoredBox(
      color: pulseEdge,
      child: Icon(Icons.newspaper_rounded, color: pulseSoft, size: 44),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Material(
        color: pulseCard,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: pulseEdge, width: 1.5),
        ),
        child: InkWell(
          onTap: () => onOpen(list, i),
          child: SizedBox(
            height: _row,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: 230,
                  child: image == null
                      ? blank
                      : CachedNetworkImage(
                          imageUrl: image,
                          fit: BoxFit.cover,
                          memCacheWidth: 600,
                          errorWidget: (_, _, _) => blank,
                        ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(18, 10, 16, 10),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          a.title,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: pulseSans(
                            25,
                            weight: FontWeight.w700,
                            height: 1.25,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          [
                            if (a.source.isNotEmpty) a.source,
                            if (when != null)
                              DateFormat('d MMM').format(when.toLocal()),
                          ].join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: pulseSans(19, color: pulseSoft),
                        ),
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

  List<Map<dynamic, dynamic>> _countries(String list) => [
    if (event.details[list] case final List<dynamic> raw)
      for (final c in raw)
        if (c is Map && c['name'] != null) c,
  ];

  /// Members, then guests, each with whether it is a guest.
  List<(Map<dynamic, dynamic>, bool)> get _invited => [
    for (final c in _countries('participants')) (c, false),
    for (final c in _countries('guests')) (c, true),
  ];

  Widget _countriesTitle(int count) => pulseTitle(
    '${event.type == 'Sports' ? tr('Teams') : tr('Participating Countries')}'
    '  •  $count',
  );

  /// The countries on one line that scrolls sideways.
  Widget _attending() {
    final all = _invited;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _countriesTitle(all.length),
        SizedBox(
          height: 56,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            itemCount: all.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (_, i) => pulseChip(all[i].$1, guest: all[i].$2),
          ),
        ),
      ],
    );
  }

  /// Every country at once, for a page with the room.
  Widget? _everyone() {
    final all = _invited;
    if (all.isEmpty) return null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _countriesTitle(all.length),
        Wrap(
          spacing: 12,
          runSpacing: 14,
          children: [
            for (final (country, guest) in all)
              pulseChip(country, guest: guest, large: true),
          ],
        ),
      ],
    );
  }

  /// What was decided and what has happened, on one timeline; null with
  /// neither. With [fill] it takes the height there is and scrolls inside,
  /// else it is as tall as its list.
  Widget? _keyMoments(List<NewsArticle> stories, {required bool fill}) {
    final (:title, list: moments) = pulseMoments(event, stories, limit: null);
    final outcomes = [
      if (event.details['outcomes'] case final List<dynamic> raw)
        for (final o in raw)
          if (o is String && o.trim().isNotEmpty) o.trim(),
    ];
    if (moments.isEmpty && outcomes.isEmpty) return null;
    final list = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final o in outcomes) _outcome(o),
        if (outcomes.isNotEmpty && moments.isNotEmpty) ...[
          const SizedBox(height: 10),
          pulseTitle(title),
          const SizedBox(height: 6),
        ],
        for (var i = 0; i < moments.length; i++)
          IntrinsicHeight(
            child: pulseTimelineRow(
              moments[i],
              newest: moments.first.date,
              last: i == moments.length - 1,
              badge: 140,
              badgeHeight: 42,
              dateSize: 22,
              textSize: 30,
              lines: null,
              gap: 26,
            ),
          ),
      ],
    );
    return pulseBox(
      padding: const EdgeInsets.fromLTRB(20, 18, 18, 0),
      child: Column(
        mainAxisSize: fill ? MainAxisSize.max : MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          pulseTitle(outcomes.isEmpty ? title : tr('Summit Results')),
          const SizedBox(height: 6),
          if (fill)
            Expanded(child: SingleChildScrollView(child: list))
          else
            list,
        ],
      ),
    );
  }

  Widget _outcome(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 18),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.only(top: 4),
          child: Icon(Icons.check_circle_rounded, color: pulseCyan, size: 32),
        ),
        const SizedBox(width: 16),
        Expanded(child: Text(text, style: pulseSans(30))),
      ],
    ),
  );

  static String _broken(String label) => label.contains('& ')
      ? label.replaceFirst('& ', '&\n')
      : label.replaceFirst(' ', '\n');

  /// Small tiles side by side, one height.
  Widget _tiles(List<List<Widget>> tiles) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        for (final tile in tiles)
          Expanded(
            child: Container(
              padding: const EdgeInsets.fromLTRB(4, 8, 4, 10),
              decoration: BoxDecoration(
                color: pulseCard,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: pulseEdge, width: 1.5),
              ),
              child: Column(children: tile),
            ),
          ),
      ],
    ),
  );

  Widget _icon(Object? name) =>
      Icon(_icons[name] ?? Icons.star_rounded, color: pulseCyan, size: 36);

  Widget? _highlights() {
    final highlights = [
      if (event.details['highlights'] case final List<dynamic> raw)
        for (final h in raw)
          if (h is Map && h['value'] != null) h,
    ];
    if (highlights.isEmpty) return null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        pulseTitle(tr('Key Highlights')),
        _tiles([
          for (final h in highlights.take(4))
            [
              _icon(h['icon']),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '${h['value']}',
                  style: pulseSans(34, weight: FontWeight.w800, height: 1.2),
                ),
              ),
              if (h['label'] != null)
                Text(
                  '${h['label']}',
                  maxLines: 3,
                  textAlign: TextAlign.center,
                  style: pulseSans(21, height: 1.25),
                ),
              if (h['sub'] != null)
                Text(
                  '${h['sub']}',
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  style: pulseSans(17, color: pulseSoft, height: 1.25),
                ),
            ],
        ]),
      ],
    );
  }

  Widget? _focus() {
    final focus = [
      if (event.details['focus'] case final List<dynamic> raw)
        for (final f in raw)
          if (f is Map && f['label'] != null) f,
    ];
    if (focus.isEmpty) return null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        pulseTitle(tr('Key Focus Areas')),
        _tiles([
          for (final f in focus.take(5))
            [
              _icon(f['icon']),
              const SizedBox(height: 2),
              // A long label wraps as it may: broken only once, it would be
              // shrunk to fit.
              if ('${f['label']}'.length > 24)
                Text(
                  '${f['label']}',
                  maxLines: 3,
                  textAlign: TextAlign.center,
                  style: pulseSans(17, height: 1.25),
                )
              else
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    _broken('${f['label']}'),
                    textAlign: TextAlign.center,
                    style: pulseSans(17, height: 1.25),
                  ),
                ),
            ],
        ]),
      ],
    );
  }
}

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../news/domain/entities/news_article.dart';
import '../data/pulse_event.dart';
import 'pulse_embed.dart';
import 'pulse_parts.dart';
import '../../../core/widgets/app_back_button.dart';
import '../../../core/localization/app_localizations.dart';

// The summit template, drawn to its design: a canvas 850 wide, scaled to fit
// the phone's screen. The page stays still; the key moments scroll in their
// own block, which takes the height that is left. All of its
// words and pictures come from the event's record and its news; a part with nothing to show is left out.
//   venue      beside the date
//   heroImage  the picture behind the title (else the event's own)
//   participants  [{name, flag}]   the members, flag an emoji
//   guests        [{name, flag}]   invited guests
//   moments       [{date, text}]   what has happened, newest first
//   outcomes   [text]           what the summit decided, above the moments
//   focus      [{icon, label}]   icon: growth, handshake, leaf, chip, people,
//              globe, institution, coins, infra, target, flag, star

const _design = 850.0;

/// The least height the sections need, above the menu. A shorter screen gets
/// the canvas scaled down.
const _least = 1500.0;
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

/// The summits whose dashboard is too full for one screen and is read as
/// [summitDashboardParts] pages instead.
bool splitsDashboard(PulseEvent event) =>
    event.isSummit && event.name.trim().startsWith('G20');

/// The hero with the focus areas and countries, the stories, the key moments.
const summitDashboardParts = 3;

class SummitView extends StatelessWidget {
  /// Which of the [summitDashboardParts] pages to draw; all on one where null.
  final int? part;

  final PulseEvent event;
  final String dates;
  final Future<List<NewsArticle>> news;
  final VoidCallback? onRetry;
  final void Function(List<NewsArticle> news, int index) onOpen;
  final VoidCallback onSeeAll;

  const SummitView({
    super.key,
    this.part,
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
          final height = math.max(room.maxHeight / s, _least + bottom);
          final focus = [
            if (event.details['focus'] case final List<dynamic> raw)
              for (final f in raw)
                if (f is Map && f['label'] != null) f,
          ];
          return AnnotatedRegion<SystemUiOverlayStyle>(
            value: SystemUiOverlayStyle.light,
            child: FittedBox(
              alignment: Alignment.topCenter,
              child: SizedBox(
                width: _design,
                height: height,
                // The canvas is already sized to the screen.
                child: MediaQuery.withNoTextScaling(
                  child: part != null
                      ? _page(context, focus, pad.top / s, s, bottom)
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            PulseHero(
                              event: event,
                              dates: dates,
                              inset: pad.top / s,
                              scale: s,
                            ),
                            Expanded(
                              child: Padding(
                                padding: EdgeInsets.fromLTRB(20, 0, 20, bottom),
                                child: FutureBuilder<List<NewsArticle>>(
                                  future: news,
                                  builder: (context, snap) => Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    spacing: 12,
                                    children: [
                                      if (focus.isNotEmpty)
                                        _focus(focus.take(5).toList()),
                                      PulseStories(
                                        snap: snap,
                                        onOpen: onOpen,
                                        onSeeAll: onSeeAll,
                                        // Short, to leave room for the moments.
                                        height: 294,
                                        titleLines: 2,
                                        topFirst: true,
                                        batch: 5,
                                        onRetry: onRetry,
                                      ),
                                      if (_countries('participants').isNotEmpty)
                                        _attending(),
                                      Expanded(
                                        child: _keyMoments(
                                          snap.data ?? const [],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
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
    );
  }

  /// One page of a split dashboard.
  Widget _page(
    BuildContext context,
    List<Map<dynamic, dynamic>> focus,
    double inset,
    double scale,
    double bottom,
  ) {
    final countries = [
      for (final c in _countries('participants')) (c, false),
      for (final c in _countries('guests')) (c, true),
    ];
    Widget body(Widget child) => Expanded(
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, bottom),
        child: child,
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (part == 0)
          PulseHero(event: event, dates: dates, inset: inset, scale: scale)
        else
          Padding(
            padding: EdgeInsets.fromLTRB(18, inset + 6, 20, 24),
            child: Row(
              children: [
                if (!PulseEmbed.of(context)) ...[
                  AppBackButton(scale: scale),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Text(
                    event.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: pulseSerif(40),
                  ),
                ),
              ],
            ),
          ),
        if (part == 0)
          body(
            SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 24,
                children: [
                  if (focus.isNotEmpty) _focus(focus.take(5).toList()),
                  if (countries.isNotEmpty)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        pulseTitle(
                          '${tr('Participating Countries')}  •  '
                          '${countries.length}',
                        ),
                        Wrap(
                          spacing: 10,
                          runSpacing: 12,
                          children: [
                            for (final (c, guest) in countries)
                              pulseChip(c, guest: guest),
                          ],
                        ),
                      ],
                    ),
                ],
              ),
            ),
          )
        else
          body(
            FutureBuilder<List<NewsArticle>>(
              future: news,
              builder: (context, snap) => part == 1
                  ? PulseStories(
                      snap: snap,
                      onOpen: onOpen,
                      onSeeAll: onSeeAll,
                      height: 430,
                      titleLines: 2,
                      topFirst: true,
                      batch: 5,
                      onRetry: onRetry,
                      vertical: true,
                    )
                  : _keyMoments(snap.data ?? const []),
            ),
          ),
      ],
    );
  }

  List<Map<dynamic, dynamic>> _countries(String list) => [
    if (event.details[list] case final List<dynamic> raw)
      for (final c in raw)
        if (c is Map && c['name'] != null) c,
  ];

  /// Members, then guests, on one line that scrolls sideways.
  Widget _attending() {
    final all = [
      for (final c in _countries('participants')) (c, false),
      for (final c in _countries('guests')) (c, true),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        pulseTitle('${tr('Participating Countries')}  •  ${all.length}'),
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

  /// Every moment on one timeline, each in full, scrolling inside its box.
  Widget _keyMoments(List<NewsArticle> stories) {
    final (:title, list: moments) = pulseMoments(event, stories, limit: null);
    final outcomes = [
      if (event.details['outcomes'] case final List<dynamic> raw)
        for (final o in raw)
          if (o is String && o.trim().isNotEmpty) o.trim(),
    ];
    if (moments.isEmpty && outcomes.isEmpty) return const SizedBox.shrink();
    return pulseBox(
      padding: const EdgeInsets.fromLTRB(20, 18, 18, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          pulseTitle(outcomes.isEmpty ? title : tr('Summit Results')),
          const SizedBox(height: 6),
          Expanded(
            child: SingleChildScrollView(
              child: Column(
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
              ),
            ),
          ),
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

  Widget _focus(List<Map<dynamic, dynamic>> focus) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      pulseTitle(tr('Key Focus Areas')),
      IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            for (final f in focus)
              Expanded(
                child: Container(
                  padding: const EdgeInsets.fromLTRB(4, 8, 4, 10),
                  decoration: BoxDecoration(
                    color: pulseCard,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: pulseEdge, width: 1.5),
                  ),
                  child: Column(
                    children: [
                      Icon(
                        _icons[f['icon']] ?? Icons.star_rounded,
                        color: pulseCyan,
                        size: 36,
                      ),
                      const SizedBox(height: 2),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          _broken('${f['label']}'),
                          textAlign: TextAlign.center,
                          style: pulseSans(17, height: 1.25),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    ],
  );
}

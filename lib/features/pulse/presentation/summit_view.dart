import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../news/domain/entities/news_article.dart';
import '../data/pulse_event.dart';
import 'pulse_parts.dart';

// The summit template, drawn to its design: a canvas 850 wide, scaled to fit
// the phone's screen, so it never scrolls downwards. All of its words and pictures come from the event's record and
// its news; a part with nothing to show is left out.
//   venue      beside the date
//   heroImage  the picture behind the title (else the event's own)
//   participants  [{name, flag}]   the members, flag an emoji
//   guests        [{name, flag}]   invited guests
//   moments       [{date, text}]   what has happened, newest first
//   focus      [{icon, label}]   icon: growth, handshake, leaf, chip, people,
//              globe, institution, coins, infra, target, flag, star

const _design = 850.0;

/// The least height the sections need, above the menu. A shorter screen gets
/// the canvas scaled down; a taller one gives the news photos the rest.
const _least = 1630.0;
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
  final bool saved;
  final VoidCallback onSave, onShare;
  final void Function(List<NewsArticle> news, int index) onOpen;
  final VoidCallback onSeeAll;

  const SummitView({
    super.key,
    required this.event,
    required this.dates,
    required this.news,
    required this.saved,
    required this.onSave,
    required this.onShare,
    required this.onOpen,
    required this.onSeeAll,
  });

  @override
  Widget build(BuildContext context) => Scaffold(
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
        return FittedBox(
          alignment: Alignment.topCenter,
          child: SizedBox(
            width: _design,
            height: height,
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
                    saved: saved,
                    onSave: onSave,
                    onShare: onShare,
                  ),
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(20, 0, 20, bottom),
                      child: FutureBuilder<List<NewsArticle>>(
                        future: news,
                        builder: (context, snap) => Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: 12,
                          children: [
                            if (focus.isNotEmpty)
                              _focus(focus.take(5).toList()),
                            PulseStories(
                              snap: snap,
                              onOpen: onOpen,
                              onSeeAll: onSeeAll,
                            ),
                            if (_countries('participants').isNotEmpty)
                              _attending(),
                            Expanded(
                              child: _keyMoments(
                                context,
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
        );
      },
    ),
  );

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
        pulseTitle('Participating Countries  •  ${all.length}'),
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

  /// One timeline of the newest ten, with all of them in a sheet.
  Widget _keyMoments(BuildContext context, List<NewsArticle> stories) {
    final (:title, list: moments) = pulseMoments(event, stories);
    if (moments.isEmpty) return const SizedBox.shrink();
    return pulseBox(
      padding: const EdgeInsets.fromLTRB(20, 12, 14, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          pulseTitle(
            title,
            onSeeAll: () =>
                showPulseMoments(context, title, moments, onSeeAll: onSeeAll),
          ),
          // Ten even places.
          for (var i = 0; i < 10; i++)
            Expanded(
              child: i < moments.length
                  ? pulseTimelineRow(
                      moments[i],
                      newest: moments.first.date,
                      last: i == 9 || i == moments.length - 1,
                    )
                  : const SizedBox.shrink(),
            ),
        ],
      ),
    );
  }

  static String _broken(String label) => label.contains('& ')
      ? label.replaceFirst('& ', '&\n')
      : label.replaceFirst(' ', '\n');

  Widget _focus(List<Map<dynamic, dynamic>> focus) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      pulseTitle('Key Focus Areas'),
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

import 'package:flutter/material.dart';

import '../data/pulse_event.dart';
import 'pulse_embed.dart';
import 'pulse_event_pages.dart';

/// One Pulse topic's own screen as a page of the feed, between two stories, so
/// it can be read and used without leaving the feed. It has the whole screen:
/// the feed's tabs go while it shows.
///
/// A swipe up or down moves on as on a story. The dashboard itself is
/// one-screen pages swiped sideways, so it never traps the feed's
/// vertical swipe; only a large-text scrolling fallback inside it does,
/// and a drag past that list's end moves on.
class FeedPulsePage extends StatefulWidget {
  final PulseEvent event;

  /// A drag past the end of a list: 1 for the next page, -1 for the one before.
  final ValueChanged<int> onPast;

  const FeedPulsePage({super.key, required this.event, required this.onPast});

  /// Room for the summary button, which rides on the menu.
  static const double foot = 34;

  /// How far past a list's end a drag goes before the page turns.
  static const double pull = 40;

  @override
  State<FeedPulsePage> createState() => _FeedPulsePageState();
}

class _FeedPulsePageState extends State<FeedPulsePage> {
  double _past = 0;
  bool _turned = false;

  bool _onScroll(ScrollNotification n) {
    if (n.metrics.axis != Axis.vertical) return false;
    if (n is ScrollStartNotification) {
      _past = 0;
      _turned = false;
    } else if (n is OverscrollNotification && n.dragDetails != null) {
      _past += n.overscroll;
      if (!_turned && _past.abs() > FeedPulsePage.pull) {
        _turned = true;
        widget.onPast(_past > 0 ? 1 : -1);
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return PulseEmbed(
      child: MediaQuery(
        data: media.copyWith(
          viewPadding: media.viewPadding.copyWith(bottom: FeedPulsePage.foot),
        ),
        // Clamped on every phone: a list that bounces never says it is past
        // its end.
        child: ScrollConfiguration(
          behavior: const _Clamped(),
          child: NotificationListener<ScrollNotification>(
            onNotification: _onScroll,
            child: pulseDashboardPage(widget.event),
          ),
        ),
      ),
    );
  }
}

class _Clamped extends MaterialScrollBehavior {
  const _Clamped();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) =>
      const ClampingScrollPhysics();
}

import 'dart:math';

import 'pulse_event.dart';

/// How For You shows Pulse: one topic to a card of its own, the first after
/// [first] stories and each next one a random [minGap] to [maxGap] stories on.
abstract final class FeedPulsePlan {
  /// The most topics one feed shows.
  static const int topics = 7;

  static const int first = 7, minGap = 5, maxGap = 8;

  /// The topics to show: those under way, in the server's order, then those
  /// coming, soonest first. Ended ones are left out.
  static List<PulseEvent> pick(List<PulseEvent> all) {
    String day(PulseEvent e) => e.actualStartDate ?? e.expectedDate ?? '9999';
    return [
      for (final e in all)
        if (e.status != 'Upcoming' && e.status != 'Ended') e,
      ...[
        for (final e in all)
          if (e.status == 'Upcoming') e,
      ]..sort((a, b) => day(a).compareTo(day(b))),
    ].take(topics).toList();
  }

  /// The story (by index) each of [count] cards follows. [from] is the story
  /// the reader is on: cards go only ahead of it. A story [taken] already has
  /// something after it, and the card moves one on.
  static List<int> slots(
    int count,
    Random random, {
    int from = 0,
    bool Function(int story)? taken,
  }) {
    int gap() => minGap + random.nextInt(maxGap - minGap + 1);
    var story = from == 0 ? first - 1 : max(first - 1, from + gap());
    final slots = <int>[];
    for (var i = 0; i < count; i++) {
      while (taken?.call(story) ?? false) {
        story++;
      }
      slots.add(story);
      story += gap();
    }
    return slots;
  }
}

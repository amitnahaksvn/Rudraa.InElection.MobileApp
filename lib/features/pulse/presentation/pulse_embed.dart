import 'package:flutter/widgets.dart';

/// Marks a topic's screen drawn inside the feed, where there is nothing to go
/// back from.
class PulseEmbed extends InheritedWidget {
  const PulseEmbed({super.key, required super.child});

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PulseEmbed>() != null;

  @override
  bool updateShouldNotify(PulseEmbed oldWidget) => false;
}

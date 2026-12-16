import 'dart:async';

import 'package:in_election/core/widgets/heartbeat.dart';
import 'package:in_election/features/comments/data/comment_live_counts.dart';
import 'package:in_election/features/news/presentation/photo_prefetch.dart';
import 'package:in_election/features/pulse/data/pulse_event.dart';
import 'package:in_election/features/watch/data/watch_next_repository.dart';

/// Applies to every test file: the live comment counts open a socket to the API, which widget
/// tests must not do. The tests of the counts themselves switch it back on. The menu's
/// heartbeat never ends, and tests that wait for the screen to settle would wait for ever.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  CommentLiveCounts.enabled = false;
  Heartbeat.animate = false;
  // Feed tabs are fetched ahead, with their photos; widget tests have no disk cache for them.
  photoPrefetchEnabled = false;
  // No Pulse events from the network; the tests of them give their own.
  PulseEvent.load = () async => const [];
  PulseEvent.keyStories = (_) async => const [];
  PulseEvent.news = (_) async => const [];
  // No films from the network, so the Watch Next tab says it has none; the tests of films give their own.
  WatchNextRepository.load = () async => null;
  await testMain();
}

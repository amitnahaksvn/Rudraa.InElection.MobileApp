import 'dart:async';

import 'package:intl/date_symbol_data_local.dart';
import 'package:in_election/core/widgets/heartbeat.dart';
import 'package:in_election/features/comments/data/comment_live_counts.dart';
import 'package:in_election/features/news/data/story_photos.dart';
import 'package:in_election/features/news/presentation/photo_prefetch.dart';
import 'package:in_election/features/pulse/data/pulse_event.dart';

/// Applies to every test file: the live comment counts open a socket to the API, which widget
/// tests must not do. The tests of the counts themselves switch it back on. The menu's
/// heartbeat never ends, and tests that wait for the screen to settle would wait for ever.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  // As main() does, before any date is written out.
  await initializeDateFormatting();
  CommentLiveCounts.enabled = false;
  Heartbeat.animate = false;
  // Feed tabs are fetched ahead, with their photos; widget tests have no disk cache for them.
  photoPrefetchEnabled = false;
  // No Pulse events from the network; the tests of them give their own.
  PulseEvent.load = () async => const [];
  PulseEvent.keyStories = (_) async => const [];
  PulseEvent.news = (_) async => const [];
  PulseEvent.allNews = (_) async => const [];
  // Nor the developments read for the pictures on the "Story so far" card.
  StoryPhotos.read = (_) async => const [];
  await testMain();
}

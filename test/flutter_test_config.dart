import 'dart:async';

import 'package:in_election/features/comments/data/comment_live_counts.dart';

/// Applies to every test file: the live comment counts open a socket to the API, which widget
/// tests must not do. The tests of the counts themselves switch it back on.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  CommentLiveCounts.enabled = false;
  await testMain();
}

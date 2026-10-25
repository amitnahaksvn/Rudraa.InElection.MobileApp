import 'dart:async';

import 'package:signalr_netcore/signalr_client.dart';

import '../../../core/constants/api_constants.dart';
import 'comment_repository.dart';
import 'comments_realtime.dart';

/// Keeps the comment count beside each story on screen right while the story is open on the
/// feed: when anyone posts a comment (or a reply, which counts) on a story being watched, its
/// count goes up at once, on every phone that has the story in view.
///
/// One connection for every story watched, joined to each story's group and left when the story
/// goes. At most [maxWatched] at a time (the server allows five a connection; the open comments
/// sheet has a connection of its own). A story that goes out of view first gives way to the next.
///
/// Anything that goes wrong is handled inside: without a connection the counts are simply read
/// when the story is built, as they were before.
class CommentLiveCounts {
  /// The server's limit is five groups a connection; one is left spare.
  static const maxWatched = 4;

  /// How long after a removal the count is read again: removing a comment may take its replies
  /// with it, which the removal alone does not say, and the server shares a count for a few
  /// seconds.
  static const _recountAfter = Duration(seconds: 16);

  static final shared = CommentLiveCounts();

  /// Whether to connect at all. Off in the app's widget tests, which must not open sockets; the
  /// tests of this class turn it on and give it a connection of their own.
  static bool enabled = true;

  final CommentRepository _repo;
  final String _baseUrl;

  /// Called to build the connection; a test supplies a fake.
  final HubConnection Function(String baseUrl)? _buildHub;

  CommentLiveCounts({
    CommentRepository? repository,
    String baseUrl = kBaseUrl,
    HubConnection Function(String baseUrl)? buildHub,
  }) : _repo = repository ?? CommentRepository.shared,
       _baseUrl = baseUrl,
       _buildHub = buildHub;

  /// Stories being watched and how many places watch each, oldest watch first.
  final _watchers = <String, int>{};
  final _joined = <String>{};
  HubConnection? _hub;
  Timer? _recount;
  bool _connecting = false;

  /// The stories being watched, for tests.
  Set<String> get watched => _watchers.keys.toSet();

  /// Starts watching [articleId]; call the returned function when the story leaves the screen.
  void Function() watch(String articleId) {
    if (articleId.isEmpty) return () {};
    _watchers[articleId] = (_watchers[articleId] ?? 0) + 1;
    // Over the limit: the story watched longest ago gives way.
    while (_watchers.length > maxWatched) {
      final oldest = _watchers.keys.firstWhere((id) => id != articleId);
      _watchers.remove(oldest);
      _leave(oldest);
    }
    _connect();
    var released = false;
    return () {
      if (released) return;
      released = true;
      final left = (_watchers[articleId] ?? 1) - 1;
      if (left <= 0) {
        _watchers.remove(articleId);
        _leave(articleId);
      } else {
        _watchers[articleId] = left;
      }
      // The next story is built before the one leaving is dropped, so none watched means none
      // is on screen: the connection is not kept for nothing.
      if (_watchers.isEmpty) _disconnect();
    };
  }

  Future<void> _connect() async {
    if (!enabled || _connecting) return;
    _connecting = true;
    try {
      final hub = _hub ??= _build();
      if (hub.state == HubConnectionState.Disconnected) await hub.start();
      await _joinAll(hub);
    } catch (_) {
      // Retried when the next story comes into view.
    } finally {
      _connecting = false;
    }
  }

  Future<void> _joinAll(HubConnection hub) async {
    for (final id in _watchers.keys.toList()) {
      if (_joined.contains(id)) continue;
      try {
        await hub.invoke('JoinArticle', args: [id]);
        _joined.add(id);
      } catch (_) {}
    }
  }

  void _leave(String articleId) {
    if (!_joined.remove(articleId)) return;
    final hub = _hub;
    if (hub == null) return;
    () async {
      try {
        await hub.invoke('LeaveArticle', args: [articleId]);
      } catch (_) {}
    }();
  }

  HubConnection _build() {
    final hub =
        _buildHub?.call(_baseUrl) ??
        (HubConnectionBuilder()
            .withUrl(
              '$_baseUrl/hubs/comments',
              options: HttpConnectionOptions(
                transport: HttpTransportType.WebSockets,
              ),
            )
            .withAutomaticReconnect(
              retryDelays: [0, 2000, 5000, 10000, 20000, 30000],
            )
            .build());
    for (final name in const ['CommentAdded', 'CommentRemoved']) {
      hub.on(name, (args) => handle(name, args));
    }
    hub.onreconnected(({connectionId}) async {
      _joined.clear();
      await _joinAll(hub);
      // Changes made while the connection was down were not delivered.
      for (final id in _watchers.keys.toList()) {
        _repo.refreshCount(id);
      }
    });
    return hub;
  }

  /// One message from the server, for the hub and for tests.
  void handle(String name, List<Object?>? args) {
    try {
      final json = args?.isNotEmpty == true ? args!.first : null;
      if (json is! Map) return;
      final event = parseCommentEvent(name, Map<String, dynamic>.from(json));
      switch (event) {
        case CommentAdded(:final comment):
          // Replies are counted too, so any visible comment adds one.
          if (_watchers.containsKey(comment.articleId)) {
            _repo.countAdded(comment.articleId, comment.id);
          }
        case CommentRemoved():
          // The message does not say which story or how many replies went with it.
          _recount?.cancel();
          _recount = Timer(_recountAfter, () {
            for (final id in _watchers.keys.toList()) {
              _repo.refreshCount(id);
            }
          });
        default:
      }
    } catch (_) {
      // A message in a shape this app doesn't know is ignored.
    }
  }

  Future<void> _disconnect() async {
    if (_watchers.isNotEmpty) return;
    final hub = _hub;
    _hub = null;
    _joined.clear();
    try {
      await hub?.stop();
    } catch (_) {}
  }
}

import 'dart:async';
import 'dart:math';

import 'package:signalr_netcore/signalr_client.dart';

import '../../../core/constants/api_constants.dart';
import '../domain/comment.dart';

/// Something that happened to the comments of the article being read, sent by the server the
/// moment it was saved.
sealed class CommentEvent {
  const CommentEvent();
}

/// A comment or reply is now visible. [Comment.isMine] is always false here — the server sends
/// the same thing to every reader — so the reader's own post is recognised by its id.
class CommentAdded extends CommentEvent {
  final Comment comment;
  const CommentAdded(this.comment);
}

/// A visible comment's text or pin changed.
class CommentUpdated extends CommentEvent {
  final Comment comment;
  const CommentUpdated(this.comment);
}

/// A comment or reply is gone from view: deleted, or hidden.
class CommentRemoved extends CommentEvent {
  final int commentId;
  final int? parentCommentId;
  const CommentRemoved(this.commentId, this.parentCommentId);
}

/// A comment's like total.
class LikesChanged extends CommentEvent {
  final int commentId;
  final int likeCount;
  const LikesChanged(this.commentId, this.likeCount);
}

/// New comments were switched off or on.
class ThreadClosedChanged extends CommentEvent {
  final bool isClosed;
  const ThreadClosedChanged(this.isClosed);
}

/// A live channel for one article's comments. Opening it joins the article; changes arrive on
/// [events]. Anything that goes wrong is handled inside — the sheet works without it, loading
/// comments when it opens — so callers never need to catch.
abstract class CommentsRealtime {
  /// What the server sends, in order.
  Stream<CommentEvent> get events;

  /// Fires when the connection came back after being lost. Changes made meanwhile were not
  /// delivered, so the listener should load again.
  Stream<void> get reconnected;

  /// Connects and joins [articleId]. Keeps trying, quietly, until it is connected or [stop].
  Future<void> start(String articleId);

  /// Leaves and disconnects.
  Future<void> stop();
}

/// The messages the server sends (see the API's `HubCommentNotifier`).
const commentEventNames = [
  'CommentAdded',
  'CommentUpdated',
  'CommentRemoved',
  'LikesChanged',
  'ThreadClosedChanged',
];

/// Turns one server message into an event; null for a name this app doesn't know.
CommentEvent? parseCommentEvent(String name, Map<String, dynamic> json) =>
    switch (name) {
      'CommentAdded' => CommentAdded(Comment.fromJson(json)),
      'CommentUpdated' => CommentUpdated(Comment.fromJson(json)),
      'CommentRemoved' => CommentRemoved(
        (json['commentId'] as num).toInt(),
        (json['parentCommentId'] as num?)?.toInt(),
      ),
      'LikesChanged' => LikesChanged(
        (json['commentId'] as num).toInt(),
        (json['likeCount'] as num).toInt(),
      ),
      'ThreadClosedChanged' => ThreadClosedChanged(json['isClosed'] as bool),
      _ => null,
    };

/// [CommentsRealtime] over SignalR (WebSockets), against the API's `/hubs/comments`.
class SignalRCommentsRealtime implements CommentsRealtime {
  final String _baseUrl;
  final _events = StreamController<CommentEvent>.broadcast();
  final _reconnected = StreamController<void>.broadcast();
  final _random = Random();

  HubConnection? _hub;
  String? _articleId;
  Timer? _retry;
  bool _stopped = true;
  int _attempt = 0;

  SignalRCommentsRealtime({String baseUrl = kBaseUrl}) : _baseUrl = baseUrl;

  @override
  Stream<CommentEvent> get events => _events.stream;

  @override
  Stream<void> get reconnected => _reconnected.stream;

  @override
  Future<void> start(String articleId) async {
    _stopped = false;
    _articleId = articleId;
    _attempt = 0;
    await _connect();
  }

  Future<void> _connect() async {
    if (_stopped) return;
    final id = _articleId;
    if (id == null) return;
    try {
      final hub = _hub ??= _build();
      if (hub.state == HubConnectionState.Disconnected) await hub.start();
      await hub.invoke('JoinArticle', args: [id]);
      _attempt = 0;
    } catch (_) {
      _scheduleRetry();
    }
  }

  /// Another try after a pause that grows to a cap, with jitter, so that a server coming back
  /// is not met by every phone in the same second.
  void _scheduleRetry() {
    if (_stopped) return;
    _retry?.cancel();
    final seconds = min(60, 2 << min(_attempt++, 5));
    final jitter = _random.nextInt(1000);
    _retry = Timer(Duration(seconds: seconds, milliseconds: jitter), _connect);
  }

  HubConnection _build() {
    final hub = HubConnectionBuilder()
        .withUrl(
          '$_baseUrl/hubs/comments',
          options: HttpConnectionOptions(
            transport: HttpTransportType.WebSockets,
          ),
        )
        // The library's own reconnect; the group is rejoined when it succeeds.
        .withAutomaticReconnect(
          retryDelays: [0, 2000, 5000, 10000, 20000, 30000],
        )
        .build();

    for (final name in commentEventNames) {
      hub.on(name, (args) {
        try {
          final json = args?.isNotEmpty == true ? args!.first : null;
          if (json is! Map) return;
          final event = parseCommentEvent(
            name,
            Map<String, dynamic>.from(json),
          );
          if (event != null) _events.add(event);
        } catch (_) {
          // A message in a shape this app doesn't know is ignored, not a crash.
        }
      });
    }

    hub.onreconnected(({connectionId}) async {
      final id = _articleId;
      if (_stopped || id == null) return;
      try {
        await hub.invoke('JoinArticle', args: [id]);
      } catch (_) {
        _scheduleRetry();
        return;
      }
      _reconnected.add(null);
    });
    // The library gave up reconnecting: start over, patiently.
    hub.onclose(({error}) {
      if (!_stopped) _scheduleRetry();
    });
    return hub;
  }

  @override
  Future<void> stop() async {
    _stopped = true;
    _retry?.cancel();
    final hub = _hub;
    _hub = null;
    try {
      await hub?.stop();
    } catch (_) {}
  }
}

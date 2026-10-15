import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';

import '../../../core/notifications/push_notifications.dart';
import '../../summary/domain/summary_link.dart';
import '../../summary/presentation/pages/news_summary_page.dart';
import '../domain/article_link.dart';
import 'pages/article_page.dart';

/// Opens the story a shared link names, whether the app was already running or
/// the link is what started it.
///
/// Wraps the app's home rather than living in `main`, because a link has to be
/// pushed onto a navigator that exists — and because a link can arrive at any
/// moment while someone is reading, not only at launch.
///
/// A tapped high-priority alert carries the same `civix://article/<id>` link
/// and comes through here too, so it is checked exactly as strictly. A tapped
/// summary alert carries `civix://summary/day` or `civix://summary/week` and
/// opens the summary tab on that kind (see [SummaryLink]).
class DeepLinkListener extends StatefulWidget {
  final GlobalKey<NavigatorState> navigatorKey;
  final Widget child;

  const DeepLinkListener({
    super.key,
    required this.navigatorKey,
    required this.child,
  });

  static int _opens = 0;

  /// How many times a link or tapped alert has opened a page. The feed reads
  /// it across a stay in the background: a tap that brought the app back has
  /// already opened its page, and the standby reset must not close it.
  static int get opens => _opens;

  @override
  State<DeepLinkListener> createState() => _DeepLinkListenerState();
}

class _DeepLinkListenerState extends State<DeepLinkListener> {
  StreamSubscription<Uri>? _links;
  StreamSubscription<Uri>? _alerts;

  /// The last article opened from a link. iOS hands the launch link to both
  /// `getInitialLink` and the stream, so without this a cold start on a shared
  /// link opens the same story twice, one route on top of the other. Cleared
  /// once that story is closed, so a later alert for it opens it again.
  String? _opened;

  /// The page the last article link opened, while it is open.
  Route<void>? _linkRoute;

  @override
  void initState() {
    super.initState();
    final appLinks = AppLinks();
    _links = appLinks.uriLinkStream.listen(_open, onError: (_) {});
    appLinks.getInitialLink().then((uri) {
      if (uri != null) _open(uri);
    }, onError: (_) {});
    _alerts = PushNotifications.taps.listen(_open);
    final launchAlert = PushNotifications.takePendingTap();
    if (launchAlert != null) {
      // The navigator is attached once this first frame is built.
      WidgetsBinding.instance.addPostFrameCallback((_) => _open(launchAlert));
    }
  }

  @override
  void dispose() {
    _links?.cancel();
    _alerts?.cancel();
    super.dispose();
  }

  void _open(Uri uri) {
    final summaryKind = SummaryLink.kindOf(uri);
    if (summaryKind != null) {
      final navigatorContext = widget.navigatorKey.currentContext;
      if (navigatorContext != null) {
        DeepLinkListener._opens++;
        NewsSummaryPage.open(navigatorContext, kind: summaryKind, reopen: true);
      }
      return;
    }
    final articleId = ArticleLink.articleIdOf(uri);
    // Anything else is not ours to act on. A link that names no article is
    // dropped rather than guessed at: it arrives from outside the app, so
    // treating a shape we don't recognise as a story id would turn any tapped
    // URL into a lookup we then perform.
    if (articleId == null || articleId == _opened) return;
    final navigator = widget.navigatorKey.currentState;
    if (navigator == null) return;
    _opened = articleId;
    DeepLinkListener._opens++;
    final route = MaterialPageRoute<void>(
      builder: (_) => ArticlePage.fromLink(articleId: articleId),
    );
    // A story opened by an earlier link that is still open is replaced, not
    // stacked on: tapping several alerts in a row leaves one story, and one
    // back press returns to wherever the reader was before the first alert.
    // Pages opened from within that story go with it.
    final previous = _linkRoute;
    _linkRoute = route;
    final Future<void> closed;
    if (previous != null && previous.isActive) {
      navigator.popUntil((r) => r == previous);
      closed = navigator.pushReplacement(route);
    } else {
      closed = navigator.push(route);
    }
    closed.whenComplete(() {
      if (_opened == articleId) _opened = null;
      if (_linkRoute == route) _linkRoute = null;
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

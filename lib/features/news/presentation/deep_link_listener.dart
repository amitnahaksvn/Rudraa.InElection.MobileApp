import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/notifications/push_notifications.dart';
import '../../pulse/data/manifesto_link.dart';
import '../../pulse/data/pulse_link.dart';
import '../../pulse/presentation/pulse_event_pages.dart';
import '../../pulse/data/pulse_event.dart';
import '../../pulse/presentation/election_outlook_pages.dart';
import '../../reels/presentation/bloc/reel_bloc.dart';
import '../../reels/presentation/bloc/reel_event.dart';
import '../../summary/domain/summary_link.dart';
import '../../summary/presentation/pages/news_summary_page.dart';
import '../domain/article_link.dart';

/// Opens the story a shared link names, whether the app was already running or
/// the link is what started it.
///
/// The story is not a page of its own: the reader is taken back to the feed,
/// on For You, with the story as its first card ([ReelArticleOpened]), so they
/// swipe on from it to the latest news rather than closing it to get there.
///
/// Wraps the app's home rather than living in `main`, because a link needs a
/// navigator that exists — and because a link can arrive at any moment while
/// someone is reading, not only at launch.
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
  static bool _lastOpenedStory = false;

  /// How many times a link or tapped alert has opened something. The feed
  /// reads it across a stay in the background: a tap that brought the app back
  /// has already opened it, and the standby reset must not undo that.
  static int get opens => _opens;

  /// Whether the last thing opened was a story (put first in the feed) rather
  /// than a page (the summaries).
  static bool get lastOpenedStory => _lastOpenedStory;

  @override
  State<DeepLinkListener> createState() => _DeepLinkListenerState();
}

class _DeepLinkListenerState extends State<DeepLinkListener> {
  StreamSubscription<Uri>? _links;
  StreamSubscription<Uri>? _alerts;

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
        DeepLinkListener._lastOpenedStory = false;
        NewsSummaryPage.open(navigatorContext, kind: summaryKind, reopen: true);
      }
      return;
    }
    final incidentId = ManifestoLink.incidentIdOf(uri);
    if (incidentId != null) {
      _openManifestos(incidentId);
      return;
    }
    final topicId = PulseLink.incidentIdOf(uri);
    if (topicId != null) {
      _openPulse(topicId);
      return;
    }
    final articleId = ArticleLink.articleIdOf(uri);
    // Anything else is not ours to act on. A link that names no article is
    // dropped rather than guessed at: it arrives from outside the app, so
    // treating a shape we don't recognise as a story id would turn any tapped
    // URL into a lookup we then perform.
    if (articleId == null) return;
    final navigator = widget.navigatorKey.currentState;
    if (navigator == null) return;
    DeepLinkListener._opens++;
    DeepLinkListener._lastOpenedStory = true;
    // Back to the feed from wherever the reader was. The same story arriving
    // twice (iOS hands a launch link over twice) is dropped by the feed.
    navigator.popUntil((route) => route.isFirst);
    context.read<ReelBloc>().add(ReelArticleOpened(articleId));
  }

  /// iOS hands a launch link over twice.
  String? _opening;

  /// A shared Pulse topic: its own screen, over the feed.
  Future<void> _openPulse(String incidentId) async {
    if (_opening == incidentId) return;
    _opening = incidentId;
    try {
      final events = await PulseEvent.load();
      final event = events.where((e) => e.incidentId == incidentId).firstOrNull;
      final navigator = widget.navigatorKey.currentState;
      if (event == null || navigator == null) return;
      DeepLinkListener._opens++;
      DeepLinkListener._lastOpenedStory = false;
      navigator.popUntil((route) => route.isFirst);
      navigator.push(
        MaterialPageRoute<void>(
          fullscreenDialog: event.hasStory,
          builder: (_) => pulseEventPage(event),
        ),
      );
    } catch (_) {
      // Left on the feed; the link can be tapped again.
    } finally {
      _opening = null;
    }
  }

  Future<void> _openManifestos(String incidentId) async {
    if (_opening == incidentId) return;
    _opening = incidentId;
    try {
      final events = await PulseEvent.load();
      final event = events.where((e) => e.incidentId == incidentId).firstOrNull;
      final navigator = widget.navigatorKey.currentState;
      if (event == null || navigator == null) return;
      DeepLinkListener._opens++;
      DeepLinkListener._lastOpenedStory = false;
      navigator.popUntil((route) => route.isFirst);
      final state = event.title.replaceFirst(' Assembly Election', '');
      navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => ManifestosPage(
            title: '$state manifestos',
            url: event.election.resultsUrl,
            photo: event.imageUrl,
            expected: event.election.expectedLabel,
            fallback: event.fallbackImage,
          ),
        ),
      );
    } catch (_) {
      // Left on the feed; the link can be tapped again.
    } finally {
      _opening = null;
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

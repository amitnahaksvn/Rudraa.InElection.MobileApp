import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter/foundation.dart';

/// Where [Analytics] sends an event. Firebase in the app; a list in tests.
abstract class AnalyticsSink {
  Future<void> log(String name, Map<String, Object> params);
  Future<void> screen(String name);
  Future<void> userProperty(String name, String? value);
}

class _FirebaseSink implements AnalyticsSink {
  final FirebaseAnalytics _fa;
  _FirebaseSink(this._fa);

  @override
  Future<void> log(String name, Map<String, Object> params) =>
      _fa.logEvent(name: name, parameters: params);

  @override
  Future<void> screen(String name) =>
      _fa.logScreenView(screenName: name, screenClass: name);

  @override
  Future<void> userProperty(String name, String? value) =>
      _fa.setUserProperty(name: name, value: value);
}

/// Usage numbers: who opens the app, which stories they read, what they do
/// with them. Answers "how many people used Civix today" and "how many
/// stories were read" in the Firebase console (Analytics → Dashboard,
/// Events), with no server or database of ours involved.
///
/// Firebase counts users, sessions, engagement time and retention by itself;
/// the events here add what it cannot see inside a Flutter app.
///
/// Nothing here names the reader: no user id, phone or email is sent, only
/// article ids and the reader's chosen language and state.
///
/// Every call is fire-and-forget and never throws: a lost event must not
/// break a swipe. Until [enable] is called (Firebase failed to start, or a
/// widget test), every call is a no-op.
class Analytics {
  Analytics._();

  static AnalyticsSink? _sink;

  /// Starts sending to Firebase. Call once Firebase has started.
  static void enable() {
    try {
      _sink = _FirebaseSink(FirebaseAnalytics.instance);
    } catch (error) {
      debugPrint('Analytics unavailable: $error');
    }
  }

  @visibleForTesting
  static set debugSink(AnalyticsSink? sink) => _sink = sink;

  /// The article id last counted by [storyView], so settling on the same
  /// story twice (a rebuild, a tab coming back to it) is one view.
  static String? _lastStory;

  /// A story came to rest on screen in the feed.
  static void storyView({
    required String articleId,
    required String tab,
    required int position,
    required String category,
    required String impact,
  }) {
    if (articleId == _lastStory) return;
    _lastStory = articleId;
    _log('story_view', {
      'article_id': articleId,
      'feed_tab': tab,
      'position': position,
      'category': category,
      'impact': impact,
    });
  }

  /// A Pulse page came to rest on screen, in the feed or on its own.
  static void pulseView(String incidentId, {required String from}) =>
      _log('pulse_view', {'incident_id': incidentId, 'from': from});

  /// The reader opened the original article at its source.
  static void sourceOpen(String source) =>
      _log('source_open', {'source': source});

  /// like, dislike, save: `on` false when the reader took it back.
  static void reaction(String kind, String articleId, {required bool on}) =>
      _log(on ? kind : 'un$kind', {'article_id': articleId});

  /// The share sheet was opened for a story. `share` is Firebase's
  /// recommended name, so it shows in the standard reports.
  static void share(String articleId) => _log('share', {
    'content_type': 'article',
    'item_id': articleId,
    'method': 'link',
  });

  /// The app was opened from a tapped alert.
  static void notificationOpen(String? link) =>
      _log('notification_open', {if (link != null) 'link': _clip(link)});

  /// A screen the reader moved to, by name (e.g. `onboarding`).
  static void screen(String name) {
    if (name == _lastScreen) return;
    _lastScreen = name;
    _run(() => _sink?.screen(name));
  }

  static String? _lastScreen;
  static int _bottomTab = 0;
  static String _feedTab = 'forYou';

  /// The bottom-menu tab the reader is in (see `AppTabObserver.activeTab`).
  /// Home is reported as the feed tab it shows, `feed_forYou` and so on.
  static void bottomTab(int tab) {
    _bottomTab = tab;
    _reportScreen();
  }

  /// The tab along the top of the feed (`FeedTab.name`).
  static void feedTab(String tab) {
    _feedTab = tab;
    if (_bottomTab == 0) _reportScreen();
  }

  static void _reportScreen() => screen(switch (_bottomTab) {
    0 => 'feed_$_feedTab',
    1 => 'elections',
    3 => 'pulse',
    4 => 'you',
    final other => 'tab_$other',
  });

  /// Records a sanitized uncaught error type and source (no message body or
  /// user data) so release failure spikes surface in Firebase Analytics.
  static void appError({required String source, required String errorType}) =>
      _log('app_error', {'source': _clip(source), 'type': _clip(errorType)});

  /// Lets every report be split by the reader's language and state.
  static void userProperty(String name, String? value) =>
      _run(() => _sink?.userProperty(name, value));

  static void _log(String name, Map<String, Object> params) =>
      _run(() => _sink?.log(name, params));

  /// Firebase caps a text parameter at 100 characters.
  static String _clip(String s) => s.length <= 100 ? s : s.substring(0, 100);

  static void _run(Future<void>? Function() send) {
    try {
      send()?.catchError((Object error) {
        debugPrint('Analytics event dropped: $error');
      });
    } catch (error) {
      debugPrint('Analytics event dropped: $error');
    }
  }

  @visibleForTesting
  static void debugReset() {
    _sink = null;
    _lastStory = null;
    _lastScreen = null;
    _bottomTab = 0;
    _feedTab = 'forYou';
  }
}

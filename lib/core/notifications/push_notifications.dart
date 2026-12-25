import 'dart:async';
import '../analytics/analytics.dart';
import 'dart:io' show Platform;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../../firebase_options.dart';
import '../region/region.dart';
import '../storage/notification_storage.dart';
import '../storage/onboarding_storage.dart';

export '../storage/notification_storage.dart' show AlertTopic;

/// Where one kind of the reader's alerts stands on this device.
enum PushStatus {
  /// Firebase failed to start (offline at launch, or a build without
  /// lib/firebase_options.dart for this platform). The switch is shown
  /// disabled.
  unavailable,

  /// The reader has not asked for alerts, or turned them off.
  off,

  /// Alerts are on and the system allows them.
  on,

  /// The reader asked for alerts but the system setting forbids them, so the
  /// only way forward is the device's own settings.
  blocked,
}

/// What came of moving the alerts switch.
enum PushToggleResult { done, permissionDenied, failed }

/// News alerts, delivered through Firebase Cloud Messaging topics: one for
/// high-priority stories and one for the evening summaries ([AlertTopic]).
///
/// The API decides what to send and sends each alert to its topic once; this
/// side only joins or leaves each topic as the reader's switches say. No device
/// token is sent to our own servers, so a guest can have alerts without an
/// account.
///
/// Messaging auto-init is off in both platform manifests, so an install that
/// never turns alerts on never registers with Firebase at all.
class PushNotifications {
  /// Matches `default_notification_channel_id` in AndroidManifest.xml, so a
  /// push delivered while the app is closed lands on the same channel the
  /// reader can mute in system settings.
  ///
  /// Alerts are silent: no sound and no vibration. Android fixes a channel's
  /// sound once it exists, so the silent channels have new ids and the old
  /// noisy ones are deleted in [_initLocal].
  static const String androidChannelId = 'high_priority_news_silent';
  static const String androidChannelName = 'Top story alerts';

  /// The summaries' own channel, named by the API in each summary push, so a
  /// reader can silence the digest without losing breaking news.
  static const String summaryChannelId = 'news_summaries_silent';
  static const String summaryChannelName = 'Daily & weekly summary';

  /// Tints an alert's icon and app name in the Android shade: the app's accent,
  /// the same as `notification_accent`, which does it for an alert delivered
  /// while the app is closed.
  static const Color accentColor = Color(0xFF07759A);

  /// Channels created by earlier versions, which played a sound.
  static const List<String> _oldChannelIds = [
    'high_priority_news',
    'news_summaries',
  ];

  static final Map<AlertTopic, ValueNotifier<PushStatus>> _status = {
    for (final topic in AlertTopic.values)
      topic: ValueNotifier(PushStatus.unavailable),
  };

  /// What the switch for [topic] shows.
  static ValueNotifier<PushStatus> statusOf(AlertTopic topic) =>
      _status[topic]!;

  /// How long a topic call may take. Without a limit a subscribe that never
  /// completes (no APNs token yet, no network) holds up everything after it.
  static const Duration _topicCallTimeout = Duration(seconds: 20);

  static bool _ready = false;

  /// Whether Firebase started, so alerts can be offered at all.
  static bool get isReady => _ready;
  static final _local = FlutterLocalNotificationsPlugin();
  static final _taps = StreamController<Uri>.broadcast();
  static Uri? _pendingTap;

  /// Links from tapped alerts. A tap that arrives before anyone listens (the
  /// alert that launched the app) is held for [takePendingTap].
  static Stream<Uri> get taps => _taps.stream;

  /// The link of the alert that launched the app, once.
  static Uri? takePendingTap() {
    final uri = _pendingTap;
    _pendingTap = null;
    return uri;
  }

  /// Starts Firebase and brings each topic in line with the saved choice.
  ///
  /// Never throws and never holds up the first frame for long: push is an
  /// extra, and a misconfigured or offline device must still open the app.
  static Future<void> init() async {
    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      ).timeout(const Duration(seconds: 5));
    } catch (error) {
      debugPrint('Push notifications unavailable: $error');
      return;
    }
    _ready = true;

    try {
      await _initLocal();
      final messaging = FirebaseMessaging.instance;
      // iOS shows a push that arrives in the foreground itself; Android does
      // not, so there it is re-posted locally in onMessage below.
      await messaging.setForegroundNotificationPresentationOptions(
        alert: true,
        sound: false,
        badge: false,
      );
      FirebaseMessaging.onMessage.listen(_showInForeground);
      FirebaseMessaging.onMessageOpenedApp.listen(_onOpened);
      final initial = await messaging.getInitialMessage();
      if (initial != null) await _onOpened(initial);
    } catch (error) {
      debugPrint('Push notification handlers failed to start: $error');
    }

    // Retried here on every launch: the topic call needs the network, so a
    // switch moved offline is only settled once one is available.
    unawaited(_syncAll());
  }

  /// Re-reads the system permission, which the reader can change in device
  /// settings at any time. Called when the app returns to the foreground.
  static Future<void> refresh() async {
    if (!_ready) return;
    await _syncAll();
  }

  /// Turns [topic]'s alerts on or off from its settings switch.
  static Future<PushToggleResult> setEnabled(
    AlertTopic topic,
    bool value,
  ) async {
    if (!_ready) return PushToggleResult.failed;
    final messaging = FirebaseMessaging.instance;
    final status = statusOf(topic);
    try {
      if (!value) {
        await NotificationStorage.setEnabled(topic, false);
        status.value = PushStatus.off;
        // Left in the sync queue, never beside it: run side by side with a
        // language change's join, the leave could clear the record of a topic
        // the join had just subscribed to, and that topic's alerts kept
        // coming with the switch off. A failure is retried on the next sync.
        unawaited(
          _syncAll().catchError((Object error) {
            debugPrint('Could not leave ${topic.topic} alerts yet: $error');
          }),
        );
        return PushToggleResult.done;
      }

      final settings = await messaging.requestPermission(
        alert: true,
        sound: false,
        badge: false,
      );
      if (!_allowed(settings.authorizationStatus)) {
        await NotificationStorage.setEnabled(topic, false);
        status.value = PushStatus.blocked;
        return PushToggleResult.permissionDenied;
      }

      await NotificationStorage.setEnabled(topic, true);
      await messaging.setAutoInitEnabled(true);
      status.value = PushStatus.on;
      // The topic call is not waited for. On a first launch it can take
      // seconds (iOS waits for its push token, and the first subscribe also
      // creates the Firebase registration), and the reader should not sit
      // behind a spinner for it. It runs in the sync queue, one at a time
      // with the sync the app starts when it comes back from the permission
      // dialog, and a failure is retried on the next launch or resume.
      unawaited(
        _syncAll().catchError((Object error) {
          debugPrint('Could not join ${topic.topic} alerts yet: $error');
        }),
      );
      return PushToggleResult.done;
    } catch (error) {
      debugPrint('Could not change ${topic.topic} alerts: $error');
      // Show what is actually saved; the next launch retries the topic call.
      await _settle(topic).catchError((_) {});
      return PushToggleResult.failed;
    }
  }

  /// Whether to show the one-time alerts prompt: never shown before, no
  /// alerts already on, and not already refused in system settings (iOS and
  /// Android 13+), where the OS permission dialog will not reappear.
  static Future<bool> shouldOffer() async {
    if (!_ready || await NotificationStorage.offered()) return false;
    for (final topic in AlertTopic.values) {
      if (await NotificationStorage.enabled(topic)) {
        await NotificationStorage.markOffered();
        return false;
      }
    }
    if (!kIsWeb && (Platform.isIOS || Platform.isAndroid)) {
      try {
        final settings = await FirebaseMessaging.instance
            .getNotificationSettings();
        if (settings.authorizationStatus == AuthorizationStatus.denied) {
          return false;
        }
      } catch (_) {
        return false;
      }
    }
    return true;
  }

  /// Turns on every kind of alert, as accepting the one-time prompt does.
  /// The system permission is asked for once, by the first topic; the rest
  /// find it already granted.
  static Future<PushToggleResult> enableAll() async {
    for (final topic in AlertTopic.values) {
      final result = await setEnabled(topic, true);
      if (result != PushToggleResult.done) return result;
    }
    return PushToggleResult.done;
  }

  /// Asks for the system permission if it has not been answered yet, and
  /// returns whether alerts are allowed. Used by features that join a topic
  /// of their own, such as following a story.
  static Future<bool> ensurePermission() async {
    if (!_ready) return false;
    try {
      final messaging = FirebaseMessaging.instance;
      var settings = await messaging.getNotificationSettings();
      if (settings.authorizationStatus == AuthorizationStatus.notDetermined) {
        settings = await messaging.requestPermission(
          alert: true,
          sound: false,
          badge: false,
        );
      }
      if (!_allowed(settings.authorizationStatus)) return false;
      await messaging.setAutoInitEnabled(true);
      return true;
    } catch (error) {
      debugPrint('Could not read the notification permission: $error');
      return false;
    }
  }

  /// Joins [topic]; false when Firebase is not running or the call fails.
  static Future<bool> joinTopic(String topic) async {
    if (!_ready) return false;
    try {
      final messaging = FirebaseMessaging.instance;
      if (!kIsWeb && Platform.isIOS) await _awaitApnsToken(messaging);
      await messaging.subscribeToTopic(topic).timeout(_topicCallTimeout);
      return true;
    } catch (error) {
      debugPrint('Could not join $topic: $error');
      return false;
    }
  }

  /// Leaves [topic]; false when Firebase is not running or the call fails.
  static Future<bool> leaveTopic(String topic) async {
    if (!_ready) return false;
    try {
      await FirebaseMessaging.instance
          .unsubscribeFromTopic(topic)
          .timeout(_topicCallTimeout);
      return true;
    } catch (error) {
      debugPrint('Could not leave $topic: $error');
      return false;
    }
  }

  /// The sync running now, which the next one waits for.
  static Future<void> _syncing = Future<void>.value();

  /// Settles every switch first, then joins or leaves the topics, one sync at
  /// a time.
  ///
  /// Launch, every resume and every language change each start one. Side by
  /// side, two read the same joined topic, each left it and each joined its
  /// own, and the first one's join was never left: a reader who changed
  /// language twice, or came back to the app as they changed it, stayed on
  /// the old language's topic and kept getting its alerts.
  static Future<void> _syncAll() {
    final run = _syncing.then((_) => _syncAllNow());
    _syncing = run.catchError((Object _) {});
    return run;
  }

  /// A topic call needs the network and can stall, so it must not keep a
  /// later switch showing as unavailable.
  static Future<void> _syncAllNow() async {
    for (final topic in AlertTopic.values) {
      try {
        await _settle(topic);
      } catch (error) {
        // Leave the last known status; the next launch or resume retries.
        debugPrint('Could not settle ${topic.topic} alerts: $error');
      }
    }
    await Future.wait([
      for (final topic in AlertTopic.values)
        _matchTopic(topic).catchError((Object error) {
          debugPrint('Could not update the ${topic.topic} topic: $error');
        }),
    ]);
  }

  /// Shows on [topic]'s switch what the reader chose and the system allows.
  static Future<void> _settle(AlertTopic topic) async {
    final status = statusOf(topic);
    if (!await NotificationStorage.enabled(topic)) {
      status.value = PushStatus.off;
      return;
    }
    final settings = await FirebaseMessaging.instance.getNotificationSettings();
    status.value = _allowed(settings.authorizationStatus)
        ? PushStatus.on
        : PushStatus.blocked;
  }

  /// Brings this device's place on [topic] in line with its switch.
  static Future<void> _matchTopic(AlertTopic topic) async {
    final messaging = FirebaseMessaging.instance;
    if (statusOf(topic).value == PushStatus.on) {
      // Joined again every launch: harmless when already on the topic, and
      // it repairs a reinstall or a token Firebase has rotated.
      await _join(messaging, topic);
    } else if (!await NotificationStorage.enabled(topic) &&
        (await NotificationStorage.joined(topic) ||
            (await NotificationStorage.maybeJoined(topic)).isNotEmpty)) {
      await _leave(messaging, topic);
    }
  }

  /// The FCM topic this install should be on for [topic].
  ///
  /// High-priority alerts are one topic per UTC offset, named for the
  /// reader's time zone as it is today (`high-priority-news-p0530`): the API
  /// keeps each offset's high alerts back from 9 PM to 6 AM on that offset's
  /// clock. Summaries are one topic for everyone. Either ends in the reader's
  /// language when the API sends alerts in it ([languageSuffix]).
  static String topicName(
    AlertTopic topic, {
    DateTime? at,
    AppLanguage? language,
  }) =>
      (topic == AlertTopic.highPriority
          ? '${topic.topic}-${Region.topicKey(Region.alertOffset(at: at))}'
          : topic.topic) +
      languageSuffix(language);

  /// What a topic name ends in for [language] (the reader's, by default):
  /// `-hi`, `-te`, `-or` where the API sends alerts in that language (it sends
  /// each alert to every topic's language topics, translated), and nothing for
  /// English or a language whose alerts are English. Must match the API's
  /// `AlertLanguages`.
  static String languageSuffix([AppLanguage? language]) {
    final l = language ?? OnboardingStorage.language;
    return l.code == kDefaultLanguage.code || !l.alerts ? '' : '-${l.code}';
  }

  /// What a topic name can end in for any language this app knows of,
  /// English's plain name included: the shipped languages and the API's.
  /// Leaving all but the reader's is how an install is made sure to be on
  /// one language's topic only.
  static Set<String> allLanguageSuffixes() => {
    '',
    for (final l in [...kAppLanguages, ...OnboardingStorage.languages])
      if (l.code != kDefaultLanguage.code) '-${l.code}',
  };

  static final List<Future<void> Function(AppLanguage previous)>
  _languageListeners = [];

  /// Called with the language that was in use whenever the reader changes it,
  /// for topics kept elsewhere (followed stories).
  static void addLanguageListener(
    Future<void> Function(AppLanguage previous) listener,
  ) => _languageListeners.add(listener);

  /// Moves every topic to the new language's: the switches' topics through
  /// the usual sync, which leaves the topic this install was on when its name
  /// changes, and the followed stories' through their listener.
  static Future<void> languageChanged(AppLanguage previous) async {
    if (languageSuffix(previous) == languageSuffix()) return;
    if (_ready) await _syncAll();
    for (final listener in _languageListeners) {
      try {
        await listener(previous);
      } catch (error) {
        debugPrint('Could not move topics to the new language: $error');
      }
    }
  }

  /// Joins [topic]'s topic, first leaving every other one this install may be
  /// on: a new time zone, a daylight-saving shift, another language, the plain
  /// topic an earlier version joined, or a subscribe that timed out here but
  /// went through in the Firebase SDK anyway. Never on two, so no alert
  /// arrives twice or in the wrong language.
  static Future<void> _join(
    FirebaseMessaging messaging,
    AlertTopic topic,
  ) async {
    if (!kIsWeb && Platform.isIOS) await _awaitApnsToken(messaging);
    final name = topicName(topic);
    final swept = await NotificationStorage.languagesSwept(topic);
    final stale = <String>{
      ...await _maybeOn(topic),
      // Once per install: every language's topic for this zone, for an
      // install already stuck on one that nothing here remembers.
      if (!swept)
        for (final suffix in allLanguageSuffixes())
          topicName(topic, language: kDefaultLanguage) + suffix,
    }..remove(name);
    for (final old in stale) {
      await messaging.unsubscribeFromTopic(old).timeout(_topicCallTimeout);
      await NotificationStorage.removeMaybeJoined(topic, old);
    }
    if (!swept) await NotificationStorage.markLanguagesSwept(topic);
    // Recorded before the call, so a subscribe that times out here but lands
    // later is still left by the next sync.
    await NotificationStorage.addMaybeJoined(topic, name);
    await messaging.subscribeToTopic(name).timeout(_topicCallTimeout);
    await NotificationStorage.setJoined(topic, true, name: name);
  }

  /// Every topic this install may be on for [topic].
  static Future<Set<String>> _maybeOn(AlertTopic topic) async => {
    ...await NotificationStorage.maybeJoined(topic),
    if (await NotificationStorage.joinedName(topic) case final name?)
      name
    else if (await NotificationStorage.joined(topic))
      topic.topic,
  };

  static Future<void> _leave(
    FirebaseMessaging messaging,
    AlertTopic topic,
  ) async {
    for (final name in await _maybeOn(topic)) {
      await messaging.unsubscribeFromTopic(name).timeout(_topicCallTimeout);
      await NotificationStorage.removeMaybeJoined(topic, name);
    }
    await NotificationStorage.setJoined(topic, false);
  }

  /// On iOS a topic subscription fails until APNs has issued the device
  /// token, which arrives a moment after permission is granted.
  static Future<void> _awaitApnsToken(FirebaseMessaging messaging) async {
    for (var attempt = 0; attempt < 10; attempt++) {
      if (await messaging.getAPNSToken() != null) return;
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
  }

  static bool _allowed(AuthorizationStatus status) =>
      status == AuthorizationStatus.authorized ||
      status == AuthorizationStatus.provisional;

  static Future<void> _initLocal() async {
    await _local.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_notification'),
        iOS: DarwinInitializationSettings(
          // Permission is asked for by the switch, through Firebase.
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (response) {
        Analytics.notificationOpen(response.payload);
        _emit(linkOf(response.payload));
      },
    );
    final android = _local
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    for (final id in _oldChannelIds) {
      await android?.deleteNotificationChannel(channelId: id);
    }
    await android?.createNotificationChannel(
      const AndroidNotificationChannel(
        androidChannelId,
        androidChannelName,
        description:
            'Top election stories at any hour; other major ones not between '
            '9 PM and 6 AM.',
        importance: Importance.high,
        playSound: false,
        enableVibration: false,
      ),
    );
    await android?.createNotificationChannel(
      const AndroidNotificationChannel(
        summaryChannelId,
        summaryChannelName,
        description:
            "Tonight's top political stories, and the week's on Sundays.",
        importance: Importance.defaultImportance,
        playSound: false,
        enableVibration: false,
      ),
    );
  }

  /// The tray slot an alert takes: the story it is about, so the same story
  /// arriving twice replaces itself instead of stacking.
  ///
  /// One article reaches a reader by more than one route — the high-priority
  /// alert everyone on that switch gets, and the story-update alert the people
  /// following it get. Those are separate sends to separate topics, so neither
  /// the API's ledger nor FCM can tell they are the same story; the id does.
  /// Falling back to the message id keeps an alert that carries no article (a
  /// summary) in a slot of its own.
  static int _trayId(RemoteMessage message) {
    final article = message.data['articleId'];
    final key = article is String && article.isNotEmpty
        ? article
        : message.messageId ?? message.notification?.title ?? '';
    return key.hashCode & 0x7fffffff;
  }

  /// Counts alerts that arrived while the app was open, so the inbox's unread
  /// dot can appear without waiting for the next resume.
  static final ValueNotifier<int> receivedWhileOpen = ValueNotifier(0);

  static Future<void> _showInForeground(RemoteMessage message) async {
    receivedWhileOpen.value++;
    if (kIsWeb || !Platform.isAndroid) return;
    final notification = message.notification;
    if (notification == null) return;
    final summary = message.data['kind'] == 'summary';
    await _local.show(
      id: _trayId(message),
      title: notification.title,
      body: notification.body,
      notificationDetails: NotificationDetails(
        android: summary
            ? const AndroidNotificationDetails(
                summaryChannelId,
                summaryChannelName,
                playSound: false,
                enableVibration: false,
                icon: 'ic_stat_notification',
                color: accentColor,
              )
            : const AndroidNotificationDetails(
                androidChannelId,
                androidChannelName,
                importance: Importance.high,
                priority: Priority.high,
                playSound: false,
                enableVibration: false,
                icon: 'ic_stat_notification',
                color: accentColor,
              ),
      ),
      payload: message.data['link'] as String?,
    );
  }

  /// Opens a tapped alert's link, once per alert.
  ///
  /// The launch alert is read again whenever Android restores the app from
  /// recent apps, and iOS can report a cold-start tap both here and through
  /// `onMessageOpenedApp`; either way an alert already opened is dropped, so a
  /// stale one never opens its story in place of the one just tapped.
  static Future<void> _onOpened(RemoteMessage message) async {
    final id = message.messageId;
    if (id != null && !await NotificationStorage.markOpened(id)) return;
    final link = message.data['link'] as String?;
    Analytics.notificationOpen(link);
    _emit(linkOf(link));
  }

  /// The link an alert carries. Only parsed here: DeepLinkListener decides
  /// whether it names one of our articles or the summaries, exactly as for a
  /// shared link.
  @visibleForTesting
  static Uri? linkOf(String? payload) =>
      payload == null || payload.isEmpty ? null : Uri.tryParse(payload);

  /// Runs the launch-time sync of every switch and topic.
  @visibleForTesting
  static Future<void> debugSyncAll() => _syncAll();

  /// Delivers [uri] as if its alert had been tapped.
  @visibleForTesting
  static void debugTap(Uri uri) => _emit(uri);

  /// Opens [uri] exactly as tapping an alert carrying it would: the inbox uses
  /// this, so an alert opened from there lands where the banner would have.
  static void open(Uri uri) => _emit(uri);

  static void _emit(Uri? uri) {
    if (uri == null) return;
    if (_taps.hasListener) {
      _taps.add(uri);
    } else {
      _pendingTap = uri;
    }
  }
}

/// Re-checks the system permission whenever the app comes back to the
/// foreground, so a change made in device settings shows on the switch.
class PushLifecycleObserver with WidgetsBindingObserver {
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) PushNotifications.refresh();
  }
}

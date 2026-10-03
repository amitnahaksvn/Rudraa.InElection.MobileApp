import 'dart:async';
import 'dart:io' show Platform;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../../firebase_options.dart';
import '../storage/notification_storage.dart';

/// Where the reader's high-priority alerts stand on this device.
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

/// High-priority news alerts, delivered through one Firebase Cloud Messaging
/// topic.
///
/// The API decides what is high priority and sends each such story to
/// [topic] once; this side only joins or leaves the topic as the reader's
/// switch says. No device token is sent to our own servers, so a guest can
/// have alerts without an account.
///
/// Messaging auto-init is off in both platform manifests, so an install that
/// never turns alerts on never registers with Firebase at all.
class PushNotifications {
  static const String topic = 'high-priority-news';

  /// Matches `default_notification_channel_id` in AndroidManifest.xml, so a
  /// push delivered while the app is closed lands on the same channel the
  /// reader can mute in system settings.
  static const String androidChannelId = 'high_priority_news';
  static const String androidChannelName = 'High-priority news';

  static final ValueNotifier<PushStatus> status = ValueNotifier(
    PushStatus.unavailable,
  );

  static bool _ready = false;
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

  /// Starts Firebase and brings the topic in line with the saved choice.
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
        sound: true,
        badge: false,
      );
      FirebaseMessaging.onMessage.listen(_showInForeground);
      FirebaseMessaging.onMessageOpenedApp.listen(_onOpened);
      final initial = await messaging.getInitialMessage();
      if (initial != null) _onOpened(initial);
    } catch (error) {
      debugPrint('Push notification handlers failed to start: $error');
    }

    // Retried here on every launch: the topic call needs the network, so a
    // switch moved offline is only settled once one is available.
    unawaited(_sync());
  }

  /// Re-reads the system permission, which the reader can change in device
  /// settings at any time. Called when the app returns to the foreground.
  static Future<void> refresh() async {
    if (!_ready) return;
    try {
      await _sync();
    } catch (_) {
      /* Leave the last known status. */
    }
  }

  /// Turns alerts on or off from the settings switch.
  static Future<PushToggleResult> setEnabled(bool value) async {
    if (!_ready) return PushToggleResult.failed;
    final messaging = FirebaseMessaging.instance;
    try {
      if (!value) {
        await NotificationStorage.setEnabled(false);
        status.value = PushStatus.off;
        await messaging.unsubscribeFromTopic(topic);
        await NotificationStorage.setJoined(false);
        return PushToggleResult.done;
      }

      final settings = await messaging.requestPermission(
        alert: true,
        sound: true,
        badge: false,
      );
      if (!_allowed(settings.authorizationStatus)) {
        await NotificationStorage.setEnabled(false);
        status.value = PushStatus.blocked;
        return PushToggleResult.permissionDenied;
      }

      await NotificationStorage.setEnabled(true);
      await messaging.setAutoInitEnabled(true);
      await _join(messaging);
      status.value = PushStatus.on;
      return PushToggleResult.done;
    } catch (error) {
      debugPrint('Could not change high-priority alerts: $error');
      // Show what is actually saved; the next launch retries the topic call.
      await _sync().catchError((_) {});
      return PushToggleResult.failed;
    }
  }

  static Future<void> _sync() async {
    final messaging = FirebaseMessaging.instance;
    final wanted = await NotificationStorage.enabled();
    if (!wanted) {
      status.value = PushStatus.off;
      if (await NotificationStorage.joined()) {
        await messaging.unsubscribeFromTopic(topic);
        await NotificationStorage.setJoined(false);
      }
      return;
    }
    final settings = await messaging.getNotificationSettings();
    if (!_allowed(settings.authorizationStatus)) {
      status.value = PushStatus.blocked;
      return;
    }
    status.value = PushStatus.on;
    // Joined again every launch: harmless when already on the topic, and
    // it repairs a reinstall or a token Firebase has rotated.
    await _join(messaging);
  }

  static Future<void> _join(FirebaseMessaging messaging) async {
    if (!kIsWeb && Platform.isIOS) await _awaitApnsToken(messaging);
    await messaging.subscribeToTopic(topic);
    await NotificationStorage.setJoined(true);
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
      onDidReceiveNotificationResponse: (response) =>
          _emit(linkOf(response.payload)),
    );
    await _local
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(
          const AndroidNotificationChannel(
            androidChannelId,
            androidChannelName,
            description: 'Breaking and high-impact election stories.',
            importance: Importance.high,
          ),
        );
  }

  static Future<void> _showInForeground(RemoteMessage message) async {
    if (kIsWeb || !Platform.isAndroid) return;
    final notification = message.notification;
    if (notification == null) return;
    await _local.show(
      id: (message.messageId ?? notification.title ?? '').hashCode & 0x7fffffff,
      title: notification.title,
      body: notification.body,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          androidChannelId,
          androidChannelName,
          importance: Importance.high,
          priority: Priority.high,
          icon: 'ic_stat_notification',
        ),
      ),
      payload: message.data['link'] as String?,
    );
  }

  static void _onOpened(RemoteMessage message) =>
      _emit(linkOf(message.data['link'] as String?));

  /// The link an alert carries. Only parsed here: DeepLinkListener decides
  /// whether it names one of our articles, exactly as for a shared link.
  @visibleForTesting
  static Uri? linkOf(String? payload) =>
      payload == null || payload.isEmpty ? null : Uri.tryParse(payload);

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

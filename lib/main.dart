import 'features/ads/data/ads_config.dart';
import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'core/analytics/analytics.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'core/localization/remote_strings.dart';
import 'core/notifications/push_notifications.dart';
import 'core/storage/token_storage.dart';
import 'core/storage/onboarding_storage.dart';
import 'app.dart';
import 'prefetch.dart';
import 'features/news/data/story_follows.dart';
import 'core/branding/app_version.dart';
import 'core/storage/theme_storage.dart';
import 'features/news/data/around_you.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await TokenStorage.init();
  // Before the saved language is read: a language the API added is known then.
  await RemoteStrings.init();
  await OnboardingStorage.init();
  unawaited(RemoteStrings.refresh(OnboardingStorage.languageCode));
  // Month and weekday names follow the reader's language.
  await initializeDateFormatting();
  Intl.defaultLocale = OnboardingStorage.languageCode;
  await ThemeStorage.init();
  await PushNotifications.init();
  await StoryFollows.init();
  await AroundYou.init();
  // The saved place follows the reader, at the start and on each return.
  unawaited(AroundYou.follow());
  AppLifecycleListener(onResume: () => unawaited(AroundYou.follow()));
  // Firebase started with push above; without it every Analytics call is a no-op.
  if (Firebase.apps.isNotEmpty) {
    Analytics.enable();
    Analytics.userProperty('app_language', OnboardingStorage.languageCode);
    Analytics.userProperty('signed_in', '${TokenStorage.token != null}');
    void reportState() =>
        Analytics.userProperty('home_state', AroundYou.state.value);
    reportState();
    AroundYou.state.addListener(reportState);
  }
  unawaited(StoryFollows.sync());
  // Ads stay off until the API's configuration arrives; never waited for.
  if (kAdsEnabled) unawaited(AdsConfig.load());
  await AppVersion.init();
  WidgetsBinding.instance.addObserver(PushLifecycleObserver());
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  runApp(const InElectionApp());
  unawaited(prefetchScreens());
}

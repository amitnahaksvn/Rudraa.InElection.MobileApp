import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'core/notifications/push_notifications.dart';
import 'core/storage/token_storage.dart';
import 'core/storage/onboarding_storage.dart';
import 'app.dart';
import 'core/branding/app_version.dart';
import 'core/storage/theme_storage.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await TokenStorage.init();
  await OnboardingStorage.init();
  await ThemeStorage.init();
  await PushNotifications.init();
  await AppVersion.init();
  WidgetsBinding.instance.addObserver(PushLifecycleObserver());
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  runApp(const InElectionApp());
}

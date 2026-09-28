import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A language a user can pick on the onboarding language screen.
///
/// This is a *preference* only — it is persisted and surfaced in the flow, but
/// the app copy is not translated yet (see the onboarding plan). [code] follows
/// ISO 639-1 so it can later drive real localization without a data migration.
class AppLanguage {
  final String code;
  final String nativeName;
  final String englishName;

  const AppLanguage({
    required this.code,
    required this.nativeName,
    required this.englishName,
  });
}

/// The languages offered on the picker, matching the set shown in the WhatsApp
/// reference (English first, then the major Indian languages).
const List<AppLanguage> kAppLanguages = [
  AppLanguage(code: 'en', nativeName: 'English', englishName: 'English'),
  AppLanguage(code: 'hi', nativeName: 'हिन्दी', englishName: 'Hindi'),
  AppLanguage(code: 'mr', nativeName: 'मराठी', englishName: 'Marathi'),
  AppLanguage(code: 'gu', nativeName: 'ગુજરાતી', englishName: 'Gujarati'),
  AppLanguage(code: 'ta', nativeName: 'தமிழ்', englishName: 'Tamil'),
  AppLanguage(code: 'bn', nativeName: 'বাংলা', englishName: 'Bengali'),
  AppLanguage(code: 'te', nativeName: 'తెలుగు', englishName: 'Telugu'),
  AppLanguage(code: 'kn', nativeName: 'ಕನ್ನಡ', englishName: 'Kannada'),
];

const AppLanguage kDefaultLanguage =
    AppLanguage(code: 'en', nativeName: 'English', englishName: 'English');

/// Persists first-run onboarding state (whether the user has finished the
/// language/welcome screens). Mirrors [TokenStorage]'s static,
/// synchronously-readable pattern so the auth gate can decide the start page
/// without awaiting.
///
/// The app is locked to English: [languageCode]/[language] always report
/// [kDefaultLanguage] and [setLanguage] is a no-op, regardless of what a
/// previous install may have persisted under the old language key.
class OnboardingStorage {
  static const _completeKey = 'onboarding_complete';

  /// Whether the welcome slides have been finished, for anything that has to
  /// change the moment they are — the bottom menu appears then.
  static final ValueNotifier<bool> completed = ValueNotifier(false);

  static Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    completed.value = prefs.getBool(_completeKey) ?? false;
  }

  static String get languageCode => kDefaultLanguage.code;

  static bool get onboardingComplete => completed.value;

  static AppLanguage get language => kDefaultLanguage;

  static Future<void> setLanguage(String code) async {}

  static Future<void> completeOnboarding() async {
    completed.value = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_completeKey, true);
  }
}

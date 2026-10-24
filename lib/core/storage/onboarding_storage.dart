import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A language a user can pick for the app.
///
/// Both the app's own labels and the news itself come in these languages: the
/// ingestion pipeline translates every story into Hindi, Telugu and Odia, and
/// the app's string tables carry the same set. [code] follows ISO 639-1, which
/// is also what the API's `?lang=` takes.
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

/// The languages offered on the pickers: English first, then the languages the
/// news is translated into. Add one here only once the pipeline translates into
/// it and its string table is filled in.
const List<AppLanguage> kAppLanguages = [
  AppLanguage(code: 'en', nativeName: 'English', englishName: 'English'),
  AppLanguage(code: 'hi', nativeName: 'हिन्दी', englishName: 'Hindi'),
  AppLanguage(code: 'te', nativeName: 'తెలుగు', englishName: 'Telugu'),
  AppLanguage(code: 'or', nativeName: 'ଓଡ଼ିଆ', englishName: 'Odia'),
];

const AppLanguage kDefaultLanguage =
    AppLanguage(code: 'en', nativeName: 'English', englishName: 'English');

/// Persists first-run onboarding state (whether the user has finished the
/// welcome screens) and the chosen language. Mirrors [TokenStorage]'s static,
/// synchronously-readable pattern so the auth gate can decide the start page
/// without awaiting.
class OnboardingStorage {
  static const _completeKey = 'onboarding_complete';
  static const _languageKey = 'app_language';

  /// Whether the welcome slides have been finished, for anything that has to
  /// change the moment they are — the bottom menu appears then.
  static final ValueNotifier<bool> completed = ValueNotifier(false);

  static AppLanguage _language = kDefaultLanguage;

  static Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    completed.value = prefs.getBool(_completeKey) ?? false;
    _language = languageFor(prefs.getString(_languageKey));
  }

  /// The offered language for [code], or English for anything else, including
  /// a language an older build offered that is no longer translated.
  static AppLanguage languageFor(String? code) => kAppLanguages.firstWhere(
    (l) => l.code == code,
    orElse: () => kDefaultLanguage,
  );

  static String get languageCode => _language.code;

  static bool get onboardingComplete => completed.value;

  static AppLanguage get language => _language;

  static Future<void> setLanguage(String code) async {
    _language = languageFor(code);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_languageKey, _language.code);
  }

  static Future<void> completeOnboarding() async {
    completed.value = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_completeKey, true);
  }
}

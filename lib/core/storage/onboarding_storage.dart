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
/// welcome screens) and the reader's preferences: language, country and time
/// zone. Mirrors [TokenStorage]'s static,
/// synchronously-readable pattern so the auth gate can decide the start page
/// without awaiting.
class OnboardingStorage {
  static const _completeKey = 'onboarding_complete';
  static const _languageKey = 'app_language';
  static const _countryKey = 'app_country';
  static const _timeZoneKey = 'app_time_zone';
  static const _preferencesKey = 'preferences_offered';

  /// Whether onboarding is done — the intro slides and the preference steps —
  /// for anything that has to change the moment it is: the bottom menu
  /// appears then.
  static final ValueNotifier<bool> completed = ValueNotifier(false);

  /// Whether the intro slides were seen, by this reader before the preference
  /// steps existed or in this onboarding.
  static bool _introSeen = false;

  static AppLanguage _language = kDefaultLanguage;
  static bool _languageChosen = false;
  static String? _countryCode;
  static String? _timeZone;
  static bool _preferencesOffered = false;

  static Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _introSeen = prefs.getBool(_completeKey) ?? false;
    _preferencesOffered = prefs.getBool(_preferencesKey) ?? false;
    // A reader onboarded before the preference steps existed is asked them
    // once, so is not done yet.
    completed.value = _introSeen && _preferencesOffered;
    final language = prefs.getString(_languageKey);
    _languageChosen = language != null;
    _language = languageFor(language);
    _countryCode = prefs.getString(_countryKey);
    _timeZone = prefs.getString(_timeZoneKey);
  }

  static bool get introSeen => _introSeen;

  /// The offered language for [code], or English for anything else, including
  /// a language an older build offered that is no longer translated.
  static AppLanguage languageFor(String? code) => kAppLanguages.firstWhere(
    (l) => l.code == code,
    orElse: () => kDefaultLanguage,
  );

  static String get languageCode => _language.code;

  static bool get onboardingComplete => completed.value;

  static AppLanguage get language => _language;

  /// Whether the reader has ever picked a language (rather than the app
  /// defaulting to English).
  static bool get languageChosen => _languageChosen;

  static Future<void> setLanguage(String code) async {
    _language = languageFor(code);
    _languageChosen = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_languageKey, _language.code);
  }

  /// The reader's country (ISO 3166-1 alpha-2), or null until they pick one.
  static String? get countryCode => _countryCode;

  /// The reader's IANA time zone, or null until they pick one: alerts then
  /// follow the device's clock.
  static String? get timeZone => _timeZone;

  static Future<void> setRegion(String countryCode, String timeZone) async {
    _countryCode = countryCode;
    _timeZone = timeZone;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_countryKey, countryCode);
    await prefs.setString(_timeZoneKey, timeZone);
  }

  /// Whether the preference steps (language, region, alerts) have been shown,
  /// answered or skipped. A reader onboarded before they existed sees them
  /// once.
  static bool get preferencesOffered => _preferencesOffered;

  static Future<void> markPreferencesOffered() async {
    _preferencesOffered = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_preferencesKey, true);
  }

  /// Marks the intro slides as seen, without finishing onboarding.
  static Future<void> markIntroSeen() async {
    _introSeen = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_completeKey, true);
  }

  /// Finishes onboarding: the slides and the preference steps both count as
  /// done, answered or skipped.
  static Future<void> completeOnboarding() async {
    _introSeen = true;
    _preferencesOffered = true;
    completed.value = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_completeKey, true);
    await prefs.setBool(_preferencesKey, true);
  }
}

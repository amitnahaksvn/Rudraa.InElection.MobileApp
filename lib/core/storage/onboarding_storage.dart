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

/// Persists first-run onboarding state (chosen language + whether the user has
/// finished the language/welcome screens). Mirrors [TokenStorage]'s static,
/// synchronously-readable pattern so the auth gate can decide the start page
/// without awaiting.
class OnboardingStorage {
  static const _langKey = 'onboarding_language';
  static const _completeKey = 'onboarding_complete';

  static String _languageCode = kDefaultLanguage.code;
  static bool _onboardingComplete = false;

  static Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _languageCode = prefs.getString(_langKey) ?? kDefaultLanguage.code;
    _onboardingComplete = prefs.getBool(_completeKey) ?? false;
  }

  static String get languageCode => _languageCode;

  static bool get onboardingComplete => _onboardingComplete;

  /// The full [AppLanguage] for the stored code, falling back to the default.
  static AppLanguage get language => kAppLanguages.firstWhere(
        (l) => l.code == _languageCode,
        orElse: () => kDefaultLanguage,
      );

  static Future<void> setLanguage(String code) async {
    _languageCode = code;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_langKey, code);
  }

  static Future<void> completeOnboarding() async {
    _onboardingComplete = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_completeKey, true);
  }
}

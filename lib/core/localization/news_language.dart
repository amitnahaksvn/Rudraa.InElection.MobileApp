import '../storage/onboarding_storage.dart';

/// [path] asking the API for the news in the reader's language.
///
/// The API translates the feed, articles, story chronologies, summaries and
/// the reader's saved/liked/disliked lists when given `?lang=` (hi, te, or).
/// English sends nothing, so an English reader's requests (and the API's
/// English caches) are exactly what they always were.
String withNewsLanguage(String path) {
  final code = OnboardingStorage.languageCode;
  if (code == kDefaultLanguage.code) return path;
  return '$path${path.contains('?') ? '&' : '?'}lang=$code';
}

/// How many more words than English the reader's language takes to say the
/// same thing. Hindi writes its particles (का, के, में, को) as words of their
/// own, so a summary the pipeline caps at 70 English words runs to about 100
/// in Hindi; Telugu and Odia join them on to the word, and come out near
/// English in words but longer in letters.
const Map<String, double> _wordsPerEnglishWord = {
  'hi': 1.7,
  'te': 1.3,
  'or': 1.3,
};

/// [englishWords], a word budget set with English in mind, in the reader's
/// language. The budget holds an outlier to the length the screen is sized
/// for; counted in English words it clipped nearly every Hindi summary
/// mid-story, though the translation was whole.
int newsWordBudget(int englishWords, {String? languageCode}) {
  final factor =
      _wordsPerEnglishWord[languageCode ?? OnboardingStorage.languageCode] ?? 1;
  return (englishWords * factor).ceil();
}

/// Whether a row the API returned has text to show in the reader's language.
///
/// In a language the API returns exactly what the pipeline has translated: a
/// story it has not got to yet comes back with an empty headline rather than
/// in English. Such a row is left out until its translation lands (minutes,
/// usually) instead of being shown as a card with no headline.
bool hasHeadline(String title) => title.trim().isNotEmpty;

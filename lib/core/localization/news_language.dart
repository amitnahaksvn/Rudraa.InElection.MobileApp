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

/// Whether a row the API returned has text to show in the reader's language.
///
/// In a language the API returns exactly what the pipeline has translated: a
/// story it has not got to yet comes back with an empty headline rather than
/// in English. Such a row is left out until its translation lands (minutes,
/// usually) instead of being shown as a card with no headline.
bool hasHeadline(String title) => title.trim().isNotEmpty;

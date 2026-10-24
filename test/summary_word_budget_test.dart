import 'package:flutter_test/flutter_test.dart';
import 'package:in_election/core/localization/news_language.dart';
import 'package:in_election/features/news/domain/entities/news_article.dart';

import 'summary_samples.dart';

NewsArticle _article(String title, String summary) => NewsArticle(
  id: 'a',
  title: title,
  summary: summary,
  source: 'DeccanHerald',
  url: 'https://example.com/story',
  category: 'News',
);

int _words(String text) => text.trim().split(RegExp(r'\s+')).length;

void main() {
  test('English keeps the budget it was sized for', () {
    expect(newsWordBudget(70, languageCode: 'en'), 70);
    expect(newsWordBudget(100, languageCode: 'en'), 100);
  });

  test('Hindi, Telugu and Odia are given more words for the same story', () {
    expect(newsWordBudget(70, languageCode: 'hi'), 119);
    expect(newsWordBudget(70, languageCode: 'te'), 91);
    expect(newsWordBudget(70, languageCode: 'or'), 91);
  });

  test('A language the app does not know is counted as English', () {
    expect(newsWordBudget(70, languageCode: 'xx'), 70);
  });

  test('The longest Hindi summary from the API is shown whole, not cut', () {
    expect(_words(hindiSummary), greaterThan(70));
    final shown = articleDisplaySummary(
      _article(hindiTitle, hindiSummary),
      maxWords: newsWordBudget(70, languageCode: 'hi'),
    );
    expect(shown, hindiSummary);
    expect(shown, isNot(endsWith('…')));
  });

  test('Counted as English, that same Hindi summary was cut', () {
    final shown = articleDisplaySummary(
      _article(hindiTitle, hindiSummary),
      maxWords: 70,
    );
    expect(shown, endsWith('…'));
  });

  test('An outlier far past the budget is still held to it', () {
    final long = List.filled(400, 'शब्द').join(' ');
    final shown = articleDisplaySummary(
      _article(hindiTitle, long),
      maxWords: newsWordBudget(70, languageCode: 'hi'),
    );
    expect(_words(shown), 119);
    expect(shown, endsWith('…'));
  });
}

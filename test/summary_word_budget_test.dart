import 'package:flutter_test/flutter_test.dart';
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

/// The feed used to hold the summary to a word budget counted in English words
/// and scaled per language. Ingestion settles the length now, so the app shows
/// whatever it is sent: these say so for the cases the budget used to cut.
void main() {
  test('The longest Hindi summary from the API is shown whole', () {
    expect(_words(hindiSummary), greaterThan(70));
    final shown = articleDisplaySummary(_article(hindiTitle, hindiSummary));
    expect(shown, hindiSummary);
    expect(shown, isNot(endsWith('…')));
  });

  test('A summary far longer than any budget is still shown whole', () {
    final long = List.filled(400, 'शब्द').join(' ');
    final shown = articleDisplaySummary(_article(hindiTitle, long));
    expect(_words(shown), 400);
    expect(shown, isNot(endsWith('…')));
  });

  test('A summary that merely repeats the headline is shown as nothing', () {
    expect(articleDisplaySummary(_article('Same text', 'same TEXT')), '');
  });
}

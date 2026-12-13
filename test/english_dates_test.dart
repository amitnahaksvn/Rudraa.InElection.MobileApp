// Dates are written in English in every language of the app: "24 Oct 2026",
// "Saturday", never the month and weekday names of Hindi, Telugu or Odia.
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:in_election/features/news/domain/entities/news_article.dart';
import 'package:in_election/features/summary/domain/news_summary.dart';
import 'package:in_election/features/summary/presentation/widgets/summary_parts.dart';

final _indic = RegExp('[ऀ-ॿఀ-౿଀-୿]');

void main() {
  setUpAll(() async => initializeDateFormatting());

  for (final code in ['en', 'hi', 'te', 'or']) {
    group('with the app set to $code', () {
      setUp(() => Intl.defaultLocale = code);
      tearDown(() => Intl.defaultLocale = null);

      test('an event date is English', () {
        expect(eventDate(DateTime(2026, 10, 24)), '24 Oct 2026');
      });

      test('a day\'s range names the weekday and month in English', () {
        final period = SummaryPeriod(
          kind: SummaryKind.day,
          start: DateTime(2026, 10, 24),
          end: DateTime(2026, 10, 24),
          isComplete: true,
          overview: '',
          stats: const SummaryStats(),
          categoryBreakdown: const [],
          events: const [],
        );
        expect(periodRange(period), 'SATURDAY, 24 OCT 2026');
      });

      test('a week\'s range is English', () {
        final range = dayRange(
          DateTime(2026, 10, 12),
          DateTime(2026, 10, 18),
          withYear: true,
        );
        expect(range, '12 – 18 Oct 2026');
        expect(range, isNot(contains(_indic)));
      });

      test('the age of an old story is a date in English', () {
        final old = DateTime.now().subtract(const Duration(days: 40));
        final shown = newsTimeAgo(old);
        expect(shown, DateFormat('d MMM', 'en_US').format(old.toLocal()));
        expect(shown, isNot(contains(_indic)));
      });
    });
  }
}

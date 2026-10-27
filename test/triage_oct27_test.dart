// Fixes from the 27 Oct triage: the timeline opens at the reader's place,
// follow taps queue their calls, "Why it matters" points end as sentences,
// and an alert already opened does not open again.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:in_election/core/network/api_client.dart';
import 'package:in_election/core/storage/notification_storage.dart';
import 'package:in_election/core/theme/app_theme.dart';
import 'package:in_election/features/news/data/repositories/news_repository.dart';
import 'package:in_election/features/news/data/story_follows.dart';
import 'package:in_election/features/news/domain/entities/news_article.dart';
import 'package:in_election/features/news/presentation/widgets/story_timeline_sheet.dart';
import 'package:in_election/features/summary/domain/news_summary.dart';

NewsArticle _event(int i, {String impact = 'High'}) => NewsArticle(
  id: 'e$i',
  title: 'Development number $i in the story',
  summary: 'What happened at step $i.',
  source: 'Mint',
  url: 'https://example.com/$i',
  category: 'News',
  incidentId: 'incident',
  incidentName: 'A long-running story',
  impact: ArticleImpact.parse(impact),
);

/// A story of [count] developments, served [pageSize] at a time.
class _Timeline extends NewsRepository {
  final int count;
  final int pageSize;
  int pages = 0;
  _Timeline(this.count, {this.pageSize = 30})
    : super(client: const ApiClient());

  @override
  Future<StoryTimeline> getTimeline(String incidentId, {String? before}) async {
    pages++;
    final start = before == null ? 0 : int.parse(before);
    final end = (start + pageSize).clamp(0, count);
    return StoryTimeline(
      description: '',
      items: [for (var i = start; i < end; i++) _event(i)],
      nextCursor: end < count ? '$end' : null,
    );
  }
}

class _Api extends ApiClient {
  int posts = 0;
  int deletes = 0;
  _Api() : super(baseUrl: 'http://test');

  @override
  Future<dynamic> post(String path, Map<String, dynamic> body) async {
    posts++;
    return null;
  }

  @override
  Future<dynamic> delete(String path) async {
    deletes++;
    return null;
  }

  @override
  Future<dynamic> get(String path) async => <dynamic>[];
}

Future<void> _openTimeline(
  WidgetTester tester,
  NewsArticle from,
  NewsRepository repository,
) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.dark(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: true),
        child: child!,
      ),
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () =>
                showStoryTimeline(context, from, repository: repository),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  group('the timeline opens at the reader’s place', () {
    testWidgets('a development in the middle of a long story is in view', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await _openTimeline(tester, _event(14), _Timeline(25));

      final here = find.text('You’re here');
      expect(here, findsOneWidget);
      final y = tester.getCenter(here).dy;
      expect(y, greaterThan(0));
      expect(y, lessThan(844));
      // Not still at the top, where the latest development is.
      expect(
        find.text('Development number 0 in the story').hitTestable(),
        findsNothing,
      );
    });

    testWidgets('an older development pages back further to find it', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final timeline = _Timeline(40, pageSize: 15);
      await _openTimeline(tester, _event(33), timeline);

      expect(timeline.pages, 3);
      final y = tester.getCenter(find.text('You’re here')).dy;
      expect(y, inInclusiveRange(0, 844));
    });

    testWidgets('the latest development stays at the top', (tester) async {
      await _openTimeline(tester, _event(0), _Timeline(25));
      expect(
        find.text('Development number 0 in the story').hitTestable(),
        findsOneWidget,
      );
    });
  });

  group('follow taps', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      StoryFollows.debugReset();
      await StoryFollows.init();
    });

    test('a quick follow, unfollow, follow ends followed', () async {
      final api = _Api();
      StoryFollows.client = api;
      final story = _event(1);
      final first = StoryFollows.follow(story);
      final second = StoryFollows.unfollow('incident');
      final third = StoryFollows.follow(story);
      // The bell changes at once, before any call has finished.
      expect(StoryFollows.isFollowing('incident'), isTrue);
      await Future.wait([first, second, third]);
      expect(StoryFollows.isFollowing('incident'), isTrue);
    });
  });

  group('“Why it matters” ends as a sentence', () {
    test('a bare point gets a full stop', () {
      expect(
        asSentence('Raises stakes for the bypoll'),
        'Raises stakes for the bypoll.',
      );
    });

    test('a point that already ends is left alone', () {
      for (final done in [
        'Raises stakes.',
        'Will it pass?',
        'A win!',
        'He said "we will."',
        'केवल मुख्य ख़बरें।',
      ]) {
        expect(asSentence(done), done);
      }
    });

    test('Hindi and Odia take the danda; Telugu a full stop', () {
      expect(asSentence('चुनाव पर असर'), 'चुनाव पर असर।');
      expect(asSentence('ନିର୍ବାଚନ ଉପରେ ପ୍ରଭାବ'), 'ନିର୍ବାଚନ ଉପରେ ପ୍ରଭାବ।');
      expect(asSentence('ఎన్నికపై ప్రభావం'), 'ఎన్నికపై ప్రభావం.');
    });

    test('the feed and the summaries both apply it', () {
      final article = NewsArticle.fromJson({
        'id': 'a',
        'title': 'T',
        'whyItMatters': ['First point', 'Second point.'],
      });
      expect(article.whyItMatters, ['First point.', 'Second point.']);
      final event = SummaryEvent.fromJson({
        'whyItMatters': ['A point'],
      });
      expect(event.whyItMatters, ['A point.']);
    });
  });

  test('an alert opens once, however often it is handed back', () async {
    SharedPreferences.setMockInitialValues({});
    expect(await NotificationStorage.markOpened('m1'), isTrue);
    expect(await NotificationStorage.markOpened('m1'), isFalse);
    expect(await NotificationStorage.markOpened('m2'), isTrue);
  });
}

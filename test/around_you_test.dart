import 'package:in_election/core/network/api_client.dart';
import 'package:in_election/features/news/data/around_you.dart';
import 'package:in_election/features/news/data/repositories/news_repository.dart';
import 'package:in_election/features/news/domain/entities/feed_tab.dart';
import 'package:in_election/features/news/domain/entities/news_article.dart';
import 'package:in_election/features/news/presentation/widgets/around_you_widgets.dart';
import 'package:in_election/features/vitals/data/vitals_location.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Paths extends ApiClient {
  final paths = <String>[];

  @override
  Future<dynamic> getPublic(String path, {Duration? cacheFor}) async {
    paths.add(path);
    return {'items': <dynamic>[], 'nextCursor': null};
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  VitalsPlace at = const VitalsPlace(PlaceStatus.denied);
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    at = const VitalsPlace(PlaceStatus.denied);
    AroundYou.locate = ({required ask}) async => at;
    await AroundYou.init();
  });

  Future<List<String>> read() async {
    final client = _Paths();
    await NewsRepository(client: client).getFeed(tab: FeedTab.aroundYou);
    return client.paths;
  }

  test('with no state nothing is asked of the server', () async {
    expect(await read(), isEmpty);
  });

  test('the phone\'s state is read, and follows the reader', () async {
    at = const VitalsPlace(PlaceStatus.found, state: 'Tamil Nadu');
    expect(await read(), ['/api/NewsFeed?limit=25&tab=state&state=Tamil+Nadu']);
    at = const VitalsPlace(PlaceStatus.found, state: 'Goa');
    expect(await read(), ['/api/NewsFeed?limit=25&tab=state&state=Goa']);
  });

  test('a picked state stands, and is kept', () async {
    at = const VitalsPlace(PlaceStatus.found, state: 'Goa');
    await AroundYou.choose('Kerala');
    await AroundYou.init();
    expect(await read(), ['/api/NewsFeed?limit=25&tab=state&state=Kerala']);
    expect(await AroundYou.useLocation(), isTrue);
    expect(AroundYou.state.value, 'Goa');
  });

  test('with no location, a picked state is not lost', () async {
    await AroundYou.choose('Kerala');
    expect(await AroundYou.useLocation(), isFalse);
    expect(AroundYou.state.value, 'Kerala');
  });

  Future<void> showAsk(
    WidgetTester tester, {
    Size size = const Size(390, 760),
    Brightness brightness = Brightness.light,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await AroundYou.current();
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(brightness: brightness),
        home: const Scaffold(body: AroundYouAsk(topInset: 110)),
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final brightness in Brightness.values) {
    testWidgets(
      'the ask is laid out as Vitals\' is and fits one screen, ${brightness.name}',
      (tester) async {
        await showAsk(tester, brightness: brightness);
        expect(find.text('Make Around You Yours'), findsOneWidget);
        expect(find.text('Share My Location'), findsOneWidget);
        expect(find.text('Choose your state'), findsOneWidget);
        expect(find.text('Here’s what you’ll get'), findsOneWidget);
        expect(find.text('More Stories'), findsOneWidget);
        expect(
          tester.getBottomLeft(find.text('Your privacy is safe')).dy,
          lessThan(760),
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('a state can be picked without sharing the location', (
    tester,
  ) async {
    await showAsk(tester);
    await tester.tap(find.text('Choose your state'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Andhra Pradesh'));
    await tester.pumpAndSettle();
    expect(AroundYou.state.value, 'Andhra Pradesh');
  });

  testWidgets(
    'a blocked location sends the reader to Settings, and is read on the way back',
    (tester) async {
      at = const VitalsPlace(PlaceStatus.deniedForever);
      await showAsk(tester);
      expect(find.text('Open settings'), findsOneWidget);
      expect(
        find.text('Location is blocked for this app. Allow it in Settings.'),
        findsOneWidget,
      );

      at = const VitalsPlace(PlaceStatus.found, state: 'Goa');
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(AroundYou.state.value, 'Goa');
    },
  );

  testWidgets('a place in no state says to choose one', (tester) async {
    at = const VitalsPlace(PlaceStatus.found, state: 'Bagmati');
    await showAsk(tester);
    expect(
      find.text('Location is unavailable. Choose your state instead.'),
      findsOneWidget,
    );
  });

  testWidgets('the state list can be searched', (tester) async {
    await showAsk(tester);
    await tester.tap(find.text('Choose your state'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), ' pradesh ');
    await tester.pumpAndSettle();
    expect(find.text('Andhra Pradesh'), findsOneWidget);
    expect(find.text('Madhya Pradesh'), findsOneWidget);
    expect(find.text('Assam'), findsNothing);
    // Searching is about the states: the location row steps aside.
    expect(find.text('Use my location'), findsNothing);

    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pumpAndSettle();
    expect(find.text('No state found'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Use my location'), findsOneWidget);
    expect(find.text('Assam'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'karna');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(AroundYou.state.value, 'Karnataka');
  });

  testWidgets(
    'a refused location goes straight on to the list, with no bar over the page',
    (tester) async {
      await showAsk(tester);
      await tester.tap(find.text('Share My Location'));
      await tester.pumpAndSettle();

      expect(find.byType(TextField), findsOneWidget);
      expect(
        find.text('Location is unavailable. Choose your state instead.'),
        findsOneWidget,
      );
      expect(find.byType(SnackBar), findsNothing);

      // Trying again from the list keeps it open.
      await tester.tap(find.text('Use my location'));
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);

      await tester.tap(find.text('Assam'));
      await tester.pumpAndSettle();
      expect(AroundYou.state.value, 'Assam');
      expect(find.byType(TextField), findsNothing);
    },
  );

  testWidgets('a location given from the list closes it', (tester) async {
    await showAsk(tester);
    await tester.tap(find.text('Choose your state'));
    await tester.pumpAndSettle();

    at = const VitalsPlace(PlaceStatus.found, state: 'Goa');
    await tester.tap(find.text('Use my location'));
    await tester.pumpAndSettle();
    expect(AroundYou.state.value, 'Goa');
    expect(find.byType(TextField), findsNothing);
  });

  group('where a story is', () {
    test('a district is shown with the state\'s short form', () {
      expect(AroundYou.placeLabel('Karnataka', 'Bengaluru'), 'Bengaluru, KA');
      expect(AroundYou.placeLabel('Tamil Nadu', ' Theni '), 'Theni, TN');
    });

    test('with no district only the state is shown', () {
      expect(AroundYou.placeLabel('Karnataka', null), 'Karnataka');
      expect(AroundYou.placeLabel('Karnataka', '  '), 'Karnataka');
    });

    test('a state we have no short form for is shown whole', () {
      expect(AroundYou.placeLabel('Atlantis', 'Pune'), 'Atlantis');
    });

    test('every state in the list has its own short form', () {
      final shorts = {
        for (final state in AroundYou.states)
          AroundYou.placeLabel(state, 'X')!.split(', ').last,
      };
      expect(shorts.length, AroundYou.states.length);
      expect(shorts.every((s) => s.length == 2), isTrue);
    });

    test('there is nothing to say with no state', () {
      expect(AroundYou.placeLabel(null, 'Pune'), isNull);
    });

    test('a story reads its state and district from the feed', () {
      final json = {
        'id': 'a',
        'title': 't',
        'summary': 's',
        'source': 'src',
        'url': 'u',
        'state': 'Karnataka',
        'district': 'Bengaluru',
      };
      final article = NewsArticle.fromJson(json);
      expect(article.state, 'Karnataka');
      expect(article.district, 'Bengaluru');
      final bare = NewsArticle.fromJson({
        ...json,
        'state': null,
        'district': ' ',
      });
      expect(bare.state, isNull);
      expect(bare.district, isNull);
    });

    testWidgets('the label on a photograph is the story\'s own', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: AroundYouChip(state: 'Karnataka', district: 'Bengaluru'),
          ),
        ),
      );
      expect(find.text('Bengaluru, KA'), findsOneWidget);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: AroundYouChip(state: 'Goa')),
        ),
      );
      expect(find.text('Goa'), findsOneWidget);

      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: AroundYouChip())),
      );
      expect(find.byKey(AroundYouChip.chipKey), findsNothing);
    });
  });
}

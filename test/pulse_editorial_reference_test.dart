import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_election/core/theme/app_theme.dart';
import 'package:in_election/features/pulse/data/pulse_event.dart';
import 'package:in_election/features/pulse/data/pulse_story.dart';
import 'package:in_election/features/pulse/presentation/pulse_story_reader.dart';

// Controlled, development-only reference cards. No fixture data is routed
// through production APIs or shown to users. The bundled parliamentary
// photographs make visual comparisons repeatable even without the network.
const _capture = bool.fromEnvironment('PULSE_REFERENCE_GOLDENS');
const _parliament = 'assets/pulse/parliament.jpg';
const _budget = 'assets/pulse/budget.jpg';
const _election = 'assets/pulse/election.jpg';

final _reference = PulseStory.fromJson({
  'incidentId': 'reference',
  'title': 'Parliament explained',
  'cards': [
    {
      'template': 'editorial',
      'title': 'Inside India’s Parliament.',
      'imageUrl': _parliament,
      'paragraphs': [
        'Parliament debates proposed laws and holds the government to account.',
        'Understanding its work helps citizens follow public decisions.',
      ],
    },
    {
      'template': 'numbers',
      'title': 'One Parliament. Two Houses.',
      'stat': {'value': '2', 'label': 'Houses'},
      'images': [
        {'url': _parliament, 'caption': 'Parliament'},
        {'url': _election, 'caption': 'Representative elections'},
      ],
      'items': [
        {'title': 'Parliament', 'text': 'The Houses consider legislation.', 'imageUrl': _parliament},
        {'title': 'Representative elections', 'text': 'Citizens choose representatives.', 'imageUrl': _election},
      ],
    },
    {
      'template': 'impact',
      'title': 'Why these debates matter',
      'images': [
        {'url': _parliament},
        {'url': _budget},
      ],
      'items': [
        {'title': 'Public spending', 'text': 'Parliament scrutinises government spending.'},
        {'title': 'Laws', 'text': 'Debates consider changes to laws and their effects.'},
        {'title': 'Accountability', 'text': 'Representatives question the government.'},
      ],
    },
    {
      'template': 'timeline',
      'title': 'How a bill becomes law',
      'items': [
        {'icon': 'done', 'title': 'Introduction', 'text': 'A proposed law is introduced.', 'imageUrl': _parliament},
        {'icon': 'done', 'title': 'Consideration', 'text': 'The Houses debate and consider the proposal.', 'imageUrl': _budget},
        {'icon': 'done', 'title': 'Assent', 'text': 'A bill passed as required is presented for assent.', 'imageUrl': _parliament},
      ],
      'action': 'explore',
    },
  ],
});

void main() {
  testWidgets('Four editorial reference screens fit and render in both themes', (tester) async {
    final oldFontFetching = GoogleFonts.config.allowRuntimeFetching;
    GoogleFonts.config.allowRuntimeFetching = false;
    final oldStory = PulseStory.load;
    final oldNews = PulseEvent.news;
    PulseStory.load = (_) async => _reference;
    PulseEvent.news = (_) async => [];
    addTearDown(() {
      GoogleFonts.config.allowRuntimeFetching = oldFontFetching;
      PulseStory.load = oldStory;
      PulseEvent.news = oldNews;
      tester.view.reset();
    });
    tester.view.physicalSize = const Size(402, 874);
    tester.view.devicePixelRatio = 1;
    final names = ['editorial', 'numbers', 'impact', 'timeline'];
    await tester.runAsync(() async {
      final icons = FontLoader('MaterialIcons')
        ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
      await icons.load();
    });

    for (final dark in [true, false]) {
      await tester.pumpWidget(MaterialApp(
        key: ValueKey(dark),
        theme: dark ? AppTheme.dark() : AppTheme.light(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            padding: const EdgeInsets.only(top: 54, bottom: 34),
            viewPadding: const EdgeInsets.only(top: 54, bottom: 34),
          ),
          child: child!,
        ),
        home: RepaintBoundary(
          key: const ValueKey('reference-screen'),
          child: PulseStoryReader(
            event: const PulseEvent(
              incidentId: 'reference',
              name: 'Parliament explained',
              status: 'Upcoming',
              type: 'ParliamentSession',
              hasStory: true,
              imageUrl: _parliament,
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        final context = tester.element(find.byType(PulseStoryReader));
        for (final path in [_parliament, _budget, _election]) {
          await precacheImage(AssetImage(path), context, onError: (error, stack) {
            throw StateError('Reference photograph failed to decode: $path ($error)');
          });
        }
        await GoogleFonts.pendingFonts();
      });
      await tester.pumpAndSettle();
      for (var i = 0; i < names.length; i++) {
        await tester.tap(find.bySemanticsLabel('Slide ${i + 2} of 5'));
        await tester.pumpAndSettle();
        await tester.runAsync(() async { await GoogleFonts.pendingFonts(); });
        await tester.pumpAndSettle();
        expect(find.text(_reference.cards[i].title!), findsOneWidget);
        expect(tester.takeException(), isNull);
        if (i == 1) {
          expect(find.text('The Houses consider legislation.'), findsOneWidget);
          expect(find.text('Citizens choose representatives.'), findsOneWidget);
          expect(tester.getTopLeft(find.text('Parliament')).dx,
              lessThan(tester.getTopLeft(find.text('Representative elections')).dx));
        }
        if (_capture) {
          await expectLater(
            find.byKey(const ValueKey('reference-screen')),
            matchesGoldenFile('goldens/pulse_${dark ? 'dark' : 'light'}_${names[i]}.png'),
          );
        }
      }
    }
  });
}

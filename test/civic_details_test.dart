import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_election/core/localization/app_localizations.dart';
import 'package:in_election/core/network/api_client.dart';
import 'package:in_election/features/manifesto/data/manifesto_repository.dart';
import 'package:in_election/features/manifesto/domain/entities/manifesto.dart';
import 'package:in_election/features/manifesto/presentation/pages/manifesto_detail_page.dart';
import 'package:in_election/features/explore/presentation/pages/explore_page.dart';

const manifesto = Manifesto(
  id: 1,
  partyCode: 'TEST',
  partyName: 'Example party',
  level: ManifestoLevel.national,
  electionYear: 2026,
  title: 'Example manifesto',
);

class FailingQuestionRepository extends ManifestoRepository {
  FailingQuestionRepository() : super(const ApiClient());
  int attempts = 0;
  @override
  Future<int> submitQuestion(
    int manifestoId,
    String question, {
    String? askedBy,
  }) async {
    attempts++;
    if (attempts == 1) throw Exception('offline');
    return 42;
  }
}

Widget app(Widget child, {double scale = 1}) => MaterialApp(
  localizationsDelegates: const [
    AppLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  supportedLocales: AppLocalizations.supportedLocales,
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
    child: child!,
  ),
  home: child,
);

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);
  testWidgets(
    'failed questions are not displayed as saved and can be retried',
    (tester) async {
      final repo = FailingQuestionRepository();
      await tester.pumpWidget(
        app(ManifestoDetailPage(manifesto: manifesto, repository: repo)),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Ask the party'));
      await tester.tap(find.text('Ask the party'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField),
        'When will this be delivered?',
      );
      await tester.tap(find.text('Submit question'));
      await tester.pumpAndSettle();
      expect(find.text('When will this be delivered?'), findsNothing);
      expect(
        find.text('Question was not saved. Please try again.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(repo.attempts, 2);
      expect(find.text('When will this be delivered?'), findsOneWidget);
      expect(find.text('Questions (1)'), findsOneWidget);
    },
  );

  for (final scale in [1.0, 1.3]) {
    testWidgets(
      'civic hub and manifesto fit a narrow phone at text scale $scale',
      (tester) async {
        tester.view.physicalSize = const Size(320, 568);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(app(const ExplorePage(), scale: scale));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(
          app(const ManifestoDetailPage(manifesto: manifesto), scale: scale),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_election/core/navigation/app_shell.dart';
import 'package:in_election/core/notifications/push_notifications.dart';
import 'package:in_election/core/theme/app_theme.dart';
import 'package:in_election/features/news/presentation/deep_link_listener.dart';
import 'package:in_election/features/summary/data/news_summary_repository.dart';
import 'package:in_election/features/summary/domain/news_summary.dart';
import 'package:in_election/features/summary/presentation/pages/news_summary_page.dart';

import 'first_release_test.dart' show mockAppLinks;

/// One period of whichever kind is asked for, so the summary already on
/// screen has something to show.
class _OnePeriod extends NewsSummaryRepository {
  @override
  Future<SummaryPage> getPage(
    SummaryKind kind, {
    String? before,
    int? limit,
  }) async => SummaryPage.fromJson({
    'items': [
      {
        'kind': kind.name,
        'start': '2026-10-05',
        'end': kind == SummaryKind.week ? '2026-10-11' : '2026-10-05',
        'overview': 'The period in brief.',
        'stats': {
          'keyEvents': 0,
          'leaders': 0,
          'developing': 0,
          'storiesAnalysed': 0,
        },
        'categoryBreakdown': const <Object>[],
        'events': const <Object>[],
      },
    ],
  });
}

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  for (final (open, tapped) in [
    (SummaryKind.week, SummaryKind.day),
    (SummaryKind.day, SummaryKind.week),
    (SummaryKind.day, SummaryKind.day),
  ]) {
    testWidgets(
      'a ${tapped.name} summary alert tapped while the ${open.name} summary is '
      'open replaces it with a fresh ${tapped.name} summary',
      (tester) async {
        mockAppLinks(tester);
        final navigatorKey = GlobalKey<NavigatorState>();
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.dark(),
            navigatorKey: navigatorKey,
            home: DeepLinkListener(
              navigatorKey: navigatorKey,
              child: const Scaffold(body: Text('Home')),
            ),
          ),
        );
        // The reader already has the summary open, as its tab.
        navigatorKey.currentState!.push(
          PageRouteBuilder<void>(
            settings: RouteSettings(
              name: AppTabObserver.routeName(NewsSummaryPage.tab),
            ),
            pageBuilder: (_, _, _) =>
                NewsSummaryPage(initialKind: open, repository: _OnePeriod()),
          ),
        );
        await tester.pumpAndSettle();
        final before = tester.state(find.byType(NewsSummaryPage));

        PushNotifications.debugTap(Uri.parse('civix://summary/${tapped.name}'));
        // One frame delivers the tap, the next builds the page it opens.
        await tester.pump();
        await tester.pump();

        final pages = tester.widgetList<NewsSummaryPage>(
          find.byType(NewsSummaryPage),
        );
        expect(pages, hasLength(1));
        expect(pages.single.initialKind, tapped);
        expect(tester.state(find.byType(NewsSummaryPage)), isNot(before));

        // Still directly over Home: one back press returns there.
        navigatorKey.currentState!.pop();
        await tester.pumpAndSettle();
        expect(find.byType(NewsSummaryPage), findsNothing);
        expect(find.text('Home'), findsOneWidget);
      },
    );
  }
}

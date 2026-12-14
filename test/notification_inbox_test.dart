import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_election/core/theme/app_colors.dart';
import 'package:in_election/features/notifications/data/notification_inbox.dart';
import 'package:in_election/features/notifications/presentation/notification_inbox_page.dart';
import 'package:in_election/features/reels/presentation/widgets/reel_top_bar.dart';
import 'package:shared_preferences/shared_preferences.dart';

InboxItem _item(
  int id,
  InboxKind kind,
  String title, {
  DateTime? at,
  String? story,
  String? period,
  String? key,
}) => InboxItem.fromJson({
  'id': id,
  'kind': kind.name,
  'sentAt': (at ?? DateTime.now()).toUtc().toIso8601String(),
  'title': title,
  'link': kind == InboxKind.summary
      ? 'civix://summary/${period ?? 'day'}'
      : 'civix://article/6b08394ffb542287b376be28',
  'storyName': ?story,
  'summaryPeriod': ?period,
  'summaryKey': ?key,
});

void main() {
  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({'notification_inbox_seen_id': 2});
  });

  testWidgets(
    'Sent alerts are listed by day; a tap opens what the alert opened',
    (tester) async {
      final opened = <Uri>[];
      final yesterday = DateTime.now().subtract(const Duration(days: 1));
      await tester.pumpWidget(
        MaterialApp(
          home: NotificationInboxPage(
            load: ({String? before}) async => InboxPage([
              _item(3, InboxKind.top, 'A new top story'),
              _item(
                2,
                InboxKind.story,
                'A development',
                story: 'The long story',
                at: yesterday,
              ),
              _item(
                1,
                InboxKind.summary,
                'Daily summary · Wed 25 Nov',
                period: 'day',
                key: '2026-11-25',
                at: yesterday,
              ),
            ], null),
            open: opened.add,
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(find.text('Today'), findsOneWidget);
      expect(find.text('Yesterday'), findsOneWidget);
      expect(find.text('A new top story'), findsOneWidget);
      expect(find.text('Story update · The long story'), findsOneWidget);
      expect(
        find.text('Wed 25 Nov'),
        findsOneWidget,
        reason: 'a summary is titled by its date',
      );
      expect(
        find.byKey(const ValueKey('inbox-unseen-dot')),
        findsOneWidget,
        reason: 'only the alert newer than the last one seen',
      );

      await tester.tap(find.text('A new top story'));
      expect(
        opened.single.toString(),
        'civix://article/6b08394ffb542287b376be28',
      );
      final prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getInt('notification_inbox_seen_id'),
        3,
        reason: 'opening the inbox marks it read',
      );
    },
  );

  testWidgets('A filter narrows the list to one kind of alert', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: NotificationInboxPage(
          load: ({String? before}) async => InboxPage([
            _item(2, InboxKind.top, 'A new top story'),
            _item(1, InboxKind.story, 'A development'),
          ], null),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(find.text('Summaries'), findsNothing, reason: 'none was sent');

    await tester.ensureVisible(find.text('Following'));
    await tester.pump();
    await tester.tap(find.text('Following'));
    await tester.pump();
    expect(find.text('A development'), findsOneWidget);
    expect(find.text('A new top story'), findsNothing);

    await tester.ensureVisible(find.text('All'));
    await tester.pump();
    await tester.tap(find.text('All'));
    await tester.pump();
    expect(find.text('A new top story'), findsOneWidget);
  });

  testWidgets('A subject chip tops the list up with older alerts', (
    tester,
  ) async {
    final asked = <String?>[];
    await tester.pumpWidget(
      MaterialApp(
        home: NotificationInboxPage(
          load: ({String? before}) async {
            asked.add(before);
            return before == null
                ? InboxPage([
                    _item(2, InboxKind.top, 'Microsoft outage hits users'),
                  ], 'older')
                : InboxPage([
                    _item(1, InboxKind.top, 'Goa election alliance agreed'),
                  ], null);
          },
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(asked, [null]);

    await tester.tap(find.byKey(const ValueKey('inbox-filter-Elections')));
    await tester.pump();
    await tester.pump();
    expect(asked, [null, 'older']);
    expect(find.text('Goa election alliance agreed'), findsOneWidget);
    expect(find.text('Microsoft outage hits users'), findsNothing);
  });

  testWidgets('Scrolling to the end brings older alerts', (tester) async {
    final asked = <String?>[];
    await tester.pumpWidget(
      MaterialApp(
        home: NotificationInboxPage(
          load: ({String? before}) async {
            asked.add(before);
            return before == null
                ? InboxPage([
                    for (var i = 30; i > 0; i--)
                      _item(i + 1, InboxKind.top, 'Alert $i'),
                  ], 'older')
                : InboxPage([
                    _item(1, InboxKind.top, 'The oldest alert'),
                  ], null);
          },
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(asked, [null]);

    await tester.scrollUntilVisible(
      find.text('The oldest alert'),
      400,
      scrollable: find.byType(Scrollable).last,
    );
    expect(asked, [null, 'older']);
  });

  testWidgets('An empty inbox says so', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: NotificationInboxPage(
          load: ({String? before}) async => const InboxPage([], null),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(find.text('No notifications in the last 30 days.'), findsOneWidget);
  });

  testWidgets('The bell carries a dot only while there is something unread', (
    tester,
  ) async {
    Widget bar(bool unread) => MaterialApp(
      home: Scaffold(
        body: ReelTopBar(
          isDark: false,
          colors: AppColorScheme.light,
          overPhoto: false,
          onInboxTap: () {},
          inboxUnread: unread,
        ),
      ),
    );
    await tester.pumpWidget(bar(false));
    Badge badge() => tester.widget<Badge>(
      find.descendant(
        of: find.byKey(ReelTopBar.inboxKey),
        matching: find.byType(Badge),
      ),
    );
    expect(badge().isLabelVisible, isFalse);
    await tester.pumpWidget(bar(true));
    expect(badge().isLabelVisible, isTrue);
  });
}

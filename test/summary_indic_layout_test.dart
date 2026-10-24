// The daily summary's cover in Hindi, Telugu and Odia, on every phone and
// tablet screen, in the fonts those scripts really use on Android: the
// overview must lay out without overflowing its card, and where the category
// counts leave it too little room to be read, they give way.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_election/core/theme/app_theme.dart';
import 'package:in_election/features/summary/data/news_summary_repository.dart';
import 'package:in_election/features/summary/domain/news_summary.dart';
import 'package:in_election/features/summary/presentation/pages/news_summary_page.dart';
import 'package:in_election/features/summary/presentation/pages/summary_event_page.dart';

import 'package:in_election/core/localization/app_localizations.dart';
import 'package:in_election/features/summary/presentation/widgets/summary_parts.dart'
    show eventDate;
import 'support/indic.dart';
import 'support/screens.dart';

class _Summaries extends NewsSummaryRepository {
  _Summaries(this.code);
  final String code;
  @override
  Future<SummaryPage> getPage(
    SummaryKind kind, {
    String? before,
    int? limit,
  }) async => SummaryPage.fromJson(
    jsonDecode(File('test/fixtures/day_$code.json').readAsStringSync())
        as Map<String, dynamic>,
  );
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  for (final MapEntry(key: code, value: language) in indicLanguages.entries) {
    group(language, () {
      for (final (platform, screens) in [
        ('iPhone', iPhones),
        ('Android', androids),
      ]) {
        for (final MapEntry(key: device, value: screen) in screens.entries) {
          testWidgets('every event page, on $platform $device', (tester) async {
            tester.view.physicalSize = screen.size;
            tester.view.devicePixelRatio = 1;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);
            await tester.runAsync(() async {
              await useLanguage(code);
              await loadFonts();
            });
            final period = SummaryPage.fromJson(
              jsonDecode(
                    File('test/fixtures/day_$code.json').readAsStringSync(),
                  )
                  as Map<String, dynamic>,
            ).items.single;
            for (final event in period.events) {
              await tester.pumpWidget(
                MaterialApp(
                  theme: withIndicFallback(AppTheme.dark()),
                  builder: (context, child) => MediaQuery(
                    data: MediaQuery.of(context).copyWith(
                      padding: EdgeInsets.only(
                        top: screen.top,
                        bottom: screen.bottom,
                      ),
                      viewPadding: EdgeInsets.only(
                        top: screen.top,
                        bottom: screen.bottom,
                      ),
                      disableAnimations: true,
                    ),
                    child: child!,
                  ),
                  home: SummaryEventPage(period: period, event: event),
                ),
              );
              await tester.pumpAndSettle();
              final error = tester.takeException();
              expect(error, isNull, reason: '${event.eventId}: $error');
              // A short screen holds the event on one page: nothing scrolls.
              final body = screen.size.height - screen.top - 52;
              if (body < 620) {
                final vertical = tester
                    .widgetList<Scrollable>(find.byType(Scrollable))
                    .where((s) => s.axisDirection == AxisDirection.down);
                expect(vertical, isEmpty, reason: '${event.eventId} scrolls');
              }
            }
          });

          testWidgets('every story slide, on $platform $device', (
            tester,
          ) async {
            tester.view.physicalSize = pageOf(screen);
            tester.view.devicePixelRatio = 1;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);
            await tester.runAsync(() async {
              await useLanguage(code);
              await loadFonts();
            });
            await tester.pumpWidget(
              MaterialApp(
                theme: withIndicFallback(AppTheme.dark()),
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    padding: EdgeInsets.only(top: screen.top),
                    viewPadding: EdgeInsets.only(top: screen.top),
                    disableAnimations: true,
                  ),
                  child: child!,
                ),
                home: NewsSummaryPage(repository: _Summaries(code)),
              ),
            );
            await tester.pumpAndSettle();
            // Into the first story from the overview, then through the rest.
            final period = SummaryPage.fromJson(
              jsonDecode(
                    File('test/fixtures/day_$code.json').readAsStringSync(),
                  )
                  as Map<String, dynamic>,
            ).items.single;
            final first = period.overview.split('|').first.trim();
            final line = find.textContaining(
              first.substring(0, first.length ~/ 2),
            );
            if (line.evaluate().isEmpty) {
              // The overview gave way to a short screen's room: nothing to open.
              return;
            }
            await tester.tap(line.first);
            await tester.pumpAndSettle();
            for (var i = 0; i < period.events.length; i++) {
              final error = tester.takeException();
              expect(error, isNull, reason: 'story $i: $error');
              expect(
                find.byType(SingleChildScrollView),
                findsNothing,
                reason: 'story $i scrolls',
              );
              // Everything on screen: each summary whole, and why it matters
              // wherever the event says, however long the story and small
              // the phone.
              final shown = period.events
                  .where((e) => find.text(e.summary).evaluate().isNotEmpty)
                  .toList();
              expect(shown, isNotEmpty, reason: 'step $i shows no story');
              for (final event in shown) {
                expect(
                  tester.widget<Text>(find.text(event.summary).first).maxLines,
                  isNull,
                  reason: 'step $i: ${event.eventId} summary is cut',
                );
              }
              // The date at the far end of its row, whatever the tag beside
              // it: the right edge of the story's panel less its 20pt padding.
              for (final event in shown) {
                final date = find.text(eventDate(event.date).toUpperCase());
                if (date.evaluate().isEmpty) continue;
                expect(
                  tester.getRect(date.first).right,
                  moreOrLessEquals(pageOf(screen).width - 20, epsilon: 1),
                  reason: 'step $i: ${event.eventId} date is not at the edge',
                );
              }
              expect(
                find.text(tr('Why it matters')),
                findsNWidgets(
                  shown.where((e) => e.whyItMatters.isNotEmpty).length,
                ),
                reason: 'step $i hides why it matters',
              );
              await tester.drag(
                find.byType(PageView).first,
                const Offset(0, -400),
              );
              await tester.pumpAndSettle();
            }
          });

          testWidgets('the daily cover, on $platform $device', (tester) async {
            tester.view.physicalSize = pageOf(screen);
            tester.view.devicePixelRatio = 1;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);
            await tester.runAsync(() async {
              await useLanguage(code);
              await loadFonts();
            });
            await tester.pumpWidget(
              MaterialApp(
                theme: withIndicFallback(AppTheme.dark()),
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    padding: EdgeInsets.only(top: screen.top),
                    viewPadding: EdgeInsets.only(top: screen.top),
                    disableAnimations: true,
                  ),
                  child: child!,
                ),
                home: NewsSummaryPage(repository: _Summaries(code)),
              ),
            );
            await tester.pumpAndSettle();
            final error = tester.takeException();
            expect(error, isNull, reason: '$error');
          });
        }
      }
    });
  }

  Future<void> open(WidgetTester tester, String code, Screen screen) async {
    tester.view.physicalSize = pageOf(screen);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.runAsync(() async {
      await useLanguage(code);
      await loadFonts();
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: withIndicFallback(AppTheme.dark()),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            padding: EdgeInsets.only(top: screen.top),
            viewPadding: EdgeInsets.only(top: screen.top),
            disableAnimations: true,
          ),
          child: child!,
        ),
        home: NewsSummaryPage(repository: _Summaries(code)),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder type(String name) =>
      find.byWidgetPredicate((w) => w.runtimeType.toString() == name);

  testWidgets('A phone with room keeps the top stories under the overview', (
    tester,
  ) async {
    await open(tester, 'te', androids['412x915 (Galaxy S Ultra), gestures']!);
    expect(type('_Highlights'), findsOneWidget);
    expect(type('_Stats'), findsOneWidget);
  });

  testWidgets(
    'On the smallest phone the counts give way, the top stories stay',
    (tester) async {
      await open(tester, 'or', androids['360x640, buttons']!);
      expect(type('_Highlights'), findsOneWidget);
      expect(type('_Stats'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}

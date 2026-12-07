// Every story the feed returned in Hindi, Telugu and Odia, on every phone and
// tablet screen, drawn in the fonts those scripts really use on Android: the
// story must lay out without overflowing, and the summary must be shown whole.
//
// Two things give way, and only where the room is not there: the points under
// the summary, on a screen narrower than 400pt (where a Telugu line holds
// barely forty letters), and, on a short screen (under 640pt of page: the
// 360 x 640 to 360 x 740 button-bar phones, an iPhone SE, an iPad's iPhone
// window), where the comment button takes room too, the longest summaries (past 500
// letters), which end in an ellipsis at the smallest size
// rather than run under the points or the menu.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_election/core/theme/app_colors.dart';
import 'package:in_election/core/theme/app_theme.dart';
import 'package:in_election/features/explore/presentation/pages/explore_page.dart';
import 'package:in_election/features/news/domain/entities/news_article.dart';
import 'package:in_election/features/news/presentation/widgets/immersive_article_view.dart';

import 'support/indic.dart';
import 'support/screens.dart';

void main() {
  // Hidden in the app for now; its behaviour and layout are still checked.
  setUpAll(() => ImmersiveArticleView.showCommentButton = true);
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  for (final MapEntry(key: code, value: language) in indicLanguages.entries) {
    group(language, () {
      for (final (platform, screens) in [
        ('iPhone', iPhones),
        ('Android', androids),
      ]) {
        for (final MapEntry(key: device, value: screen) in screens.entries) {
          testWidgets('Explore, on $platform $device', (tester) async {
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
                home: const ExplorePage(),
              ),
            );
            await tester.pumpAndSettle();
            final error = tester.takeException();
            expect(error, isNull, reason: '$error');
          });

          testWidgets('the feed, on $platform $device', (tester) async {
            final size = pageOf(screen);
            tester.view.physicalSize = size;
            tester.view.devicePixelRatio = 1;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);
            await tester.runAsync(() async {
              await useLanguage(code);
              await loadFonts();
            });

            final problems = <String>[];
            for (final story in feedIn(code)) {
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
                  home: Scaffold(
                    body: ImmersiveArticleView(
                      key: ValueKey(story.id),
                      article: story,
                      colors: AppColorScheme.dark,
                      isLiked: false,
                      isSaved: false,
                      onLike: () {},
                      onSave: () {},
                      onNext: () {},
                    ),
                  ),
                ),
              );
              await tester.pumpAndSettle();
              final error = tester.takeException();
              if (error != null) {
                problems.add(
                  '${story.id}: ${error.toString().split('\n').first}',
                );
              }
              final summary = _shown(story);
              if (summary.isNotEmpty) {
                final paragraph = tester.renderObject<RenderParagraph>(
                  find
                      .descendant(
                        of: find.text(summary),
                        matching: find.byType(RichText),
                      )
                      .first,
                );
                // A short screen: under 640pt of page, which the comment button now
                // shares with the summary.
                final smallest = pageOf(screen).height < 640;
                if (paragraph.didExceedMaxLines &&
                    !(smallest && summary.length > 500)) {
                  problems.add(
                    '${story.id}: summary cut (${summary.length} letters)',
                  );
                }
              }
              // The box names the first two points; the rest are not drawn.
              for (final point in story.whyItMatters.take(2)) {
                if (find.text(point).evaluate().isEmpty &&
                    screen.size.width >= 400) {
                  problems.add('${story.id}: a point is hidden');
                  break;
                }
              }

              // The comment button: on screen, over no line of the story, and
              // nothing in the story below its panel or scrolling.
              final bubbleFinder = find.byKey(
                ImmersiveArticleView.commentButtonKey,
              );
              if (bubbleFinder.evaluate().length == 1) {
                final bubble = tester.getRect(bubbleFinder);
                final page = Offset.zero & pageOf(screen);
                if (!page.inflate(0.5).contains(bubble.topLeft) ||
                    !page.inflate(0.5).contains(bubble.bottomRight)) {
                  problems.add('${story.id}: comment button off screen');
                }
                final panel = find.byKey(ImmersiveArticleView.storyPanelKey);
                final panelRect = tester.getRect(panel);
                for (final element
                    in find
                        .descendant(of: panel, matching: find.byType(RichText))
                        .evaluate()) {
                  final paragraph = element.renderObject! as RenderParagraph;
                  if (paragraph.text.style?.fontFamily == 'MaterialIcons') {
                    continue;
                  }
                  final rect = Rect.fromPoints(
                    paragraph.localToGlobal(Offset.zero),
                    paragraph.localToGlobal(
                      Offset(paragraph.size.width, paragraph.size.height),
                    ),
                  );
                  final line = paragraph.text.toPlainText();
                  // The count set inside the button is the button's own.
                  if (RegExp(r'^(\+|[\d.,]+[kKmM]?)$').hasMatch(line)) {
                    continue;
                  }
                  if (rect.overlaps(bubble)) {
                    problems.add(
                      '${story.id}: under the comment button: "$line"',
                    );
                  }
                  if (rect.bottom > panelRect.bottom + 0.5) {
                    problems.add('${story.id}: below the story: "$line"');
                  }
                }
              }
              final scrolls = tester
                  .widgetList<Scrollable>(find.byType(Scrollable))
                  .where((s) => s.axisDirection == AxisDirection.down);
              if (scrolls.isNotEmpty) problems.add('${story.id}: scrolls');
            }
            expect(problems, isEmpty);
          });
        }
      }
    });
  }
}

/// The summary as the feed shows it, which is the text on screen.
String _shown(NewsArticle story) =>
    story.summary.trim() == story.title.trim() ? '' : story.summary.trim();

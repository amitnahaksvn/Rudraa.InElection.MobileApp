// The feed, Explore and the map on every iPhone and every common Android
// screen, as the app lays them out: the screen less the menu (64pt) and the
// bottom inset, under the status bar, and on a screen wider than 600pt the
// tablet column.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_election/core/network/api_client.dart';
import 'package:in_election/core/theme/app_colors.dart';
import 'package:in_election/core/theme/app_theme.dart';
import 'package:in_election/features/explore/data/election_repository.dart';
import 'package:in_election/features/explore/domain/election.dart';
import 'package:in_election/features/explore/presentation/pages/explore_page.dart';
import 'package:in_election/features/map/data/india_geo.dart';
import 'package:in_election/features/map/data/repositories/map_repository.dart';
import 'package:in_election/features/map/domain/entities/state_government.dart';
import 'package:in_election/features/map/presentation/pages/political_map_page.dart';
import 'package:in_election/features/news/domain/entities/news_article.dart';
import 'package:in_election/features/news/presentation/widgets/immersive_article_view.dart';
import 'package:in_election/features/parties/data/repositories/party_repository.dart';
import 'package:in_election/features/parties/domain/entities/party.dart';

import 'support/screens.dart';

// A feed story with points, from the feed; the longest a story runs (seventy
// words, two of the feed's longest points, the chronology link); and one
// without points.
const _ccpaSummary =
    'The Central Consumer Protection Authority has taken regulatory action '
    'against seven online marketplaces for unauthorized listings and sales '
    'facilitation of hazardous explosive substances like ammonium nitrate '
    'and PETN. Authorities delisted nearly four thousand sellers across '
    'platforms including IndiaMART and ExportersIndia, while imposing '
    'financial penalties totaling thirty lakh rupees on Dial4Trade and '
    'ExportersIndia for violating consumer protection and explosives '
    'regulations.';
final _stories = {
  'a story with points': NewsArticle(
    id: 'ccpa',
    title:
        'CCPA Cracks Down on Seven E-Commerce Platforms for Explosive Listings',
    summary: _ccpaSummary,
    source: 'Mint',
    url: 'https://example.com/ccpa',
    imageUrl: 'https://example.com/ccpa.jpg',
    category: 'News',
    tags: const ['ccpa', 'indiamart', 'exportersindia'],
    whyItMatters: const [
      'Authorities delisted nearly four thousand unauthorized.',
      'Major e-commerce platforms faced heavy statutory.',
    ],
  ),
  'the longest story': NewsArticle(
    id: 'longest',
    title:
        'Union Minister Ravneet Singh Bittu Confronts Chitta Ravana Burning '
        'In Punjab',
    summary:
        '$_ccpaSummary Officials said audits of listings on other '
        'marketplaces would follow soon.',
    source: 'TimesOfIndia',
    url: 'https://example.com/longest',
    imageUrl: 'https://example.com/longest.jpg',
    category: 'News',
    tags: const ['punjab', 'ravneetbittu', 'chitta'],
    incidentId: 'incident-2',
    eventCount: 16,
    whyItMatters: const [
      'Authorities delisted nearly four thousand unauthorized.',
      'Highlights corporate accountability in workplace safety',
    ],
  ),
  'a story without points': NewsArticle(
    id: 'dri',
    title: 'DRI Busts Gold Smuggling Syndicate at Mumbai Airport, Arrests Five',
    summary:
        'Officials from the Directorate of Revenue Intelligence at '
        'Chhatrapati Shivaji Maharaj International Airport in Mumbai busted '
        'an international gold smuggling syndicate, arresting five '
        'individuals. Authorities seized 2,317 grams of 24-karat gold valued '
        'at Rs 3.47 crore. The operation uncovered a clandestine network '
        'involving passengers carrying contraband from Dubai, an airport '
        'staff member assisting in security bypass, and handlers waiting '
        'outside.',
    source: 'FreePressJournal',
    url: 'https://example.com/dri',
    imageUrl: 'https://example.com/dri.jpg',
    category: 'News',
    tags: const ['mumbai', 'dri', 'goldsmuggling'],
    incidentId: 'incident-3',
    eventCount: 4,
  ),
};

/// The one screen where seventy words and the points cannot both fit under
/// the photograph at a size worth reading (11pt): the oldest 16:9 Android
/// phones with a row of buttons. The summary still shows whole there; the
/// points give way.
const _seventyWordsWithoutPoints = {'360x640, buttons'};

class _Elections extends ElectionRepository {
  _Elections() : super(const ApiClient());
  static const _results = [
    ElectionPartyResult(partyName: 'Bharatiya Janata Party', seatsWon: 240),
    ElectionPartyResult(partyName: 'Indian National Congress', seatsWon: 99),
    ElectionPartyResult(partyName: 'Samajwadi Party', seatsWon: 37),
    ElectionPartyResult(
      partyName: 'All India Trinamool Congress',
      seatsWon: 29,
    ),
    ElectionPartyResult(partyName: 'Dravida Munnetra Kazhagam', seatsWon: 22),
  ];
  @override
  Future<List<ElectionRecord>> getElections() async => [
    for (final (id, year) in [(1, 2019), (2, 2024)])
      ElectionRecord(
        id: id,
        year: year,
        name: 'General election $year',
        type: 'LokSabha',
        status: 'Completed',
        candidateCount: 20,
        results: _results,
      ),
  ];
}

class _States extends MapRepository {
  _States() : super(const ApiClient());
  @override
  Future<List<int>> getYears({String? house}) async => [2024, 2019];
  @override
  Future<List<StateGovernment>> getStateGovernments({
    int? year,
    String? house,
  }) async => [
    StateGovernment(
      stateCode: 'UP',
      stateName: 'Uttar Pradesh',
      electionYear: year ?? 2024,
      electionName: 'General election',
      rulingPartySeatsWon: 10,
      rulingPartyName: 'Bharatiya Janata Party',
    ),
  ];
}

class _Parties extends PartyRepository {
  _Parties() : super(const ApiClient());
  @override
  Future<List<Party>> getParties() async => const [];
}

Finder _type(String name) =>
    find.byWidgetPredicate((w) => w.runtimeType.toString() == name);

void main() {
  // Hidden in the app for now; its behaviour and layout are still checked.
  setUpAll(() => ImmersiveArticleView.showCommentButton = true);
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  Future<void> show(
    WidgetTester tester,
    Screen screen,
    Widget page, {
    double scale = 1.0,
  }) async {
    final size = pageOf(screen);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    // In the app's own fonts from the first frame: text is measured to fit.
    await tester.runAsync(() async {
      for (final w in [
        FontWeight.w400,
        FontWeight.w500,
        FontWeight.w600,
        FontWeight.w700,
        FontWeight.w800,
      ]) {
        GoogleFonts.publicSans(fontWeight: w);
        GoogleFonts.inter(fontWeight: w);
        if (w != FontWeight.w500 && w != FontWeight.w800) {
          GoogleFonts.lora(fontWeight: w);
        }
      }
      await GoogleFonts.pendingFonts();
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            padding: EdgeInsets.only(top: screen.top),
            viewPadding: EdgeInsets.only(top: screen.top),
            disableAnimations: true,
            textScaler: TextScaler.linear(scale),
          ),
          child: child!,
        ),
        home: page,
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }

  for (final (platform, screens) in [
    ('iPhone', iPhones),
    ('Android', androids),
  ]) {
    group(platform, () {
      for (final MapEntry(key: device, value: screen) in screens.entries) {
        group(device, () {
          for (final MapEntry(key: kind, value: story) in _stories.entries) {
            testWidgets('the feed shows $kind whole', (tester) async {
              await show(
                tester,
                screen,
                Scaffold(
                  body: ImmersiveArticleView(
                    article: story,
                    colors: AppColorScheme.dark,
                    isLiked: false,
                    isSaved: false,
                    onLike: () {},
                    onSave: () {},
                    onNext: () {},
                  ),
                ),
              );
              final longest = story.id == 'longest';
              final paragraph = tester.renderObject<RenderParagraph>(
                find
                    .descendant(
                      of: find.text(story.summary),
                      matching: find.byType(RichText),
                    )
                    .first,
              );
              expect(
                paragraph.didExceedMaxLines,
                isFalse,
                reason: 'summary cut',
              );
              final points =
                  longest && _seventyWordsWithoutPoints.contains(device)
                  ? const <String>[]
                  : story.whyItMatters;
              for (final point in points) {
                expect(find.text(point), findsOneWidget, reason: point);
              }
              // The photograph keeps its share.
              expect(
                tester
                    .getRect(find.byKey(ImmersiveArticleView.storyPanelKey))
                    .top,
                moreOrLessEquals(
                  pageOf(screen).height *
                      ImmersiveArticleView.photoHeightFraction,
                ),
              );

              // The comment button costs no text anything: no line of the story —
              // headline, summary, points, the "Story so far" line — is cut or
              // ends in "…", and none runs under the button.
              final panel = find.byKey(ImmersiveArticleView.storyPanelKey);
              final bubble = tester.getRect(
                find.byKey(ImmersiveArticleView.commentButtonKey),
              );
              final panelRect = tester.getRect(panel);
              for (final element
                  in find
                      .descendant(of: panel, matching: find.byType(RichText))
                      .evaluate()) {
                final paragraph = element.renderObject! as RenderParagraph;
                final text = paragraph.text.toPlainText();
                // Icons are drawn as text too; the button's own is not a line of the story.
                if (paragraph.text.style?.fontFamily == 'MaterialIcons')
                  continue;
                // The count set inside the button is the button's own.
                if (RegExp(r'^(\+|[\d.,]+[kKmM]?)$').hasMatch(text)) continue;
                // As drawn: a line set smaller to fit is scaled, so take both corners.
                final rect = Rect.fromPoints(
                  paragraph.localToGlobal(Offset.zero),
                  paragraph.localToGlobal(
                    Offset(paragraph.size.width, paragraph.size.height),
                  ),
                );
                expect(
                  paragraph.didExceedMaxLines,
                  isFalse,
                  reason: 'cut or ellipsized: "$text"',
                );
                expect(
                  rect.overlaps(bubble),
                  isFalse,
                  reason: 'under the comment button: "$text"',
                );
                expect(
                  rect.bottom,
                  lessThanOrEqualTo(panelRect.bottom + 0.5),
                  reason: 'below the story: "$text"',
                );
              }
              // Nothing in the story scrolls: all of it is on the page.
              expect(
                tester
                    .widgetList<Scrollable>(find.byType(Scrollable))
                    .where((s) => s.axisDirection == AxisDirection.down),
                isEmpty,
                reason: 'the story scrolls',
              );
            });
          }

          testWidgets('Explore has every destination on screen', (
            tester,
          ) async {
            await show(tester, screen, const ExplorePage());
            final parties = tester.getRect(find.text('Political Parties'));
            final candidates = tester.getRect(find.text('Candidates'));
            expect(parties.top, candidates.top, reason: 'side by side');
            final arrows = find.byIcon(Icons.arrow_forward_rounded);
            for (final arrow in arrows.evaluate()) {
              expect(
                tester.getRect(find.byWidget(arrow.widget).first).bottom,
                lessThanOrEqualTo(pageOf(screen).height),
              );
            }
          });

          testWidgets('the map is one screen', (tester) async {
            await show(
              tester,
              screen,
              PoliticalMapPage(
                repository: _States(),
                electionRepository: _Elections(),
                partyRepository: _Parties(),
                loadShapes: () async => const [
                  StateShape('Uttar Pradesh', [
                    [
                      Offset(78, 24),
                      Offset(84, 24),
                      Offset(84, 30),
                      Offset(78, 30),
                    ],
                  ]),
                ],
              ),
            );
            expect(find.byType(SingleChildScrollView), findsNothing);
            final results = tester.getRect(_type('_Results'));
            final year = tester.getRect(_type('_YearCard'));
            expect(year.top, results.top, reason: 'side by side');
            expect(results.bottom, lessThanOrEqualTo(pageOf(screen).height));
            expect(
              tester.getRect(_type('_MapPanel')).height,
              greaterThanOrEqualTo(120),
            );
          });
        });
      }
    });
  }

  // Larger system text. The story panel as a whole was never built to keep every
  // line whole at these sizes — it sets its summary smaller down to a floor, and
  // may cut it — so that is not asserted here. What the comment button controls is:
  // no line runs under it, none leaves the panel, and "Story so far" is never cut.
  group('large text', () {
    const scales = [1.3, 1.6];
    const some = {
      'iPhone SE (2nd, 3rd gen)',
      'iPhone 16 Pro, 17, 17 Pro, 18 Pro',
      'iPhone 12/13 Pro Max, 14 Plus',
      'iPad 10th gen, Air, mini (iPhone window)',
      '360x640, buttons',
      '360x800 (Galaxy A), buttons',
      '344x882 (Galaxy Z Fold, cover)',
    };
    for (final scale in scales) {
      for (final (platform, screens) in [
        ('iPhone', iPhones),
        ('Android', androids),
      ]) {
        for (final MapEntry(key: device, value: screen) in screens.entries) {
          if (!some.contains(device)) continue;
          for (final MapEntry(key: kind, value: story) in _stories.entries) {
            testWidgets('$platform $device at ${scale}x: $kind', (
              tester,
            ) async {
              await show(
                tester,
                screen,
                Scaffold(
                  body: ImmersiveArticleView(
                    article: story,
                    colors: AppColorScheme.dark,
                    isLiked: false,
                    isSaved: false,
                    onLike: () {},
                    onSave: () {},
                    onNext: () {},
                  ),
                ),
                scale: scale,
              );
              final panel = find.byKey(ImmersiveArticleView.storyPanelKey);
              final panelRect = tester.getRect(panel);
              final bubble = tester.getRect(
                find.byKey(ImmersiveArticleView.commentButtonKey),
              );
              for (final element
                  in find
                      .descendant(of: panel, matching: find.byType(RichText))
                      .evaluate()) {
                final paragraph = element.renderObject! as RenderParagraph;
                if (paragraph.text.style?.fontFamily == 'MaterialIcons')
                  continue;
                final text = paragraph.text.toPlainText();
                // The count set inside the button is the button's own.
                if (RegExp(r'^(\+|[\d.,]+[kKmM]?)$').hasMatch(text)) continue;
                final rect = Rect.fromPoints(
                  paragraph.localToGlobal(Offset.zero),
                  paragraph.localToGlobal(
                    Offset(paragraph.size.width, paragraph.size.height),
                  ),
                );
                expect(
                  rect.overlaps(bubble),
                  isFalse,
                  reason: 'under the button: "$text"',
                );
                expect(
                  rect.bottom,
                  lessThanOrEqualTo(panelRect.bottom + 0.5),
                  reason: 'below the story: "$text"',
                );
                if (text.startsWith('Story so far')) {
                  expect(
                    paragraph.didExceedMaxLines,
                    isFalse,
                    reason: 'cut: "$text"',
                  );
                }
              }
            });
          }
        }
      }
    }
  });
}

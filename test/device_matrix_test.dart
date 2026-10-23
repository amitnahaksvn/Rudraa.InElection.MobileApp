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
import 'package:in_election/core/widgets/tablet_frame.dart';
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

/// A screen in points, its status bar, and its bottom inset (the home
/// indicator, or Android's gesture bar or button row).
typedef _Screen = ({Size size, double top, double bottom});

const _iPhones = <String, _Screen>{
  'iPhone SE (2nd, 3rd gen)': (size: Size(375, 667), top: 20, bottom: 0),
  'iPhone 12/13 mini': (size: Size(375, 812), top: 50, bottom: 34),
  'iPhone 11, XR': (size: Size(414, 896), top: 48, bottom: 34),
  'iPhone 12/13/14, 16e, 17e': (size: Size(390, 844), top: 47, bottom: 34),
  'iPhone 14 Pro, 15, 15 Pro, 16': (size: Size(393, 852), top: 59, bottom: 34),
  'iPhone 16 Pro, 17, 17 Pro, 18 Pro': (
    size: Size(402, 874),
    top: 62,
    bottom: 34,
  ),
  'iPhone Air': (size: Size(420, 912), top: 62, bottom: 34),
  'iPhone 12/13 Pro Max, 14 Plus': (size: Size(428, 926), top: 47, bottom: 34),
  'iPhone 14/15 Pro Max, 15/16 Plus': (
    size: Size(430, 932),
    top: 59,
    bottom: 34,
  ),
  'iPhone 16/17/18 Pro Max': (size: Size(440, 956), top: 62, bottom: 34),
  'iPhone Duo, open': (size: Size(466, 678), top: 32, bottom: 20),
  // iPadOS runs this iPhone app in a window of an iPhone's size.
  'iPad 10th gen, Air, mini (iPhone window)': (
    size: Size(375, 667),
    top: 24,
    bottom: 24,
  ),
  'iPad Pro (iPhone window)': (size: Size(402, 874), top: 24, bottom: 24),
};

const _androids = <String, _Screen>{
  '360x640, buttons': (size: Size(360, 640), top: 24, bottom: 48),
  '360x720, buttons': (size: Size(360, 720), top: 24, bottom: 48),
  '360x740 (Galaxy S8, S9), buttons': (
    size: Size(360, 740),
    top: 24,
    bottom: 48,
  ),
  '360x760, gestures': (size: Size(360, 760), top: 32, bottom: 24),
  '360x780 (Galaxy S2x), gestures': (size: Size(360, 780), top: 32, bottom: 24),
  '360x800 (Galaxy A), buttons': (size: Size(360, 800), top: 32, bottom: 48),
  '344x882 (Galaxy Z Fold, cover)': (size: Size(344, 882), top: 32, bottom: 24),
  '384x854, buttons': (size: Size(384, 854), top: 24, bottom: 48),
  '393x851 (Pixel 5), gestures': (size: Size(393, 851), top: 24, bottom: 24),
  '393x873 (Pixel 7, 8), gestures': (size: Size(393, 873), top: 40, bottom: 24),
  '411x914 (Pixel 6, 7 Pro), gestures': (
    size: Size(411, 914),
    top: 40,
    bottom: 24,
  ),
  '412x892, buttons': (size: Size(412, 892), top: 32, bottom: 48),
  '412x915 (Galaxy S Ultra), gestures': (
    size: Size(412, 915),
    top: 40,
    bottom: 24,
  ),
  '600x960 tablet': (size: Size(600, 960), top: 24, bottom: 48),
  '800x1280 tablet': (size: Size(800, 1280), top: 24, bottom: 48),
  '1280x800 tablet, landscape': (size: Size(1280, 800), top: 24, bottom: 48),
  '673x841 (Galaxy Z Fold, open)': (size: Size(673, 841), top: 32, bottom: 24),
};

/// The page the app gives a tab on [screen]: [TabletFrame]'s column on a
/// wide screen, less the menu and the bottom inset.
Size _page(_Screen screen) => Size(
  screen.size.width > TabletFrame.maxWidth
      ? TabletFrame.maxWidth
      : screen.size.width,
  screen.size.height - 64 - screen.bottom,
);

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
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  Future<void> show(
    WidgetTester tester,
    _Screen screen,
    Widget page, {
    double scale = 1.0,
  }) async {
    final size = _page(screen);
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
    ('iPhone', _iPhones),
    ('Android', _androids),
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
                  _page(screen).height *
                      ImmersiveArticleView.photoHeightFraction,
                ),
              );

              // The comment button costs no text anything: no line of the story —
              // headline, summary, points, the "Story so far" line — is cut or
              // ends in "…", and none runs under the button.
              final panel = find.byKey(ImmersiveArticleView.storyPanelKey);
              final bubble = tester.getRect(
                find.byIcon(Icons.mode_comment_outlined),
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
                lessThanOrEqualTo(_page(screen).height),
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
            expect(results.bottom, lessThanOrEqualTo(_page(screen).height));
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
        ('iPhone', _iPhones),
        ('Android', _androids),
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
                find.byIcon(Icons.mode_comment_outlined),
              );
              for (final element
                  in find
                      .descendant(of: panel, matching: find.byType(RichText))
                      .evaluate()) {
                final paragraph = element.renderObject! as RenderParagraph;
                if (paragraph.text.style?.fontFamily == 'MaterialIcons')
                  continue;
                final text = paragraph.text.toPlainText();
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

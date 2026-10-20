import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:in_election/core/network/api_client.dart';
import 'package:in_election/core/storage/token_storage.dart';
import 'package:in_election/core/theme/app_colors.dart';
import 'package:in_election/core/theme/app_theme.dart';
import 'package:in_election/features/news/data/repositories/news_interaction_repository.dart';
import 'package:in_election/features/news/data/repositories/news_repository.dart';
import 'package:in_election/features/news/domain/entities/news_article.dart';
import 'package:in_election/features/news/presentation/widgets/immersive_article_view.dart';
import 'package:in_election/features/reels/presentation/bloc/reel_bloc.dart';
import 'package:in_election/features/reels/presentation/bloc/reel_event.dart';
import 'package:in_election/features/reels/presentation/bloc/reel_state.dart';

const _one = NewsArticle(
  id: 'one',
  title: 'The first story',
  summary: '',
  source: 'Example source',
  url: 'https://example.com/one',
  imageUrl: 'https://example.com/one.jpg',
  category: 'City',
  newsFeed: true,
);

const _two = NewsArticle(
  id: 'two',
  title: 'The second story',
  summary: '',
  source: 'Example source',
  url: 'https://example.com/two',
  imageUrl: 'https://example.com/two.jpg',
  category: 'City',
  newsFeed: true,
);

class _Feed extends NewsRepository {
  _Feed() : super(client: const ApiClient());
  @override
  Future<NewsFeedPage> getFeed({String? before, int limit = 25}) async =>
      const NewsFeedPage(items: [_one, _two]);
}

class _Reactions extends NewsInteractionRepository {
  final Map<String, ReactionCounts> totals;
  bool failWrites = false;
  final writes = <String>[];
  final counted = <List<String>>[];

  _Reactions(this.totals) : super(const ApiClient());

  @override
  Future<InteractionState> getState() async => const InteractionState();

  @override
  Future<Map<String, ReactionCounts>> getCounts(Iterable<String> ids) async {
    counted.add(ids.toList());
    return {
      for (final id in ids)
        if (totals[id] != null) id: totals[id]!,
    };
  }

  @override
  Future<void> setLiked(NewsArticle article, bool liked) =>
      _write('like ${article.id} $liked');

  @override
  Future<void> setDisliked(NewsArticle article, bool disliked) =>
      _write('dislike ${article.id} $disliked');

  Future<void> _write(String what) async {
    writes.add(what);
    if (failWrites) throw const ApiException(500, 'down');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
    await TokenStorage.init();
    await TokenStorage.save('token', phoneNumber: '+911234567890');
  });

  Future<(ReelBloc, _Reactions)> feed(
    Map<String, ReactionCounts> totals,
  ) async {
    final reactions = _Reactions(totals);
    final bloc = ReelBloc(_Feed(), reactions);
    addTearDown(bloc.close);
    await bloc.stream.firstWhere((s) => s.counts.containsKey('one'));
    return (bloc, reactions);
  }

  Future<ReelState> settle(ReelBloc bloc) async {
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    return bloc.state;
  }

  test(
    'The feed asks for its stories’ totals once they are on screen',
    () async {
      final (bloc, reactions) = await feed({
        'one': const ReactionCounts(likes: 7),
      });

      expect(reactions.counted.first, ['one', 'two']);
      expect(bloc.state.likeCount('one'), 7);
      expect(bloc.state.likeCount('two'), 0);
      // Dislike totals are not published, so there is no number to draw.
      expect(bloc.state.dislikeCount('one'), isNull);
    },
  );

  test('A dislike replaces a like, and the totals follow the icons', () async {
    final (bloc, reactions) = await feed({
      'one': const ReactionCounts(likes: 7, dislikes: 2),
    });

    bloc.add(const ReelLikeToggled(_one));
    var s = await settle(bloc);
    expect(s.isLiked('one'), isTrue);
    expect(s.likeCount('one'), 8);

    bloc.add(const ReelDislikeToggled(_one));
    s = await settle(bloc);
    expect(s.isLiked('one'), isFalse);
    expect(s.isDisliked('one'), isTrue);
    expect(s.likeCount('one'), 7);
    expect(s.dislikeCount('one'), 3);

    bloc.add(const ReelDislikeToggled(_one));
    s = await settle(bloc);
    expect(s.isDisliked('one'), isFalse);
    expect(s.dislikeCount('one'), 2);

    expect(reactions.writes, [
      'like one true',
      'dislike one true',
      'dislike one false',
    ]);
  });

  test('A dislike that cannot be saved puts the like back', () async {
    final (bloc, reactions) = await feed({
      'one': const ReactionCounts(likes: 7),
    });
    bloc.add(const ReelLikeToggled(_one));
    await settle(bloc);

    reactions.failWrites = true;
    bloc.add(const ReelDislikeToggled(_one));
    final s = await bloc.stream.firstWhere((s) => s.interactionError != null);

    expect(s.isLiked('one'), isTrue);
    expect(s.isDisliked('one'), isFalse);
    expect(s.likeCount('one'), 8);
    expect(s.interactionError, contains('dislike'));
  });

  test('Totals read as short numbers that never round up', () {
    expect(compactCount(0), '0');
    expect(compactCount(999), '999');
    expect(compactCount(1000), '1K');
    expect(compactCount(1250), '1.2K');
    expect(compactCount(1999), '1.9K');
    expect(compactCount(12345), '12K');
    expect(compactCount(999999), '999K');
    expect(compactCount(1250000), '1.2M');
  });

  testWidgets('The story shows the like total and offers a dislike', (
    tester,
  ) async {
    var disliked = 0;
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
        home: Scaffold(
          body: ImmersiveArticleView(
            article: _one,
            colors: AppColorScheme.dark,
            isLiked: true,
            isSaved: false,
            likeCount: 1250,
            onLike: () {},
            onSave: () {},
            onDislike: () => disliked++,
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('1.2K'), findsOneWidget);
    expect(find.byTooltip('Unlike (1250)'), findsOneWidget);
    await tester.tap(find.byTooltip('Dislike'));
    expect(disliked, 1);
  });

  // The totals sit on the dark pill over the photograph whatever the theme,
  // so they must be drawn in the icons' colour, never the theme's text colour
  // (near-black in light mode).
  for (final light in [true, false]) {
    for (final reacted in [true, false]) {
      final mode = light ? 'light' : 'dark';
      final state = reacted ? 'reacted' : 'not reacted';
      testWidgets('Totals read on the photo in $mode mode, $state', (
        tester,
      ) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: light ? AppTheme.light() : AppTheme.dark(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: true),
              child: child!,
            ),
            home: Scaffold(
              body: ImmersiveArticleView(
                article: _one,
                colors: light ? AppColorScheme.light : AppColorScheme.dark,
                isLiked: reacted,
                isDisliked: false,
                isSaved: false,
                likeCount: 7,
                dislikeCount: 3,
                onLike: () {},
                onSave: () {},
                onDislike: () {},
              ),
            ),
          ),
        );
        await tester.pump();

        Color? textColor(String text) => tester
            .renderObject<RenderParagraph>(find.text(text))
            .text
            .style
            ?.color;
        Color? iconColor(IconData icon) => tester
            .renderObject<RenderParagraph>(
              find.descendant(
                of: find.byIcon(icon),
                matching: find.byType(RichText),
              ),
            )
            .text
            .style
            ?.color;

        final likeIcon = reacted ? Icons.thumb_up : Icons.thumb_up_outlined;
        expect(textColor('7'), iconColor(likeIcon));
        expect(textColor('3'), iconColor(Icons.thumb_down_outlined));
        expect(textColor('3'), Colors.white);
      });
    }
  }
}

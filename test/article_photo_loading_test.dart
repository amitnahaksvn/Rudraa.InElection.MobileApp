import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_election/core/theme/app_colors.dart';
import 'package:in_election/core/widgets/loading_photo.dart';
import 'package:in_election/features/news/domain/entities/news_article.dart';
import 'package:in_election/features/news/presentation/widgets/immersive_article_view.dart';

NewsArticle _article({String? thumbnailUrl}) => NewsArticle.fromJson({
  'id': 'a1',
  'title': 'High Court stays the new tax rule',
  'summary': 'The court paused the rule for a month.',
  'newsFeed': true,
  'imageUrl': 'https://example.com/a.jpg',
  'thumbnailUrl': thumbnailUrl,
});

Widget _view(NewsArticle article, {bool lessMotion = false}) => MaterialApp(
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(disableAnimations: lessMotion),
    child: child!,
  ),
  home: Scaffold(
    body: ImmersiveArticleView(
      article: article,
      colors: AppColorScheme.light,
      isLiked: false,
      isSaved: false,
      onLike: () {},
      onSave: () {},
    ),
  ),
);

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('While the photo loads, its small copy is shown blurred', (
    tester,
  ) async {
    await tester.pumpWidget(
      _view(_article(thumbnailUrl: 'https://example.com/a-thumb.jpg')),
    );
    await tester.pump();

    expect(find.byKey(photoLoadingKey), findsOneWidget);
    final preview = tester.widget<CachedNetworkImage>(
      find.byKey(photoPreviewKey),
    );
    expect(preview.imageUrl, 'https://example.com/a-thumb.jpg');
    expect(
      find.ancestor(
        of: find.byKey(photoPreviewKey),
        matching: find.byType(ImageFiltered),
      ),
      findsOneWidget,
    );
  });

  testWidgets('A story with no small copy loads under the light sweep alone', (
    tester,
  ) async {
    await tester.pumpWidget(_view(_article()));
    await tester.pump();

    expect(find.byKey(photoLoadingKey), findsOneWidget);
    expect(find.byKey(photoPreviewKey), findsNothing);
    expect(
      find.descendant(
        of: find.byKey(photoLoadingKey),
        matching: find.byType(FractionalTranslation),
      ),
      findsOneWidget,
    );
  });

  testWidgets('A reader who asked for less motion gets no sweep', (
    tester,
  ) async {
    await tester.pumpWidget(_view(_article(), lessMotion: true));
    await tester.pump();

    expect(
      find.descendant(
        of: find.byKey(photoLoadingKey),
        matching: find.byType(FractionalTranslation),
      ),
      findsNothing,
    );
  });
}

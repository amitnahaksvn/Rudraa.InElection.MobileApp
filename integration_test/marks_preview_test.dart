// Renders real feed stories as critical and as good news, in both themes, for
// a look at the marks when the live feed has none of one kind:
//
//   flutter drive --driver=test_driver/integration_test.dart \
//     --target=integration_test/marks_preview_test.dart -d <device>
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:integration_test/integration_test.dart';
import 'package:in_election/core/network/api_client.dart';
import 'package:in_election/core/theme/app_colors.dart';
import 'package:in_election/features/news/domain/entities/news_article.dart';
import 'package:in_election/features/news/presentation/widgets/immersive_article_view.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('marks preview', (tester) async {
    GoogleFonts.config.allowRuntimeFetching = true;
    final data = await const ApiClient(timeout: Duration(seconds: 30))
        .get('/api/NewsFeed?limit=10') as Map<String, dynamic>;
    final rows = (data['items'] as List).cast<Map<String, dynamic>>()
        .where((r) => (r['imageUrl'] as String? ?? '').startsWith('http'))
        .toList();
    final kinds = {
      'critical': {...rows[0], 'impact': 'Critical', 'goodNews': false, 'isTrending': true},
      'good_news': {...rows[1], 'impact': 'High', 'goodNews': true},
    };
    for (final dark in [true, false]) {
      for (final kind in kinds.entries) {
        await tester.pumpWidget(MaterialApp(
          debugShowCheckedModeBanner: false,
          home: Scaffold(
            backgroundColor: dark ? AppColorScheme.dark.page : AppColorScheme.light.page,
            body: ImmersiveArticleView(
              article: NewsArticle.fromJson(kind.value),
              colors: dark ? AppColorScheme.dark : AppColorScheme.light,
              isLiked: false,
              isSaved: false,
              onLike: () {},
              onSave: () {},
            ),
          ),
        ));
        for (var i = 0; i < 40; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        await binding.takeScreenshot('preview_${dark ? 'dark' : 'light'}_${kind.key}');
      }
    }
  });
}

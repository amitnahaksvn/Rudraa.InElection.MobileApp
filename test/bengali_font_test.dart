// Bengali is drawn in the bundled Noto Sans Bengali rather than the phone's
// font, which on iOS has only a thin weight and a heavy one (script_fonts.dart).
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart' show GoogleFonts;
import 'package:in_election/core/theme/app_colors.dart';
import 'package:in_election/core/theme/app_theme.dart';
import 'package:in_election/core/theme/app_typography.dart';
import 'package:in_election/core/theme/script_fonts.dart'
    show scriptFontFallback;
import 'package:in_election/features/news/presentation/widgets/immersive_article_view.dart';

import 'support/indic.dart';

const _sample = 'খবরে এগিয়ে থাকুন প্রধান';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  test('only Bengali gets the bundled font', () async {
    for (final code in ['en', 'hi', 'te', 'or', 'kn', 'ta']) {
      await useLanguage(code);
      expect(scriptFontFallback, isNull, reason: code);
      expect(AppTypography.body(Colors.white).fontFamilyFallback, ['Inter']);
      expect(AppTheme.light().textTheme.bodyMedium!.fontFamilyFallback, [
        'Inter',
      ]);
    }
    await useLanguage('bn');
    expect(AppTypography.body(Colors.white).fontFamilyFallback, [
      'NotoSansBengali',
      'Inter',
    ]);
    for (final theme in [AppTheme.light(), AppTheme.dark()]) {
      expect(theme.textTheme.bodyMedium!.fontFamilyFallback, [
        'NotoSansBengali',
        'Inter',
      ]);
      // The theme's own font stays first, so Latin text stays in Inter.
      expect(theme.textTheme.bodyMedium!.fontFamily, contains('Inter'));
    }
  });

  test('every weight the app asks for is a different cut', () async {
    final loader = FontLoader('NotoSansBengali');
    for (final name in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
      final bytes = File(
        'assets/fonts/NotoSansBengali-$name.ttf',
      ).readAsBytesSync();
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await loader.load();
    final widths = {
      for (final w in [
        FontWeight.w400,
        FontWeight.w500,
        FontWeight.w600,
        FontWeight.w700,
      ])
        (TextPainter(
          text: TextSpan(
            text: _sample,
            style: TextStyle(
              fontFamily: 'NotoSansBengali',
              fontWeight: w,
              fontSize: 40,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout()).width,
    };
    expect(widths, hasLength(4));
  });

  testWidgets('all the text of a story in Bengali has it', (tester) async {
    await tester.runAsync(() async {
      await useLanguage('bn');
      await loadFonts();
    });
    final story = feedIn('bn').first;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
        home: Scaffold(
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
      ),
    );
    await tester.pumpAndSettle();
    final paragraphs = tester.allRenderObjects.whereType<RenderParagraph>();
    expect(paragraphs, isNotEmpty);
    for (final p in paragraphs) {
      if (p.text.style?.fontFamily == 'MaterialIcons') continue;
      expect(
        p.text.style?.fontFamilyFallback,
        contains('NotoSansBengali'),
        reason: p.text.toPlainText(),
      );
    }
  });
}

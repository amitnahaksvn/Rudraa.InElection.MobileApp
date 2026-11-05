// The chronology sheet's header: the story's name gets the width beside two
// round buttons of a fixed size, in every language and on every screen, and the
// follow and close buttons are easy to find and to hit.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_election/core/network/api_client.dart';
import 'package:in_election/core/theme/app_theme.dart';
import 'package:in_election/features/news/data/repositories/news_repository.dart';
import 'package:in_election/features/news/domain/entities/news_article.dart';
import 'package:in_election/features/news/presentation/widgets/follow_story_button.dart';
import 'package:in_election/features/news/presentation/widgets/story_timeline_sheet.dart';

import 'support/indic.dart';
import 'support/screens.dart';

class _NoArticles extends NewsRepository {
  _NoArticles() : super(client: const ApiClient());
}

NewsArticle _story(String name) => NewsArticle(
  id: 'a',
  title: 'A headline',
  summary: 'A summary',
  source: 'Mint',
  url: 'https://example.com',
  category: 'News',
  incidentId: 'incident',
  incidentName: name,
);

// The long story names of the live feed, as the header met them.
const _names = {
  'te':
      'కోల్‌కతా పండల్ తొక్కిసలాటలో 19 మంది మృతి, లోపాలు, పోలీసుల నిర్లక్ష్యంపై బీజేపీని టార్గెట్ చేసిన TMC',
  'hi':
      'कोलकाता पंडाल भगदड़ में 19 की मौत, खामियों और पुलिस की लापरवाही पर बीजेपी को निशाना बनाने वाली टीएमसी',
  'or':
      'କୋଲକାତା ପଣ୍ଡାଲ ଦଳାଚକଟାରେ ୧୯ ଜଣଙ୍କ ମୃତ୍ୟୁ, ତ୍ରୁଟି ଓ ପୋଲିସ ଅବହେଳା ଉପରେ ବିଜେପିକୁ ନିଶାଣ କରିଥିବା ଟିଏମସି',
  'bn':
      'মাদ্রাজ হাইকোর্টের নির্দেশ, জেইনস ওয়েস্টমিনস্টার অ্যাপার্টমেন্ট নতুন করে তৈরি করবে জেইন হাউজিং',
};

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  for (final MapEntry(key: code, value: language) in indicLanguages.entries) {
    group(language, () {
      for (final (platform, screens) in [
        ('iPhone', iPhones),
        ('Android', androids),
      ]) {
        for (final MapEntry(key: device, value: screen) in screens.entries) {
          testWidgets('the header, on $platform $device', (tester) async {
            tester.view.physicalSize = screen.size;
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
                  data: MediaQuery.of(
                    context,
                  ).copyWith(disableAnimations: true),
                  child: child!,
                ),
                home: Builder(
                  builder: (context) => Scaffold(
                    body: TextButton(
                      onPressed: () => showStoryTimeline(
                        context,
                        _story(_names[code]!),
                        repository: _NoArticles(),
                      ),
                      child: const Text('open'),
                    ),
                  ),
                ),
              ),
            );
            await tester.tap(find.text('open'));
            await tester.pump(const Duration(milliseconds: 600));
            expect(tester.takeException(), isNull);

            final follow = tester.getRect(
              find.byKey(FollowStoryButton.buttonKey),
            );
            expect(follow.size, const Size(40, 40));
            final closeButton = tester.getSize(
              find
                  .ancestor(
                    of: find.byIcon(Icons.close_rounded),
                    matching: find.byType(SizedBox),
                  )
                  .first,
            );
            expect(closeButton, const Size(40, 40));

            // The name has the width the two buttons leave, not a sliver: at
            // about half the screen (on a phone), and no more than four lines of it (five on a 344pt Fold cover).
            final name = tester.getRect(find.text(_names[code]!));
            expect(
              name.width,
              greaterThan(math.min(screen.size.width, 600) * 0.45),
            );
            final lines = (name.height / (16 * 1.25 * 1.3)).ceil();
            expect(
              lines,
              lessThanOrEqualTo(screen.size.width < 360 ? 5 : 4),
              reason: 'name is $lines lines',
            );
            // Level with the buttons, not hanging below them.
            expect(name.top, lessThan(follow.bottom));
          });
        }
      }
    });
  }
}

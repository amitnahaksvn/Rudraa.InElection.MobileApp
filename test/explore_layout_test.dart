import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_election/core/theme/app_theme.dart';
import 'package:in_election/features/explore/presentation/pages/explore_page.dart';

// The page's height on each: the screen less the menu and the bottom inset,
// with the status bar the page sits under.
const _devices = {
  'an iPad (the iPhone window)': (Size(375, 579), 24.0),
  'an iPhone SE': (Size(375, 603), 20.0),
  'an iPhone 17 / 17 Pro / 18 Pro': (Size(402, 776), 62.0),
  'an iPhone 14 Plus': (Size(428, 828), 47.0),
  'a 360x760 Android phone': (Size(360, 672), 32.0),
  'a 360x800 Android phone': (Size(360, 688), 32.0),
  'a Pixel 7': (Size(393, 785), 40.0),
};

void main() {
  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  Future<void> show(WidgetTester tester, Size size, double top) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    // Laid out in the page's own fonts from the first frame: the tiles are
    // made the same height by measuring their text.
    await tester.runAsync(() async {
      for (final w in [FontWeight.w400, FontWeight.w600, FontWeight.w700]) {
        GoogleFonts.lora(fontWeight: w);
        GoogleFonts.publicSans(fontWeight: w);
      }
      await GoogleFonts.pendingFonts();
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            padding: EdgeInsets.only(top: top),
            viewPadding: EdgeInsets.only(top: top),
          ),
          child: child!,
        ),
        home: const ExplorePage(),
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final MapEntry(key: device, value: (size, top)) in _devices.entries) {
    testWidgets('On $device every destination is on screen, side by side', (
      tester,
    ) async {
      await show(tester, size, top);
      expect(tester.takeException(), isNull);
      final parties = tester.getRect(find.text('Political Parties'));
      final candidates = tester.getRect(find.text('Candidates'));
      // Two across on every phone, not stacked on the narrower ones.
      expect(parties.top, candidates.top);
      expect(candidates.left, greaterThan(parties.right));
      // Down to the tiles' arrows, with no scroll.
      final arrows = find.byIcon(Icons.arrow_forward_rounded);
      for (final arrow in arrows.evaluate()) {
        expect(
          tester.getRect(find.byWidget(arrow.widget).first).bottom,
          lessThanOrEqualTo(size.height),
        );
      }
      expect(
        tester.getRect(find.text('India General Elections')).top,
        greaterThan(top),
      );
    });
  }

  testWidgets('A taller phone keeps the page as it was set', (tester) async {
    await show(tester, const Size(402, 776), 62);
    final title = tester.widget<Text>(find.text('Elections'));
    expect(title.style!.fontSize, 32);
  });

  testWidgets('A short one sets it closer', (tester) async {
    await show(tester, const Size(375, 579), 24);
    final title = tester.widget<Text>(find.text('Elections'));
    expect(title.style!.fontSize, lessThan(32));
  });
}

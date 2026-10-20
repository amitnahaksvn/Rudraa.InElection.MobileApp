import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_election/core/widgets/tablet_frame.dart';

void main() {
  /// What the screens inside the frame are told about the screen.
  Future<MediaQueryData> inside(WidgetTester tester, Size screen) async {
    tester.view.physicalSize = screen;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    late MediaQueryData seen;
    await tester.pumpWidget(
      MediaQuery(
        data: MediaQueryData(size: screen),
        child: TabletFrame(
          background: Colors.black,
          child: Builder(
            builder: (context) {
              seen = MediaQuery.of(context);
              return const SizedBox.expand();
            },
          ),
        ),
      ),
    );
    return seen;
  }

  testWidgets('A phone gets the screen exactly as it is', (tester) async {
    final media = await inside(tester, const Size(440, 956));
    expect(media.size, const Size(440, 956));
  });

  for (final tablet in [const Size(744, 1133), const Size(1032, 1376)]) {
    testWidgets('A $tablet tablet gets a centred column, text untouched', (
      tester,
    ) async {
      final media = await inside(tester, tablet);
      expect(media.size, Size(TabletFrame.maxWidth, tablet.height));
      expect(media.textScaler.scale(10), 10);
      final column = tester.getRect(find.byType(SizedBox).first);
      expect(column.width, TabletFrame.maxWidth);
      expect(column.center.dx, tablet.width / 2);
    });
  }
}

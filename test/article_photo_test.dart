import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_election/features/news/presentation/widgets/immersive_article_view.dart';

/// A plain PNG of the given shape, standing in for a publisher's photo.
Future<MemoryImage> photo(WidgetTester tester, int width, int height) async {
  final bytes = await tester.runAsync(() async {
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawRect(
      Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
      Paint()..color = const Color(0xFF3366AA),
    );
    final image = await recorder.endRecording().toImage(width, height);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return data!.buffer.asUint8List();
  });
  return MemoryImage(bytes!);
}

Future<void> show(
  WidgetTester tester,
  ImageProvider image, {
  Size frame = const Size(390, 300),
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Center(
        child: SizedBox.fromSize(
          size: frame,
          child: FramedPhoto(image: image, frame: frame),
        ),
      ),
    ),
  );
  // Decoding happens off the test clock.
  await tester.runAsync(
    () => precacheImage(image, tester.element(find.byType(FramedPhoto))),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('A portrait photo is shown whole, not cropped to the band', (
    tester,
  ) async {
    await show(tester, await photo(tester, 60, 120));
    final whole = tester.widget<Image>(find.byKey(articlePhotoWholeKey));
    expect(whole.fit, BoxFit.contain);
  });

  testWidgets('A landscape photo still fills the band', (tester) async {
    await show(tester, await photo(tester, 160, 90));
    expect(find.byKey(articlePhotoWholeKey), findsNothing);
    expect(tester.widget<Image>(find.byType(Image)).fit, BoxFit.cover);
  });

  testWidgets('A 3:2 photo in a wider band is shown whole, not cropped', (
    tester,
  ) async {
    // A compact phone's band: wider than 3:2, so covering it with a 3:2 press
    // photo would cut about a tenth off its top and bottom.
    await show(
      tester,
      await photo(tester, 150, 100),
      frame: const Size(375, 227),
    );
    final whole = tester.widget<Image>(find.byKey(articlePhotoWholeKey));
    expect(whole.fit, BoxFit.contain);
  });

  testWidgets('A photo the band barely crops still fills it', (tester) async {
    // 1.5 against a 1.52 band: covering trims about one percent.
    await show(
      tester,
      await photo(tester, 150, 100),
      frame: const Size(390, 257),
    );
    expect(find.byKey(articlePhotoWholeKey), findsNothing);
    expect(tester.widget<Image>(find.byType(Image)).fit, BoxFit.cover);
  });
}

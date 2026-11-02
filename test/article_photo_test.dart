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
          child: FramedPhoto(image: image),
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

/// The photograph is drawn whole: fitted inside the band, never cropped.
void expectWhole(WidgetTester tester) {
  final whole = tester.widget<Image>(find.byKey(articlePhotoWholeKey));
  expect(whole.fit, BoxFit.contain);
}

void main() {
  testWidgets('A portrait photo is shown whole, not cropped to the band', (
    tester,
  ) async {
    await show(tester, await photo(tester, 60, 120));
    expectWhole(tester);
  });

  testWidgets('A 16:9 photo is shown whole, not cropped to the band', (
    tester,
  ) async {
    // Press photos cropped tight to a face lost the face when the band was
    // covered.
    await show(tester, await photo(tester, 160, 90));
    expectWhole(tester);
  });

  testWidgets('A panorama is shown whole, not cropped at the sides', (
    tester,
  ) async {
    await show(tester, await photo(tester, 300, 100));
    expectWhole(tester);
  });

  testWidgets('A photo of the band\'s own shape fills it', (tester) async {
    await show(tester, await photo(tester, 390, 300));
    expectWhole(tester);
    expect(
      tester.getSize(find.byKey(articlePhotoWholeKey)),
      const Size(390, 300),
    );
  });
}

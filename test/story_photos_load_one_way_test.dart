import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_election/core/theme/app_colors.dart';
import 'package:in_election/core/widgets/full_screen_image_viewer.dart';
import 'package:in_election/core/widgets/loading_photo.dart';
import 'package:in_election/features/news/presentation/widgets/article_parts.dart';

const _photo = 'https://example.com/a.jpg';
const _small = 'https://example.com/a-thumb.webp';

Future<void> _show(WidgetTester tester, Widget child) async {
  await tester.pumpWidget(MaterialApp(home: Scaffold(body: child)));
  // Not pumpAndSettle: the light sweeps for as long as the photo is awaited.
  await tester.pump();
}

String _previewed(WidgetTester tester) =>
    tester.widget<CachedNetworkImage>(find.byKey(photoPreviewKey)).imageUrl;

void main() {
  test('Every story photo is drawn by LoadingPhoto, so it is changed in one '
      'place', () {
    // The screens that show stories. A picture that is not a story's photograph
    // says so on the lines above it.
    const screens = [
      'lib/features/news',
      'lib/features/summary',
      'lib/features/notifications',
      'lib/features/ads',
    ];
    final raw = RegExp(r'\b(CachedNetworkImage|Image\.network)\(');
    final strays = <String>[];
    for (final folder in [
      ...screens,
      'lib/core/widgets/full_screen_image_viewer.dart',
    ]) {
      final files = folder.endsWith('.dart')
          ? [File(folder)]
          : Directory(folder)
                .listSync(recursive: true)
                .whereType<File>()
                .where((f) => f.path.endsWith('.dart'))
                .toList();
      expect(files, isNotEmpty, reason: folder);
      for (final file in files) {
        final lines = file.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          if (!raw.hasMatch(lines[i])) continue;
          final above = lines.sublist(i < 3 ? 0 : i - 3, i).join('\n');
          if (above.contains('Not a story photo')) continue;
          strays.add('${file.path}:${i + 1}');
        }
      }
    }
    expect(
      strays,
      isEmpty,
      reason: 'Use LoadingPhoto (lib/core/widgets/loading_photo.dart).',
    );
  });

  testWidgets('A card photo previews its small copy', (tester) async {
    await _show(
      tester,
      ArticleCoverPhoto(
        imageUrl: _photo,
        previewUrl: _small,
        colors: AppColorScheme.light,
        onTap: () {},
        displayWidth: 400,
      ),
    );

    expect(find.byKey(photoLoadingKey), findsOneWidget);
    expect(_previewed(tester), _small);
  });

  testWidgets('A row that draws the small copy itself loads under the light '
      'alone', (tester) async {
    await _show(
      tester,
      const SizedBox.square(
        dimension: 92,
        child: LoadingPhoto(url: _small, previewUrl: _small),
      ),
    );

    expect(find.byKey(photoLoadingKey), findsOneWidget);
    expect(find.byKey(photoPreviewKey), findsNothing);
  });

  testWidgets('A photo opened full screen loads the same way', (tester) async {
    await _show(
      tester,
      const FullScreenImageViewer(imageUrl: _photo, previewUrl: _small),
    );

    expect(find.byKey(photoLoadingKey), findsOneWidget);
    expect(_previewed(tester), _small);
  });
}

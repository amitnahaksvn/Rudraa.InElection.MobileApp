import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_election/core/widgets/app_back_button.dart';

void main() {
  test('Every screen uses the one back button, not an arrow of its own', () {
    final allowed = {
      'lib/core/widgets/app_back_button.dart',
      'lib/core/widgets/back_icon.dart',
    };
    final offenders = <String>[];
    for (final file in Directory('lib').listSync(recursive: true)) {
      if (file is! File || !file.path.endsWith('.dart')) continue;
      if (allowed.contains(file.path)) continue;
      final source = file.readAsStringSync();
      if (RegExp(
        r'\bBackIcon\(|Icons\.arrow_back|(?<![A-Za-z_])BackButton\(',
      ).hasMatch(source)) {
        offenders.add(file.path);
      }
    }
    expect(offenders, isEmpty, reason: 'Use AppBackButton instead.');
  });

  for (final (name, onPhoto) in const [
    ('on a page', false),
    ('on a photo', true),
  ]) {
    testWidgets('The back button is 40 points $name and leaves the page', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => Scaffold(
                        body: Center(child: AppBackButton(onPhoto: onPhoto)),
                      ),
                    ),
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      final box = tester.getSize(find.byType(AppBackButton));
      expect(box, const Size(40, 40));
      await tester.tap(find.byType(AppBackButton));
      await tester.pumpAndSettle();
      expect(find.text('open'), findsOneWidget);
    });
  }

  testWidgets('On a scaled grid the button still comes out 40 points', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(402, 874);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: FittedBox(
              child: SizedBox(
                width: 804,
                height: 1748,
                child: Align(
                  alignment: Alignment.topLeft,
                  child: AppBackButton(scale: 0.5),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final rect = tester.getRect(find.byType(AppBackButton));
    expect(rect.width, closeTo(40, 0.5));
  });
}

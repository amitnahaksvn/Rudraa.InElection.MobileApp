import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_election/core/widgets/share_origin.dart';

void main() {
  testWidgets('A button on a scaled canvas stays inside the screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(402, 874);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Rect? origin;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topCenter,
            // A wide canvas shrunk to the screen, as the pulse pages are.
            child: FittedBox(
              child: SizedBox(
                width: 852,
                height: 1800,
                child: Stack(
                  children: [
                    Positioned(
                      left: 744,
                      top: 100,
                      width: 76,
                      height: 76,
                      child: Builder(
                        builder: (context) => GestureDetector(
                          onTap: () => origin = shareOrigin(context),
                          child: const ColoredBox(color: Colors.red),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byType(GestureDetector));
    final screen = Offset.zero & const Size(402, 874);
    expect(origin, isNotNull);
    expect(screen.contains(origin!.topLeft), isTrue);
    expect(screen.contains(origin!.bottomRight), isTrue);
    // Scaled with the canvas: 76 wide on a canvas shown at about 0.47.
    expect(origin!.width, lessThan(76));
  });
}

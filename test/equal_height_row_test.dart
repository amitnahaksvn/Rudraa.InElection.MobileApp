import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_election/core/widgets/equal_height_row.dart';

Widget _card(String text, {Key? key}) => ColoredBox(
  key: key,
  color: Colors.blue,
  child: Padding(
    padding: const EdgeInsets.all(8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [Text(text), const SizedBox(height: 10)],
    ),
  ),
);

void main() {
  Future<void> show(WidgetTester tester, Widget row, {double width = 300}) =>
      tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(width: width, child: row),
          ),
        ),
      );

  testWidgets('Children share the width and are as tall as the tallest', (
    tester,
  ) async {
    await show(
      tester,
      EqualHeightRow(
        children: [
          Expanded(child: _card('a', key: const Key('short'))),
          const SizedBox(width: 10),
          // Wraps to several lines in a 145pt column.
          Expanded(
            child: _card(
              'a much longer line of text that has to wrap onto lines',
              key: const Key('long'),
            ),
          ),
        ],
      ),
    );
    final short = tester.getRect(find.byKey(const Key('short')));
    final long = tester.getRect(find.byKey(const Key('long')));
    expect(short.width, 145);
    expect(long.width, 145);
    expect(long.left, 155);
    expect(short.height, long.height);
    expect(
      long.height,
      greaterThan(tester.getSize(find.text('a')).height + 28),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('A card whose text wraps to more lines than a row-wide measure '
      'would give it does not overflow', (tester) async {
    // 5 lines of text in a half-width column; measured at the full row's width
    // (what IntrinsicHeight did) it would be taken for 3, and overflow.
    await show(
      tester,
      EqualHeightRow(
        children: [
          Expanded(child: _card('x y z ' * 20)),
          const SizedBox(width: 12),
          Expanded(child: _card('short')),
        ],
      ),
      width: 280,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('A child can be tapped where it sits', (tester) async {
    var tapped = '';
    await show(
      tester,
      EqualHeightRow(
        children: [
          Expanded(
            child: GestureDetector(
              onTap: () => tapped = 'left',
              child: _card('left'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: GestureDetector(
              onTap: () => tapped = 'right',
              child: _card('right'),
            ),
          ),
        ],
      ),
    );
    await tester.tap(find.text('right'));
    expect(tapped, 'right');
    await tester.tap(find.text('left'));
    expect(tapped, 'left');
  });

  testWidgets('A divider keeps its width and takes the row\'s height', (
    tester,
  ) async {
    await show(
      tester,
      EqualHeightRow(
        children: [
          Expanded(child: _card('a', key: const Key('a'))),
          const VerticalDivider(width: 21, key: Key('divider')),
          Expanded(
            child: _card(
              'a much longer line that wraps onto lines',
              key: const Key('b'),
            ),
          ),
        ],
      ),
    );
    final divider = tester.getRect(find.byKey(const Key('divider')));
    final a = tester.getRect(find.byKey(const Key('a')));
    final b = tester.getRect(find.byKey(const Key('b')));
    expect(divider.width, 21);
    expect(a.width, 139.5);
    expect(b.width, 139.5);
    expect(divider.height, a.height);
    expect(a.height, b.height);
    expect(tester.takeException(), isNull);
  });

  testWidgets('When a child\'s text grows later, the row measures again', (
    tester,
  ) async {
    final text = ValueNotifier('short');
    await show(
      tester,
      EqualHeightRow(
        children: [
          Expanded(
            child: ValueListenableBuilder<String>(
              valueListenable: text,
              builder: (_, value, _) => _card(value, key: const Key('grows')),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(child: _card('b', key: const Key('other'))),
        ],
      ),
    );
    final before = tester.getSize(find.byKey(const Key('other'))).height;
    text.value = 'a much longer line of text that has to wrap onto lines';
    await tester.pump();
    final after = tester.getSize(find.byKey(const Key('other'))).height;
    expect(after, greaterThan(before));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'A fixed child with an Expanded part of its own fills the height',
    (tester) async {
      await show(
        tester,
        EqualHeightRow(
          children: [
            SizedBox(
              width: 24,
              child: Column(
                children: [
                  const SizedBox(width: 10, height: 10, key: Key('bullet')),
                  Expanded(
                    child: Container(
                      key: const Key('line'),
                      width: 1,
                      color: Colors.red,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _card(
                'a long line of text that has to wrap onto several lines',
                key: const Key('text'),
              ),
            ),
          ],
        ),
      );
      final text = tester.getRect(find.byKey(const Key('text')));
      final line = tester.getRect(find.byKey(const Key('line')));
      expect(line.bottom, text.bottom);
      expect(tester.takeException(), isNull);
    },
  );
}

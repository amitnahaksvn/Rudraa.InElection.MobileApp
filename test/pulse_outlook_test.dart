import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_election/features/pulse/data/election_outlook.dart';
import 'package:in_election/features/pulse/data/election_results.dart';
import 'package:in_election/features/pulse/presentation/election_outlook_pages.dart';
import 'package:share_plus/share_plus.dart';
import 'package:share_plus_platform_interface/share_plus_platform_interface.dart';

class _FakeShare extends SharePlatform {
  final shared = <ShareParams>[];

  @override
  Future<ShareResult> share(ShareParams params) async {
    shared.add(params);
    return ShareResult.unavailable;
  }
}

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);
  tearDown(() => ElectionOutlook.load = ElectionOutlook.fetch);

  test('A file with only results has no manifestos or polls', () {
    final outlook = ElectionOutlook.parse('{"elections": []}');
    expect(outlook.manifestos, isEmpty);
    expect(outlook.before, isEmpty);
    expect(outlook.after, isEmpty);
  });

  test('Logos and leader photos come from the file when it carries them', () {
    final outlook = ElectionOutlook.parse(
      '{"partyLogos": {"AAP": "https://x.test/aap.png"}, '
      '"exitPolls": [{"agency": "New Agency", '
      '"logo": "https://x.test/agency.png", '
      '"seats": [{"party": "AAP", "low": 60, "high": 70}], '
      '"leaders": [{"name": "A B", "party": "AAP", "pct": 40, '
      '"photo": "https://x.test/ab.jpg"}]}, '
      '{"agency": "Plain", "seats": [{"party": "AAP", "low": 50}]}]}',
    );
    expect(outlook.partyLogos['AAP'], 'https://x.test/aap.png');
    expect(outlook.after.first.logo, 'https://x.test/agency.png');
    expect(outlook.after.first.leaders.single.photo, 'https://x.test/ab.jpg');
    expect(outlook.after.last.logo, isNull);
    expect(ElectionOutlook.parse('{}').partyLogos, isEmpty);
  });

  testWidgets('Polls show their seat ranges, and what is still to come', (
    tester,
  ) async {
    ElectionOutlook.load = (_) async => ElectionOutlook.parse(
      '{"opinionPolls": [{"agency": "Sample Agency", "seats": '
      '[{"party": "AAA", "low": 10, "high": 20}, '
      '{"party": "BBB", "low": 5}]}]}',
    );
    await tester.pumpWidget(
      const MaterialApp(
        home: PollsPage(title: 'Goa polls', url: 'x'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Sample Agency'), findsOneWidget);
    expect(find.text('10–20'), findsWidgets);
    expect(find.text('5'), findsOneWidget);
    expect(find.text('No exit polls yet'), findsNothing);
    await tester.tap(find.text('Post-poll'));
    await tester.pumpAndSettle();
    expect(find.text('No exit polls yet'), findsOneWidget);
    expect(find.text('Before the vote'), findsNothing);
    await tester.tap(find.text('Pre-poll'));
    await tester.pumpAndSettle();
    expect(find.text('No exit polls yet'), findsNothing);
    expect(find.text('Sample Agency'), findsOneWidget);
  });

  for (final (label, url, shown) in const [
    ('with a link', ', "url": "https://x.test/poll"', true),
    ('without one', '', false),
  ]) {
    testWidgets('A poll $label ${shown ? 'shows' : 'has no'} Source', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      ElectionOutlook.load = (_) async => ElectionOutlook.parse(
        '{"opinionPolls": [{"agency": "Sample Agency"$url, "seats": '
        '[{"party": "AAA", "low": 10, "high": 20}, '
        '{"party": "BBB", "low": 5}]}]}',
      );
      await tester.pumpWidget(
        const MaterialApp(
          home: PollsPage(title: 'Goa polls', url: 'x'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Source'), shown ? findsOneWidget : findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Manifestos say so while there are none', (tester) async {
    ElectionOutlook.load = (_) async => const ElectionOutlook();
    await tester.pumpWidget(
      const MaterialApp(
        home: ManifestosPage(title: 'Goa', url: 'x'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('No manifestos yet'), findsOneWidget);
  });

  for (final (name, file) in const [
    ('Uttar Pradesh', '6aa6ab90ae38b6b1a37bce07'),
    ('Punjab', '6aa815e8e729634f9fcb754a'),
    ('Uttarakhand', '6aa7a8dee729634f9fcb6d11'),
  ]) {
    testWidgets('The published $name polls fit a small phone', (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final body = File('docs/election-results/$file.json').readAsStringSync();
      ElectionOutlook.load = (_) async => ElectionOutlook.parse(body);
      ElectionResult.load = (_) async => const [];
      addTearDown(() => ElectionResult.load = ElectionResult.fetch);
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: Brightness.dark),
          home: const PollsPage(title: 'Polls', url: 'x'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.drag(
        find.byType(SingleChildScrollView).first,
        const Offset(0, -3000),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Share sends the party\'s promises and a link to the page', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(402, 874);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final previous = SharePlatform.instance;
    final fake = _FakeShare();
    SharePlatform.instance = fake;
    addTearDown(() => SharePlatform.instance = previous);
    final body = File(
      'docs/election-results/6aa815e8e729634f9fcb754a.json',
    ).readAsStringSync();
    ElectionOutlook.load = (_) async => ElectionOutlook.parse(body);
    ElectionResult.load = (_) async => ElectionResult.parse(body);
    addTearDown(() => ElectionResult.load = ElectionResult.fetch);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(brightness: Brightness.dark),
        home: const ManifestosPage(
          title: 'Punjab manifestos',
          url: 'https://x.test/ElectionResults/6aa815e8e729634f9fcb754a.json',
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Share'));
    await tester.pumpAndSettle();
    expect(fake.shared, hasLength(1));
    final text = fake.shared.single.text!;
    expect(text, contains('Punjab party manifestos on'));
    expect(text, contains('Shiromani Akali Dal:'));
    expect(text, contains('•'));
    expect(text, contains('/m/6aa815e8e729634f9fcb754a'));
  });

  for (final brightness in Brightness.values) {
    testWidgets('A manifesto\'s details read as cards, ${brightness.name}', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(402, 874);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final body = File(
        'docs/election-results/6aa815e8e729634f9fcb754a.json',
      ).readAsStringSync();
      ElectionOutlook.load = (_) async => ElectionOutlook.parse(body);
      ElectionResult.load = (_) async => ElectionResult.parse(body);
      addTearDown(() => ElectionResult.load = ElectionResult.fetch);
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: brightness),
          home: const ManifestosPage(title: 'Punjab manifestos', url: 'x'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('View Details'));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.checklist_rounded), findsOneWidget);
      expect(find.byIcon(Icons.check_circle_rounded), findsWidgets);
      expect(
        find.text(
          'A summary of what the party says it will do. It is not an '
          'endorsement.',
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  }

  for (final (name, file) in const [
    ('Goa', '6a9ffc57066dccc65fc97baf'),
    ('Manipur', '6ad4fdab5e10090d3c6db8ae'),
    ('Punjab', '6aa815e8e729634f9fcb754a'),
    ('Uttar Pradesh', '6aa6ab90ae38b6b1a37bce07'),
    ('Uttarakhand', '6aa7a8dee729634f9fcb6d11'),
  ]) {
    for (final brightness in Brightness.values) {
      testWidgets('$name has its facts and issues, ${brightness.name}', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(320, 568);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final body = File(
          'docs/election-results/$file.json',
        ).readAsStringSync();
        ElectionOutlook.load = (_) async => ElectionOutlook.parse(body);
        ElectionResult.load = (_) async => ElectionResult.parse(body);
        addTearDown(() => ElectionResult.load = ElectionResult.fetch);
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(brightness: brightness),
            home: PollsPage(title: '$name polls', url: 'x'),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        // Manipur has no poll yet, so last time's result stands in.
        final none = name == 'Manipur';
        expect(
          find.textContaining('Party-wise'),
          none ? findsNothing : findsOneWidget,
        );
        expect(
          find.text('No opinion polls yet'),
          none ? findsOneWidget : findsNothing,
        );
        expect(tester.takeException(), isNull);
      });
    }
  }

  for (final (name, file) in const [
    ('Manipur', '6ad4fdab5e10090d3c6db8ae'),
    ('Uttar Pradesh', '6aa6ab90ae38b6b1a37bce07'),
    ('Goa', '6a9ffc57066dccc65fc97baf'),
  ]) {
    testWidgets('The published $name manifesto fits a small phone', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final body = File('docs/election-results/$file.json').readAsStringSync();
      ElectionOutlook.load = (_) async => ElectionOutlook.parse(body);
      ElectionResult.load = (_) async => const [];
      addTearDown(() => ElectionResult.load = ElectionResult.fetch);
      await tester.pumpWidget(
        const MaterialApp(
          home: ManifestosPage(title: 'Manifestos', url: 'x'),
        ),
      );
      await tester.pumpAndSettle();
      final topic = switch (name) {
        'Manipur' => 'Relief and rehabilitation',
        'Goa' => 'Land and planning',
        _ => 'Social justice',
      };
      expect(find.text(topic), findsWidgets);
      await tester.tap(find.text('View Details  →'));
      await tester.pumpAndSettle();
      expect(find.text('All promises'), findsNothing);
      expect(find.text(topic), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_election/core/theme/app_theme.dart';
import 'package:in_election/core/widgets/source_link.dart';
import 'package:in_election/features/settings/presentation/pages/terms_page.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  // Play rejected the first release under its Misleading Claims policy for
  // showing government information without a link to the official source.
  testWidgets('Terms page links every official government source', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light(), home: const TermsPage()),
    );
    await tester.pumpAndSettle();

    expect(
      find.textContaining('does not represent any government entity'),
      findsOneWidget,
    );
    for (final source in officialSources.entries) {
      final link = find.byWidgetPredicate(
        (w) => w is SourceLink && w.source == source.value,
      );
      await tester.scrollUntilVisible(link, 200);
      expect(link, findsOneWidget, reason: source.key);
      expect(Uri.parse(source.value).host, endsWith('.in'));
    }
  });
}

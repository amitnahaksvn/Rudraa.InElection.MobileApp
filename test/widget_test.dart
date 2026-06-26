import 'package:flutter_test/flutter_test.dart';
import 'package:in_election/app.dart';

void main() {
  testWidgets('App smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const InElectionApp());
    expect(find.text('InElection'), findsWidgets);
  });
}

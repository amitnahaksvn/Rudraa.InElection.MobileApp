// The code is six digits: Verify stays off until the sixth is typed, and the
// sixth sends it without a tap on Verify.
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:in_election/core/network/api_client.dart';
import 'package:in_election/core/storage/token_storage.dart';
import 'package:in_election/features/auth/data/repositories/auth_repository.dart';
import 'package:in_election/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:in_election/features/auth/presentation/pages/otp_page.dart';

void main() {
  setUp(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
    await TokenStorage.init();
  });

  Future<List<http.Request>> open(WidgetTester tester) async {
    final requests = <http.Request>[];
    final auth = AuthBloc(
      AuthRepository(
        ApiClient(
          transport: MockClient((request) async {
            requests.add(request);
            return http.Response('{"title":"Wrong code"}', 400);
          }),
        ),
      ),
    );
    addTearDown(auth.close);
    await tester.pumpWidget(
      BlocProvider.value(
        value: auth,
        child: const MaterialApp(home: OtpPage(phoneNumber: '+919876543210')),
      ),
    );
    await tester.pump();
    return requests;
  }

  Finder verify() => find.text('Verify & Sign in');

  testWidgets('five digits do not enable Verify or send anything', (
    tester,
  ) async {
    final requests = await open(tester);
    await tester.enterText(find.byType(TextField), '12345');
    await tester.pump();
    expect(requests, isEmpty);
    await tester.tap(verify());
    await tester.pump();
    expect(requests, isEmpty, reason: 'Verify is not ready at five digits');
  });

  testWidgets('four digits no longer enable Verify', (tester) async {
    final requests = await open(tester);
    await tester.enterText(find.byType(TextField), '1234');
    await tester.pump();
    await tester.tap(verify());
    await tester.pump();
    expect(requests, isEmpty);
  });

  testWidgets('the sixth digit sends the code by itself, once', (tester) async {
    final requests = await open(tester);
    await tester.enterText(find.byType(TextField), '12345');
    await tester.pump();
    await tester.enterText(find.byType(TextField), '123456');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(requests, hasLength(1));
    expect(requests.single.body, contains('123456'));
    // Nothing more is sent by the box's own redraws.
    await tester.pump(const Duration(seconds: 1));
    expect(requests, hasLength(1));
  });

  testWidgets('after a wrong code the box is cleared and a new one is sent', (
    tester,
  ) async {
    final requests = await open(tester);
    await tester.enterText(find.byType(TextField), '123456');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
    expect(requests, hasLength(1));
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      '',
    );
    await tester.enterText(find.byType(TextField), '654321');
    await tester.pump(const Duration(milliseconds: 100));
    expect(requests, hasLength(2));
    expect(requests.last.body, contains('654321'));
  });
}

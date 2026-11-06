import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:in_election/core/network/api_client.dart';

void main() {
  test('A public read sends no sign-in token and parses the answer', () async {
    late http.Request seen;
    final client = ApiClient(
      transport: MockClient((request) async {
        seen = request;
        return http.Response('{"ok": true}', 200);
      }),
    );
    final data = await client.getPublic('/api/NewsFeed?limit=5');
    expect(data, {'ok': true});
    expect(seen.headers.containsKey('Authorization'), isFalse);
    expect(seen.url.path, '/api/NewsFeed');
  });

  test('Without a cache time every read asks again', () async {
    var asked = 0;
    final client = ApiClient(
      transport: MockClient((_) async {
        asked++;
        return http.Response('[]', 200);
      }),
    );
    await client.getPublic('/a');
    await client.getPublic('/a');
    expect(asked, 2);
  });

  test('A cached answer is reused, and reads in flight are shared', () async {
    var asked = 0;
    final gate = Completer<void>();
    final client = ApiClient(
      transport: MockClient((_) async {
        asked++;
        await gate.future;
        return http.Response('[1, 2]', 200);
      }),
    );
    const minutes = Duration(minutes: 10);
    final first = client.getPublic('/years', cacheFor: minutes);
    final second = client.getPublic('/years', cacheFor: minutes);
    gate.complete();
    expect(await first, [1, 2]);
    expect(await second, [1, 2]);
    expect(await client.getPublic('/years', cacheFor: minutes), [1, 2]);
    expect(asked, 1);
    // Another path is its own entry.
    await client.getPublic('/other', cacheFor: minutes);
    expect(asked, 2);
  });

  test('A failed read is not kept', () async {
    var asked = 0;
    final client = ApiClient(
      transport: MockClient((_) async {
        asked++;
        return asked == 1
            ? http.Response('down', 503)
            : http.Response('{"n": 2}', 200);
      }),
    );
    const minutes = Duration(minutes: 10);
    await expectLater(
      client.getPublic('/x', cacheFor: minutes),
      throwsA(isA<ApiException>()),
    );
    await Future<void>.delayed(Duration.zero);
    expect(await client.getPublic('/x', cacheFor: minutes), {'n': 2});
    expect(asked, 2);
  });
}

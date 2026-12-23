import 'package:flutter_test/flutter_test.dart';
import 'package:in_election/features/ads/data/seen_ads.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  /// The native side: what the ad under each key says.
  var ads = <String, String>{};
  var time = DateTime(2026, 1, 1, 9);

  setUp(() {
    SeenAds.reset();
    time = DateTime(2026, 1, 1, 9);
    SeenAds.now = () => time;
    messenger.setMockMethodCallHandler(
      SeenAds.channel,
      (call) async => ads.remove(call.arguments),
    );
  });
  tearDown(() => messenger.setMockMethodCallHandler(SeenAds.channel, null));

  /// The key the ad is held under, or null when it is turned down.
  Future<String?> load(String ad) async {
    final key = SeenAds.newKey();
    ads[key] = ad;
    return await SeenAds.allow(key) ? key : null;
  }

  test('One ad is seen twice an hour and no more', () async {
    SeenAds.shown((await load('Acme | Buy'))!);
    SeenAds.shown((await load('Acme | Buy'))!);
    expect(await load('Acme | Buy'), isNull);
    expect(await load('Other | Try'), isNotNull, reason: 'another ad shows');

    time = time.add(SeenAds.window);
    expect(await load('Acme | Buy'), isNotNull);
  });

  test('An ad let go without being seen does not count', () async {
    for (var i = 0; i < 3; i++) {
      SeenAds.release((await load('Acme | Buy'))!);
    }
    expect(await load('Acme | Buy'), isNotNull);
  });

  test('Ads waiting to be seen count against the limit', () async {
    expect(await load('Acme | Buy'), isNotNull);
    expect(await load('Acme | Buy'), isNotNull);
    expect(await load('Acme | Buy'), isNull);
  });

  test('An ad that cannot be told apart is let through', () async {
    for (var i = 0; i < 3; i++) {
      expect(await SeenAds.allow(SeenAds.newKey()), isTrue);
    }
    messenger.setMockMethodCallHandler(SeenAds.channel, null);
    expect(await SeenAds.allow(SeenAds.newKey()), isTrue);
  });
}
